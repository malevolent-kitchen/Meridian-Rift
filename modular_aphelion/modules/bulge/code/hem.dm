/**
 * The per-shape reveal hem. A hard revealing skirt or loincloth lifts its hem to fit the penis shape under it. A family
 * opts in with shaped_hem (families.dm). "Today's" print, flap, cut or mask is what the family draws without this
 * rule. The rule matches the lab's Python copy (lab/bulge/hem_rule.py) pixel for pixel.
 *
 * A spec (/datum/bulge_hem) holds what an identity brings to the rule, the same on every garment: its sprite facing
 * south, east and west, the skirt's flaps, today's print and the size 4 one, and its anatomy clearance. A fit
 * (/datum/bulge_hem_fit) is the rule run on a spec and a garment's uncut worn sprite. For each facing it holds what the
 * cut takes of the cover, the cloth drawn over it, the penis drawn over that cloth, and whether it hangs below the hem.
 * A skirt's raised hem is then lifted to the shaft (/datum/bulge_hem_lift). A loincloth has no spec. Its fit is run on
 * the family's own worn sprite (bulge_loin()), so every loincloth of the family shares it.
 *
 * The renderer takes a fit's cut, cloth and anatomy mask. The cut is a derived sheet state. It also copies the cover's
 * own pixels that a raised hem moves, so they keep the cover's colour. The cloth is a derived template, or on a printed
 * skirt a patch copied from today's print and the size 4 one (bulge_derive_hem_patch()). Where a fit draws exactly today's
 * cut, cloth or mask, it hands back today's datum.
 *
 * Columns and rows count from 0 at the top left, and an index is row * 32 + column + 1. West is worked mirrored to
 * east (column -> 31 - column) and mirrored back. The tests freeze what the rule draws (BULGE_HEM_RECORD), loop order
 * and mode names included, so keep both. Nothing here runs on every render pass. A fit is derived once per identity
 * and garment sprite, and kept for the round.
 */

// The rule's constants.
/// A strip starts at most this many rows above the skirt's top front row.
#define BULGE_HEM_MAX_LIFT 3
/// A strip stops once it has climbed this many rows more than the reference print did.
#define BULGE_HEM_SLOPE_CAP 2
/// The size the prints were drawn for. The reference print and the loincloths' Human drape are taken at this size.
#define BULGE_HEM_REFERENCE_SIZE 4
/// The penis sprite size of the loincloths' reference drape.
#define BULGE_HEM_REFERENCE_SPRITE 3
/// A shaft rising this many rows or more above the skirt's top stands in front of the cover.
#define BULGE_HEM_UPRIGHT_RISE 3
/// How many front columns a raised hem raises.
#define BULGE_HEM_CUE_COLUMNS 3
/// The rows a loincloth's belt stub keeps.
#define BULGE_HEM_STUB_ROWS 2
// The rows and columns that decide, facing east, if the sprite under a loincloth hangs or stands upright.
/// The hip's bottom row. Below it the sprite counts as hanging.
#define BULGE_HEM_HIP_ROW 24
/// The hip's front column. Past it the sprite counts as outside the body.
#define BULGE_HEM_HIP_FRONT 20
/// The waist's row, which an upright sprite's root rises above.
#define BULGE_HEM_WAIST_ROW 19
/// The root's first column.
#define BULGE_HEM_ROOT_FIRST 19
/// The root's last column.
#define BULGE_HEM_ROOT_LAST 21

/// The slot a spec or a loincloth's fit takes in its memo list, from 1 to 224.
#define BULGE_HEM_SLOT(size, sprite_size, digi, toned) (((digi) ? 112 : 0) + ((((toned) ? 8 : 0) + (size) - 1) * 7 + (sprite_size)))

/// An index mirrored to the other side of the tile.
#define BULGE_HEM_MIRROR(at) ((at) + 31 - 2 * BULGE_HEM_COLUMN(at))

/// Whether an identity's size, sprite size and shape are ones the rule fits.
#define BULGE_HEM_FITTABLE(size, sprite_size, shape) ((size) >= 1 && (size) <= 8 && (sprite_size) >= 1 && (sprite_size) <= 7 && ISINTEGER(size) && ISINTEGER(sprite_size) && ispath(shape, /datum/sprite_accessory/genital/penis))

// The raised hem's lift (/datum/bulge_hem_lift).
/// Facing south, a flank this many columns wide or narrower rises one row and keeps its outer column.
#define BULGE_HEM_NARROW_FLANK 3
/// A cover colour within this of a skirt colour, on every channel, counts as skirt: a textured skirt's in-between
/// shades, or a facing's own take on the side's colours.
#define BULGE_HEM_SHADE_NEAR 8
// What the lift did at a pixel.
/// Drew the hem's new bottom edge.
#define BULGE_HEM_LIFT_EDGE 1
/// Cut the skirt away.
#define BULGE_HEM_LIFT_CUT 2
/// Drew the pocket under a swoop.
#define BULGE_HEM_LIFT_POCKET 3
/// Drew the skirt's inside in a closed-in gap.
#define BULGE_HEM_LIFT_INSIDE 4
/// Whether anything is drawn at `at` in the lift's lists, the reference body included.
#define BULGE_HEM_LIFT_DRAWN(at) (body[at] || penis[at] || cloth[at] || mask[at] || (cover[at] && !cut[at]))
/// Whether the shaft shows at `at` in the lift's lists, which it does where it's masked or nothing is drawn over it.
#define BULGE_HEM_LIFT_SHAFT(at) (penis[at] && (mask[at] || !(cloth[at] || (cover[at] && !cut[at]))))
/// Whether the skirt shows at `at` in the lift's lists. It shows as the cloth or the kept cover in the skirt's colours
/// or their shades, where the shaft doesn't show. Unlike skirt(), it doesn't check the skirt's top row.
#define BULGE_HEM_LIFT_SKIRT(at) (!BULGE_HEM_LIFT_SHAFT(at) && (cloth[at] || (cover[at] && !cut[at] && shades[cover[at]])))

/// An identity's inputs to the rule, the same on every garment (see the file's header). Only skirts have one.
/datum/bulge_hem
	/// The identity's bulge size, as bulge_shape() takes it.
	var/size
	/// Whether the identity is on digitigrade legs.
	var/digi
	/// The identity's penis shape, a /datum/sprite_accessory/genital/penis type.
	var/shape
	/// Today's flap at this size, the cut a fit replaces.
	var/datum/bulge_print_template/flap
	/// The flap at size 1. The rule reads its constants off it, and refills the cover inside it.
	var/datum/bulge_print_template/flap_first
	/// Today's hard shape at this size: today's print.
	var/datum/bulge_print_template/print
	/// The hard shape at the reference size: the reference print.
	var/datum/bulge_print_template/reference
	/// Today's anatomy clearance, or null.
	var/datum/bulge_sheet_state/clearance
	/// The family's lift floor on digitigrade legs (bulge_hem_floor()), or null.
	var/list/floor
	/// Facing south, east and west: the penis sprite's pixels, TRUE by index.
	var/list/penis
	/// Facing south, east and west: the clearance's pixels, TRUE by index.
	var/list/clear
	/// Fits by "[ref(sprite)]|[state]": a /datum/bulge_hem_fit, or FALSE for an unreadable sprite. Null until used.
	var/list/fits

/**
 * The rule's result for one identity on one garment sprite. It holds what the renderer draws and, for each facing, what
 * the tests record. Facing lists hold south, east and west, in that order.
 */
/datum/bulge_hem_fit
	/// The skirt spec it was fitted from, or null for a loincloth's fit.
	var/datum/bulge_hem/spec
	/// The cut: a derived /datum/bulge_sheet_state, today's flap or loincloth cut where it is the same, or null to
	/// leave the cover whole.
	var/datum/cut
	/// The cloth's kinds, less the cover's own pixels (the cut copies those): a derived template, today's shape or
	/// drape where it is the same, or null for no cloth.
	var/datum/bulge_print_template/template
	/// The penis drawn over the cloth: a derived mask, today's clearance where it is the same, or null.
	var/datum/bulge_sheet_state/mask
	/// Facing south, east and west: the rule's mode.
	var/list/modes = new /list(3)
	/// Facing south, east and west: the strip's path, as indices.
	var/list/paths = new /list(3)
	/// Facing south, east and west: what the cut takes of the uncut cover, as indices.
	var/list/cuts = new /list(3)
	/// Facing south, east and west: the cloth, as a flat list of (index, kind, source) triples in index order.
	var/list/cloths = new /list(3)
	/// Facing south, east and west: the penis drawn over the cloth, as indices.
	var/list/masks = new /list(3)

/**
 * One facing as the rule works it: its inputs, its constants and its result. East and west are both worked as if
 * facing east, and south in the tile's own frame. A side lives only while its fit is derived, and the fit keeps only
 * what store() takes. Lists are by index, 1024 long.
 */
/datum/bulge_hem_side
	/// The penis sprite, TRUE on its pixels.
	var/list/penis
	/// The uncut cover's colours, "#rrggbb".
	var/list/uncut
	/// The cover's colours, less what today's cut takes.
	var/list/kept
	/// Today's print, as kinds.
	var/list/print
	/// The reference print, as kinds.
	var/list/reference
	/// A skirt's anatomy clearance, TRUE on its pixels.
	var/list/clear
	/// The flap (a skirt's size 1 flap, a loincloth's cut), TRUE on its pixels. The rule refills the cover inside it.
	var/list/flap
	/// The cloth's colours: the cover's colours in the flap's rows. Colour -> TRUE.
	var/alist/palette
	/// The flap's back column.
	var/back
	/// The flap's top row.
	var/flap_top
	/// The skirt's top front row: the flap's top row, moved up while the pixel above it in the back column is cloth.
	var/top
	/// The hem's bottom row over the flap's columns.
	var/bottom
	/// The first column a strip may take.
	var/strip_start
	/// The penis's top row in each column, stored at column + 1, or null where it has none.
	var/list/shaft_tops
	/// Today's print's top pixel in each column forward of the back column, as indices.
	var/list/print_path
	/// The same for the reference print.
	var/list/reference_path
	/// Today's print where it lies over the kept cover, as indices.
	var/list/liftable
	// The result.
	/// What the rule draws over the cover: encoded sources (BULGE_HEM_SOURCE()).
	var/list/drape = new /list(1024)
	/// The shaft drawn over the cloth in addition to the skirt's original clearance.
	var/list/front = new /list(1024)
	/// The cover cut away, TRUE on its pixels.
	var/list/erase = new /list(1024)
	/// The band facing south, raised or in its original position, as encoded sources.
	var/list/band
	/// The rule's mode, as the tests record it.
	var/mode
	/// The strip's path, as indices.
	var/list/path

/**
 * The raised hem's lift. Where a skirt's side shows the raised hem cue, the hem climbs to the shaft, so it reads as
 * lifted. Facing south it does so where the east side shows the cue. It changes one facing's cut, cloth and mask, in
 * the tile's frame. Each pixel it draws copies one of the skirt's colours off the cover, and none goes over the shown
 * shaft. It lives only while a fit is derived. bulge_derive_hem_fit() makes it, and terms() applies it.
 */
/datum/bulge_hem_lift
	/// SOUTH, EAST or WEST.
	var/facing
	/// The bulge size, which picks the pocket's size.
	var/size
	/// The rows the hem climbs at the root.
	var/rise
	/// Whether the side swoops (a short climb in the skirt's shade, over a pocket of its dark inside) rather than
	/// climbing high and long in its outline.
	var/swoop
	/// The skirt's top row. Facing south, south_top() finds it.
	var/top
	/// The skirt's colours, from the side's palette (the east side's, facing south). Colour -> TRUE.
	var/alist/palette
	/// The palette and the cover's colours near it (BULGE_HEM_SHADE_NEAR): what counts as skirt. Colour -> TRUE.
	var/alist/shades
	/// The uncut cover's colours, by index.
	var/list/cover
	/// The penis sprite, TRUE on its pixels.
	var/list/penis
	/// The reference wearer's bare body (bulge_hem_body()), TRUE on its pixels.
	var/list/body
	/// The family's lift floor facing east (bulge_hem_floor()), or null.
	var/list/floor
	// The lists from terms() that it changes, by index.
	/// The cover cut away, TRUE on its pixels.
	var/list/cut
	/// The cloth's sources.
	var/list/cloth
	/// The cloth's kinds.
	var/list/kinds
	/// The penis drawn over the cloth, TRUE on its pixels.
	var/list/mask
	/// What it did at each index: BULGE_HEM_LIFT_EDGE, _CUT, _POCKET or _INSIDE.
	var/list/added
	/// The cover source of the skirt's darkest colour: the hem's outline, and the skirt's inside.
	var/outline
	/// The cover source of its next darkest colour: a swoop's hem.
	var/shade
	/// The cover source of its median colour: the hem over a pocket.
	var/mid

/**
 * Returns the spec of a revealing skirt's identity (see /datum/bulge_hem), or null where the family has no flap, shape
 * or reference shape there. It's derived on the first call, and later calls are a few list reads. Its arguments are
 * bulge_drape()'s, plus `digi`.
 */
/proc/bulge_hem_spec(family, size, sprite_size, digi, shape, toned)
	SHOULD_NOT_SLEEP(TRUE)
	if(!BULGE_HEM_FITTABLE(size, sprite_size, shape))
		return null
	var/slot = BULGE_HEM_SLOT(size, sprite_size, digi, toned)
	var/known = GLOB.bulge_hem_memo?[family]?[shape]?[slot]
	if(!isnull(known))
		return known || null
	var/datum/bulge_hem/spec = bulge_derive_hem_spec(family, size, sprite_size, digi, shape, toned)
	GLOB.bulge_hem_memo ||= alist()
	var/list/slots = bulge_memo_slots(GLOB.bulge_hem_memo, family, shape, 224)
	slots[slot] = spec || FALSE
	return spec

/// Derives a skirt's spec (see bulge_hem_spec()), uncached.
/proc/bulge_derive_hem_spec(family, size, sprite_size, digi, datum/sprite_accessory/genital/penis/shape, toned)
	SHOULD_NOT_SLEEP(TRUE)
	var/static/list/facings = list(SOUTH, EAST, WEST)
	var/datum/bulge_print_template/flap = bulge_flap(family, size, digi)
	var/datum/bulge_print_template/flap_first = bulge_flap(family, 1, digi)
	var/datum/bulge_print_template/print = bulge_shape(family, TRUE, size, digi, shape, toned)
	var/datum/bulge_print_template/reference = bulge_shape(family, TRUE, BULGE_HEM_REFERENCE_SIZE, digi, shape, toned)
	if(!flap || !flap_first || !print || !reference)
		return null
	for(var/facing in facings)
		if(!length(flap_first.pixels_facing(facing)))
			return null // The rule reads its constants off the flap
	var/datum/bulge_hem/spec = new
	spec.size = size
	spec.digi = digi
	spec.shape = shape
	spec.flap = flap
	spec.flap_first = flap_first
	spec.print = print
	spec.reference = reference
	spec.clearance = bulge_clearance(family, TRUE, size)
	spec.floor = digi ? bulge_hem_floor(family) : null
	var/datum/bulge_print_template/clear = spec.clearance ? bulge_decode_template(spec.clearance, TRUE) : null
	var/state = bulge_penis_state(shape, sprite_size, TRUE, !toned)
	spec.penis = bulge_hem_grids(initial(shape.icon), state)
	spec.clear = bulge_hem_grids(clear)
	return spec

/// A sprite state or clearance template supplies the same three read-only grids to every fit that uses it.
/// Keep one set per source instead of six 1024-entry lists per combination of family, legs, shape, tone and size.
/proc/bulge_hem_grids(source, state)
	var/static/alist/cache
	var/sprite = isfile(source)
	var/key = sprite ? "[source]|[state]" : (source || FALSE)
	var/list/grids = cache?[key]
	if(!grids)
		grids = list()
		for(var/facing in list(SOUTH, EAST, WEST))
			grids += list(sprite ? bulge_sprite_grid(source, state, facing) : bulge_hem_pixels(source, facing))
		cache ||= alist()
		cache[key] = grids
	return grids

/// Returns a family's lift floor (its lift_floor) as a 32 long list: each column's lowest kept row plus 1, or null. Null
/// for a family with none. Read once per family.
/proc/bulge_hem_floor(datum/bulge_family/family)
	var/static/alist/floors
	if(floors && (family in floors))
		return floors[family]
	var/list/floor
	var/text = initial(family.lift_floor)
	if(text)
		floor = new /list(32)
		for(var/pair in splittext(text, ","))
			var/list/parts = splittext(pair, ":")
			floor[text2num(parts[1]) + 1] = text2num(parts[2]) + 1
	floors ||= alist()
	floors[family] = floor
	return floor

/// Returns the spec's fit on a garment's uncut worn sprite (a resource file) and state, or null where the sprite can't
/// be read. The fit is derived on the first call and kept.
/datum/bulge_hem/proc/fit_for(sprite, state)
	SHOULD_NOT_SLEEP(TRUE)
	if(!isfile(sprite) || isnull(state))
		return null
	var/key = "[ref(sprite)]|[state]"
	var/datum/bulge_hem_fit/fit = fits?[key]
	if(isnull(fit))
		var/list/cover = bulge_hem_cover(sprite, state)
		fit = cover ? bulge_derive_hem_fit(src, cover) : FALSE
		LAZYSET(fits, key, fit)
	return fit || null

/// Returns the cut a cover's sprite is drawn with. That's `cut` itself, or for a per-shape hem spec, its fit's cut on
/// that sprite (null for none).
/proc/bulge_fitted_cut(datum/cut, sprite, state)
	if(!istype(cut, /datum/bulge_hem))
		return cut
	var/datum/bulge_hem/spec = cut
	var/datum/bulge_hem_fit/fit = spec.fit_for(sprite, state)
	return fit?.cut

/**
 * Returns a sprite's state facing south, east and west, frame 1, as the rule reads a cover. It's a list of three, each
 * the facing's colours by index as "#rrggbb", null where the pixel is clear. A pixel that isn't fully clear is read as
 * opaque. A state with one direction gives its south view every way. Null when the state is missing or isn't 32x32.
 * It's read once per sprite and state and kept for the round, so never change what it returns.
 */
/proc/bulge_hem_cover(sprite, state)
	SHOULD_NOT_SLEEP(TRUE)
	var/static/list/facings = list(SOUTH, EAST, WEST)
	var/static/alist/covers
	var/key = "[ref(sprite)]|[state]"
	var/list/known = covers?[key]
	if(!isnull(known))
		return known || null
	var/icon/frames = bulge_four_way(sprite, state)
	var/list/read
	if(frames)
		read = list()
		for(var/facing in facings)
			var/list/colours = new /list(1024)
			for(var/row in 0 to 31)
				for(var/column in 0 to 31)
					var/colour = frames.GetPixel(column + 1, 32 - row, null, facing)
					if(colour)
						colours[row * 32 + column + 1] = copytext(colour, 1, 8)
			read += list(colours)
	covers ||= alist()
	covers[key] = read || FALSE
	return read

/// Returns a template's pixels facing one way, by index, as kinds (BULGE_KIND_CLOTH for a mask). Empty for no template.
/proc/bulge_hem_pixels(datum/bulge_print_template/template, facing, mirrored)
	. = new /list(1024)
	var/list/found = template?.pixels_facing(facing)
	for(var/index = 1; index <= length(found); index += 3)
		var/column = mirrored ? 31 - found[index] : found[index]
		.[found[index + 1] * 32 + column + 1] = found[index + 2]

/// Returns a list by index mirrored to the other side of the tile when `mirrored`, else the list itself.
/proc/bulge_hem_mirrored(list/pixels, mirrored)
	if(!mirrored)
		return pixels
	. = new /list(1024)
	for(var/at in 1 to 1024)
		if(pixels[at])
			.[BULGE_HEM_MIRROR(at)] = pixels[at]

/**
 * Fits a skirt's spec to a cover (as bulge_hem_cover() reads one), uncached. It works east first, because south takes
 * east's mode, then west, then south. With `records_only` it fills in only the facings' records, and makes no cut,
 * template or mask.
 */
/proc/bulge_derive_hem_fit(datum/bulge_hem/spec, list/cover, records_only)
	SHOULD_NOT_SLEEP(TRUE)
	var/static/list/facings = list(SOUTH, EAST, WEST)
	var/datum/bulge_hem_fit/fit = new
	fit.spec = spec
	var/list/today_cuts = new /list(3)
	var/list/today_masks = new /list(3)
	var/datum/bulge_hem_side/east
	for(var/index in list(2, 3, 1))
		var/facing = facings[index]
		var/mirrored = facing == WEST
		var/list/uncut = cover[index]
		var/list/flap = bulge_hem_pixels(spec.flap, facing)
		var/list/penis = spec.penis[index]
		var/list/clear = spec.clear[index]
		var/list/cut_today = list()
		var/list/mask_today = list()
		var/any_penis = FALSE
		for(var/at in 1 to 1024)
			if(flap[at] && uncut[at])
				cut_today += at
			if(penis[at])
				any_penis = TRUE
				if(clear[at])
					mask_today += at
		today_cuts[index] = cut_today
		today_masks[index] = mask_today
		var/datum/bulge_hem_side/side = new
		side.setup(facing, uncut, penis, cut_today, spec.print, spec.reference)
		side.clear = bulge_hem_mirrored(clear, mirrored)
		var/datum/bulge_hem_lift/lift
		if(facing == SOUTH)
			side.south_band(east.mode)
			if(east.mode == "cue-hemline")
				lift = bulge_hem_lift(spec, facing, uncut, penis, east.palette)
		else if(any_penis)
			side.constants(bulge_hem_pixels(spec.flap_first, facing, mirrored), TRUE)
			side.side_rule(FALSE)
			if(side.mode == "cue-hemline")
				lift = bulge_hem_lift(spec, facing, uncut, penis, side.palette, side.top)
		else
			side.mode = "no penis" // The smallest Tentacled (Alt) has no pixels facing east or west
		if(facing == EAST)
			east = side
		fit.store(index, side, mirrored, lift)
	if(records_only)
		return fit
	var/today_mask = (spec.clearance && bulge_mask_shows(spec.clearance)) ? spec.clearance : null
	fit.finish(today_cuts, spec.flap, spec.print, today_masks, today_mask, "[spec.print.key]|[spec.reference.key]")
	return fit

/**
 * Returns the fit of a hard loincloth's identity (a /datum/bulge_hem_fit), or null where it has no drape. The fit is
 * the same for every loincloth of the family, because it's run on the family's own worn sprite. Its print is today's
 * drape, its flap today's cut, and its reference the Human drape at the reference size. It's derived on the first
 * call, and later calls are a few list reads. Its arguments are bulge_drape()'s. Legs don't matter, because a
 * loincloth draws one sprite on any legs.
 */
/proc/bulge_loin(family, size, sprite_size, shape, toned)
	SHOULD_NOT_SLEEP(TRUE)
	if(!BULGE_HEM_FITTABLE(size, sprite_size, shape))
		return null
	var/slot = BULGE_HEM_SLOT(size, sprite_size, FALSE, toned)
	var/known = GLOB.bulge_loin_memo?[family]?[shape]?[slot]
	if(!isnull(known))
		return known || null
	var/datum/bulge_hem_fit/fit = bulge_derive_loin(family, size, sprite_size, shape, toned)
	GLOB.bulge_loin_memo ||= alist()
	var/list/slots = bulge_memo_slots(GLOB.bulge_loin_memo, family, shape, 112)
	slots[slot] = fit || FALSE
	return fit

/// Derives a loincloth's fit (see bulge_loin()), uncached. It works east, west, then south, which takes east's mode.
/proc/bulge_derive_loin(datum/bulge_family/family, size, sprite_size, datum/sprite_accessory/genital/penis/shape, toned)
	SHOULD_NOT_SLEEP(TRUE)
	var/static/list/facings = list(SOUTH, EAST, WEST)
	var/datum/bulge_print_template/drape = bulge_drape(family, size, sprite_size, shape, toned)
	var/datum/bulge_sheet_state/today_cut = bulge_loincloth_cut(family, size, sprite_size, shape, toned)
	var/datum/bulge_print_template/reference = bulge_drape(family, BULGE_HEM_REFERENCE_SIZE, BULGE_HEM_REFERENCE_SPRITE, /datum/sprite_accessory/genital/penis/human, toned)
	var/list/cover = bulge_hem_cover(initial(family.worn_icon), initial(family.worn_icon_state))
	if(!drape || !today_cut || !reference || !cover)
		return null
	var/icon/keep = bulge_patch_keep(today_cut)
	var/state = bulge_penis_state(shape, sprite_size, TRUE, !toned)
	var/datum/bulge_hem_fit/fit = new
	var/list/today_cuts = new /list(3)
	var/datum/bulge_hem_side/east
	for(var/index in list(2, 3, 1))
		var/facing = facings[index]
		var/mirrored = facing == WEST
		var/list/uncut = cover[index]
		var/list/penis = bulge_sprite_grid(initial(shape.icon), state, facing)
		// The flap, what today's cut takes of the cover
		var/list/gone = new /list(1024)
		var/list/cut_today = list()
		for(var/at in 1 to 1024)
			if(uncut[at] && !keep.GetPixel(BULGE_HEM_COLUMN(at) + 1, 32 - BULGE_HEM_ROW(at), "", facing))
				gone[at] = TRUE
				cut_today += at
		today_cuts[index] = cut_today
		var/datum/bulge_hem_side/side = new
		side.setup(facing, uncut, penis, cut_today, drape, reference)
		if(facing == SOUTH)
			side.south_band(east.mode, TRUE)
		else
			side.constants(bulge_hem_mirrored(gone, mirrored), FALSE)
			side.side_rule(TRUE)
			if(facing == EAST)
				east = side
		fit.store(index, side, mirrored)
	fit.finish(today_cuts, today_cut, drape, null, null, "")
	return fit

/// A fitted skirt copies each cloth pixel from the original print or size 4 reference. A missing source falls back
/// to adaptive colour. Pixels copied from the cover are handled by the cut itself.
/proc/bulge_derive_hem_patch(sprite, state, datum/bulge_hem_fit/fit, colour)
	SHOULD_NOT_SLEEP(TRUE)
	var/static/list/facings = list(SOUTH, EAST, WEST)
	var/datum/bulge_hem/spec = fit.spec
	var/today = bulge_print_patch(sprite, state, spec.print, colour)
	var/reference = bulge_print_patch(sprite, state, spec.reference, colour)
	var/icon/today_icon = today ? icon(today) : null
	var/icon/reference_icon = reference ? icon(reference) : null
	var/icon/patch = icon()
	var/drawn = 0
	for(var/index in 1 to 3)
		var/facing = facings[index]
		var/icon/frame = icon(bulge_blank_tile())
		var/list/triples = fit.cloths[index]
		for(var/at = 1; at <= length(triples); at += 3)
			var/source = triples[at + 2]
			var/icon/from
			switch(BULGE_HEM_FROM(source))
				if(BULGE_HEM_PRINT)
					from = today_icon
				if(BULGE_HEM_REFERENCE)
					from = reference_icon
				else
					continue // The cover's own pixels, which the cut copies
			if(!from)
				return null
			var/source_at = BULGE_HEM_FROM_AT(source)
			var/pixel = from.GetPixel(BULGE_HEM_COLUMN(source_at) + 1, 32 - BULGE_HEM_ROW(source_at), "", facing)
			if(!pixel)
				return null
			var/target = triples[at]
			frame.DrawBox(pixel, BULGE_HEM_COLUMN(target) + 1, 32 - BULGE_HEM_ROW(target))
			drawn++
		// Every facing is inserted, so the state has four directions and north stays empty
		patch.Insert(frame, "", facing)
	if(!drawn)
		return null
	return bulge_register_icon(patch)

/// Takes one facing's result (`index`: 1 south, 2 east, 3 west), in the tile's frame, lifted by `lift` if any.
/datum/bulge_hem_fit/proc/store(index, datum/bulge_hem_side/side, mirrored, datum/bulge_hem_lift/lift)
	modes[index] = side.mode
	var/list/path = list()
	for(var/at in side.path)
		path += mirrored ? BULGE_HEM_MIRROR(at) : at
	paths[index] = path
	var/list/found = side.terms(mirrored, lift)
	cuts[index] = found[1]
	cloths[index] = found[2]
	masks[index] = found[3]

/**
 * Makes the fit's cut, template and mask from its facings. Each is today's datum where all three facings draw what
 * today's does (`today_cuts` and `today_masks` hold today's indices by facing, as the fit's lists do). Derived ones are
 * named by their content, so equal fits share them. The template's name also takes `salt`, what its sources index.
 */
/datum/bulge_hem_fit/proc/finish(list/today_cuts, datum/today_cut, datum/bulge_print_template/today_print, list/today_masks, datum/bulge_sheet_state/today_mask, salt)
	var/static/list/keep_slots = list(1, 3, 4) // South, east and west's slots in a keep mask's south, north, east, west
	var/static/list/facings = list(SOUTH, EAST, WEST)
	// The cut, and the cover's own pixels it copies to where the cloth has them
	var/list/erased = list(list(), list(), list(), list())
	var/list/moves = list(list(), list(), list(), list())
	var/moved = FALSE
	var/cut_any = FALSE
	var/same_cut = !!today_cut
	// The cloth's kinds, without the cover's own pixels
	var/list/kinds = list(null, null, null)
	var/list/sourced = list(list(), list(), list())
	var/cloth_any = FALSE
	var/same_print = !!today_print
	var/mask_any = FALSE
	var/same_mask = !!today_mask
	for(var/index in 1 to 3)
		var/slot = keep_slots[index]
		erased[slot] = cuts[index]
		cut_any ||= length(cuts[index])
		if(same_cut && !(cuts[index] ~= today_cuts[index]))
			same_cut = FALSE
		var/list/found
		var/list/triples = cloths[index]
		for(var/at = 1; at <= length(triples); at += 3)
			var/target = triples[at]
			var/source = triples[at + 2]
			if(BULGE_HEM_FROM(source) == BULGE_HEM_COVER)
				moves[slot] += list(target, BULGE_HEM_FROM_AT(source))
				moved = TRUE
				continue
			LAZYADD(found, list(BULGE_HEM_COLUMN(target), BULGE_HEM_ROW(target), triples[at + 1]))
			sourced[index] += list(target, source)
			if(source != BULGE_HEM_SOURCE(BULGE_HEM_PRINT, target))
				same_print = FALSE
		if(found)
			cloth_any = TRUE
		// Every target is unique. If each still takes its own print pixel, only the count can differ.
		if(same_print && length(found) != length(today_print.pixels_facing(facings[index])))
			same_print = FALSE
		kinds[index] = found
		mask_any ||= length(masks[index])
		if(same_mask && !(masks[index] ~= today_masks[index]))
			same_mask = FALSE
	if(cut_any || moved)
		if(same_cut && !moved)
			cut = today_cut
		else
			var/name = "bulge_hem_cut_[md5(json_encode(list(erased, moves)))]"
			var/datum/bulge_sheet_state/derived = bulge_sheet_state(null, name, 0, 0)
			derived.moves = moved ? moves : null
			bulge_patch_keep(derived, erased)
			cut = derived
	if(cloth_any)
		if(same_print)
			template = today_print
		else
			var/name = "bulge_hem_[md5(json_encode(list(salt, kinds, sourced)))]"
			template = GLOB.bulge_print_templates?[name]
			if(!template)
				template = new
				template.key = name
				template.icon_state = name
				template.south = kinds[1]
				template.east = kinds[2]
				template.west = kinds[3]
				LAZYSET(GLOB.bulge_print_templates, name, template)
	if(mask_any)
		if(same_mask)
			mask = today_mask
		else
			var/name = "bulge_hem_mask_[md5(json_encode(masks))]"
			mask = bulge_sheet_state(null, name, 0, 0)
			if(!GLOB.bulge_mask_tiles?["|[name]"])
				var/datum/bulge_print_template/pixels = new
				var/list/drawn = list(null, null, null)
				for(var/index in 1 to 3)
					for(var/at in masks[index])
						LAZYADD(drawn[index], list(BULGE_HEM_COLUMN(at), BULGE_HEM_ROW(at), BULGE_KIND_CLOTH))
				pixels.south = drawn[1]
				pixels.east = drawn[2]
				pixels.west = drawn[3]
				bulge_mask_tile(mask, pixels)

/**
 * Returns one facing of the fit (`index`: 1 south, 2 east, 3 west) as the tests record it: its mode, whether it hangs,
 * the strip's path, the cut, the mask, and the cloth as (index, kind, source, source index).
 */
/datum/bulge_hem_fit/proc/record(index)
	var/static/list/from_names = list("cover", "print", "ref")
	var/list/cloth = list()
	var/list/triples = cloths[index]
	for(var/at = 1; at <= length(triples); at += 3)
		var/source = triples[at + 2]
		cloth += list(list(triples[at], triples[at + 1], from_names[BULGE_HEM_FROM(source)], BULGE_HEM_FROM_AT(source)))
	var/mode = modes[index]
	return list("mode" = mode, "hangs" = (mode == "hanging" || mode == "south hanging"), "path" = paths[index], "cut" = cuts[index], "mask" = masks[index], "cloth" = cloth)

/// Work west as east. Keep the original cover and a copy without what today's cut takes (`taken`, as indices).
/datum/bulge_hem_side/proc/setup(facing, list/cover, list/sprite, list/taken, datum/bulge_print_template/today, datum/bulge_print_template/sample)
	var/mirrored = facing == WEST
	penis = bulge_hem_mirrored(sprite, mirrored)
	uncut = bulge_hem_mirrored(cover, mirrored)
	print = bulge_hem_pixels(today, facing, mirrored)
	reference = bulge_hem_pixels(sample, facing, mirrored)
	kept = uncut.Copy()
	for(var/at in taken)
		kept[mirrored ? BULGE_HEM_MIRROR(at) : at] = null

/// Reads the rule's constants off the cover and the `flap`, which it keeps. With `palette_bottom`, as a skirt has it,
/// the hem's bottom row counts only cloth-coloured pixels. Without it, any pixel counts.
/datum/bulge_hem_side/proc/constants(list/flap, palette_bottom)
	src.flap = flap
	palette = alist()
	liftable = list()
	shaft_tops = new /list(32)
	var/list/flap_rows = new /list(32)
	var/list/flap_columns = new /list(32)
	back = 31
	flap_top = 31
	for(var/at in 1 to 1024)
		if(print[at] && kept[at])
			liftable += at
		if(penis[at] && isnull(shaft_tops[BULGE_HEM_COLUMN(at) + 1]))
			shaft_tops[BULGE_HEM_COLUMN(at) + 1] = BULGE_HEM_ROW(at)
		if(flap[at])
			flap_rows[BULGE_HEM_ROW(at) + 1] = TRUE
			flap_columns[BULGE_HEM_COLUMN(at) + 1] = TRUE
			back = min(back, BULGE_HEM_COLUMN(at))
			flap_top = min(flap_top, BULGE_HEM_ROW(at))
	for(var/at in flap_top * 32 + 1 to 1024)
		if(uncut[at] && flap_rows[BULGE_HEM_ROW(at) + 1])
			palette[uncut[at]] = TRUE
	top = flap_top
	while(top > 0)
		var/colour = kept[(top - 1) * 32 + back + 1]
		if(!colour || !palette[colour])
			break
		top--
	bottom = -1
	for(var/at in 1024 to 1 step -1)
		if(uncut[at] && flap_columns[BULGE_HEM_COLUMN(at) + 1] && (!palette_bottom || palette[uncut[at]]))
			bottom = BULGE_HEM_ROW(at)
			break
	strip_start = back + 1
	print_path = bulge_hem_print_line(print, back)
	reference_path = bulge_hem_print_line(reference, back)

/// Returns a print's top pixel in each column forward of `back`, as indices, columns ascending.
/proc/bulge_hem_print_line(list/print, back)
	. = list()
	for(var/column in back + 1 to 31)
		for(var/at in column + 1 to 1024 step 32)
			if(print[at])
				. += at
				break

/// Returns whether most of the penis outside the cover is below the hem's bottom row, so it hangs below the hem.
/datum/bulge_hem_side/proc/hanging()
	var/outside = 0
	var/below = 0
	for(var/at in 1 to 1024)
		if(penis[at] && !uncut[at])
			outside++
			if(BULGE_HEM_ROW(at) > bottom)
				below++
	return below > outside - below

/// Returns whether a pixel beside `at` (the eight around it) is the skirt's cloth at or below its top row.
/datum/bulge_hem_side/proc/near_cloth(at)
	var/column = BULGE_HEM_COLUMN(at)
	var/row = BULGE_HEM_ROW(at)
	for(var/near_column in column - 1 to column + 1)
		for(var/near_row in row - 1 to row + 1)
			if((near_column == column && near_row == row) || near_column < 0 || near_column > 31 || near_row < 0 || near_row > 31 || near_row < top)
				continue
			var/colour = kept[near_row * 32 + near_column + 1]
			if(colour && palette[colour])
				return TRUE
	return FALSE

/**
 * Returns the strip the lifted hem rests on, one pixel above the shaft in each column. It runs from the flap's back
 * forward, as long as today's print is wide. It's a list of two or more indices, else empty. With `capped`, it stops
 * once it climbs BULGE_HEM_SLOPE_CAP rows more than the reference print does.
 */
/datum/bulge_hem_side/proc/strip_path(capped)
	var/list/found = list()
	var/wanted = length(print_path)
	var/previous_top
	var/column = strip_start
	while(length(found) < wanted && column < 32)
		var/shaft_top = shaft_tops[column + 1]
		if(isnull(shaft_top))
			if(!length(found) && column < strip_start + 2)
				column++
				continue
			// Past the tip, one more pixel level with the last if that makes today's print
			if(!capped && length(found) && length(found) + 1 == length(print_path))
				var/onward = BULGE_HEM_ROW(found[length(found)]) * 32 + column + 1
				if(onward == print_path[length(print_path)] && (found ~= print_path.Copy(1, length(print_path))))
					found += onward
			break
		var/at = (shaft_top - 1) * 32 + column + 1
		if(!length(found))
			if(shaft_top - 1 < top - BULGE_HEM_MAX_LIFT)
				break
			// The print can lift off the kept cover, so its pixels are available to the strip.
			if((!kept[at] || print[at]) && !penis[at] && near_cloth(at))
				found += at
				previous_top = shaft_top
			column++
			continue
		var/rise = previous_top - shaft_top
		if(rise >= 2)
			break
		if(rise < 0)
			at = BULGE_HEM_ROW(found[length(found)]) * 32 + column + 1
			shaft_top = previous_top
		if(capped && length(reference_path))
			var/step = min(length(found), length(reference_path) - 1)
			if((BULGE_HEM_ROW(found[1]) - BULGE_HEM_ROW(at)) - (BULGE_HEM_ROW(reference_path[1]) - BULGE_HEM_ROW(reference_path[step + 1])) >= BULGE_HEM_SLOPE_CAP)
				break
		if((kept[at] && !print[at]) || penis[at])
			break
		found += at
		previous_top = shaft_top
		column++
	return length(found) >= 2 ? found : list()

/// Returns whether today's print rests on the shaft. Each pixel sits one above the shaft's top in its column (the last
/// may run on past the tip, level). It never climbs two rows at once, and starts no higher than a strip may.
/datum/bulge_hem_side/proc/rests_on_shaft()
	if(length(print_path) < 2)
		return FALSE
	for(var/index in 1 to length(print_path))
		var/at = print_path[index]
		var/row = BULGE_HEM_ROW(at)
		var/shaft_top = shaft_tops[BULGE_HEM_COLUMN(at) + 1]
		if(!isnull(shaft_top))
			if(row != shaft_top - 1)
				return FALSE
		else if(index != length(print_path) || row != BULGE_HEM_ROW(print_path[index - 1]))
			return FALSE
		if(index > 1 && BULGE_HEM_ROW(print_path[index - 1]) - row >= 2)
			return FALSE
	return BULGE_HEM_ROW(print_path[1]) >= top - BULGE_HEM_MAX_LIFT

/**
 * Works one side as if facing east. A hanging shaft leaves the cover whole. A loincloth keeps its original print
 * wherever it rests on the shaft, and lifts to its belt when no strip fits. An upright shaft always raises the hem.
 */
/datum/bulge_hem_side/proc/side_rule(loincloth)
	var/decision = loincloth ? penis_decision() : null
	if(loincloth ? decision == "hanging" : hanging())
		for(var/at in 1 to 1024)
			if(flap[at] && uncut[at])
				drape[at] = BULGE_HEM_SOURCE(BULGE_HEM_COVER, at)
		mode = "hanging"
		return
	var/today = FALSE
	if(decision != "upright")
		var/print_climbed = length(print_path) && BULGE_HEM_ROW(print_path[1]) < flap_top - 1
		if(loincloth || !print_climbed)
			today = (strip_path(FALSE) ~= print_path) || (loincloth && rests_on_shaft())
		path = today ? print_path : strip_path(TRUE)
	if(!loincloth || decision == "upright")
		var/list/strip_rows = new /list(32)
		for(var/at in path)
			strip_rows[BULGE_HEM_COLUMN(at) + 1] = BULGE_HEM_ROW(at)
		for(var/at in 1 to 1024)
			if(!flap[at] || !uncut[at] || penis[at])
				continue
			var/row = strip_rows[BULGE_HEM_COLUMN(at) + 1]
			if(isnull(row) || BULGE_HEM_ROW(at) > row)
				drape[at] = BULGE_HEM_SOURCE(BULGE_HEM_COVER, at)
	if(length(path))
		if(today)
			for(var/at in path)
				drape[at] = BULGE_HEM_SOURCE(BULGE_HEM_PRINT, at)
			// Today's tail, below its last pixel
			var/last = print_path[length(print_path)]
			for(var/row in BULGE_HEM_ROW(last) + 1 to 31)
				var/at = row * 32 + BULGE_HEM_COLUMN(last) + 1
				if(print[at] && (!penis[at] || loincloth))
					drape[at] = BULGE_HEM_SOURCE(BULGE_HEM_PRINT, at)
		else
			// The reference print's tones, its first ones then its last two
			var/list/tones = list()
			var/count = length(reference_path)
			for(var/index = 1; index <= min(length(path) - 2, count); index++)
				tones += reference_path[index]
			for(var/index = max(1, count - 1); index <= count; index++)
				tones += reference_path[index]
			for(var/index = 1; index <= min(length(path), length(tones)); index++)
				drape[path[index]] = BULGE_HEM_SOURCE(BULGE_HEM_REFERENCE, tones[index])
		for(var/at in liftable)
			if(at in path)
				continue
			if(penis[at])
				front[at] = TRUE
			else
				erase[at] = TRUE // The body shows here, so the cut takes the cloth away
		mode = "[today ? "today" : "strip"] [length(path)]"
	else if(loincloth && decision != "upright")
		mode = "lifted, no strip"
		for(var/at in liftable)
			if(penis[at])
				front[at] = TRUE
		belt_stub()
	else
		mode = "cue-hemline"
		raise_hem()

/// Draws the raised hem. A shaft standing high stands in front. The cloth gives way where the shaft shows above and
/// below it, and the hem's front columns rise one row.
/datum/bulge_hem_side/proc/raise_hem()
	var/shaft_top = 32
	for(var/row in shaft_tops)
		if(!isnull(row))
			shaft_top = min(shaft_top, row)
	if(top - shaft_top >= BULGE_HEM_UPRIGHT_RISE)
		for(var/column in strip_start to 31)
			for(var/row in 0 to top - 1)
				var/at = row * 32 + column + 1
				if(penis[at] && kept[at])
					front[at] = TRUE
	// At this point the drape only refills pixels off the shaft, so only kept cover can cross it.
	for(var/column in strip_start to 31)
		for(var/row in 0 to 31)
			var/at = row * 32 + column + 1
			if(kept[at] && penis[at] && cue_shown(at - 32) && cue_shown(at + 32))
				front[at] = TRUE
	var/raised = 0
	for(var/column = 31; column >= 0 && raised < BULGE_HEM_CUE_COLUMNS; column--)
		var/at = bottom * 32 + column + 1
		if(!cue_cloth(at) || penis[at])
			continue
		raised++
		var/edge = drape[at] || BULGE_HEM_SOURCE(BULGE_HEM_COVER, at)
		drape[at] = null
		if(kept[at])
			erase[at] = TRUE
		if(cue_cloth(at - 32) && !penis[at - 32])
			drape[at - 32] = edge

/// Returns whether the penis shows at `at`, for the raised hem.
/datum/bulge_hem_side/proc/cue_shown(at)
	if(at < 1 || at > 1024)
		return FALSE
	return front[at] || (penis[at] && !kept[at] && !drape[at])

/// Returns whether `at` is cloth, for the raised hem.
/datum/bulge_hem_side/proc/cue_cloth(at)
	if(at < 1 || at > 1024)
		return FALSE
	return drape[at] || (kept[at] && palette[kept[at]])

/// Draws a loincloth's belt stub when it's lifted with no strip. The top two rows of its flap off the penis stay.
/datum/bulge_hem_side/proc/belt_stub()
	var/rows = 0
	for(var/row in 0 to 31)
		var/drawn = FALSE
		for(var/column in 0 to 31)
			var/at = row * 32 + column + 1
			if(flap[at] && uncut[at] && !penis[at])
				drape[at] = BULGE_HEM_SOURCE(BULGE_HEM_COVER, at)
				drawn = TRUE
		if(drawn)
			rows++
			if(rows == BULGE_HEM_STUB_ROWS)
				break

/// Returns a loincloth's decision, made on the sprite under it alone, as if facing east: "hanging", "upright" or "own".
/datum/bulge_hem_side/proc/penis_decision()
	var/outside = 0
	var/below = 0
	var/root_top
	for(var/at in 1 to 1024)
		if(!penis[at])
			continue
		var/column = BULGE_HEM_COLUMN(at)
		var/row = BULGE_HEM_ROW(at)
		if(column > BULGE_HEM_HIP_FRONT || row > BULGE_HEM_HIP_ROW)
			outside++
			if(row > BULGE_HEM_HIP_ROW)
				below++
		if(column >= BULGE_HEM_ROOT_FIRST && column <= BULGE_HEM_ROOT_LAST && (isnull(root_top) || row < root_top))
			root_top = row
	if(below > outside - below)
		return "hanging"
	if(!isnull(root_top) && root_top <= BULGE_HEM_WAIST_ROW - BULGE_HEM_UPRIGHT_RISE)
		return "upright"
	return "own"

/**
 * South takes the east side's mode. A raised skirt shifts the print down one row. A raised loincloth uses the
 * reference drape instead. All other lifted hems keep the original print.
 */
/datum/bulge_hem_side/proc/south_band(side_mode, loincloth = FALSE)
	if(side_mode == "no penis")
		clear = null
		mode = "south no penis"
		return
	if(side_mode == "hanging")
		for(var/at in 1 to 1024)
			if(uncut[at] && (!kept[at] || print[at]))
				drape[at] = BULGE_HEM_SOURCE(BULGE_HEM_COVER, at)
		mode = "south hanging"
		return

	var/raised = side_mode == "cue-hemline"
	mode = raised ? "south raised hem" : "south lifted"
	band = new /list(1024)
	if(raised && loincloth)
		raise_loin_band()
		close_bands()
		return

	// Keep the bottom even when the last row shifts off the tile.
	var/band_top = 32
	var/band_bottom = -1
	for(var/at in 1 to 1024)
		if(!print[at])
			continue
		var/row = BULGE_HEM_ROW(at) + raised
		band_top = min(band_top, row)
		band_bottom = max(band_bottom, row)
		if(row <= 31)
			band[at + raised * 32] = BULGE_HEM_SOURCE(BULGE_HEM_PRINT, at)
	if(!loincloth)
		for(var/at in 1 to 1024)
			if(raised && band[at] && penis[at])
				front[at] = TRUE
			if(!uncut[at] || penis[at] || (raised && band[at]))
				continue
			if((raised && print[at]) || (!kept[at] && BULGE_HEM_ROW(at) < band_top))
				drape[at] = BULGE_HEM_SOURCE(BULGE_HEM_COVER, at)
	if(findtext(side_mode, "today") != 1)
		close_bands()
	if(loincloth)
		return

	// A shaft above the skirt's band stands in front through its bottom row.
	var/standing = FALSE
	for(var/at in 1 to 1024)
		if(!penis[at])
			continue
		var/row = BULGE_HEM_ROW(at)
		if(row < band_top)
			standing = TRUE
		if(!standing || row > band_bottom)
			break
		front[at] = TRUE
	if(standing)
		mode += " +front"
		close_bands(TRUE)

/// Reveal a run of one hidden pixel on the cover, or up to two anywhere below a standing shaft.
/// Both ends have to be visible already, so filling a run cannot change which other runs qualify.
/datum/bulge_hem_side/proc/close_bands(wide = FALSE)
	for(var/at in 33 to 992)
		if(!penis[at] || (!wide && !uncut[at]) || south_shown(at) || !south_shown(at - 32))
			continue
		if(!south_shown(at + 32))
			if(!wide || at > 960 || !penis[at + 32] || !south_shown(at + 64))
				continue
			front[at + 32] = TRUE
		front[at] = TRUE

/// The south drape only restores cover pixels off the shaft. On it, only the band and kept cover can hide it.
/datum/bulge_hem_side/proc/south_shown(at)
	return penis[at] && (front[at] || clear?[at] || !(band[at] || kept[at]))

/// A raised loincloth takes its reference drape's top row, with a shade at the bottom of each cut column.
/datum/bulge_hem_side/proc/raise_loin_band()
	// The cut's columns, and the cover's bottom row in each
	var/list/bottoms = new /list(32)
	for(var/at in 1 to 1024)
		if(uncut[at] && !kept[at])
			bottoms[BULGE_HEM_COLUMN(at) + 1] = -1
	for(var/at in 1 to 1024)
		var/column = BULGE_HEM_COLUMN(at) + 1
		if(uncut[at] && !isnull(bottoms[column]))
			bottoms[column] = max(bottoms[column], BULGE_HEM_ROW(at))
	var/top_row = 32
	for(var/at in 1 to 1024)
		if(reference[at])
			top_row = min(top_row, BULGE_HEM_ROW(at))
	var/shade
	for(var/at in 1 to 1024)
		if(!reference[at])
			continue
		if(BULGE_HEM_ROW(at) == top_row)
			band[at] = BULGE_HEM_SOURCE(BULGE_HEM_REFERENCE, at)
		else if(!shade)
			shade = BULGE_HEM_SOURCE(BULGE_HEM_REFERENCE, at)
	if(!shade)
		// No shade in the reference, so take the cover's darkest pixel, the first found columns then rows
		var/darkest
		for(var/column in 0 to 31)
			for(var/row in 0 to 31)
				var/at = row * 32 + column + 1
				if(!uncut[at])
					continue
				var/list/channels = rgb2num(uncut[at])
				var/sum = channels[1] + channels[2] + channels[3]
				if(isnull(darkest) || sum < darkest)
					darkest = sum
					shade = BULGE_HEM_SOURCE(BULGE_HEM_COVER, at)
	for(var/column in 0 to 31)
		if(isnull(bottoms[column + 1]))
			continue
		var/at = (bottoms[column + 1] - 1) * 32 + column + 1
		if(at >= 1 && uncut[at])
			band[at] = shade
	for(var/at in 1 to 1024)
		if(band[at] && penis[at])
			front[at] = TRUE
		if(!uncut[at] || penis[at] || band[at])
			continue
		var/bottom_row = bottoms[BULGE_HEM_COLUMN(at) + 1]
		if(print[at] || (!kept[at] && (isnull(bottom_row) || BULGE_HEM_ROW(at) < bottom_row)))
			drape[at] = BULGE_HEM_SOURCE(BULGE_HEM_COVER, at)

/**
 * Returns the result in the renderer's terms, in the tile's frame, as list(cut, cloth, mask). Each is by index: the
 * indices of the uncut cover the cut takes, the cloth as flat (index, kind, source) triples, and the penis drawn over
 * the cloth. `mirrored` means the side was worked facing west. `lift`, if any, lifts the result.
 */
/datum/bulge_hem_side/proc/terms(mirrored, datum/bulge_hem_lift/lift)
	// Hanging, or nothing to lift, leaves the cover whole
	var/static/list/whole_modes = list("hanging", "south hanging", "no penis", "south no penis")
	var/whole = (mode in whole_modes)
	// Every pixel reads these, and a local is quicker to read
	var/list/uncut = src.uncut
	var/list/penis = src.penis
	var/list/drape = src.drape
	var/list/band = src.band
	var/list/cut_tile = new /list(1024)
	var/list/mask_tile = new /list(1024)
	var/list/cloth_tile = new /list(1024)
	var/list/kind_tile = new /list(1024)
	for(var/at in 1 to 1024)
		var/draped = drape[at]
		var/source = draped || band?[at]
		if(!source && !uncut[at] && !penis[at])
			continue
		// A cover pixel put back in its own place outside the band needs neither a cut nor a copy.
		if(uncut[at] && draped == BULGE_HEM_SOURCE(BULGE_HEM_COVER, at) && !band?[at])
			continue
		var/tile_at = mirrored ? BULGE_HEM_MIRROR(at) : at
		if(!whole && uncut[at] && (!kept[at] || erase[at]))
			cut_tile[tile_at] = TRUE
		if(penis[at] && !draped && (front[at] || clear?[at]))
			mask_tile[tile_at] = TRUE
		if(!source)
			continue
		var/source_at = BULGE_HEM_FROM_AT(source)
		switch(BULGE_HEM_FROM(source))
			if(BULGE_HEM_PRINT)
				kind_tile[tile_at] = print[source_at]
			if(BULGE_HEM_REFERENCE)
				kind_tile[tile_at] = reference[source_at]
			else
				kind_tile[tile_at] = BULGE_KIND_CLOTH
		cloth_tile[tile_at] = mirrored ? BULGE_HEM_SOURCE(BULGE_HEM_FROM(source), BULGE_HEM_MIRROR(source_at)) : source
	lift?.apply(cut_tile, cloth_tile, kind_tile, mask_tile)
	var/list/cuts = list()
	var/list/cloths = list()
	var/list/masks = list()
	for(var/at in 1 to 1024)
		if(cut_tile[at])
			cuts += at
		if(cloth_tile[at])
			cloths += list(at, kind_tile[at], cloth_tile[at])
		if(mask_tile[at])
			masks += at
	return list(cuts, cloths, masks)

/**
 * Makes a raised hem's lift for one facing of `spec`'s fit. It takes `cover` and `penis` by index in the tile's frame,
 * the skirt's `palette`, and its `top` row. `top` is null facing south, where the lift finds it.
 */
/proc/bulge_hem_lift(datum/bulge_hem/spec, facing, list/cover, list/penis, alist/palette, top)
	var/static/list/rises = list(1, 1, 2, 2, 3, 4, 4, 4)
	// Shapes whose side swoops. The others climb high and long
	var/static/list/swoops = list(
		/datum/sprite_accessory/genital/penis/hemi = TRUE,
		/datum/sprite_accessory/genital/penis/hemi/alt = TRUE,
		/datum/sprite_accessory/genital/penis/hemiknot = TRUE,
		/datum/sprite_accessory/genital/penis/hemiknot/alt = TRUE,
		/datum/sprite_accessory/genital/penis/tapered/alt = TRUE,
		/datum/sprite_accessory/genital/penis/barbknot = TRUE,
		/datum/sprite_accessory/genital/penis/flared = TRUE,
	)
	var/datum/bulge_hem_lift/lift = new
	lift.facing = facing
	lift.size = spec.size
	lift.rise = rises[spec.size]
	lift.swoop = !!swoops[spec.shape]
	lift.top = top
	lift.palette = palette
	lift.shades = bulge_hem_shades(cover, palette)
	lift.cover = cover
	lift.penis = penis
	lift.body = bulge_hem_body(spec.digi, facing)
	lift.floor = facing == EAST ? spec.floor : null
	return lift

/**
 * Returns what the lift counts as skirt on `cover`: the skirt's `palette`, and the cover's colours within
 * BULGE_HEM_SHADE_NEAR of one of them. Colour -> TRUE. It's worked out once per cover and palette, and every
 * identity on that garment shares it, so never change what it returns.
 */
/proc/bulge_hem_shades(list/cover, alist/palette)
	var/static/alist/known
	var/list/skirt_colours = list()
	for(var/skirt_colour in palette)
		skirt_colours += skirt_colour
	var/key = "[ref(cover)]|[skirt_colours.Join()]"
	// Each entry holds its cover too, so the list stays alive and its ref is never another list's
	var/list/entry = known?[key]
	if(entry)
		return entry[2]
	var/alist/shades = palette.Copy()
	var/list/skirt_channels = list()
	for(var/skirt_colour in skirt_colours)
		skirt_channels += list(rgb2num(skirt_colour))
	var/alist/tried = alist()
	for(var/at in 1 to 1024)
		var/colour = cover[at]
		if(!colour || tried[colour])
			continue
		tried[colour] = TRUE
		var/list/channels = rgb2num(colour)
		for(var/list/near as anything in skirt_channels)
			if(abs(channels[1] - near[1]) <= BULGE_HEM_SHADE_NEAR && abs(channels[2] - near[2]) <= BULGE_HEM_SHADE_NEAR && abs(channels[3] - near[3]) <= BULGE_HEM_SHADE_NEAR)
				shades[colour] = TRUE
				break
	known ||= alist()
	known[key] = list(cover, shades)
	return shades

/**
 * Returns the reference wearer's bare body facing one way, TRUE by index on its limbs' pixels. The body is a Human of
 * male physique, on digitigrade legs or not. The lift reads its gaps. It's read once per legs and facing.
 */
/proc/bulge_hem_body(digi, facing)
	var/static/alist/bodies
	var/key = "[digi]|[facing]"
	. = bodies?[key]
	if(.)
		return
	var/human = 'modular_nova/modules/bodyparts/icons/human_parts_greyscale.dmi'
	var/list/limbs = list("human_chest_m" = human, "human_head_m" = human, "human_l_arm" = human, "human_r_arm" = human, "human_l_hand" = human, "human_r_hand" = human)
	if(digi)
		limbs["mammal_l_leg_digi"] = 'modular_nova/modules/bodyparts/icons/mammal_parts_greyscale.dmi'
		limbs["mammal_r_leg_digi"] = 'modular_nova/modules/bodyparts/icons/mammal_parts_greyscale.dmi'
	else
		limbs["human_l_leg"] = human
		limbs["human_r_leg"] = human
	. = new /list(1024)
	for(var/state, sprite in limbs)
		var/list/found = bulge_sprite_pixels(sprite, state, facing, TRUE)
		for(var/index = 1; index <= length(found); index += 2)
			.[found[index]] = TRUE
	bodies ||= alist()
	bodies[key] = .

#define BULGE_HEM_FLOOD_TO(near) if(open[near]) { open[near] = null; stack += (near) }
/**
 * Fills `open` (TRUE by index) from `seeds` through pixels sharing a side, taking what it reaches out of `open`.
 * Returns the indices reached, or null.
 */
/proc/bulge_hem_flood(list/open, list/seeds)
	var/list/stack = list()
	for(var/at in seeds)
		if(open[at])
			open[at] = null
			stack += at
	for(var/count in 1 to 1024)
		if(!length(stack))
			break
		var/at = stack[length(stack)]
		stack.len--
		LAZYADD(., at)
		var/column = BULGE_HEM_COLUMN(at)
		if(column > 0)
			BULGE_HEM_FLOOD_TO(at - 1)
		if(column < 31)
			BULGE_HEM_FLOOD_TO(at + 1)
		if(at > 32)
			BULGE_HEM_FLOOD_TO(at - 32)
		if(at <= 992)
			BULGE_HEM_FLOOD_TO(at + 32)
#undef BULGE_HEM_FLOOD_TO

/// Orders colours for sortTim(), darkest first: by luminance, then by red, green and blue.
/proc/cmp_bulge_hem_darker(colour_a, colour_b)
	var/list/first = rgb2num(colour_a)
	var/list/second = rgb2num(colour_b)
	return ((299 * first[1] + 587 * first[2] + 114 * first[3]) - (299 * second[1] + 587 * second[2] + 114 * second[3])) || (first[1] - second[1]) || (first[2] - second[2]) || (first[3] - second[3])

/// Lifts the lists terms() made, in place: the cut, the cloth's sources and kinds, and the mask, by index.
/datum/bulge_hem_lift/proc/apply(list/cut_tile, list/cloth_tile, list/kind_tile, list/mask_tile)
	cut = cut_tile
	cloth = cloth_tile
	kinds = kind_tile
	mask = mask_tile
	added = new /list(1024)
	if(facing == SOUTH)
		top = south_top()
	// The shown shaft's first and last columns in the skirt's rows
	var/first
	var/last
	for(var/column in 0 to 31)
		for(var/row in top to 31)
			if(BULGE_HEM_LIFT_SHAFT(row * 32 + column + 1))
				first = isnull(first) ? column : first
				last = column
				break
	if(isnull(first))
		return
	// This facing's own skirt colours, as facing south a side's shade can be missing
	// Darkest first, each mapped to its last pixel, the lowest then the rightmost
	var/list/ranked
	for(var/at in 1 to 1024)
		if(cover[at] && palette[cover[at]])
			LAZYSET(ranked, cover[at], at)
	if(!length(ranked))
		return
	sortTim(ranked, GLOBAL_PROC_REF(cmp_bulge_hem_darker))
	outline = BULGE_HEM_SOURCE(BULGE_HEM_COVER, ranked[ranked[1]])
	shade = BULGE_HEM_SOURCE(BULGE_HEM_COVER, ranked[ranked[min(2, length(ranked))]])
	mid = BULGE_HEM_SOURCE(BULGE_HEM_COVER, ranked[ranked[(length(ranked) >> 1) + 1]])
	if(facing == SOUTH)
		south(first, last)
	else
		side(first, last)
	close_holes()
	if(floor)
		lower_to_floor()

/**
 * Cuts the skirt to the family's floor in each column behind the shaft: below the floor the cover is cut and any cloth
 * goes, at or above it a cut cover shows again unless the penis is there or cloth covers it.
 */
/datum/bulge_hem_lift/proc/lower_to_floor()
	var/front = 32
	for(var/column in 0 to 31)
		for(var/row in top to 31)
			if(BULGE_HEM_LIFT_SHAFT(row * 32 + column + 1))
				front = column
				break
		if(front < 32)
			break
	for(var/column in 0 to front - 1)
		var/lowest = floor[column + 1]
		if(!lowest)
			continue
		for(var/row in top to 31)
			var/at = row * 32 + column + 1
			if(!cover[at] || penis[at])
				continue
			if(row > lowest - 1)
				cloth[at] = null
				cut[at] = TRUE
			else if(cut[at] && !cloth[at])
				cut[at] = null

/**
 * Gives each hole its cover back. A hole is a cut where no penis is and the skirt carries on past it: the kept cover
 * right under it, a notch one or two pixels wide with the kept cover on both sides and above, or skirt on all four
 * sides. A raised hem's cut reaches the skirt's bottom, so it's never a hole. It repeats until nothing changes.
 */
/datum/bulge_hem_lift/proc/close_holes()
	for(var/pass in 1 to 32)
		var/list/holes
		for(var/at in 1 to 1024)
			if(!cut[at] || penis[at] || cloth[at])
				continue
			var/row = BULGE_HEM_ROW(at)
			if(row < top)
				continue
			var/column = BULGE_HEM_COLUMN(at)
			if(kept(column, row + 1) || (kept(column, row - 1) && notch(column, row)) || boxed(column, row))
				LAZYADD(holes, at)
		if(!holes)
			return
		for(var/at in holes)
			cut[at] = null

/// Returns whether the skirt's own cover is kept at `column`, `row`: not cut, no cloth over it, no shaft showing.
/datum/bulge_hem_lift/proc/kept(column, row)
	if(column < 0 || column > 31 || row < 0 || row > 31)
		return FALSE
	var/at = row * 32 + column + 1
	return cover[at] && !cut[at] && !cloth[at] && !BULGE_HEM_LIFT_SHAFT(at)

/// Returns whether the skirt shows at `column`, `row` as kept cover, or as cloth off the shaft.
/datum/bulge_hem_lift/proc/kept_or_cloth(column, row)
	if(kept(column, row))
		return TRUE
	if(column < 0 || column > 31 || row < 0 || row > 31)
		return FALSE
	var/at = row * 32 + column + 1
	return cloth[at] && !BULGE_HEM_LIFT_SHAFT(at)

/// Returns whether the skirt, kept cover or cloth, shows on all four sides of `column`, `row`.
/datum/bulge_hem_lift/proc/boxed(column, row)
	return kept_or_cloth(column, row - 1) && kept_or_cloth(column, row + 1) && kept_or_cloth(column - 1, row) && kept_or_cloth(column + 1, row)

/// Returns whether the cut at `column`, `row` is in a run of cuts one or two pixels wide, with no penis in it, between
/// two kept cover pixels.
/datum/bulge_hem_lift/proc/notch(column, row)
	for(var/left in 1 to 2)
		for(var/right in 1 to 3 - left)
			if(!kept(column - left, row) || !kept(column + right, row))
				continue
			var/gap = TRUE
			for(var/step in 1 to left + right - 1)
				var/at = row * 32 + column - left + step + 1
				if(!cut[at] || penis[at])
					gap = FALSE
					break
			if(gap)
				return TRUE
	return FALSE

/// Returns whether the shaft shows at `column`, `row`.
/datum/bulge_hem_lift/proc/shaft(column, row)
	if(column < 0 || column > 31 || row < 0 || row > 31)
		return FALSE
	var/at = row * 32 + column + 1
	return BULGE_HEM_LIFT_SHAFT(at)

/// Returns whether the skirt shows at `column`, `row`, from its top row down. It shows as the cloth, or the kept cover
/// in the skirt's colours, where the shaft doesn't show.
/datum/bulge_hem_lift/proc/skirt(column, row)
	if(column < 0 || column > 31 || row < top || row > 31)
		return FALSE
	var/at = row * 32 + column + 1
	return BULGE_HEM_LIFT_SKIRT(at)

/// Returns the rows the skirt shows in at `column`, or null for none.
/datum/bulge_hem_lift/proc/skirt_rows(column)
	if(column < 0 || column > 31)
		return null
	for(var/at = top * 32 + column + 1; at <= 1024; at += 32)
		if(BULGE_HEM_LIFT_SKIRT(at))
			LAZYADD(., BULGE_HEM_ROW(at))

/// Returns the skirt's top row facing south: the highest top of its pieces that reach within 3 rows of its bottom. A
/// shaft can split the skirt into pieces. 32 where no skirt shows.
/datum/bulge_hem_lift/proc/south_top()
	top = 0
	var/list/left = new /list(1024)
	var/bottom = 0
	for(var/at in 1 to 1024)
		if(BULGE_HEM_LIFT_SKIRT(at))
			left[at] = TRUE
			bottom = BULGE_HEM_ROW(at)
	. = 32
	for(var/start in 1 to 1024)
		if(!left[start])
			continue
		var/piece_top = 31
		var/piece_bottom = 0
		for(var/at in bulge_hem_flood(left, list(start)))
			piece_top = min(piece_top, BULGE_HEM_ROW(at))
			piece_bottom = max(piece_bottom, BULGE_HEM_ROW(at))
		if(piece_bottom >= bottom - 3)
			. = min(., piece_top)

/// Draws a cover `source` at `at`, over the penis there.
/datum/bulge_hem_lift/proc/set_cloth(at, source, what)
	cloth[at] = source
	kinds[at] = BULGE_KIND_CLOTH
	mask[at] = null
	added[at] = what

/// Takes the cloth and the cover away at `at`, so the body or the penis behind shows.
/datum/bulge_hem_lift/proc/remove(at, what)
	cloth[at] = null
	if(cover[at])
		cut[at] = TRUE
	added[at] = what

/**
 * Raises `column`'s hem `climb` rows, but never above its first skirt row or above `floor`. The skirt under the new
 * bottom is cut. If the shaft shows at the new bottom, the hem rises behind it. Facing south, if the shaft would show
 * right above and below it, the shaft is in front. Otherwise the new bottom takes `edge` (the outline by default), which
 * on a side can cross the shaft. Returns the new bottom row, or null for a column with no skirt.
 */
/datum/bulge_hem_lift/proc/raise_column(column, climb, edge, floor)
	var/list/rows = skirt_rows(column)
	if(!rows)
		return null
	var/bottom = rows[length(rows)]
	var/raised = max(bottom - climb, rows[1], floor)
	if(raised >= bottom)
		return bottom
	for(var/row in rows)
		if(row > raised)
			remove(row * 32 + column + 1, BULGE_HEM_LIFT_CUT)
	if(shaft(column, raised))
		return raised
	if(facing == SOUTH && shaft(column, raised - 1) && shaft(column, raised + 1))
		remove(raised * 32 + column + 1, BULGE_HEM_LIFT_CUT)
	else
		set_cloth(raised * 32 + column + 1, edge || outline, BULGE_HEM_LIFT_EDGE)
	return raised

/**
 * Climbs the hem toward the root. The anchor column rises by `profile`'s first entry in rows, and each column further
 * back (a step of `back`) by the next. With `monotone`, no column ends higher than the one nearer the root. With
 * `shade_hem`, all but the outermost raised column take the shade. The skirt under the anchor's new bottom is cut in
 * the `ahead` columns forward of it. Returns the new bottoms by place in `profile` (null where a column doesn't rise
 * or has no skirt), or null for an empty `profile`.
 */
/datum/bulge_hem_lift/proc/lift_flank(anchor, back, list/profile, ahead, shade_hem, monotone)
	if(!length(profile))
		return null
	var/list/bottoms = new /list(length(profile))
	var/outermost = 1
	for(var/place in 1 to length(profile))
		if(profile[place])
			outermost = place
	var/nearer = -1
	for(var/place in 1 to length(profile))
		if(!profile[place])
			continue
		var/raised = raise_column(anchor + (place - 1) * back, profile[place], (shade_hem && place < outermost) ? shade : null, monotone ? nearer : -1)
		bottoms[place] = raised
		if(!isnull(raised))
			nearer = raised
	if(!isnull(bottoms[1]))
		for(var/step in 1 to ahead)
			var/column = anchor - step * back
			if(column < 0 || column > 31)
				break
			for(var/row in skirt_rows(column))
				if(row > bottoms[1])
					remove(row * 32 + column + 1, BULGE_HEM_LIFT_CUT)
	return bottoms

/// Shows the skirt's dark inside under the raised hem nearest the root, `columns` by `rows` from the hem down. It fills
/// only pixels the lift cut, off the penis. The hem over it takes the mid tone.
/datum/bulge_hem_lift/proc/pocket(anchor, back, columns, rows, list/bottoms)
	for(var/place in 1 to min(columns, length(bottoms)))
		var/bottom = bottoms[place]
		if(isnull(bottom))
			continue
		var/column = anchor + (place - 1) * back
		var/done = FALSE
		for(var/row in bottom + 1 to min(bottom + rows, 31))
			var/at = row * 32 + column + 1
			if(added[at] != BULGE_HEM_LIFT_CUT || penis[at])
				break
			set_cloth(at, outline, BULGE_HEM_LIFT_POCKET)
			done = TRUE
		if(done && added[bottom * 32 + column + 1] == BULGE_HEM_LIFT_EDGE)
			set_cloth(bottom * 32 + column + 1, mid, BULGE_HEM_LIFT_EDGE)

/// Cuts the skirt pixels the lift left with no skirt beside them.
/datum/bulge_hem_lift/proc/strays()
	for(var/column in 0 to 31)
		for(var/row in skirt_rows(column))
			var/near_lift = FALSE
			for(var/near_row in max(row - 1, 0) to min(row + 1, 31))
				for(var/near_column in max(column - 1, 0) to min(column + 1, 31))
					if(added[near_row * 32 + near_column + 1])
						near_lift = TRUE
			if(near_lift && !skirt(column + 1, row) && !skirt(column - 1, row) && !skirt(column, row + 1) && !skirt(column, row - 1))
				remove(row * 32 + column + 1, BULGE_HEM_LIFT_CUT)

/**
 * Shows the skirt's dark inside on each pixel the lift emptied that the picture closes in. The picture is the
 * reference body, the penis, the cover and the cloth. With `under_shaft` (facing south), a 1-px notch emptied right
 * under the shown shaft shows it too. A wider leg gap stays open.
 */
/datum/bulge_hem_lift/proc/inside(under_shaft)
	var/static/list/border
	if(!border)
		border = list()
		for(var/at in 1 to 1024)
			if(BULGE_HEM_ROW(at) == 0 || BULGE_HEM_ROW(at) == 31 || BULGE_HEM_COLUMN(at) == 0 || BULGE_HEM_COLUMN(at) == 31)
				border += at
	var/emptied = FALSE
	for(var/at in 1 to 1024)
		if(added[at] == BULGE_HEM_LIFT_CUT && !BULGE_HEM_LIFT_DRAWN(at))
			emptied = TRUE
			break
	if(!emptied)
		return // Nothing it cut is left empty
	var/list/drawn = new /list(1024)
	var/list/closed_in = new /list(1024)
	for(var/at in 1 to 1024)
		drawn[at] = BULGE_HEM_LIFT_DRAWN(at)
		if(!drawn[at])
			closed_in[at] = TRUE
	bulge_hem_flood(closed_in, border)
	for(var/at in 1 to 1024)
		if(closed_in[at] && added[at] == BULGE_HEM_LIFT_CUT)
			set_cloth(at, outline, BULGE_HEM_LIFT_INSIDE)
	if(!under_shaft)
		return
	for(var/at in 1 to 1024)
		var/column = BULGE_HEM_COLUMN(at)
		if(added[at] == BULGE_HEM_LIFT_CUT && !drawn[at] && column > 0 && column < 31 && drawn[at - 1] && drawn[at + 1] && shaft(column, BULGE_HEM_ROW(at) - 1))
			set_cloth(at, outline, BULGE_HEM_LIFT_INSIDE)

/// Lifts the side view. The hem climbs to the root (the shown shaft's back-most column) from behind it.
/datum/bulge_hem_lift/proc/side(first, last)
	var/static/list/swoop_profiles = list(list(1, 1), list(2, 2, 1), list(3, 2, 1), list(4, 2, 1))
	var/static/list/pockets = list(null, null, list(1, 2), list(1, 2), list(2, 2), list(2, 2), list(1, 2), list(1, 2))
	var/step = facing == EAST ? 1 : -1
	var/anchor = (step == 1 ? first : last) - step
	var/list/profile = swoop ? swoop_profiles[rise] : list(rise, rise, max(rise - 1, 0), max(rise - 2, 0), max(rise - 3, 0))
	var/list/bottoms = lift_flank(anchor, -step, profile, 32, swoop, swoop)
	strays()
	var/list/pocket_size = swoop ? pockets[size] : null
	if(pocket_size)
		pocket(anchor, -step, pocket_size[1], pocket_size[2], bottoms)
	inside(FALSE)

/// Lifts the south view. Both flanks of the shaft arch up to it, and the skirt under the shaft is cut below them.
/datum/bulge_hem_lift/proc/south(first, last)
	var/list/flanks = list()
	for(var/out in list(-1, 1))
		var/anchor = out == -1 ? first - 1 : last + 1
		var/width = 0
		for(var/column = anchor; column >= 0 && column <= 31 && skirt_rows(column); column += out)
			width++
		var/list/profile = list(min(rise, 3), min(rise, 2), 1)
		if(width <= BULGE_HEM_NARROW_FLANK)
			profile = null
			for(var/place in 2 to width)
				// A column already open under it is a band over an opening, which stays whole
				var/column = anchor + (place - 2) * out
				var/list/rows = skirt_rows(column)
				var/under = rows[length(rows)] + 1
				LAZYADD(profile, (under <= 31 && cut[under * 32 + column + 1]) ? 0 : 1)
		flanks += list(list(anchor, out, profile))
	var/edge
	for(var/list/flank as anything in flanks)
		var/list/bottoms = lift_flank(flank[1], flank[2], flank[3], 0, FALSE, TRUE)
		if(!isnull(bottoms?[1]))
			edge = isnull(edge) ? bottoms[1] : min(edge, bottoms[1])
	for(var/column in first to last)
		if(isnull(edge))
			raise_column(column, min(rise, 2), null, -1) // No flank shows, so the band under the shaft arches by itself
			continue
		for(var/row in skirt_rows(column))
			if(row > edge)
				remove(row * 32 + column + 1, BULGE_HEM_LIFT_CUT)
	strays()
	inside(TRUE)

#undef BULGE_HEM_MAX_LIFT
#undef BULGE_HEM_SLOPE_CAP
#undef BULGE_HEM_REFERENCE_SIZE
#undef BULGE_HEM_REFERENCE_SPRITE
#undef BULGE_HEM_UPRIGHT_RISE
#undef BULGE_HEM_CUE_COLUMNS
#undef BULGE_HEM_STUB_ROWS
#undef BULGE_HEM_HIP_ROW
#undef BULGE_HEM_HIP_FRONT
#undef BULGE_HEM_WAIST_ROW
#undef BULGE_HEM_ROOT_FIRST
#undef BULGE_HEM_ROOT_LAST
#undef BULGE_HEM_SLOT
#undef BULGE_HEM_MIRROR
#undef BULGE_HEM_FITTABLE
#undef BULGE_HEM_NARROW_FLANK
#undef BULGE_HEM_SHADE_NEAR
#undef BULGE_HEM_LIFT_EDGE
#undef BULGE_HEM_LIFT_CUT
#undef BULGE_HEM_LIFT_POCKET
#undef BULGE_HEM_LIFT_INSIDE
#undef BULGE_HEM_LIFT_DRAWN
#undef BULGE_HEM_LIFT_SHAFT
#undef BULGE_HEM_LIFT_SKIRT
