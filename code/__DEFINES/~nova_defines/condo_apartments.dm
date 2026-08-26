/// Per-apartment cap on saved placeable objects, enforced at both save time and placement time.
#define CONDO_APARTMENT_OBJECT_CAP 200

/// How many of an object's own contents persist across a save/load cycle, and (separately) the live insertion
/// ceiling enforced while it sits inside an owned apartment - applies independently at every nesting depth.
#define CONDO_CONTAINER_CONTENTS_CAP 20

/// Safety ceiling on how many container levels deep save/restore will recurse - a hard stop against a cyclic or
/// pathologically deep object graph, not a design opinion about normal play.
#define CONDO_CONTAINER_MAX_NESTING_DEPTH 10

/// Cap on how many overflow items a single owner's lost & found can hold - an in-memory-only safety net, never saved.
#define CONDO_LOST_AND_FOUND_CAP 30

/// ADD_TRAIT/REMOVE_TRAIT source for the TRAIT_LIGHTING_DEBUGGED suppression rotate_loaded_interior() applies
/// around its own forceMove() calls, so a wall-mounted object doesn't deconstruct itself when repositioned.
#define CONDO_ROTATION_TRAIT_SOURCE "condo_rotation"

/// Delta test for condo_bulk_convert_turfs() - a macro because it runs once per candidate turf over regions of
/// tens of thousands, where a proc frame per turf would dominate the check itself.
#define CONDO_TURF_NEEDS_CONVERT(checked_turf, target_path) (checked_turf.type != target_path)

/// Signals a turf type registers on *itself* during Initialize(). Turfs keep their signal registrations across
/// ChangeTurf() by design, so without clearing these first a converted turf carries a dangling self-registration
/// onto its replacement, and the next type to re-register warns about overriding it.
#define CONDO_TURF_SELF_REGISTERED_SIGNALS list(COMSIG_ATOM_REQUESTING_CONTEXT_FROM_ITEM)

// Keys of the list resolve_apartment_bounds() returns, shared by every proc that reads one.
#define APARTMENT_BOUNDS_BOTTOM_LEFT "bottom_left"
#define APARTMENT_BOUNDS_WIDTH "width"
#define APARTMENT_BOUNDS_HEIGHT "height"
#define APARTMENT_BOUNDS_TEMPLATE "template"
#define APARTMENT_BOUNDS_TURFS "turfs"
