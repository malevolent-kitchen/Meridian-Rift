/// Outer footprint reserved for a single apartment unit inside a district block. An interior template is placed
/// via solve_interior_bottom_left() (apartment_save_load.dm), which aligns it exactly to the slot's own front
/// door - not centered in this footprint the way an earlier anchor-based design worked. Height (20) stays wider
/// than DISTRICT_INTERIOR_MAX_HEIGHT to fit the legacy 15x16 "Condo - Apartment" template, the current district
/// default.
#define DISTRICT_SLOT_WIDTH 15
#define DISTRICT_SLOT_HEIGHT 20

/// Largest footprint a district interior template is allowed to have - boot-time-validated
/// (validate_district_interior_footprints(), apartment_subsystem.dm) and re-checked at purchase time. Width has
/// zero slack against DISTRICT_SLOT_WIDTH, since a slot's own front door aligns exactly to the interior's entrance.
#define DISTRICT_INTERIOR_MAX_WIDTH 15
#define DISTRICT_INTERIOR_MAX_HEIGHT 16

/// SScondos.condo_templates key for the shared, system-only "vacant unit" interior every district slot shows when
/// nobody's saved content is loaded there (register_block_instance()'s initial load, and unload_slot_apartment()'s
/// revert-to-vacant - both apartment_save_load.dm/district_subsystem.dm). Matched against
/// /datum/map_template/condo/district_vacant_unit's own `name` once that template has a real mappath (district
/// revision's Phase 6) - a plain string key here, not a direct type reference, so both lookup sites stay
/// consistent with how every other condo template (legacy or district) is already resolved via record["template_key"].
#define DISTRICT_VACANT_UNIT_TEMPLATE_KEY "District Vacant Unit"

/// Level trait marking a district z-level as using the sky backdrop (district_sky baseturf + suppressed default
/// starfield parallax) instead of ordinary space - see district_sky_turf.dm/district_parallax_layer.dm. A brand-new
/// string key, not part of the core ZTRAIT_* enum in code/__DEFINES/maps.dm - level traits are generic string-keyed
/// lookups (SSmapping.level_trait()), so this needs no core-file edit to add.
#define ZTRAIT_DISTRICT_SKY "District Sky"

/// Minimum gap (in tiles) kept between any two block instances on a district's own z-level, and between a block
/// and the edge of whatever region SSmapping.initialize_reserved_level() marks reservable - achieved by
/// reserving a footprint padded by this amount on every side beyond what the block template itself needs, then
/// loading the template centered in that padding (SSdistricts.spawn_block_instance()/replay_blocks()). Distinct
/// from the reservation system's own always-on 1-tile cordon (CORNER_OUTLINE(), space_reservation.dm) - that
/// alone keeps two reservations from literally touching, but reads as cramped for stand-alone "building" blocks
/// meant to look like separate structures rather than adjacent rooms.
#define DISTRICT_BLOCK_MARGIN 6

/// How many pool turfs SSdistricts converts to district sky per fire() tick. The pool pre-paint is monotone
/// background work with no deadline, so this is tuned for invisibility rather than throughput.
#define DISTRICT_POOL_PAINT_CHUNK 250
