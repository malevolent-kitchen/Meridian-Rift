#ifdef DOGMOS_IN_PROCESS
/** Shared admin panel; diagnostics own histories and each UI session owns its browse request. */
GLOBAL_DATUM_INIT(dogmos_kennel, /datum/dogmos_kennel, new())

ADMIN_VERB(dogmos_kennel, R_DEBUG, "Dogmos Kennel", "Open the Dogmos Kennel - where the subsystem keeps all its data heeled.", ADMIN_CATEGORY_DEBUG)
	GLOB.dogmos_kennel.ui_interact(user.mob)

#define KENNEL_BROWSE_PAGE_SIZE 250
#define KENNEL_BROWSE_SEARCH_MAX_LENGTH 64

/** Per-session state for the bounded Kennel machinery browser. */
/datum/tgui/dogmos_kennel
	/// One-indexed machinery browse page requested by this UI session.
	var/browse_page = 1
	/// Bounded machinery browse search requested by this UI session.
	var/browse_search = ""
	/// Panel requested by this viewer; unused panels do not build expensive datasets.
	var/selected_tab = "Overview"
	/// Last explicit browse request result; refreshed by page/search actions.
	var/list/browse_result

/datum/dogmos_kennel
	/// Shared cheap sample, refreshed at most once per second across all viewers.
	var/list/process_metrics
	var/process_metrics_sampled_at = -INFINITY
	/// Work done for all viewers. Each response gets its own copy.
	var/list/producer_telemetry = list(
		"process_metric_samples" = 0,
		"machinery_candidates_inspected" = 0,
		"browse_pages_built" = 0,
		"active_viewers" = 0,
	)

/datum/dogmos_kennel/ui_state(mob/user)
	return ADMIN_STATE(R_DEBUG)

/datum/dogmos_kennel/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new /datum/tgui/dogmos_kennel(user, src, "DogmosKennel")
		ui.set_autoupdate(FALSE)
		ui.open()

/datum/dogmos_kennel/ui_close(mob/user)
	. = ..()
	if(!SSair.diagnostics.kennel_profile_machines || length(open_uis) != 1)
		return
	// A failed open can also call ui_close, before SStgui registers that window.
	var/datum/tgui/ui = SStgui.get_open_ui(user, src)
	if(ui?.closing)
		SSair.diagnostics.kennel_profile_machines = FALSE
		SSair.diagnostics.kennel_machine_cost_ewma.Cut()
		log_admin("Dogmos machine profiling stopped when the last Kennel window closed.")

/** Returns Kennel limits which remain constant for the lifetime of an open UI. */
/datum/dogmos_kennel/ui_static_data(mob/user)
	return list(
		"kennel_browse_page_size" = KENNEL_BROWSE_PAGE_SIZE,
		"kennel_browse_search_max_length" = KENNEL_BROWSE_SEARCH_MAX_LENGTH,
	)

/** Returns a valid finite Kennel threshold or null for malformed input. */
/datum/dogmos_kennel/proc/normalize_threshold(threshold, raw_value)
	var/value = raw_value
	if(istext(value))
		value = text2num(value)
	if(!isnum(value) || value != value || value == INFINITY || value == -INFINITY)
		return null

	switch(threshold)
		if("fire_group_notable_size")
			return clamp(value, 1, SHORT_REAL_LIMIT)
		if("reaction_magnitude_threshold", "machine_cost_ms_threshold", "high_cost_ms_threshold")
			return clamp(value, 0, SHORT_REAL_LIMIT)
	return null

/** Returns a machinery search string within the per-session input limit. */
/datum/dogmos_kennel/proc/normalize_browse_search(raw_search)
	if(!istext(raw_search))
		return ""
	return copytext_char(raw_search, 1, KENNEL_BROWSE_SEARCH_MAX_LENGTH + 1)

/** Builds one bounded machinery browse page without retaining or materializing the full result set. */
/datum/dogmos_kennel/proc/build_machinery_browse_page(list/candidates, raw_search, raw_page)
	producer_telemetry["browse_pages_built"] = min(producer_telemetry["browse_pages_built"] + 1, SHORT_REAL_LIMIT)
	var/candidates_inspected = 0
	var/search = normalize_browse_search(raw_search)
	var/requested_page = raw_page
	if(istext(requested_page))
		requested_page = text2num(requested_page)
	if(!isnum(requested_page) || requested_page != requested_page || requested_page == INFINITY || requested_page == -INFINITY)
		requested_page = 1

	// Pages partition candidates, not matches: even a no-match search has bounded work.
	var/total_pages = max(1, CEILING(length(candidates) / KENNEL_BROWSE_PAGE_SIZE, 1))
	var/page = clamp(round(requested_page), 1, total_pages)
	var/first_row = (page - 1) * KENNEL_BROWSE_PAGE_SIZE + 1
	var/last_row = min(first_row + KENNEL_BROWSE_PAGE_SIZE - 1, length(candidates))
	var/list/rows = list()
	for(var/index in first_row to last_row)
		var/datum/candidate = candidates[index]
		candidates_inspected++
		if(!ismachinery(candidate) || QDELETED(candidate))
			continue
		var/obj/machinery/machine = candidate
		var/area/candidate_area = get_area(machine)
		if(length(search) && !findtext("[machine.name] [candidate_area?.name]", search))
			continue
		rows += list(list("ref" = REF(machine), "name" = machine.name, "area" = candidate_area?.name))
	producer_telemetry["machinery_candidates_inspected"] = min(producer_telemetry["machinery_candidates_inspected"] + candidates_inspected, SHORT_REAL_LIMIT)
	return list("rows" = rows, "page" = page, "pages" = total_pages, "total" = length(rows), "search" = search)

/** Returns live Dogmos telemetry and bounded Kennel histories for the Overview tab. */
/datum/dogmos_kennel/ui_data(mob/user)
	producer_telemetry["active_viewers"] = length(open_uis)
	var/list/data = list()
	data["reaction_explanation"] = user.client?.dogmos_reaction_explanation
	data["active_size"] = SSair.active_turfs.len
	data["hotspots_size"] = SSair.hotspots.len
	data["conducting_size"] = dogmos_heat_graph_count()
	data["low_pressure_turfs"] = SSair.low_pressure_turfs
	data["high_pressure_turfs"] = SSair.high_pressure_turfs
	data["group_turfs_processed"] = SSair.num_group_turfs_processed
	data["equalize_processed"] = SSair.num_equalize_processed
	data["space_boundary_size"] = dogmos_space_boundary_count()
	data["heat_telemetry"] = list(
		"graph_nodes" = SSair.dogmos_heat_graph_nodes,
		"edge_attempts" = SSair.dogmos_heat_edge_attempts,
		"edges_applied" = SSair.dogmos_heat_edges_applied,
		"lock_contention" = SSair.dogmos_heat_lock_contention,
		"registration_changes" = SSair.dogmos_heat_registration_changes,
		"callback_enqueue_failures" = dogmos_callback_enqueue_failures(),
	)
	data["dogmos_costs"] = list(
		"turfs" = SSair.cost_turfs,
		"groups" = SSair.cost_groups,
		"highpressure" = SSair.cost_highpressure,
		"equalize" = SSair.cost_equalize,
		"superconductivity" = SSair.cost_superconductivity,
		"pipenets" = SSair.cost_pipenets,
		"atmos_machinery" = SSair.cost_atmos_machinery,
		"hotspots" = SSair.cost_hotspots,
		"atoms" = SSair.cost_atoms,
		"rebuilds" = SSair.cost_rebuilds,
		"adjacent" = SSair.cost_adjacent,
		"fdm" = SSair.cost_fdm,
		"mc_total" = SSair.cost,
		"post_process" = SSair.cost_post_process,
	)
	data["frozen"] = !SSair.can_fire
	data["realistic_space_radiation"] = SSair.realistic_space_radiation
	data["equalize_enabled"] = SSair.equalize_enabled
	data["fire_count"] = SSair.times_fired
	data["showing_user"] = user.hud_used.atmos_debug_overlays
	data["kennel_slow_mode"] = SSair.diagnostics.kennel_slow_mode
	data["kennel_profile_machines"] = SSair.diagnostics.kennel_profile_machines
	if(world.time >= process_metrics_sampled_at + 1 SECONDS)
		process_metrics = dogmos_process_metrics_snapshot()
		process_metrics_sampled_at = world.time
		producer_telemetry["process_metric_samples"] = min(producer_telemetry["process_metric_samples"] + 1, SHORT_REAL_LIMIT)
	data["process_metrics"] = process_metrics
	data["event_counts"] = list(
		"fire_groups" = length(SSair.diagnostics.recent_fire_groups),
		"high_cost_zones" = length(SSair.diagnostics.recent_high_cost_zones),
		"explosions" = length(SSair.diagnostics.recent_explosions),
		"reactions_of_interest" = length(SSair.diagnostics.recent_reactions_of_interest),
		"breaches" = length(SSair.diagnostics.recent_breaches),
	)

	// Histories are already bounded; browsing is produced only on an explicit viewer request.
	data["recent_fire_groups"] = SSair.diagnostics.recent_fire_groups
	data["recent_explosions"] = SSair.diagnostics.recent_explosions
	data["recent_high_cost_zones"] = SSair.diagnostics.recent_high_cost_zones
	data["recent_reactions_of_interest"] = SSair.diagnostics.recent_reactions_of_interest
	data["recent_breaches"] = SSair.diagnostics.recent_breaches
	data["structures_of_interest"] = SSair.diagnostics.structures_of_interest

	var/datum/tgui/dogmos_kennel/kennel_ui = SStgui.get_open_ui(user, src)
	data["selected_tab"] = kennel_ui?.selected_tab || "Overview"
	if(kennel_ui?.selected_tab == "Structures/Machines")
		if(!kennel_ui.browse_result)
			kennel_ui.browse_result = build_machinery_browse_page(
				SSair.atmos_machinery,
				kennel_ui.browse_search,
				kennel_ui.browse_page,
			)
		var/list/browse_page = kennel_ui.browse_result
		kennel_ui.browse_search = browse_page["search"]
		kennel_ui.browse_page = browse_page["page"]
		data["atmos_machinery_browse"] = browse_page["rows"]
		data["atmos_machinery_browse_page"] = browse_page["page"]
		data["atmos_machinery_browse_pages"] = browse_page["pages"]
		data["atmos_machinery_browse_total"] = browse_page["total"]
		data["atmos_machinery_browse_search"] = browse_page["search"]

	data["producer_telemetry"] = producer_telemetry.Copy()

	data["kennel_fire_group_notable_size"] = SSair.diagnostics.kennel_fire_group_notable_size
	data["kennel_reaction_magnitude_threshold"] = SSair.diagnostics.kennel_reaction_magnitude_threshold
	data["kennel_machine_cost_ms_threshold"] = SSair.diagnostics.kennel_machine_cost_ms_threshold
	data["kennel_profile_reactions"] = SSair.kennel_profile_reactions
	data["kennel_high_cost_ms_threshold"] = SSair.kennel_high_cost_ms_threshold
	return data

/// The air subsystem also tracks components. Only machines can appear in the browser.
/datum/dogmos_kennel/proc/resolve_machine(reference)
	var/datum/target = locate(reference) in SSair.atmos_machinery
	if(ismachinery(target) && !QDELETED(target))
		return target

/// An unavailable target clears the previous inspection instead of showing another machine's air.
/datum/dogmos_kennel/proc/explain_reactions(atom/target, reference, index)
	if(QDELETED(target))
		return
	var/mixtures = target.return_analyzable_air()
	var/list/airs = islist(mixtures) ? mixtures : list(mixtures)
	var/count = min(length(airs), 8)
	if(isnull(index))
		index = 1
	else if(istext(index))
		index = text2num(index)
	if(!dogmos_fusion_finite(index) || index != round(index) || index < 1 || index > count)
		return
	var/datum/gas_mixture/air = airs[index]
	if(!istype(air) || QDELETED(air))
		return
	return list(
		"target" = "[target]",
		"reference" = reference,
		"index" = index,
		"count" = count,
		"time" = world.time,
		"fusion" = air.dogmos_fusion_display_status(target),
		"suppressed" = air.get_moles(/datum/gas/hypernoblium) >= REACTION_OPPRESSION_THRESHOLD && air.return_temperature() > REACTION_OPPRESSION_MIN_TEMP,
		"immutable" = air.is_immutable(),
		"rows" = air.dogmos_explain_reactions(),
		"loaded_build" = json_decode(dogmos_in_process_capabilities()),
	)

/datum/dogmos_kennel/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	var/mob/user = ui?.user
	if(. || !user?.client || !check_rights_for(user.client, R_DEBUG))
		return
	var/datum/tgui/dogmos_kennel/kennel_ui = ui
	switch(action)
		if("kennel_select_tab")
			if(!istype(kennel_ui) || !(params["tab"] in list("Overview", "Fire Groups", "High-Cost Zones", "Explosions", "Profiling", "Structures/Machines", "Breaches", "About", "Glossary", "Credits")))
				return
			kennel_ui.selected_tab = params["tab"]
			kennel_ui.browse_result = null
			return TRUE
		if("kennel_explain_reactions")
			var/atom/target = params["ref"] ? resolve_machine(params["ref"]) : get_turf(user)
			user.client.dogmos_reaction_explanation = explain_reactions(target, params["ref"], params["index"])
			return TRUE
		if("move-to-target")
			var/turf/target = SSair.diagnostics.resolve_kennel_jump_target(params["spot"])
			if(target)
				user.forceMove(target)
			return TRUE
		if("toggle-freeze")
			SSair.can_fire = !SSair.can_fire
			log_admin("[key_name(user)] [SSair.can_fire ? "resumed" : "froze"] atmospherics in the Dogmos Kennel.")
			return TRUE
		if("toggle_realistic_space_radiation")
			SSair.realistic_space_radiation = !SSair.realistic_space_radiation
			log_admin("[key_name(user)] [SSair.realistic_space_radiation ? "enabled" : "disabled"] Dogmos realistic space radiation.")
			return TRUE
		if("toggle_equalize_enabled")
			SSair.equalize_enabled = !SSair.equalize_enabled
			log_admin("[key_name(user)] [SSair.equalize_enabled ? "enabled" : "disabled"] Dogmos pressure equalization.")
			return TRUE
		if("toggle_kennel_profile_machines")
			SSair.diagnostics.kennel_profile_machines = !SSair.diagnostics.kennel_profile_machines
			SSair.diagnostics.kennel_machine_cost_ewma.Cut()
			log_admin("[key_name(user)] [SSair.diagnostics.kennel_profile_machines ? "enabled" : "disabled"] Dogmos machine profiling.")
			return TRUE
		if("toggle_kennel_slow_mode")
			SSair.diagnostics.kennel_slow_mode = !SSair.diagnostics.kennel_slow_mode
			log_admin("[key_name(user)] [SSair.diagnostics.kennel_slow_mode ? "enabled" : "disabled"] Dogmos Kennel slow mode.")
			return TRUE
		if("toggle_kennel_profile_reactions")
			SSair.kennel_profile_reactions = !SSair.kennel_profile_reactions
			log_admin("[key_name(user)] [SSair.kennel_profile_reactions ? "enabled" : "disabled"] Dogmos reaction profiling.")
			return TRUE
		if("toggle_user_display")
			return toggle_dogmos_overlays(user)
		if("kennel_pin")
			var/obj/machinery/target = resolve_machine(params["ref"])
			if(!target)
				return
			SSair.diagnostics.kennel_pin_structure(target, "manually leashed", null)
			return TRUE
		if("kennel_unpin")
			SSair.diagnostics.kennel_unpin_structure(params["ref"])
			return TRUE
		if("kennel_set_browse_search")
			if(!istype(kennel_ui))
				return
			kennel_ui.browse_search = normalize_browse_search(params["search"])
			kennel_ui.browse_page = 1
			kennel_ui.browse_result = null
			return TRUE
		if("kennel_set_browse_page")
			if(!istype(kennel_ui))
				return
			var/page = text2num(params["page"])
			if(!isnum(page) || page != page || page == INFINITY || page == -INFINITY)
				return
			kennel_ui.browse_page = max(1, round(page))
			kennel_ui.browse_result = null
			return TRUE
		if("kennel_set_threshold")
			var/value = normalize_threshold(params["threshold"], params["value"])
			if(isnull(value))
				return
			switch(params["threshold"])
				if("fire_group_notable_size")
					SSair.diagnostics.kennel_fire_group_notable_size = value
				if("reaction_magnitude_threshold")
					SSair.diagnostics.kennel_reaction_magnitude_threshold = value
				if("machine_cost_ms_threshold")
					SSair.diagnostics.kennel_machine_cost_ms_threshold = value
				if("high_cost_ms_threshold")
					SSair.kennel_high_cost_ms_threshold = value
				else
					return
			log_admin("[key_name(user)] set Dogmos Kennel [params["threshold"]] to [value].")
			return TRUE

#undef KENNEL_BROWSE_PAGE_SIZE
#undef KENNEL_BROWSE_SEARCH_MAX_LENGTH

/// Both admin panels share the HUD switch. Keep the selected goggles mode on exit.
/proc/toggle_dogmos_overlays(mob/user)
	if(!user?.hud_used)
		return FALSE
	var/client/viewer = GET_CLIENT(user)
	if(!viewer)
		return FALSE
	user.hud_used.atmos_debug_overlays = !user.hud_used.atmos_debug_overlays
	if(user.hud_used.atmos_debug_overlays)
		viewer.images |= GLOB.colored_images
		viewer.images |= GLOB.kennel_overlay_images
	else
		viewer.images -= GLOB.colored_images
		viewer.images -= GLOB.kennel_overlay_images
		restore_dogmos_goggle_overlays(user)
	return TRUE

/proc/restore_dogmos_goggle_overlays(mob/living/carbon/human/wearer)
	if(!istype(wearer))
		return
	var/obj/item/clothing/glasses/meson/engine/dogmos/goggles = wearer.glasses
	if(istype(goggles))
		goggles.update_dogmos_overlay_images()
#endif
