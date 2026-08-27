/// Configures one named district (id, display name, which block templates it's built from) - subtyped once per
/// district. A district has no shell/hallway template of its own - just its own dedicated z-level populated with
/// separate block "buildings."
/datum/district_definition
	var/district_id
	var/display_name
	/// Every block design this district can spawn - spawn_block_instance() picks one at random each time a new
	/// block is needed.
	var/list/datum/map_template/district_block/block_templates = list()
	/// SScondos.condo_templates keys for this district's interiors, one per room_type a slot's front door can be
	/// flagged with. Every district must have at least a "normal" entry.
	var/list/interior_template_keys_by_room_type = list("normal" = "Condo - Apartment (District)")
	/// Resolved from interior_template_keys_by_room_type above, one /datum/map_template/condo per room_type key.
	var/list/datum/map_template/condo/interior_templates_by_room_type
	/// SScondos.condo_templates keys for this district's own vacant-unit shells, same shape as
	/// interior_template_keys_by_room_type. A room_type with no entry falls back to the shared generic shell.
	var/list/vacant_template_keys_by_room_type = list()
	/// Resolved from vacant_template_keys_by_room_type above, same shape as interior_templates_by_room_type.
	var/list/datum/map_template/condo/vacant_templates_by_room_type
	/// How many block instances this district builds and pins at round start. Pinned blocks never unload.
	var/preload_block_count = 0
	/// How many storeys tall this district's buildings are - one dedicated z-level per floor, stacked and linked.
	/// 4 is the ceiling: a 5th trips MAX_EXPECTED_Z_DEPTH and outruns the multi-z performance preference's range.
	var/floor_count = 1
	/// Player-facing building label, formatted "[prefix] 01".
	var/building_display_prefix = "Megabuilding"
	/// Per-room_type interior footprint ceiling, as list(width, height). Anything unlisted falls back to
	/// DISTRICT_INTERIOR_MAX_WIDTH/HEIGHT. Penthouses need this - they're far larger than an ordinary unit.
	var/list/interior_max_size_by_room_type = list()
	/// This district's own sky tint - defaults to the plain, untinted abstract base.
	var/turf/open/district_sky/sky_turf_type = /turf/open/district_sky
	/// ZTRAIT_BASETURF for every floor above the ground one - openspace, so an upper floor drops through.
	var/turf/open/openspace/district_sky/open_sky_turf_type = /turf/open/openspace/district_sky
	/// This district's own parallax backdrop.
	var/atom/movable/screen/parallax_layer/district_sky/parallax_layer_type = /atom/movable/screen/parallax_layer/district_sky

/// Resolves interior_template_keys_by_room_type -> interior_templates_by_room_type, shared by every subtype.
/datum/district_definition/New()
	. = ..()
	interior_templates_by_room_type = list()
	for(var/room_type in interior_template_keys_by_room_type)
		interior_templates_by_room_type[room_type] = SScondos.condo_templates[interior_template_keys_by_room_type[room_type]]
	vacant_templates_by_room_type = list()
	for(var/room_type in vacant_template_keys_by_room_type)
		vacant_templates_by_room_type[room_type] = SScondos.condo_templates[vacant_template_keys_by_room_type[room_type]]

/// The vacant-shell template for a given (district, room_type) - this district's own override if it has one,
/// else the shared generic DISTRICT_VACANT_UNIT_TEMPLATE_KEY.
/datum/district_definition/proc/resolve_vacant_template_for_room_type(room_type)
	var/datum/map_template/condo/specific = vacant_templates_by_room_type[room_type]
	return specific || SScondos.condo_templates[DISTRICT_VACANT_UNIT_TEMPLATE_KEY]

/// The footprint ceiling for a room_type, as list(width, height).
/datum/district_definition/proc/resolve_interior_max_size(room_type)
	return interior_max_size_by_room_type[room_type] || list(DISTRICT_INTERIOR_MAX_WIDTH, DISTRICT_INTERIOR_MAX_HEIGHT)

/// This district's label for one of its buildings.
/datum/district_definition/proc/building_display_name(building_number)
	return "[building_display_prefix] [add_leading("[building_number]", 2, "0")]"

/// Reusable single-building module - self-contained (exterior walls, one front door per unit plus any secondary/
/// balcony doors), placed as an independent "island" directly onto its district's own z-level.
/datum/map_template/district_block
	// A block reloads onto the same physical turfs every time its district empties out and gets reloaded.
	should_place_on_top = FALSE
	// register_block_instance() needs every door, mailbox and placement marker the load just created. initTemplateBounds()
	// already walks the whole footprint's contents to build that list, so take its answer instead of walking it again.
	returns_created_atoms = TRUE

/// The shared, system-only interior every district slot shows when nobody's saved content is loaded there - a
/// trivial bare room, never player-purchasable.
/datum/map_template/condo/district_vacant_unit
	name = DISTRICT_VACANT_UNIT_TEMPLATE_KEY
	mappath = "modular_nova/modules/condo_apartments/_maps/district_vacant_unit.dmm"
	district_interior = TRUE
	keep_cached_map = TRUE
	// Its wall-gap entrance is authored on the WEST edge, not south, so the class default of SOUTH is wrong here.
	default_entrance_dir = WEST

// ---------------------------------------------------------------------------------------------------------------
// Placeholder concrete content - proves the whole pipeline end to end. Real district art/layout/interiors are
// mapper work tracked separately; this is scaffolding, meant to be replaced wholesale, not iterated on.
// ---------------------------------------------------------------------------------------------------------------

/datum/map_template/district_block/standard
	name = "Standard District Block"
	mappath = "modular_nova/modules/condo_apartments/_maps/district_block_standard.dmm"
	keep_cached_map = TRUE

/// A real, fully-furnished 1-bedroom interior. 7x7, square - eligible for rotation. Its landing offsets come from
/// its own apartment_entrance marker, resolved at boot, not hand-authored here.
/datum/map_template/condo/district_interior/onebed_lower
	name = "1BR Apartment"
	mappath = "modular_nova/modules/condo_apartments/_maps/1br_lower.dmm"
	district_interior = TRUE
	keep_cached_map = TRUE
	default_entrance_dir = SOUTH

/// The corner-unit counterpart to onebed_lower - 12x7, not square, so never eligible for rotation; corner units
/// use a district_unit_mirror marker for their left/right variance instead.
/datum/map_template/condo/district_interior/twobed_lower
	name = "2BR Apartment"
	mappath = "modular_nova/modules/condo_apartments/_maps/2br_lower.dmm"
	district_interior = TRUE
	keep_cached_map = TRUE
	default_entrance_dir = SOUTH

/// The Lower district's own vacant-unit shells, one per room_type its front doors can be flagged with.
/datum/map_template/condo/district_vacant_unit/lower_normal
	name = "Lower Vacant Unit (Normal)"
	mappath = "modular_nova/modules/condo_apartments/_maps/lower_vacant_normal.dmm"
	default_entrance_dir = SOUTH

/datum/map_template/condo/district_vacant_unit/lower_corner
	name = "Lower Vacant Unit (Corner)"
	mappath = "modular_nova/modules/condo_apartments/_maps/lower_vacant_corner.dmm"
	default_entrance_dir = SOUTH

/datum/district_definition/lower
	// district_id/display_name deliberately don't match this type's own name - swapped per explicit request.
	// Everything else (block/interior/vacant templates, sky tint) stays where it physically is.
	district_id = "middle"
	display_name = "Middle District"
	sky_turf_type = /turf/open/district_sky/lower
	parallax_layer_type = /atom/movable/screen/parallax_layer/district_sky/lower

/datum/district_definition/lower/New()
	. = ..()
	block_templates = list(new /datum/map_template/district_block/standard())

/datum/map_template/district_block/lower
	name = "Lower District Block"
	mappath = "modular_nova/modules/condo_apartments/_maps/lower_district.dmm"
	keep_cached_map = TRUE

/datum/district_definition/middle
	// See /datum/district_definition/lower's own comment - district_id/display_name are swapped the same way.
	district_id = "lower"
	display_name = "Lower District"
	preload_block_count = 4
	sky_turf_type = /turf/open/district_sky/center
	parallax_layer_type = /atom/movable/screen/parallax_layer/district_sky/center
	interior_template_keys_by_room_type = list(
		"normal" = "1BR Apartment",
		"corner" = "2BR Apartment",
	)
	vacant_template_keys_by_room_type = list(
		"normal" = "Lower Vacant Unit (Normal)",
		"corner" = "Lower Vacant Unit (Corner)",
	)

/datum/district_definition/middle/New()
	. = ..()
	block_templates = list(new /datum/map_template/district_block/lower())

// ---------------------------------------------------------------------------------------------------------------
// Multi-storey scaffolding. Same status as the block above: proves the four-floor pipeline end to end, meant to be
// replaced with real mapping rather than iterated on.
// ---------------------------------------------------------------------------------------------------------------

/// 45x15 and four storeys tall. Five 7x7 units per floor on the lower three, two penthouses on the top, one ladder
/// in the hallway linking them all.
/datum/map_template/district_block/megabuilding
	name = "Megabuilding Block"
	mappath = "modular_nova/modules/condo_apartments/_maps/megabuilding_block.dmm"
	keep_cached_map = TRUE

/// WIP - this and its vacant counterpart below are still block-shell placeholders (they hold front_door
/// airlocks, district_hallway_floor and district_sky turfs), not finished unit interiors, and are the same
/// 37x39-ish footprint as a lower-district block. Wider than DISTRICT_INTERIOR_MAX_WIDTH either way, which is
/// what interior_max_size_by_room_type is for.
/datum/map_template/condo/district_interior/penthouse
	name = "Penthouse"
	mappath = "modular_nova/modules/condo_apartments/_maps/megabuilding_penthouse.dmm"
	district_interior = TRUE
	keep_cached_map = TRUE
	default_entrance_dir = SOUTH

/datum/map_template/condo/district_vacant_unit/penthouse
	name = "Vacant Penthouse"
	mappath = "modular_nova/modules/condo_apartments/_maps/megabuilding_vacant_penthouse.dmm"
	default_entrance_dir = SOUTH

/datum/district_definition/megabuilding
	district_id = "megabuilding"
	display_name = "Megabuilding District"
	floor_count = 4
	preload_block_count = 2
	sky_turf_type = /turf/open/district_sky/upper
	// Deliberately the lower district's backdrop rather than a matching /upper one - the megabuilding's own maps were
	// authored against that look. Its sky_turf_type stays /upper, so the block map's hardcoded district_sky/lower
	// turfs still disagree with it; that's a mapping fix, not a code one.
	parallax_layer_type = /atom/movable/screen/parallax_layer/district_sky/lower
	interior_template_keys_by_room_type = list(
		"normal" = "1BR Apartment",
		// The block places front_door/corner doors on 16 of its units - without an entry here they register but
		// can never be purchased, and log a line each on every registration.
		"corner" = "2BR Apartment",
		"penthouse" = "Penthouse",
	)
	vacant_template_keys_by_room_type = list(
		"normal" = "Lower Vacant Unit (Normal)",
		"corner" = "Lower Vacant Unit (Corner)",
		"penthouse" = "Vacant Penthouse",
	)
	// Matches the lower-district block footprint the WIP penthouse maps were authored on. Tighten this once
	// they are remapped as real unit interiors.
	interior_max_size_by_room_type = list("penthouse" = list(37, 39))

/datum/district_definition/megabuilding/New()
	. = ..()
	block_templates = list(new /datum/map_template/district_block/megabuilding())
