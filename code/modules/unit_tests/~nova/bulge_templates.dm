/**
 * The bulge template sheets, the templates derived past small_cap, and their accessors (templates.dm).
 *
 * bulge_template_identities: every identity the families declare resolves to a template, in a sheet or derived; every
 * state of the sheets is reached by one and holds what its sheet may hold; and the identities resolved, by kind, are
 * the frozen record's.
 *
 * bulge_derivation: what is derived past small_cap is the frozen record of the sheet states it replaced;
 * bulge_derivation/pin pins what it is derived from.
 */
/// The hash of what the shapes past small_cap are derived from (bulge_derivation/pin): change it only with approval.
/// It was e9c65cbf69fa29aaca40e9a9858bb5d0 until the pin sorted its lines before hashing them, so that the order
/// the types are defined in no longer changes it: what it pins did not change.
/// The previous digest d2b843a5f6f425c3b9673150111754cd included icon paths. Key each sprite by shape and
/// state so moving a sheet leaves the pin unchanged. The shape data and all sampled pixels are the same.
#define BULGE_DERIVATION_INPUTS "c2a337858a2f7d1eda1c18f7afba073f"
/// What bulge_derivation derives: its states by kind, the shapes that cover the whole penis, and the digest of every
/// pixel derived. Frozen when the sheets those states lived in were deleted, after it had matched them pixel for pixel
/// (0 differed): change it only with approval, after checking the bulges it changes. Recorded again for the amended
/// shapes past small_cap and the Alt shapes capped in every family; it was 630 shapes, 577 bare, 53 covering, digest
/// b60eb5968107a3f0418b2b301e126c5a.
#define BULGE_DERIVATION_RECORD "{\"shape\":561,\"bare\":513,\"drape\":353,\"cut\":16}; 48 covering; digest dfc190031779069ae027dfd413010498"
/// What bulge_hem_derivation fits: its facings by mode, and the digest of every record. The DM fits match
/// lab/bulge/hem_rule.py record for record. Change it only with approval.
#define BULGE_HEM_RECORD "{\"south raised hem +front\":3925,\"cue-hemline\":8304,\"south hanging\":1199,\"hanging\":2392,\"south no penis\":64,\"no penis\":128,\"south lifted +front\":3648,\"today 4\":72,\"strip 3\":592,\"today 6\":288,\"strip 5\":938,\"strip 6\":2860,\"strip 2\":1496,\"south lifted\":124,\"strip 4\":850}; digest 5894426ff73ed4f94f7ca8db8a1a59c9"
/// What bulge_loin_derivation fits, in the same form as BULGE_HEM_RECORD.
#define BULGE_LOIN_RECORD "{\"south lifted\":406,\"today 4\":28,\"today 6\":516,\"today 3\":4,\"south hanging\":80,\"hanging\":160,\"south raised hem\":74,\"cue-hemline\":148,\"lifted, no strip\":40,\"today 7\":116,\"strip 3\":40,\"strip 2\":24,\"today 5\":28,\"strip 4\":4,\"strip 5\":4,\"strip 6\":8}; digest 7efe9d19464210aaabeca8b80b013f53"
/// The identities bulge_template_identities resolves, by kind, and the states of the sheets they reach.
#define BULGE_IDENTITIES_RECORD "{\"shape\":3438,\"exposed\":2576,\"patch\":214,\"covering shape\":196,\"drape\":840,\"cut\":840,\"clearance\":200,\"flap\":256}; 658 states in 5 sheets"

/**
 * Every identity the families declare resolves through the accessors, to a state in the template sheets or to one
 * derived at run time, and every state of the sheets is reached by one. For every family that draws, in both forms, at
 * every size up to its cap and on both legs: its shape (past small_cap one per penis shape, with and without skin tones
 * where the shape has them, derived), the anatomy that shape leaves bare (derived; none where it covers the penis), a
 * skirt's flap and (on either legs) its clearance, a printed family's precoloured patch and each penis shape's own,
 * where the sheet has one for its profile (and one for its untoned sprites, where they differ); and for each loincloth
 * its drape and cut under every penis shape, at every length from 1 to 100 inches (derived). A penis shape with no
 * shapes of its own (the tentacles) draws the family's small_cap shape and no anatomy, and so does a shape past its
 * print_cap, in every family (under a printed family's patches, with no patch). The counts, by kind, must be
 * BULGE_IDENTITIES_RECORD's.
 */
/datum/unit_test/bulge_template_identities
	test_flags = UNIT_TEST_BASIC | UNIT_TEST_NORMAL_BUILD_ONLY
	/// "[sheet]|[state]" -> TRUE for every sheet state an identity resolved to.
	var/list/visited = list()
	/// "[sheet]" -> the sheet, for every sheet an identity resolved to.
	var/list/sheets = list()
	/// Identities resolved, by kind.
	var/list/counts = list()

/datum/unit_test/bulge_template_identities/Run()
	var/list/shapes = list()
	for(var/datum/sprite_accessory/genital/penis/shape as anything in subtypesof(/datum/sprite_accessory/genital/penis))
		if(initial(shape.icon_state) && initial(shape.icon_state) != "none")
			shapes += shape
	for(var/datum/bulge_family/family as anything in subtypesof(/datum/bulge_family))
		if(!initial(family.shapes) && !initial(family.half_shapes_of) && !initial(family.hard_shapes_of) \
			&& !initial(family.large_shapes_of) && !initial(family.drapes))
			continue // An abstract parent: nothing draws it.
		for(var/hard in list(FALSE, TRUE))
			for(var/size in 1 to (hard ? initial(family.hard_cap) : initial(family.half_cap)))
				if(initial(family.clearance))
					var/datum/bulge_sheet_state/clearance = bulge_clearance(family, hard, size)
					resolve("clearance", "[family] [hard ? "hard" : "half"] [size]", clearance?.icon, clearance?.icon_state)
				for(var/digi in list(FALSE, TRUE))
					var/what = "[family] [hard ? "hard" : "half"] [size] [digi ? "digi" : "plain"]"
					if(!hard || !initial(family.loincloth))
						if(size <= initial(family.small_cap))
							var/datum/bulge_sheet_state/where = bulge_shape_where(family, hard, size, digi, null, TRUE)
							resolve("shape", what, where?.icon, where?.icon_state)
						else if(initial(family.printed_patches) && size <= initial(family.print_cap))
							var/datum/bulge_sheet_state/patch = bulge_printed_patch(family, hard, size, digi)
							resolve("patch", what, patch?.icon, patch?.icon_state)
							var/datum/bulge_sheet_state/capped = bulge_shape_where(family, hard, initial(family.small_cap), digi, null, TRUE)
							for(var/datum/sprite_accessory/genital/penis/penis as anything in shapes)
								if(bulge_shape_size(family, hard, size, penis) <= initial(family.small_cap))
									// The tentacles, and a shape past its print_cap: the small_cap shape and its print, no patch.
									var/datum/bulge_sheet_state/where = bulge_printed_patch(family, hard, size, digi, penis, TRUE)
									if(where || bulge_shape_where(family, hard, size, digi, penis, TRUE) != capped || bulge_exposed(family, hard, size, digi, penis, TRUE))
										TEST_FAIL("[what] [penis]: not the small_cap shape alone (patch [where?.icon_state])")
									continue
								// Its own patch where it differs from the human penis's, then, drawn without skin tones, its untoned one
								// where that differs from its own.
								var/datum/bulge_sheet_state/known = patch
								for(var/toned in (initial(penis.bulge_untoned) ? list(TRUE, FALSE) : list(TRUE)))
									var/datum/bulge_sheet_state/where = bulge_printed_patch(family, hard, size, digi, penis, toned)
									if(where != known)
										resolve("patch", "[what] [penis][toned ? "" : " untoned"]", where?.icon, where?.icon_state)
									known = where
							if(bulge_shape_where(family, hard, size, digi, /datum/sprite_accessory/genital/penis/human, TRUE))
								TEST_FAIL("[what]: a precoloured patch is drawn alone, with no shape")
						else
							check_large(family, hard, size, digi, shapes, what)
					if(hard && initial(family.flaps))
						var/datum/bulge_print_template/flap = bulge_flap(family, size, digi)
						resolve("flap", what, flap?.icon, flap?.icon_state)
		if(initial(family.drapes))
			check_drapes(family, shapes)
	var/missing = 0
	var/bad = 0
	for(var/sheet_name, sheet in sheets)
		var/list/metadata = list()
		for(var/list/state_data as anything in icon_metadata(sheet)?["states"])
			metadata[state_data["name"]] = state_data
		for(var/state in icon_states(sheet))
			if(!visited["[sheet_name]|[state]"])
				missing++
				if(missing <= 20)
					TEST_FAIL("[sheet_name] [state]: no identity reaches it")
				continue
			var/problem = check_content(sheet, state, metadata[state])
			if(problem)
				bad++
				if(bad <= 20)
					TEST_FAIL("[sheet_name] [state]: [problem]")
	var/identities = "[json_encode(counts)]; [length(visited)] states in [length(sheets)] sheets"
	log_test("Identities resolved: [identities] visited.")
	TEST_ASSERT_EQUAL(identities, BULGE_IDENTITIES_RECORD, "Identities resolved, by kind, and sheet states reached")

/**
 * What is wrong with a state of a template sheet (`metadata`: its DMI metadata, icon_metadata()), or null: four
 * directions and one frame; a kind map (the small cloth shapes, skirt shapes) holds only the five kind greys, opaque,
 * and a mask (skirt clearances and flaps) only opaque white, neither drawn facing north; a precoloured patch (the large
 * heart boxers) holds any colour, any way.
 */
/datum/unit_test/bulge_template_identities/proc/check_content(sheet, state, list/metadata)
	var/list/allowed = list("#808080" = TRUE, "#a3a3a3" = TRUE, "#b7b7b7" = TRUE, "#646464" = TRUE, "#4b4b4b" = TRUE)
	if(metadata?["dirs"] != 4 || length(metadata["delays"]) > 1)
		return "[metadata?["dirs"] || "no"] directions and [length(metadata?["delays"]) || 1] frames, where four and one are wanted"
	var/sheet_name = "[sheet]"
	if(findtext(sheet_name, "printed_patches"))
		return null
	var/mask = findtext(sheet_name, "skirt_clearance") || findtext(sheet_name, "skirt_flaps")
	for(var/facing in list(SOUTH, NORTH, EAST, WEST))
		var/icon/frame = icon(sheet, state, facing, 1, 0)
		var/width = frame.Width()
		var/height = frame.Height()
		for(var/y in 1 to height)
			for(var/x in 1 to width)
				var/pixel = frame.GetPixel(x, y)
				if(!pixel)
					continue
				if(facing == NORTH)
					return "drawn facing north at [x],[y]"
				if(mask ? pixel != "#ffffff" : !allowed[pixel])
					return "[pixel] at [x],[y] facing [dir2text(facing)], which is no [mask ? "white mask" : "kind's grey"]"
	return null

/// Records an identity of `kind` resolved to a state, a sheet's or (no sheet) a derived one, or fails it when it resolved
/// to none.
/datum/unit_test/bulge_template_identities/proc/resolve(kind, what, sheet, state)
	counts[kind] = (counts[kind] || 0) + 1
	if(isnull(state))
		TEST_FAIL("[what]: no [kind]")
		return FALSE
	if(sheet)
		visited["[sheet]|[state]"] = TRUE
		sheets["[sheet]"] = sheet
	return TRUE

/// A family's shapes past small_cap, one per penis shape, derived, and the anatomy each leaves bare.
/datum/unit_test/bulge_template_identities/proc/check_large(datum/bulge_family/family, hard, size, digi, list/shapes, what)
	var/datum/bulge_sheet_state/capped = bulge_shape_where(family, hard, initial(family.small_cap), digi, null, TRUE)
	for(var/datum/sprite_accessory/genital/penis/shape as anything in shapes)
		for(var/toned in (initial(shape.has_skintone_shading) ? list(TRUE, FALSE) : list(FALSE)))
			var/identity = "[what] [shape] [toned ? "toned" : "untoned"]"
			var/datum/bulge_sheet_state/where = bulge_shape_where(family, hard, size, digi, shape, toned)
			var/datum/bulge_sheet_state/exposed = bulge_exposed(family, hard, size, digi, shape, toned)
			if(bulge_shape_size(family, hard, size, shape) <= initial(family.small_cap)) // The tentacles, a shape past its print_cap.
				if(where != capped || exposed)
					TEST_FAIL("[identity]: draws [where?.icon_state] and [exposed?.icon_state], not the small_cap shape alone")
				continue
			if(where?.icon)
				TEST_FAIL("[identity]: [where.icon_state] is read from [where.icon], not derived")
			if(!resolve("shape", identity, where?.icon, where?.icon_state))
				continue
			if(!bulge_shape(family, hard, size, digi, shape, toned))
				TEST_FAIL("[identity]: nothing derived for [where.icon_state]")
			if(!exposed)
				counts["covering shape"] = (counts["covering shape"] || 0) + 1 // The shape covers the whole penis.
				continue
			resolve("exposed", identity, exposed.icon, exposed.icon_state)

/// A loincloth's drapes and cuts under every penis shape, at every length from 1 to 100 inches.
/datum/unit_test/bulge_template_identities/proc/check_drapes(datum/bulge_family/family, list/shapes)
	for(var/datum/sprite_accessory/genital/penis/shape as anything in shapes)
		for(var/toned in (initial(shape.has_skintone_shading) ? list(TRUE, FALSE) : list(FALSE)))
			var/cap = initial(shape.max_sprite_size_affix)
			if(toned && initial(shape.skintone_max_sprite_size_affix))
				cap = initial(shape.skintone_max_sprite_size_affix)
			var/list/seen = list()
			for(var/length_inches in 1 to 100)
				var/size = bulge_size(length_inches)
				var/sprite_size = bulge_sprite_size(length_inches, cap)
				var/key = "[size] [sprite_size]"
				if(seen[key])
					continue
				seen[key] = TRUE
				var/identity = "[family] [shape] [toned ? "toned" : "untoned"] size [size] sprite [sprite_size]"
				var/datum/bulge_print_template/drape = bulge_drape(family, size, sprite_size, shape, toned)
				resolve("drape", identity, drape?.icon, drape?.icon_state)
				var/datum/bulge_sheet_state/cut = bulge_loincloth_cut(family, size, sprite_size, shape, toned)
				resolve("cut", identity, cut?.icon, cut?.icon_state)

/**
 * Every shape past small_cap, the anatomy each leaves bare, and every loincloth drape and cut, as derived from the
 * game's sprites (templates.dm), against BULGE_DERIVATION_RECORD: the states derived, by kind, the shapes that leave
 * nothing bare, and a digest of every pixel derived, the bare anatomy's mask tiles and the cuts' keep masks with them.
 * The record was frozen from the sheet states these replaced, which they matched pixel for pixel. Each state is derived
 * once, from the family that owns it, so the families that share a stem must agree on the vars it is derived from.
 * Logs the time it took.
 */
/datum/unit_test/bulge_derivation
	priority = TEST_LONGER
	test_flags = UNIT_TEST_BASIC | UNIT_TEST_NORMAL_BUILD_ONLY
	/// "[kind] [state]" -> TRUE for every state derived.
	var/list/visited = list()
	/// States derived, by kind.
	var/list/counts = list()
	/// States derived as nothing, and pixels of mask tiles and keep masks that are not what they must draw.
	var/errors = 0
	/// What was derived, a line per state and direction, for the digest.
	var/list/raw = list()

/datum/unit_test/bulge_derivation/Run()
	rustg_time_reset("bulge_derivation")
	// What is derived is kept for the round by its name, which says the family's stem but not these vars: the families
	// that share a stem (a shapes stem past small_cap, bulge_large_name(); a drapes stem, bulge_drape_name()) must
	// agree on them, or whichever is drawn first in a round decides for all of them.
	var/list/known = list()
	for(var/datum/bulge_family/family as anything in subtypesof(/datum/bulge_family))
		var/list/found = list()
		if(initial(family.shapes) && !initial(family.large_shapes_of))
			found["shapes stem [initial(family.shapes)]"] = list("top_row" = initial(family.top_row), "hem" = initial(family.hem), "long" = initial(family.long), "contained" = initial(family.contained), "curtain" = initial(family.curtain))
		if(initial(family.drapes))
			found["drapes stem [initial(family.drapes)]"] = list("worn_icon" = initial(family.worn_icon), "worn_icon_state" = initial(family.worn_icon_state), "start_x" = initial(family.start_x), "start_y" = initial(family.start_y), "drop" = initial(family.drop), "first_column" = initial(family.first_column), "last_column" = initial(family.last_column))
		for(var/stem in found)
			var/list/values = found[stem]
			var/list/first = known[stem]
			if(!first)
				values["family"] = family
				known[stem] = values
				continue
			for(var/var_name in values)
				if("[values[var_name]]" != "[first[var_name]]")
					TEST_FAIL("[family] and [first["family"]] share the [stem] but not its [var_name] ([values[var_name]], [first[var_name]]): what is derived for the stem is kept by its names.")
	var/list/shapes = list()
	for(var/datum/sprite_accessory/genital/penis/shape as anything in subtypesof(/datum/sprite_accessory/genital/penis))
		if(initial(shape.icon_state) && initial(shape.icon_state) != "none")
			shapes += shape
	var/list/covering = list()
	// The shapes past small_cap and the anatomy each leaves bare, every state once, from the family that owns it.
	for(var/datum/bulge_family/family as anything in subtypesof(/datum/bulge_family))
		if(initial(family.large_shapes_of))
			continue
		for(var/hard in list(FALSE, TRUE))
			if(hard && initial(family.loincloth))
				continue
			for(var/size in initial(family.small_cap) + 1 to (hard ? initial(family.hard_cap) : initial(family.half_cap)))
				for(var/digi in list(FALSE, TRUE))
					for(var/datum/sprite_accessory/genital/penis/shape as anything in shapes)
						if(bulge_shape_size(family, hard, size, shape) <= initial(family.small_cap))
							continue // The tentacles, and a shape past its print_cap: the small_cap shape, nothing derived.
						for(var/toned in (initial(shape.has_skintone_shading) ? list(TRUE, FALSE) : list(FALSE)))
							var/datum/bulge_sheet_state/where = bulge_shape_where(family, hard, size, digi, shape, toned)
							if(!where || visited["shape [where.icon_state]"])
								continue
							record(where.icon_state, "shape")
							compare(bulge_shape(family, hard, size, digi, shape, toned), where.icon_state)
							var/datum/bulge_print_template/bare = bulge_derive_large(family, hard, size, digi, shape, toned, TRUE)
							var/datum/bulge_sheet_state/exposed = bulge_exposed(family, hard, size, digi, shape, toned)
							if(!bare)
								covering += where.icon_state
								if(exposed)
									TEST_FAIL("[where.icon_state]: covers the penis, yet shows [exposed.icon_state].")
								continue
							if(!exposed)
								TEST_FAIL("[where.icon_state]: leaves anatomy bare, but has no exposed mask.")
								continue
							record(exposed.icon_state, "bare")
							compare(bare, "bare [exposed.icon_state]")
							// Its mask tile: white where the derived mask has a pixel, clear elsewhere and facing north.
							var/list/wanted = list()
							for(var/facing in list(SOUTH, NORTH, EAST, WEST))
								var/list/mask = new /list(1024)
								var/list/pixels = bare.pixels_facing(facing)
								for(var/index = 1; index <= length(pixels); index += 3)
									mask[pixels[index + 1] * 32 + pixels[index] + 1] = TRUE
								wanted += list(mask)
							check(bulge_mask_tile(exposed), wanted, "[exposed.icon_state] mask tile")
	// Every loincloth's drapes and cuts, at every length from 1 to 100 inches.
	for(var/datum/bulge_family/family as anything in subtypesof(/datum/bulge_family))
		if(!initial(family.drapes))
			continue
		for(var/datum/sprite_accessory/genital/penis/shape as anything in shapes)
			for(var/toned in (initial(shape.has_skintone_shading) ? list(TRUE, FALSE) : list(FALSE)))
				var/cap = initial(shape.max_sprite_size_affix)
				if(toned && initial(shape.skintone_max_sprite_size_affix))
					cap = initial(shape.skintone_max_sprite_size_affix)
				for(var/length_inches in 1 to 100)
					var/size = bulge_size(length_inches)
					var/sprite_size = bulge_sprite_size(length_inches, cap)
					var/datum/bulge_print_template/drape = bulge_drape(family, size, sprite_size, shape, toned)
					if(drape && !visited["drape [drape.icon_state]"])
						record(drape.icon_state, "drape")
						compare(drape, drape.icon_state)
					var/datum/bulge_sheet_state/cut = bulge_loincloth_cut(family, size, sprite_size, shape, toned)
					if(!cut || visited["cut [cut.icon_state]"])
						continue
					record(cut.icon_state, "cut")
					check(bulge_patch_keep(cut), null, "[cut.icon_state] keep mask")
	sortTim(raw, GLOBAL_PROC_REF(cmp_text_asc))
	var/derivation = "[json_encode(counts)]; [length(covering)] covering; digest [md5(jointext(raw, "\n"))]"
	log_test("Derived [derivation]; [errors] errors, in [round(rustg_time_microseconds("bulge_derivation") / 1000)] ms.")
	TEST_ASSERT_EQUAL(errors, 0, "States derived as nothing, or masks drawn otherwise than their pixels")
	TEST_ASSERT_EQUAL(derivation, BULGE_DERIVATION_RECORD, "What is derived past small_cap: a change to it needs approval (check the bulges it changes), then a new record")

/// Records a state as derived.
/datum/unit_test/bulge_derivation/proc/record(state, kind)
	visited["[kind] [state]"] = TRUE
	counts[kind] = (counts[kind] || 0) + 1

/// Adds a derived template's pixels, facing south, east and west, to the digest; fails it when nothing was derived.
/datum/unit_test/bulge_derivation/proc/compare(datum/bulge_print_template/mine, what)
	if(!mine)
		errors++
		TEST_FAIL("[what]: nothing derived")
		return
	for(var/facing in list(SOUTH, EAST, WEST))
		var/list/found = mine.pixels_facing(facing)
		raw += "[what] [facing] [found ? jointext(found, ",") : ""]"

/**
 * Adds a derived icon (a mask tile or a keep mask, its state "" facing four ways) to the digest, and reports its pixels
 * that are neither opaque white nor clear or, given `wanted`, that differ from it: facing south, north, east and west,
 * a list by row * 32 + column + 1 (from the top left) that is TRUE where the icon must be opaque white; everywhere else
 * it must be clear.
 */
/datum/unit_test/bulge_derivation/proc/check(icon/built, list/wanted, what)
	var/static/list/facings = list(SOUTH, NORTH, EAST, WEST)
	var/bad = 0
	for(var/index in 1 to length(facings))
		var/list/mask = wanted?[index]
		var/list/pixels = list()
		for(var/y in 1 to 32)
			for(var/x in 1 to 32)
				var/pixel = built.GetPixel(x, y, "", facings[index])
				pixels += pixel || "-"
				if(mask ? (mask[(32 - y) * 32 + x] ? pixel != "#ffffff" : !isnull(pixel)) : (pixel && pixel != "#ffffff"))
					bad++
		raw += "[what] [facings[index]] [jointext(pixels, ",")]"
	if(bad)
		errors += bad
		TEST_FAIL("[what]: [bad] pixels are not what it must draw")

/**
 * What the shapes past small_cap are derived from (templates.dm), pinned: every penis sprite state a derivation can
 * read, and the testicles drawn under them, facing south, east and west; each loincloth's own sprite, every way; and
 * the penis shapes' data the derivation reads. A change to any of them changes bulges on screen, so it needs approval.
 * Every penis and testicle sprite must also stay inside the window a derivation reads of it, the ways it reads it: a
 * penis sprite facing south, east and west, or only facing east, for a drape, where the penis shape has no shapes past
 * small_cap (the tentacles).
 */
/datum/unit_test/bulge_derivation/pin
	priority = TEST_DEFAULT

/datum/unit_test/bulge_derivation/pin/Run()
	var/list/text = list()
	var/list/sprites = list()
	for(var/datum/sprite_accessory/genital/penis/shape as anything in subtypesof(/datum/sprite_accessory/genital/penis))
		if(!initial(shape.icon_state) || initial(shape.icon_state) == "none")
			continue
		text += "[shape] [initial(shape.icon_state)] [initial(shape.max_sprite_size_affix)] [initial(shape.skintone_max_sprite_size_affix)] [initial(shape.has_skintone_shading)] [initial(shape.color_src)] [initial(shape.bulge_hyper)] [initial(shape.bulge_untoned)]"
		for(var/size in 1 to 7)
			for(var/hard in list(FALSE, TRUE))
				for(var/untoned in list(FALSE, TRUE))
					var/state = bulge_penis_state(shape, size, hard, untoned)
					if(state)
						sprites["[shape]|[state]"] = list(initial(shape.icon), state, initial(shape.bulge_hyper) ? list(SOUTH, EAST, WEST) : list(EAST))
	// The testicles under every penis (templates.dm's BULGE_TESTICLES_SPRITE and BULGE_TESTICLES_STATE).
	sprites["testicles"] = list('modular/resources/icons/mob/sprite_accessory/genitals/testicles_onmob.dmi', "m_testicles_pair_3_s_FRONT_UNDER", list(SOUTH, EAST, WEST))
	for(var/datum/bulge_family/family as anything in subtypesof(/datum/bulge_family))
		if(initial(family.drapes))
			sprites["[family]"] = list(initial(family.worn_icon), initial(family.worn_icon_state), null)
	var/list/names = list()
	for(var/name in sprites)
		names += name
	sortTim(names, GLOBAL_PROC_REF(cmp_text_asc))
	// Each sprite's frames as GetPixel() reads them, bottom row first, "-" where clear: a penis or testicle sprite facing
	// south, east and west, a loincloth every way.
	for(var/name in names)
		var/list/sprite = sprites[name]
		var/list/facings = sprite[3] // The ways a derivation reads a penis or testicle sprite inside its window.
		for(var/facing in (facings ? list(SOUTH, EAST, WEST) : list(SOUTH, NORTH, EAST, WEST)))
			var/icon/frame = icon(sprite[1], sprite[2], facing, 1, 0)
			var/list/pixels = list()
			var/count = 0
			for(var/y in 1 to 32)
				for(var/x in 1 to 32)
					var/pixel = frame.GetPixel(x, y)
					if(pixel)
						count++
					pixels += pixel || "-"
			text += "[name] [facing] [jointext(pixels, ",")]"
			if(facings && (facing in facings) && count * 2 != length(bulge_sprite_pixels(sprite[1], sprite[2], facing)))
				TEST_FAIL("[sprite[2]] facing [dir2text(facing)] draws outside the window bulges past small_cap read of it.")
	// Sorted, so that the order the types are defined in does not change the hash.
	sortTim(text, GLOBAL_PROC_REF(cmp_text_asc))
	var/hash = md5(jointext(text, "\n"))
	TEST_ASSERT_EQUAL(hash, BULGE_DERIVATION_INPUTS, "Bulges past small_cap are derived from these sprites and penis shapes: a change to them needs approval (check bulge_derivation and the bulges it changes), then pin the new hash here.")

/**
 * The per-shape reveal hem (hem.dm) on one garment of each revealing skirt class. Every identity's fit, facing south,
 * east and west, is held to BULGE_HEM_RECORD (its modes and a digest of every record), to the rule's invariants, and
 * to the Human literals in human_literals().
 */
/datum/unit_test/bulge_hem_derivation
	priority = TEST_LONGER
	test_flags = UNIT_TEST_BASIC | UNIT_TEST_NORMAL_BUILD_ONLY // the optimized build has dirt_manifest, and both take minutes
	/// Facings fitted, by mode.
	var/list/counts = list()
	/// A line per identity and facing, for the digest.
	var/list/raw = list()
	/// Invariants broken.
	var/errors = 0

/datum/unit_test/bulge_hem_derivation/Run()
	rustg_time_reset("bulge_hem_derivation")
	var/list/shapes = list()
	for(var/shape in bulge_hem_test_shapes())
		shapes[shape] = bulge_hem_test_lengths(shape)
	var/list/literals = human_literals()
	// One wearer per legs wears each class's garment in turn, for its uncut sprite as the class draws it on them
	var/list/wearers = list(allocate(/mob/living/carbon/human/consistent), allocate(/mob/living/carbon/human/consistent))
	if(!set_legs(wearers[2], DIGITIGRADE_LEGS))
		TEST_FAIL("Could not give the wearer digitigrade legs.")
		return
	var/list/derived = list()
	for(var/datum/bulge_family/family as anything in typesof(/datum/bulge_family/skirt/short_reveal))
		if(!initial(family.shaped_hem))
			continue
		var/obj/item/clothing/under/garment_type = family == /datum/bulge_family/skirt/short_reveal/hem_24 ? /obj/item/clothing/under/costume/seifuku : null
		if(!garment_type)
			for(var/obj/item/clothing/under/candidate as anything in subtypesof(/obj/item/clothing/under))
				if(initial(candidate.bulge_family) == family)
					garment_type = candidate
					break
		if(!garment_type)
			TEST_FAIL("[family]: no garment of the class to fit.")
			continue
		// Check the derived cut, cloth and mask on the seifuku.
		var/seifuku = garment_type == /obj/item/clothing/under/costume/seifuku
		for(var/digi in list(FALSE, TRUE))
			var/mob/living/carbon/human/consistent/wearer = wearers[digi ? 2 : 1]
			var/obj/item/clothing/under/garment = allocate(garment_type)
			if(seifuku)
				garment.set_greyscale("#942737#3E8E2E#EBEBEB") // The green seifuku human_literals() is recorded on
			if(wearer.w_uniform)
				wearer.dropItemToGround(wearer.w_uniform)
			if(!wearer.equip_to_slot_if_possible(garment, ITEM_SLOT_ICLOTHING))
				TEST_FAIL("[garment_type]: could not be worn[digi ? " on digitigrade legs" : ""].")
				continue
			var/image/leaf = bulge_drawn_leaf(bulge_drawn_root(wearer.overlays_standing[UNIFORM_LAYER]))
			var/list/cover = leaf ? bulge_hem_cover(leaf.icon, leaf.icon_state) : null
			if(!cover)
				TEST_FAIL("[garment_type]: no sprite to fit[digi ? " on digitigrade legs" : ""].")
				continue
			var/legs = digi ? "digi" : "plain"
			for(var/datum/sprite_accessory/genital/penis/shape as anything in shapes)
				var/list/lengths = shapes[shape]
				var/list/tones = initial(shape.has_skintone_shading) ? list(TRUE, FALSE) : list(FALSE)
				for(var/pair, length_inches in lengths)
					var/size = bulge_size(length_inches)
					var/sprite_size = bulge_sprite_size(length_inches, initial(shape.max_sprite_size_affix))
					var/datum/bulge_hem_fit/fit
					for(var/toned in tones)
						var/datum/bulge_hem/spec = bulge_derive_hem_spec(family, size, sprite_size, digi, shape, toned)
						if(!spec)
							errors++
							TEST_FAIL("[family] [legs] [shape] [size]/[sprite_size]: no spec.")
							continue
						// Tone can change just the colours. Still record and check both identities.
						if(!fit || !same_inputs(fit.spec, spec))
							fit = bulge_derive_hem_fit(spec, cover, !seifuku)
						var/what = "[family] [legs] [initial(shape.name)][toned ? " toned" : ""] [size]/[sprite_size]"
						for(var/index in 1 to 3)
							var/list/record = fit.record(index)
							counts[record["mode"]] = (counts[record["mode"]] || 0) + 1
							raw += "[what] [index] [json_encode(record)]"
							for(var/failure in bulge_hem_check(fit, index, spec.penis[index], cover, record))
								errors++
								TEST_FAIL("[what] facing [index]: [failure]")
						if(seifuku)
							for(var/failure in bulge_hem_check_datums(fit, derived))
								errors++
								TEST_FAIL("[what]: [failure]")
						if(seifuku && shape == /datum/sprite_accessory/genital/penis/human && !toned)
							check_human(spec, fit, cover, legs, length_inches, literals)
	sortTim(raw, GLOBAL_PROC_REF(cmp_text_asc))
	var/derivation = "[json_encode(counts)]; digest [md5(jointext(raw, "\n"))]"
	log_test("Fitted [derivation]; [errors] errors, in [round(rustg_time_microseconds("bulge_hem_derivation") / 1000)] ms.")
	TEST_ASSERT_EQUAL(errors, 0, "Fits that break the rule's invariants")
	TEST_ASSERT_EQUAL(derivation, BULGE_HEM_RECORD, "What the per-shape reveal hem fits: a change to it needs approval (check the bulges it changes), then a new record")

/// Compare tone variants on the same worn sprite. Templates and clearance grids are shared by source.
/// Different sprite states can have the same silhouette, so compare the three anatomy grids by value.
/datum/unit_test/bulge_hem_derivation/proc/same_inputs(datum/bulge_hem/a, datum/bulge_hem/b)
	if(a.size != b.size || a.digi != b.digi || a.shape != b.shape || a.floor != b.floor)
		return FALSE
	if(a.flap != b.flap || a.flap_first != b.flap_first || a.print != b.print || a.reference != b.reference)
		return FALSE
	if(a.clearance != b.clearance || a.clear != b.clear)
		return FALSE
	for(var/index in 1 to 3)
		if(!(a.penis[index] ~= b.penis[index]))
			return FALSE
	return TRUE

/**
 * Where the per-shape hem draws Human on the green seifuku otherwise than today, by "[facing] [legs] [length]": the
 * pixels as indices (past 20 pixels, their count and the md5 of the list). The length is the first one of its size and
 * sprite size, as bulge_hem_test_lengths() gives it. Recorded from lab/bulge/hem_rule.py: the refills at sizes 1 and 3,
 * the strip at sizes 6 and 7, and facing south the shaft in front.
 */
/datum/unit_test/bulge_hem_derivation/proc/human_literals()
	return list(
		"E digi 1" = "691,723",
		"E digi 8" = "787",
		"E digi 12" = "",
		"E digi 37" = "",
		"E digi 49" = "568,569,597,598,599,628",
		"E digi 57" = "504,505,534,535,565,596",
		"W digi 1" = "686,718",
		"W digi 8" = "782",
		"W digi 12" = "",
		"W digi 37" = "",
		"W digi 49" = "552,553,586,587,588,621",
		"W digi 57" = "488,489,522,523,556,589",
		"E plain 1" = "691,723",
		"E plain 8" = "787",
		"E plain 12" = "",
		"E plain 37" = "",
		"E plain 49" = "568,569,597,598,599,628",
		"E plain 57" = "504,505,534,535,565,596",
		"W plain 1" = "686,718",
		"W plain 8" = "782",
		"W plain 12" = "",
		"W plain 37" = "",
		"W plain 49" = "552,553,586,587,588,621",
		"W plain 57" = "488,489,522,523,556,589",
		"S digi 1" = "719,720,721",
		"S digi 8" = "624,655,656,657",
		"S digi 12" = "",
		"S digi 37" = "590,591,592,593,594,622,623,624,625,626,653,654,655,656,657,658,659",
		"S digi 49" = "61 6061aee633e442d2b2150409ed1122cd",
		"S digi 57" = "74 69f8f1d57310bb435ca800125be8a998",
		"S plain 1" = "719,720,721",
		"S plain 8" = "624,655,656,657",
		"S plain 12" = "",
		"S plain 37" = "590,591,592,593,594,622,623,624,625,626,653,654,655,656,657,658,659",
		"S plain 49" = "61 6061aee633e442d2b2150409ed1122cd",
		"S plain 57" = "74 69f8f1d57310bb435ca800125be8a998"
	)

/// Checks a Human fit on the green seifuku against its literal: the pixels where what's on top differs from today's.
/datum/unit_test/bulge_hem_derivation/proc/check_human(datum/bulge_hem/spec, datum/bulge_hem_fit/fit, list/cover, legs, length_inches, list/literals)
	var/static/list/facing_names = list("S", "E", "W")
	var/static/list/facings = list(SOUTH, EAST, WEST)
	for(var/index in 1 to 3)
		var/key = "[facing_names[index]] [legs] [length_inches]"
		if(isnull(literals[key]))
			continue
		var/list/uncut = cover[index]
		var/list/penis = spec.penis[index]
		var/list/flap = bulge_hem_pixels(spec.flap, facings[index])
		var/list/print = bulge_hem_pixels(spec.print, facings[index])
		var/list/clear = spec.clear[index]
		var/list/cut = new /list(1024)
		var/list/cloth = new /list(1024)
		var/list/mask = new /list(1024)
		for(var/at in fit.cuts[index])
			cut[at] = TRUE
		var/list/triples = fit.cloths[index]
		for(var/at = 1; at <= length(triples); at += 3)
			cloth[triples[at]] = triples[at + 2]
		for(var/at in fit.masks[index])
			mask[at] = TRUE
		var/list/changed = list()
		for(var/at in 1 to 1024)
			// What is on top, today and now: the penis (-1), a cloth source (BULGE_HEM_SOURCE()), the cover's own
			// pixel as a source, or nothing (0).
			var/today = (penis[at] && clear[at]) ? -1 : (print[at] ? BULGE_HEM_SOURCE(BULGE_HEM_PRINT, at) : ((uncut[at] && !flap[at]) ? BULGE_HEM_SOURCE(BULGE_HEM_COVER, at) : (penis[at] ? -1 : 0)))
			var/now = (penis[at] && mask[at]) ? -1 : (cloth[at] ? cloth[at] : ((uncut[at] && !cut[at]) ? BULGE_HEM_SOURCE(BULGE_HEM_COVER, at) : (penis[at] ? -1 : 0)))
			if(today != now)
				changed += at
		var/text = jointext(changed, ",")
		TEST_ASSERT_EQUAL(length(changed) <= 20 ? text : "[length(changed)] [md5(text)]", literals[key], "Human on the green seifuku, [key]: where the look differs from today's")

/**
 * The per-shape hem of both loincloth families (hem.dm). Every identity's fit, facing south, east and west, is held to
 * BULGE_LOIN_RECORD and the rule's invariants, and the Human loincloth draws today's cut and drape, with no mask.
 */
/datum/unit_test/bulge_loin_derivation
	priority = TEST_LONGER
	test_flags = UNIT_TEST_BASIC | UNIT_TEST_NORMAL_BUILD_ONLY
	/// Facings fitted, by mode.
	var/list/counts = list()
	/// A line per identity and facing, for the digest.
	var/list/raw = list()
	/// Invariants broken.
	var/errors = 0

/datum/unit_test/bulge_loin_derivation/Run()
	rustg_time_reset("bulge_loin_derivation")
	var/list/facings = list(SOUTH, EAST, WEST)
	var/list/shapes = bulge_hem_test_shapes()
	var/list/derived = list()
	for(var/datum/bulge_family/family as anything in subtypesof(/datum/bulge_family))
		if(!initial(family.loincloth) || !initial(family.shaped_hem))
			continue
		var/list/cover = bulge_hem_cover(initial(family.worn_icon), initial(family.worn_icon_state))
		for(var/datum/sprite_accessory/genital/penis/shape as anything in shapes)
			for(var/toned in (initial(shape.has_skintone_shading) ? list(TRUE, FALSE) : list(FALSE)))
				var/cap = initial(shape.max_sprite_size_affix)
				if(toned && initial(shape.skintone_max_sprite_size_affix))
					cap = initial(shape.skintone_max_sprite_size_affix)
				var/list/seen = list()
				for(var/length_inches in 1 to 100)
					var/size = bulge_size(length_inches)
					var/sprite_size = bulge_sprite_size(length_inches, cap)
					if(seen["[size]/[sprite_size]"])
						continue
					seen["[size]/[sprite_size]"] = TRUE
					var/what = "[family] [initial(shape.name)][toned ? " toned" : ""] [size]/[sprite_size]"
					var/datum/bulge_hem_fit/fit = bulge_derive_loin(family, size, sprite_size, shape, toned)
					if(!fit)
						if(bulge_drape(family, size, sprite_size, shape, toned))
							errors++
							TEST_FAIL("[what]: a drape, but no fit.")
						continue
					var/state = bulge_penis_state(shape, sprite_size, TRUE, !toned)
					for(var/index in 1 to 3)
						var/list/record = fit.record(index)
						counts[record["mode"]] = (counts[record["mode"]] || 0) + 1
						raw += "[what] [index] [json_encode(record)]"
						for(var/failure in bulge_hem_check(fit, index, bulge_sprite_grid(initial(shape.icon), state, facings[index]), cover))
							errors++
							TEST_FAIL("[what] facing [index]: [failure]")
					for(var/failure in bulge_hem_check_datums(fit, derived))
						errors++
						TEST_FAIL("[what]: [failure]")
					// The Human loincloth draws today's cut and drape, the very same datums
					if(shape == /datum/sprite_accessory/genital/penis/human && (fit.cut != bulge_loincloth_cut(family, size, sprite_size, shape, toned) || fit.template != bulge_drape(family, size, sprite_size, shape, toned) || fit.mask))
						errors++
						TEST_FAIL("[what]: the Human loincloth is not today's.")
	sortTim(raw, GLOBAL_PROC_REF(cmp_text_asc))
	var/derivation = "[json_encode(counts)]; digest [md5(jointext(raw, "\n"))]"
	log_test("Fitted [derivation]; [errors] errors, in [round(rustg_time_microseconds("bulge_loin_derivation") / 1000)] ms.")
	TEST_ASSERT_EQUAL(errors, 0, "Fits that break the rule's invariants")
	TEST_ASSERT_EQUAL(derivation, BULGE_LOIN_RECORD, "What the per-shape loincloth hem fits: a change to it needs approval (check the bulges it changes), then a new record")

/// Returns the penis shapes a derivation runs over: every one with a sprite.
/proc/bulge_hem_test_shapes()
	. = list()
	for(var/datum/sprite_accessory/genital/penis/shape as anything in subtypesof(/datum/sprite_accessory/genital/penis))
		if(initial(shape.icon_state) && initial(shape.icon_state) != "none")
			. += shape

/// Returns a shape's (size, sprite size) pairs over lengths 1 to 80 inches: "[size]/[sprite size]" -> the first length.
/proc/bulge_hem_test_lengths(datum/sprite_accessory/genital/penis/shape)
	. = list()
	for(var/length_inches in 1 to 80)
		var/pair = "[bulge_size(length_inches)]/[bulge_sprite_size(length_inches, initial(shape.max_sprite_size_affix))]"
		if(isnull(.[pair]))
			.[pair] = length_inches

/**
 * Checks the rule's invariants on one facing of a fit (`index`: 1 south, 2 east, 3 west). No cloth the rule draws sits
 * between two shown shaft pixels in its column, except on a side with a raised hem, whose lifted edge can cross the
 * shaft. Hanging, no shaft shows inside the cover. Facing south, the mode follows the east side's. A skirt facing south
 * with its shaft in front (not hanging) shows it in one piece, with no band of one or two rows of cloth across it. What
 * shows follows the game's order: the penis behind, the cover less its cut, the cloth, the masked penis. On a skirt,
 * every pixel copied off the cover (a raised hem and its lift draw only these) is one of the skirt's colours: the
 * cover's on the rows of its size 1 flap (facing south, the east side's). `cover` is the uncut cover facing south,
 * east and west. For a skirt, pass this facing's record as `skirt`. Returns what fails, or null.
 */
/proc/bulge_hem_check(datum/bulge_hem_fit/fit, index, list/penis, list/cover, list/skirt)
	var/list/uncut = cover[index]
	var/list/cut = fit.cuts[index]
	var/list/mask = fit.masks[index]
	var/list/cloth = new /list(1024)
	var/list/triples = fit.cloths[index]
	for(var/at = 1; at <= length(triples); at += 3)
		cloth[triples[at]] = TRUE
	var/list/shown = new /list(1024)
	for(var/at = penis.Find(TRUE); at; at = penis.Find(TRUE, at + 1))
		if((at in mask) || (!cloth[at] && (!uncut[at] || (at in cut))))
			shown[at] = TRUE
	var/mode = fit.modes[index]
	// A side's raised hem is lifted, and its edge can cross the shaft
	var/edge_crosses = index != 1 && mode == "cue-hemline"
	for(var/at = 1; at <= length(triples); at += 3)
		var/target = triples[at]
		if(!edge_crosses && !shown[target] && target > 32 && target <= 992 && shown[target - 32] && shown[target + 32])
			LAZYADD(., "the cloth at [target] bands the shaft")
	if(skirt)
		var/alist/palette
		for(var/list/pixel as anything in skirt["cloth"])
			if(pixel[3] != "cover")
				continue
			if(!palette)
				palette = alist()
				var/list/side_cover = cover[index == 1 ? 2 : index]
				var/list/flap = fit.spec.flap_first.pixels_facing(index == 3 ? WEST : EAST)
				var/list/rows = new /list(32)
				for(var/at = 2; at <= length(flap); at += 3)
					rows[flap[at] + 1] = TRUE
				for(var/row in 0 to 31)
					if(rows[row + 1])
						for(var/column in 0 to 31)
							var/colour = side_cover[row * 32 + column + 1]
							if(colour)
								palette[colour] = TRUE
			if(!palette[uncut[pixel[4]]])
				LAZYADD(., "the cloth at [pixel[1]] copies [uncut[pixel[4]] || "nothing"] off the cover, not a skirt colour")
	if(mode == "hanging" || mode == "south hanging")
		for(var/at = shown.Find(TRUE); at; at = shown.Find(TRUE, at + 1))
			if(uncut[at])
				LAZYADD(., "hanging, yet the shaft shows inside the cover at [at]")
				break
	if(index != 1)
		return
	var/side = fit.modes[2]
	var/wanted = side == "hanging" ? "south hanging" : (side == "no penis" ? "south no penis" : (findtext(side, "cue") == 1 ? "south raised hem" : "south lifted"))
	if(findtext(mode, wanted) != 1)
		LAZYADD(., "facing south [mode], facing east [side]")
	// Only check a skirt's shaft in front, as a hanging one shows wherever the whole skirt doesn't, gaps and all
	if(!skirt || mode == "south hanging" || mode == "south no penis")
		return
	// A hidden pixel between visible ones, or two consecutive hidden pixels between them.
	for(var/at = penis.Find(TRUE, 33); at && at <= 992; at = penis.Find(TRUE, at + 1))
		if(!uncut[at] || shown[at] || !shown[at - 32])
			continue
		if(shown[at + 32] || (at <= 960 && penis[at + 32] && shown[at + 64]))
			LAZYADD(., "facing south, cloth bands the shaft at [at]")
	// One piece, its pixels joined at sides or corners. Consume the local grid as we go.
	var/pieces = 0
	for(var/start = shown.Find(TRUE); start; start = shown.Find(TRUE, start + 1))
		pieces++
		var/list/stack = list(start)
		shown[start] = null
		for(var/count in 1 to 1024) // each pixel goes on the stack once
			if(!length(stack))
				break
			var/at = stack[length(stack)]
			stack.len--
			var/column = BULGE_HEM_COLUMN(at)
			for(var/near_row in -1 to 1)
				for(var/near_column in -1 to 1)
					var/near = at + near_row * 32 + near_column
					if(near >= 1 && near <= 1024 && column + near_column >= 0 && column + near_column <= 31 && shown[near])
						shown[near] = null
						stack += near
	if(pieces > 1)
		LAZYADD(., "facing south, the shaft shows in [pieces] pieces")

/**
 * Checks what a fit derived from its facings (hem.dm's finish()), once per state in `derived`. A derived cut's keep
 * mask is clear exactly where the cut takes the cover facing south, east and west, and nowhere facing north. Its moves
 * are the cloth taken from the cover. A derived mask's tile is white exactly at the mask. A derived template's pixels
 * are the cloth not taken from the cover, with its kinds. Returns what fails, or null.
 */
/proc/bulge_hem_check_datums(datum/bulge_hem_fit/fit, list/derived)
	var/static/list/facings = list(SOUTH, EAST, WEST)
	var/static/list/keep_slots = list(1, 3, 4)
	var/datum/bulge_sheet_state/cut = fit.cut
	if(istype(cut) && findtext(cut.icon_state, "bulge_hem_cut_") == 1 && !derived["cut [cut.icon_state]"])
		derived["cut [cut.icon_state]"] = TRUE
		var/icon/keep = bulge_patch_keep(cut)
		for(var/index in 1 to 3)
			var/list/wanted = new /list(1024)
			for(var/at in fit.cuts[index])
				wanted[at] = TRUE
			var/list/moves = list()
			var/list/triples = fit.cloths[index]
			for(var/at = 1; at <= length(triples); at += 3)
				if(BULGE_HEM_FROM(triples[at + 2]) == BULGE_HEM_COVER)
					moves += list(triples[at], BULGE_HEM_FROM_AT(triples[at + 2]))
			if(!(moves ~= (cut.moves?[keep_slots[index]] || list())))
				LAZYADD(., "the cut's moves facing [facings[index]] are not its cloth from the cover")
			for(var/at in 1 to 1024)
				if(isnull(keep.GetPixel(BULGE_HEM_COLUMN(at) + 1, 32 - BULGE_HEM_ROW(at), "", facings[index])) != !!wanted[at])
					LAZYADD(., "the cut's keep mask facing [facings[index]] differs from it at [at]")
					break
		for(var/at in 1 to 1024)
			if(isnull(keep.GetPixel(BULGE_HEM_COLUMN(at) + 1, 32 - BULGE_HEM_ROW(at), "", NORTH)))
				LAZYADD(., "the cut's keep mask takes [at] facing north")
				break
	var/datum/bulge_sheet_state/mask = fit.mask
	if(mask && findtext(mask.icon_state, "bulge_hem_mask_") == 1 && !derived["mask [mask.icon_state]"])
		derived["mask [mask.icon_state]"] = TRUE
		var/icon/tile = bulge_mask_tile(mask)
		for(var/index in 1 to 3)
			var/list/wanted = new /list(1024)
			for(var/at in fit.masks[index])
				wanted[at] = TRUE
			for(var/at in 1 to 1024)
				if(isnull(tile.GetPixel(BULGE_HEM_COLUMN(at) + 1, 32 - BULGE_HEM_ROW(at), "", facings[index])) == !!wanted[at])
					LAZYADD(., "the mask's tile facing [facings[index]] differs from it at [at]")
					break
	var/datum/bulge_print_template/template = fit.template
	if(template && findtext(template.key, "bulge_hem_") == 1 && !derived["template [template.key]"])
		derived["template [template.key]"] = TRUE
		for(var/index in 1 to 3)
			var/list/wanted = list()
			var/list/triples = fit.cloths[index]
			for(var/at = 1; at <= length(triples); at += 3)
				if(BULGE_HEM_FROM(triples[at + 2]) != BULGE_HEM_COVER)
					wanted += list(BULGE_HEM_COLUMN(triples[at]), BULGE_HEM_ROW(triples[at]), triples[at + 1])
			if(!(wanted ~= (template.pixels_facing(facings[index]) || list())))
				LAZYADD(., "the template facing [facings[index]] is not its cloth")

#undef BULGE_DERIVATION_INPUTS
#undef BULGE_DERIVATION_RECORD
#undef BULGE_IDENTITIES_RECORD
#undef BULGE_HEM_RECORD
#undef BULGE_LOIN_RECORD
