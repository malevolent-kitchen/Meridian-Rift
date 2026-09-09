/// Typed outcome shared by live measurement and saved-entry sanitization.
/datum/apartment_persistence_result
	var/classification = APARTMENT_PERSIST_DENIED
	var/reason = APARTMENT_PERSIST_REASON_MALFORMED
	var/list/canonical_entry

/datum/apartment_persistence_result/New(classification, reason, list/canonical_entry)
	src.classification = classification
	src.reason = reason
	src.canonical_entry = canonical_entry

/// One mutable counter set is carried across the complete apartment graph.
/datum/apartment_persistence_budget
	var/top_level_count = 0
	var/total_count = 0
	var/max_depth_seen = 0

/datum/apartment_persistence_budget/proc/admit(depth, top_level)
	if(depth > CONDO_CONTAINER_MAX_NESTING_DEPTH)
		return APARTMENT_PERSIST_REASON_DEPTH_CAP
	if(top_level && top_level_count >= CONDO_APARTMENT_OBJECT_CAP)
		return APARTMENT_PERSIST_REASON_TOP_LEVEL_CAP
	if(total_count >= CONDO_APARTMENT_TOTAL_OBJECT_CAP)
		return APARTMENT_PERSIST_REASON_TOTAL_CAP
	if(top_level)
		top_level_count++
	total_count++
	max_depth_seen = max(max_depth_seen, depth)
	return null

/// One explicitly bounded primitive field an exact finish adapter may persist.
/datum/apartment_persisted_field
	var/kind
	var/minimum
	var/maximum
	var/max_length
	var/list/allowed_values

/datum/apartment_persisted_field/New(kind, minimum, maximum, max_length, list/allowed_values)
	src.kind = kind
	src.minimum = minimum
	src.maximum = maximum
	src.max_length = max_length
	src.allowed_values = allowed_values

/datum/apartment_persisted_field/proc/is_valid(value)
	switch(kind)
		if(APARTMENT_PERSIST_FIELD_TEXT)
			return istext(value) && length_char(value) <= max_length
		if(APARTMENT_PERSIST_FIELD_COLOR)
			return istext(value) && length(value) <= max_length && !isnull(sanitize_hexcolor(value, default = null))
		if(APARTMENT_PERSIST_FIELD_NUMBER)
			return isnum(value) && value >= minimum && value <= maximum
		if(APARTMENT_PERSIST_FIELD_ENUM)
			return !islist(value) && (value in allowed_values)
	return FALSE

/datum/apartment_persisted_field/proc/canonicalize(value)
	if(kind == APARTMENT_PERSIST_FIELD_COLOR)
		return sanitize_hexcolor(value, default = null)
	return value

/// Exact turf-finish schema. Floors remain opt-in because they alter a protected coordinate's perimeter state.
/datum/apartment_finish_adapter
	var/registered_type
	var/list/fields = list()
	var/list/dirty_signals = list(COMSIG_ATOM_DIR_CHANGE)

/datum/apartment_finish_adapter/New(list/fields, list/dirty_signals)
	if(fields)
		src.fields = fields
	if(dirty_signals)
		src.dirty_signals = dirty_signals

/datum/apartment_finish_adapter/proc/copy_for_type(type_path)
	var/datum/apartment_finish_adapter/copy = new type(fields, dirty_signals)
	copy.registered_type = type_path
	return copy

/datum/apartment_finish_adapter/proc/build_live_vars(atom/target, datum/apartment_persistence_result/result)
	var/list/canonical_vars = list()
	for(var/field_name in fields)
		var/current_value = target.vars[field_name]
		if(current_value == initial(target.vars[field_name]))
			continue
		var/datum/apartment_persisted_field/field = fields[field_name]
		if(!field.is_valid(current_value))
			result.classification = APARTMENT_PERSIST_DENIED
			result.reason = APARTMENT_PERSIST_REASON_FIELD_BOUNDS
			return null
		canonical_vars[field_name] = field.canonicalize(current_value)
	return canonical_vars

/datum/apartment_finish_adapter/proc/sanitize_saved_vars(list/raw_vars, datum/apartment_persistence_result/result)
	var/list/canonical_vars = list()
	if(isnull(raw_vars))
		return canonical_vars
	if(!islist(raw_vars))
		result.classification = APARTMENT_PERSIST_DENIED
		result.reason = APARTMENT_PERSIST_REASON_MALFORMED
		return null
	for(var/field_name in raw_vars)
		if(!istext(field_name) || isnull(fields[field_name]))
			result.classification = APARTMENT_PERSIST_DENIED
			result.reason = APARTMENT_PERSIST_REASON_UNKNOWN_FIELD
			return null
		var/datum/apartment_persisted_field/field = fields[field_name]
		var/value = raw_vars[field_name]
		if(!field.is_valid(value))
			result.classification = APARTMENT_PERSIST_DENIED
			result.reason = APARTMENT_PERSIST_REASON_FIELD_BOUNDS
			return null
		canonical_vars[field_name] = field.canonicalize(value)
	return canonical_vars

/datum/apartment_finish_adapter/proc/apply_saved_vars(atom/target, list/canonical_vars)
	for(var/field_name in canonical_vars)
		target.vars[field_name] = canonical_vars[field_name]

/// Apartment persistence removes structural/damage and resource vars from the map export contract.
/// The remaining list is still owned by the concrete object's get_save_vars() implementation.
/proc/condo_get_save_vars(atom/target)
	SHOULD_NOT_SLEEP(TRUE)
	if(!target)
		return list()
	var/list/save_vars = target.get_save_vars()
	if(!islist(save_vars))
		return list()
	save_vars -= list(
		"dir",
		"icon",
		"atom_integrity",
		"max_integrity",
		"integrity_failure",
		"damage_deflection",
		"resistance_flags",
		"initial_gas_mix",
	)
	return save_vars

/// Optional per-implementation semantic validation for a get_save_vars() field.
/atom/proc/condo_validate_saved_var(var_name, value)
	return TRUE

/// Optional post-application hook for state that needs an implementation-specific refresh.
/atom/proc/condo_after_state_restored(list/restored_fields)
	update_appearance()

/// Single owner of broad object eligibility, exact finish eligibility, and symmetric graph accounting.
/datum/apartment_persistence_policy
	var/list/finish_adapters = list()
	var/list/immutable_template_turfs = list()

/datum/apartment_persistence_policy/New()
	register_default_finish_adapters()
	register_immutable_template_turfs()

/datum/apartment_persistence_policy/proc/register_finish_adapter(type_path, datum/apartment_finish_adapter/adapter)
	PROTECTED_PROC(TRUE)
	if(!ispath(type_path, /turf/open/floor) || !adapter)
		CRASH("Apartment finish adapter registration requires an exact open-floor type and adapter.")
	finish_adapters[type_path] = adapter.copy_for_type(type_path)

/datum/apartment_persistence_policy/proc/get_finish_adapter(type_path)
	return finish_adapters[type_path]

/datum/apartment_persistence_policy/proc/classify_live_atom(atom/target)
	if(ismob(target) || isprojectile(target) || iseffect(target))
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_TRANSIENT, APARTMENT_PERSIST_REASON_TRANSIENT)
	if(!isobj(target) || QDELETED(target))
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_UNKNOWN_TYPE)
	var/obj/object_target = target
	if((object_target.flags_1 & HOLOGRAM_1) || is_district_block_architecture(object_target) || istype(object_target, /obj/structure/fluff/airlock_filler) || istype(object_target, /obj/structure/apartment_panel) || HAS_TRAIT(object_target, TRAIT_CONTRABAND) || HAS_TRAIT(object_target, TRAIT_APARTMENT_SHELL))
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_UNSAFE)
	if(SScondos?.item_blacklist && is_type_in_list(object_target, SScondos.item_blacklist))
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_UNSAFE)
	return new /datum/apartment_persistence_result(APARTMENT_PERSIST_ALLOWED, APARTMENT_PERSIST_REASON_ALLOWED)

/datum/apartment_persistence_policy/proc/classify_saved_type(type_path)
	if(ispath(type_path, /mob) || ispath(type_path, /obj/projectile) || ispath(type_path, /obj/effect))
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_TRANSIENT, APARTMENT_PERSIST_REASON_TRANSIENT)
	if(!ispath(type_path, /obj))
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_UNKNOWN_TYPE)
	if(ispath(type_path, /obj/machinery/door/airlock/district_slot) || ispath(type_path, /obj/structure/apartment_mailbox) || ispath(type_path, /obj/structure/fans/tiny/invisible) || ispath(type_path, /obj/structure/fluff/airlock_filler) || ispath(type_path, /obj/structure/apartment_panel))
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_UNSAFE)
	if(SScondos?.item_blacklist && is_path_in_list(type_path, SScondos.item_blacklist))
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_UNSAFE)
	return new /datum/apartment_persistence_result(APARTMENT_PERSIST_ALLOWED, APARTMENT_PERSIST_REASON_ALLOWED)

/datum/apartment_persistence_policy/proc/is_globally_forbidden_field(field_name)
	var/static/list/forbidden_fields = list(
		"atom_integrity" = TRUE,
		"max_integrity" = TRUE,
		"integrity_failure" = TRUE,
		"damage_deflection" = TRUE,
		"resistance_flags" = TRUE,
		"icon" = TRUE,
		"loc" = TRUE,
		"type" = TRUE,
		"x" = TRUE,
		"y" = TRUE,
		"z" = TRUE,
		"contents" = TRUE,
		"client" = TRUE,
		"key" = TRUE,
		"ckey" = TRUE,
		"verbs" = TRUE,
		"appearance" = TRUE,
		"overlays" = TRUE,
		"vis_contents" = TRUE,
		"filters" = TRUE,
		"transform" = TRUE,
		"initial_gas_mix" = TRUE,
	)
	return forbidden_fields[field_name]

/datum/apartment_persistence_policy/proc/fail_field(datum/apartment_persistence_result/result, reason = APARTMENT_PERSIST_REASON_FIELD_BOUNDS)
	result.classification = APARTMENT_PERSIST_DENIED
	result.reason = reason
	return null

/// Encodes only JSON-safe scalar/path/list state into an unambiguous, bounded representation.
/datum/apartment_persistence_policy/proc/canonicalize_live_value(value, depth, list/value_budget, list/visited, datum/apartment_persistence_result/result)
	value_budget["nodes"] = (value_budget["nodes"] || 0) + 1
	if(value_budget["nodes"] > CONDO_PERSISTED_VALUE_NODE_CAP)
		return fail_field(result)
	if(isnull(value) || isnum(value))
		return value
	if(ispath(value))
		var/path_text = "[value]"
		if(length(path_text) > CONDO_PERSISTED_TYPEPATH_LENGTH_CAP)
			return fail_field(result)
		return list("$apartment_kind" = "path", "value" = path_text)
	if(istext(value))
		if(length_char(value) > CONDO_PERSISTED_TEXT_LENGTH_CAP)
			return fail_field(result)
		return value
	if(!islist(value) || depth >= CONDO_PERSISTED_VALUE_DEPTH_CAP)
		return fail_field(result)
	var/list/source_list = value
	if(length(source_list) > CONDO_PERSISTED_COLLECTION_CAP)
		return fail_field(result)
	var/reference_key = REF(source_list)
	if(visited[reference_key])
		return fail_field(result, APARTMENT_PERSIST_REASON_DUPLICATE)
	visited[reference_key] = source_list
	var/list/canonical_entries = list()
	for(var/index in 1 to length(source_list))
		var/raw_key = source_list[index]
		var/raw_value = raw_key
		var/is_association = FALSE
		// Match kvpify_list(): numeric entries are positional; nonnumeric keys with values are associative.
		if(!isnull(raw_key) && !isnum(raw_key) && !isnull(source_list[raw_key]))
			is_association = TRUE
			raw_value = source_list[raw_key]
		var/canonical_key = canonicalize_live_value(is_association ? raw_key : index, depth + 1, value_budget, visited, result)
		if(result.classification != APARTMENT_PERSIST_ALLOWED)
			return null
		var/canonical_value = canonicalize_live_value(raw_value, depth + 1, value_budget, visited, result)
		if(result.classification != APARTMENT_PERSIST_ALLOWED)
			return null
		canonical_entries += list(list("association" = is_association, "key" = canonical_key, "value" = canonical_value))
	return list("$apartment_kind" = "list", "entries" = canonical_entries)

/// Rebuilds a canonical value from hostile JSON without accepting arbitrary list shapes.
/datum/apartment_persistence_policy/proc/sanitize_saved_value(value, depth, list/value_budget, list/visited, datum/apartment_persistence_result/result)
	value_budget["nodes"] = (value_budget["nodes"] || 0) + 1
	if(value_budget["nodes"] > CONDO_PERSISTED_VALUE_NODE_CAP)
		return fail_field(result)
	if(isnull(value) || isnum(value))
		return value
	if(istext(value))
		if(length_char(value) > CONDO_PERSISTED_TEXT_LENGTH_CAP)
			return fail_field(result)
		return value
	if(!islist(value))
		return fail_field(result)
	var/list/raw_tag = value
	var/reference_key = REF(raw_tag)
	if(visited[reference_key])
		return fail_field(result, APARTMENT_PERSIST_REASON_DUPLICATE)
	visited[reference_key] = raw_tag
	var/kind = raw_tag["$apartment_kind"]
	if(kind == "path")
		for(var/key in raw_tag)
			if(!(key in list("$apartment_kind", "value")))
				return fail_field(result, APARTMENT_PERSIST_REASON_MALFORMED)
		var/path_text = raw_tag["value"]
		var/resolved_path = istext(path_text) ? text2path(path_text) : null
		if(!resolved_path || length(path_text) > CONDO_PERSISTED_TYPEPATH_LENGTH_CAP)
			return fail_field(result)
		return list("$apartment_kind" = "path", "value" = "[resolved_path]")
	if(kind != "list")
		return fail_field(result, APARTMENT_PERSIST_REASON_MALFORMED)
	if(depth >= CONDO_PERSISTED_VALUE_DEPTH_CAP)
		return fail_field(result)
	for(var/key in raw_tag)
		if(!(key in list("$apartment_kind", "entries")))
			return fail_field(result, APARTMENT_PERSIST_REASON_MALFORMED)
	var/list/raw_entries = raw_tag["entries"]
	if(!islist(raw_entries) || length(raw_entries) > CONDO_PERSISTED_COLLECTION_CAP)
		return fail_field(result)
	var/list/canonical_entries = list()
	for(var/index in 1 to length(raw_entries))
		var/raw_entry = raw_entries[index]
		if(!islist(raw_entry))
			return fail_field(result, APARTMENT_PERSIST_REASON_MALFORMED)
		for(var/key in raw_entry)
			if(!(key in list("association", "key", "value")))
				return fail_field(result, APARTMENT_PERSIST_REASON_MALFORMED)
		var/is_association = raw_entry["association"]
		if(!isnum(is_association) || !(is_association in list(FALSE, TRUE)))
			return fail_field(result, APARTMENT_PERSIST_REASON_MALFORMED)
		var/canonical_key = sanitize_saved_value(raw_entry["key"], depth + 1, value_budget, visited, result)
		if(result.classification != APARTMENT_PERSIST_ALLOWED)
			return null
		if(!is_association && canonical_key != index)
			return fail_field(result, APARTMENT_PERSIST_REASON_MALFORMED)
		var/canonical_value = sanitize_saved_value(raw_entry["value"], depth + 1, value_budget, visited, result)
		if(result.classification != APARTMENT_PERSIST_ALLOWED)
			return null
		canonical_entries += list(list("association" = !!is_association, "key" = canonical_key, "value" = canonical_value))
	return list("$apartment_kind" = "list", "entries" = canonical_entries)

/datum/apartment_persistence_policy/proc/is_semantically_valid_field(atom/target, field_name, value)
	switch(field_name)
		if("name")
			return istext(value) && length_char(value) <= MAX_NAME_LEN && reject_bad_text(value, MAX_NAME_LEN, FALSE) == value
		if("icon_state")
			return (isnull(value) || (istext(value) && length_char(value) <= CONDO_PERSISTED_ICON_STATE_LENGTH_CAP)) && !target.smoothing_flags
		if("pixel_x")
			return isnum(value) && value >= -4 * ICON_SIZE_X && value <= 4 * ICON_SIZE_X
		if("pixel_y")
			return isnum(value) && value >= -4 * ICON_SIZE_Y && value <= 4 * ICON_SIZE_Y
		if("amount")
			return isstack(target) && isnum(value) && value == round(value) && value > 0 && value <= target.vars["max_amount"]
		if("anchored", "density", "opacity")
			return isnum(value) && (value == FALSE || value == TRUE)
		if("color")
			if(isnull(value))
				return TRUE
			if(istext(value))
				return length_char(value) <= CONDO_PERSISTED_COLOR_LENGTH_CAP
			if(!islist(value) || length(value) > 25)
				return FALSE
			for(var/component in value)
				if(!isnum(component))
					return FALSE
			return TRUE

	var/current_value = target.vars[field_name]
	var/expected_value = !isnull(current_value) ? current_value : initial(target.vars[field_name])
	if(!isnull(expected_value))
		if(ispath(expected_value) != ispath(value))
			return FALSE
		if(!ispath(expected_value))
			if(isnum(expected_value) != isnum(value) || istext(expected_value) != istext(value) || islist(expected_value) != islist(value))
				return FALSE
	return target.condo_validate_saved_var(field_name, value)

/datum/apartment_persistence_policy/proc/build_live_vars(atom/target, datum/apartment_persistence_result/result)
	var/list/save_vars = condo_get_save_vars(target)
	if(length(save_vars) > CONDO_PERSISTED_VAR_CAP)
		return fail_field(result)
	var/list/field_names = list()
	for(var/field_name in save_vars)
		if(!istext(field_name) || length(field_name) > CONDO_PERSISTED_FIELD_NAME_LENGTH_CAP || is_globally_forbidden_field(field_name) || !(field_name in target.vars))
			return fail_field(result, APARTMENT_PERSIST_REASON_UNKNOWN_FIELD)
		if(!(field_name in field_names))
			field_names += field_name
	field_names = sort_list(field_names)
	var/list/canonical_vars = list()
	var/list/value_budget = list("nodes" = 0)
	var/list/visited = list()
	for(var/field_name in field_names)
		var/current_value = target.vars[field_name]
		if(!issaved(target.vars[field_name]))
			continue
		if(field_name == "icon_state" && target.smoothing_flags)
			continue
		if(islist(current_value))
			if(!length(current_value))
				continue
		else if(current_value == initial(target.vars[field_name]))
			continue
		if(!is_semantically_valid_field(target, field_name, current_value))
			return fail_field(result)
		var/canonical_value = canonicalize_live_value(current_value, 0, value_budget, visited, result)
		if(result.classification != APARTMENT_PERSIST_ALLOWED)
			return null
		canonical_vars[field_name] = canonical_value
	return canonical_vars

/datum/apartment_persistence_policy/proc/sanitize_saved_vars(raw_vars, datum/apartment_persistence_result/result)
	var/list/canonical_vars = list()
	if(isnull(raw_vars))
		return canonical_vars
	if(!islist(raw_vars) || length(raw_vars) > CONDO_PERSISTED_VAR_CAP)
		return fail_field(result, APARTMENT_PERSIST_REASON_MALFORMED)
	var/list/field_names = list()
	for(var/field_name in raw_vars)
		if(!istext(field_name) || length(field_name) > CONDO_PERSISTED_FIELD_NAME_LENGTH_CAP)
			return fail_field(result, APARTMENT_PERSIST_REASON_MALFORMED)
		if(is_globally_forbidden_field(field_name))
			return fail_field(result, APARTMENT_PERSIST_REASON_UNKNOWN_FIELD)
		field_names += field_name
	field_names = sort_list(field_names)
	var/list/value_budget = list("nodes" = 0)
	var/list/visited = list()
	for(var/field_name in field_names)
		var/raw_value = raw_vars[field_name]
		if(field_name == "name" && (!istext(raw_value) || length_char(raw_value) > MAX_NAME_LEN || reject_bad_text(raw_value, MAX_NAME_LEN, FALSE) != raw_value))
			return fail_field(result)
		if(field_name == "icon_state" && !(isnull(raw_value) || (istext(raw_value) && length_char(raw_value) <= CONDO_PERSISTED_ICON_STATE_LENGTH_CAP)))
			return fail_field(result)
		var/canonical_value = sanitize_saved_value(raw_value, 0, value_budget, visited, result)
		if(result.classification != APARTMENT_PERSIST_ALLOWED)
			return null
		canonical_vars[field_name] = canonical_value
	return canonical_vars

/datum/apartment_persistence_policy/proc/decode_canonical_value(value, datum/apartment_persistence_result/result)
	if(!islist(value))
		return value
	var/list/tagged_value = value
	switch(tagged_value["$apartment_kind"])
		if("path")
			var/resolved_path = text2path(tagged_value["value"])
			if(!resolved_path)
				return fail_field(result)
			return resolved_path
		if("list")
			var/list/decoded = list()
			var/list/entries = tagged_value["entries"]
			for(var/list/entry as anything in entries)
				var/decoded_key = decode_canonical_value(entry["key"], result)
				if(result.classification != APARTMENT_PERSIST_ALLOWED)
					return null
				var/decoded_value = decode_canonical_value(entry["value"], result)
				if(result.classification != APARTMENT_PERSIST_ALLOWED)
					return null
				if(entry["association"])
					decoded[decoded_key] = decoded_value
				else
					decoded += list(decoded_value)
			return decoded
	return fail_field(result, APARTMENT_PERSIST_REASON_MALFORMED)

/datum/apartment_persistence_policy/proc/apply_object_canonical_entry(obj/target, list/canonical_entry)
	if(!target || QDELETED(target) || "[target.type]" != canonical_entry["type"])
		return FALSE
	var/datum/apartment_persistence_result/classification = classify_live_atom(target)
	if(classification.classification != APARTMENT_PERSIST_ALLOWED)
		return FALSE
	var/list/trusted_fields = condo_get_save_vars(target)
	var/list/canonical_vars = canonical_entry["vars"]
	if(!islist(canonical_vars))
		canonical_vars = list()
	var/list/decoded_names = list()
	var/list/decoded_values = list()
	var/datum/apartment_persistence_result/decode_result = new(APARTMENT_PERSIST_ALLOWED, APARTMENT_PERSIST_REASON_ALLOWED)
	for(var/field_name in canonical_vars)
		if(!(field_name in trusted_fields) || is_globally_forbidden_field(field_name) || !(field_name in target.vars))
			return FALSE
		var/decoded_value = decode_canonical_value(canonical_vars[field_name], decode_result)
		if(decode_result.classification != APARTMENT_PERSIST_ALLOWED || !is_semantically_valid_field(target, field_name, decoded_value))
			return FALSE
		decoded_names += field_name
		decoded_values += list(decoded_value)
	target.setDir(canonical_entry["dir"])
	for(var/index in 1 to length(decoded_names))
		target.vars[decoded_names[index]] = decoded_values[index]
	target.condo_after_state_restored(decoded_names)
	return TRUE

/datum/apartment_persistence_policy/proc/measure_live_subtree(
	obj/root,
	depth,
	top_level,
	datum/apartment_persistence_budget/budget,
	list/visited,
	build_canonical = TRUE,
	obj/excluded_root,
	datum/apartment_snapshot/manifest,
	atom/manifest_parent,
	persistent_sibling_ordinal,
	obj/prospective_root,
	atom/prospective_destination,
)
	SHOULD_NOT_SLEEP(TRUE)
	budget ||= new
	visited ||= list()
	if(root == excluded_root)
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_ALLOWED, APARTMENT_PERSIST_REASON_ALLOWED)
	var/datum/apartment_persistence_result/result = classify_live_atom(root)
	if(result.classification != APARTMENT_PERSIST_ALLOWED)
		return result
	var/reference_key = REF(root)
	if(visited[reference_key])
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_DUPLICATE)
	visited[reference_key] = root
	var/budget_failure = budget.admit(depth, top_level)
	if(budget_failure)
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, budget_failure)
	if(manifest && !manifest.record_live_atom(root, manifest_parent, persistent_sibling_ordinal))
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_MALFORMED)
	var/list/canonical_entry
	if(build_canonical)
		canonical_entry = list("type" = "[root.type]", "dir" = root.dir)
		result.canonical_entry = canonical_entry
		var/list/canonical_vars = build_live_vars(root, result)
		if(result.classification != APARTMENT_PERSIST_ALLOWED)
			return result
		if(length(canonical_vars))
			canonical_entry["vars"] = canonical_vars
	var/list/canonical_contents = list()
	var/persistent_children = 0
	var/list/children = root.contents
	if(prospective_root)
		children = children.Copy()
		children -= prospective_root
		if(root == prospective_destination)
			children += prospective_root
	for(var/atom/child as anything in children)
		if(child == excluded_root)
			continue
		var/datum/apartment_persistence_result/child_classification = classify_live_atom(child)
		if(child_classification.classification == APARTMENT_PERSIST_TRANSIENT)
			continue
		if(child_classification.classification != APARTMENT_PERSIST_ALLOWED)
			return child_classification
		persistent_children++
		if(persistent_children > CONDO_CONTAINER_CONTENTS_CAP)
			return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_CHILD_CAP)
		var/datum/apartment_persistence_result/child_result = measure_live_subtree(child, depth + 1, FALSE, budget, visited, build_canonical, excluded_root, manifest, root, persistent_children, prospective_root, prospective_destination)
		if(child_result.classification != APARTMENT_PERSIST_ALLOWED)
			return child_result
		if(build_canonical)
			canonical_contents += list(child_result.canonical_entry)
	if(build_canonical && length(canonical_contents))
		canonical_entry["contents"] = canonical_contents
	return result

/// No-instantiation preflight: exact resolved types, record shape, bounded values, and complete graph budget.
/datum/apartment_persistence_policy/proc/sanitize_saved_entry(list/raw, depth, top_level, datum/apartment_persistence_budget/budget, list/visited)
	budget ||= new
	visited ||= list()
	if(!islist(raw))
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_MALFORMED)
	var/reference_key = REF(raw)
	if(visited[reference_key])
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_DUPLICATE)
	visited[reference_key] = raw
	var/static/list/allowed_keys = list("type", "dir", "offset_x", "offset_y", "vars", "contents")
	for(var/key in raw)
		if(!istext(key) || !(key in allowed_keys))
			return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_MALFORMED)
	if(!istext(raw["type"]) || length(raw["type"]) > CONDO_PERSISTED_TYPEPATH_LENGTH_CAP || !isnum(raw["dir"]) || !(raw["dir"] in GLOB.alldirs))
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_MALFORMED)
	if(isnull(raw["offset_x"]) != isnull(raw["offset_y"]))
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_MALFORMED)
	if(!isnull(raw["offset_x"]) && (!isnum(raw["offset_x"]) || !isnum(raw["offset_y"]) || raw["offset_x"] != round(raw["offset_x"]) || raw["offset_y"] != round(raw["offset_y"])))
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_FIELD_BOUNDS)
	if(!top_level && (!isnull(raw["offset_x"]) || !isnull(raw["offset_y"])))
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_MALFORMED)
	var/type_path = text2path(raw["type"])
	var/datum/apartment_persistence_result/result = classify_saved_type(type_path)
	if(result.classification != APARTMENT_PERSIST_ALLOWED)
		return result
	var/budget_failure = budget.admit(depth, top_level)
	if(budget_failure)
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, budget_failure)
	var/list/canonical_entry = list("type" = "[type_path]", "dir" = raw["dir"])
	result.canonical_entry = canonical_entry
	if(!isnull(raw["offset_x"]))
		canonical_entry["offset_x"] = raw["offset_x"]
		canonical_entry["offset_y"] = raw["offset_y"]
	var/list/canonical_vars = sanitize_saved_vars(raw["vars"], result)
	if(result.classification != APARTMENT_PERSIST_ALLOWED)
		return result
	if(length(canonical_vars))
		canonical_entry["vars"] = canonical_vars
	var/raw_contents = raw["contents"]
	if(!isnull(raw_contents) && !islist(raw_contents))
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_MALFORMED)
	var/list/canonical_contents = list()
	var/persistent_children = 0
	for(var/raw_child as anything in raw_contents)
		if(!islist(raw_child) || !istext(raw_child["type"]))
			return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_MALFORMED)
		var/datum/apartment_persistence_result/child_classification = classify_saved_type(text2path(raw_child["type"]))
		if(child_classification.classification == APARTMENT_PERSIST_TRANSIENT)
			continue
		if(child_classification.classification != APARTMENT_PERSIST_ALLOWED)
			return child_classification
		persistent_children++
		if(persistent_children > CONDO_CONTAINER_CONTENTS_CAP)
			return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_CHILD_CAP)
		var/datum/apartment_persistence_result/child_result = sanitize_saved_entry(raw_child, depth + 1, FALSE, budget, visited)
		if(child_result.classification != APARTMENT_PERSIST_ALLOWED)
			return child_result
		canonical_contents += list(child_result.canonical_entry)
	if(length(canonical_contents))
		canonical_entry["contents"] = canonical_contents
	return result

/datum/apartment_persistence_policy/proc/build_live_finish_entry(turf/target, offset_x, offset_y)
	var/datum/apartment_finish_adapter/adapter = get_finish_adapter(target?.type)
	if(!adapter)
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_UNKNOWN_TYPE)
	var/datum/apartment_persistence_result/result = new(APARTMENT_PERSIST_ALLOWED, APARTMENT_PERSIST_REASON_ALLOWED)
	var/list/canonical_entry = list("type" = "[target.type]", "dir" = target.dir, "offset_x" = offset_x, "offset_y" = offset_y)
	result.canonical_entry = canonical_entry
	var/list/canonical_vars = adapter.build_live_vars(target, result)
	if(result.classification != APARTMENT_PERSIST_ALLOWED)
		return result
	if(length(canonical_vars))
		canonical_entry["vars"] = canonical_vars
	return result

/datum/apartment_persistence_policy/proc/sanitize_saved_finish_entry(list/raw)
	if(!islist(raw))
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_MALFORMED)
	var/static/list/allowed_keys = list("type", "dir", "offset_x", "offset_y", "vars")
	for(var/key in raw)
		if(!istext(key) || !(key in allowed_keys))
			return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_MALFORMED)
	if(!istext(raw["type"]) || !isnum(raw["dir"]) || !(raw["dir"] in GLOB.alldirs))
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_MALFORMED)
	if(!isnum(raw["offset_x"]) || !isnum(raw["offset_y"]) || raw["offset_x"] != round(raw["offset_x"]) || raw["offset_y"] != round(raw["offset_y"]))
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_FIELD_BOUNDS)
	var/type_path = text2path(raw["type"])
	var/datum/apartment_finish_adapter/adapter = get_finish_adapter(type_path)
	if(!adapter)
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_UNKNOWN_TYPE)
	var/datum/apartment_persistence_result/result = new(APARTMENT_PERSIST_ALLOWED, APARTMENT_PERSIST_REASON_ALLOWED)
	var/list/canonical_entry = list("type" = "[type_path]", "dir" = raw["dir"], "offset_x" = raw["offset_x"], "offset_y" = raw["offset_y"])
	result.canonical_entry = canonical_entry
	var/list/canonical_vars = adapter.sanitize_saved_vars(raw["vars"], result)
	if(result.classification != APARTMENT_PERSIST_ALLOWED)
		return result
	if(length(canonical_vars))
		canonical_entry["vars"] = canonical_vars
	return result

/datum/apartment_persistence_policy/proc/apply_canonical_entry(atom/target, list/canonical_entry)
	if(isobj(target))
		return apply_object_canonical_entry(target, canonical_entry)
	var/datum/apartment_finish_adapter/adapter = get_finish_adapter(target?.type)
	if(!adapter || "[target.type]" != canonical_entry["type"])
		return FALSE
	target.setDir(canonical_entry["dir"])
	adapter.apply_saved_vars(target, canonical_entry["vars"])
	return TRUE

/datum/apartment_persistence_policy/proc/classify_template_turf(type_path)
	if(type_path == /turf/open/floor/plating || type_path == /turf/open/floor/plating/apartment_structural)
		return APARTMENT_OFFSET_FINISHABLE_FLOOR
	if(get_finish_adapter(type_path))
		return APARTMENT_OFFSET_FINISHABLE_FLOOR
	if(ispath(type_path, /turf/closed) || ispath(type_path, /turf/open/space) || immutable_template_turfs[type_path])
		return APARTMENT_OFFSET_IMMUTABLE_SHELL
	return null

/datum/apartment_persistence_policy/proc/register_default_finish_adapters()
	PRIVATE_PROC(TRUE)
	var/list/finish_fields = list(
		"color" = new /datum/apartment_persisted_field(APARTMENT_PERSIST_FIELD_COLOR, max_length = 9),
	)
	var/datum/apartment_finish_adapter/finish_adapter = new(finish_fields, list(COMSIG_ATOM_DIR_CHANGE, COMSIG_ATOM_COLOR_UPDATED))
	var/static/list/finish_types = list(
		/turf/open/floor/asphalt,
		/turf/open/floor/carpet,
		/turf/open/floor/carpet/black,
		/turf/open/floor/carpet/blue,
		/turf/open/floor/carpet/donk,
		/turf/open/floor/carpet/green,
		/turf/open/floor/carpet/kinaris/black,
		/turf/open/floor/carpet/lone,
		/turf/open/floor/carpet/lone/star,
		/turf/open/floor/carpet/neon/simple/purple,
		/turf/open/floor/carpet/orange,
		/turf/open/floor/carpet/purple,
		/turf/open/floor/carpet/red,
		/turf/open/floor/carpet/royalblue,
		/turf/open/floor/circuit/red/off,
		/turf/open/floor/glass,
		/turf/open/floor/glass/reinforced,
		/turf/open/floor/glass/bronze,
		/turf/open/floor/glass/titatanium,
		/turf/open/floor/glass/plastitatanium,
		/turf/open/floor/glass/stained_red,
		/turf/open/floor/glass/stained_orange,
		/turf/open/floor/glass/stained_yellow,
		/turf/open/floor/glass/stained_green,
		/turf/open/floor/glass/stained_blue,
		/turf/open/floor/glass/stained_purple,
		/turf/open/floor/glass/stained_white,
		/turf/open/floor/glass/stained_black,
		/turf/open/floor/grass,
		/turf/open/floor/iron,
		/turf/open/floor/iron/dark,
		/turf/open/floor/iron/dark/brick,
		/turf/open/floor/iron/dark/diagonal,
		/turf/open/floor/iron/dark/herringbone,
		/turf/open/floor/iron/dark/small,
		/turf/open/floor/iron/dark/smooth_large,
		/turf/open/floor/iron/dark/textured_edge,
		/turf/open/floor/iron/freezer,
		/turf/open/floor/iron/kitchen,
		/turf/open/floor/iron/lowered,
		/turf/open/floor/iron/pool,
		/turf/open/floor/iron/pool/cobble/corner,
		/turf/open/floor/iron/sepia,
		/turf/open/floor/iron/showroomfloor,
		/turf/open/floor/iron/smooth_large,
		/turf/open/floor/iron/terracotta/diagonal,
		/turf/open/floor/iron/textured_large,
		/turf/open/floor/iron/white/diagonal,
		/turf/open/floor/mineral/plastitanium,
		/turf/open/floor/mineral/titanium,
		/turf/open/floor/mineral/titanium/tiled/white,
		/turf/open/floor/stone,
		/turf/open/floor/wood,
		/turf/open/floor/wood/large,
		/turf/open/floor/wood/parquet,
		/turf/open/floor/wood/tile,
		/turf/open/floor/wood/wood_5,
	)
	for(var/type_path in finish_types)
		register_finish_adapter(type_path, finish_adapter)

/datum/apartment_persistence_policy/proc/register_immutable_template_turfs()
	PRIVATE_PROC(TRUE)
	var/static/list/immutable_types = list(
		/turf/cordon,
		/turf/open/floor/fakeice,
		/turf/open/floor/fakespace,
		/turf/open/floor/iron/shuttle/exploration/blanktile,
		/turf/open/floor/iron/shuttle/exploration/hazard,
		/turf/open/floor/iron/shuttle/exploration/uside,
		/turf/open/floor/iron/solarpanel/ocean,
		/turf/open/floor/plating,
		/turf/open/floor/plating/airless,
		/turf/open/floor/plating/ocean_plating,
		/turf/open/indestructible/hoteltile,
		/turf/open/misc/asteroid,
		/turf/open/misc/asteroid/moon,
		/turf/open/misc/asteroid/snow/standard_air,
		/turf/open/misc/beach/coast,
		/turf/open/misc/beach/coast/corner,
		/turf/open/misc/beach/sand,
		/turf/open/misc/dirt/jungle,
		/turf/open/misc/dirt/jungle/dark,
		/turf/open/misc/dirt/station,
		/turf/open/misc/grass/jungle/station,
		/turf/open/misc/ironsand/ocean,
		/turf/open/misc/ocean,
		/turf/open/misc/ocean/rock/warm/fissure,
		/turf/open/misc/snow,
		/turf/open/water/beach,
		/turf/open/water/hot_spring/cafe,
		/turf/open/water/jungle,
	)
	for(var/type_path in immutable_types)
		immutable_template_turfs[type_path] = TRUE
