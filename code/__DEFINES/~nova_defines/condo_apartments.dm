// Apartment-owned pre-mutation hooks and provenance; implementations live in the apartment module.
///from base of atom/movable movement funnels before destination callbacks and again immediately before loc changes: (atom/movable/arriving, atom/old_loc, movement_kind, final_check, atom/exact_destination)
#define COMSIG_ATOM_PRE_MOVABLE_ARRIVAL "atom_pre_movable_arrival"
	/// Block the prospective arrival before the moving atom's loc changes.
	#define COMPONENT_ATOM_BLOCK_MOVABLE_ARRIVAL (1<<0)

///from base of atom/movable/abstract_move() and doMove(): (atom/destination, movement_kind)
#define COMSIG_MOVABLE_PRE_UNCONDITIONAL_MOVE "movable_pre_unconditional_move"
	#define COMPONENT_MOVABLE_BLOCK_UNCONDITIONAL_MOVE (1<<0)
	#define MOVEMENT_KIND_NORMAL 0
	#define MOVEMENT_KIND_FORCE 1
	#define MOVEMENT_KIND_NULLSPACE 2
	#define MOVEMENT_KIND_ABSTRACT 3

///called before atom/movable/set_anchored() changes anchored: (old_value, new_value)
#define COMSIG_MOVABLE_PRE_SET_ANCHORED "movable_pre_set_anchored"
	#define COMPONENT_MOVABLE_BLOCK_SET_ANCHORED (1<<0)

/// sent immediately before qdel begins destroying a movable: (atom/movable/target, force, pre_destroy_token)
#define COMSIG_GLOB_MOVABLE_PRE_QDEL "!movable_pre_qdel"
	/// Prevent qdel from invoking the target's Destroy() proc.
	#define COMPONENT_GLOB_BLOCK_MOVABLE_QDEL (1<<0)

///from base of obj/deconstruct(), before debris or state changes: (disassembled)
#define COMSIG_OBJ_PRE_DECONSTRUCT "obj_pre_deconstruct"
	#define COMPONENT_BLOCK_OBJ_DECONSTRUCT (1<<0)

/// Before base /turf/ChangeTurf() creates or deletes anything: (path, list/new_baseturfs, flags).
#define COMSIG_TURF_PRE_CHANGE "turf_pre_change"
	#define COMPONENT_BLOCK_TURF_CHANGE (1<<0)
/// Before a tile stack is consumed for placement: (turf/placed_turf_path, mob/user).
#define COMSIG_TURF_PRE_TILE_PLACEMENT "turf_pre_tile_placement"
	#define COMPONENT_BLOCK_TILE_PLACEMENT (1<<0)

/// Template-provenance marker applied only to a live perimeter object owned by an apartment/district shell.
#define TRAIT_APARTMENT_SHELL "apartment_shell"

/// Trusted apartment template/normalization/teardown operation. Never expose to gameplay tools.
#define CHANGETURF_IGNORE_APARTMENT_SHELL (1<<11)

/// Per-apartment cap on saved placeable objects, enforced at both save time and placement time.
#define CONDO_APARTMENT_OBJECT_CAP 200

/// How many of an object's own contents persist across a save/load cycle, and (separately) the live insertion
/// ceiling enforced while it sits inside an owned apartment - applies independently at every nesting depth.
#define CONDO_CONTAINER_CONTENTS_CAP 20

/// Safety ceiling on how many container levels deep save/restore will recurse - a hard stop against a cyclic or
/// pathologically deep object graph, not a design opinion about normal play.
#define CONDO_CONTAINER_MAX_NESTING_DEPTH 10

/// Recursive persistent-object ceiling shared by live admission, snapshot, and restore sanitization.
#define CONDO_APARTMENT_TOTAL_OBJECT_CAP 1000

/// Maximum canonical content-file size. Authority shards use the same bound but enforce it before file2text().
#define CONDO_APARTMENT_CONTENT_BYTE_CAP (2 * 1024 * 1024)

#define CONDO_APARTMENT_CONTENT_SCHEMA_VERSION 2

#define APARTMENT_PERSIST_TRANSIENT 1
#define APARTMENT_PERSIST_ALLOWED 2
#define APARTMENT_PERSIST_DENIED 3

#define APARTMENT_OFFSET_IMMUTABLE_SHELL 1
#define APARTMENT_OFFSET_FINISHABLE_FLOOR 2

#define APARTMENT_PERSIST_REASON_ALLOWED "allowed"
#define APARTMENT_PERSIST_REASON_TRANSIENT "transient"
#define APARTMENT_PERSIST_REASON_UNKNOWN_TYPE "unknown_type"
#define APARTMENT_PERSIST_REASON_UNSAFE "unsafe"
#define APARTMENT_PERSIST_REASON_MALFORMED "malformed"
#define APARTMENT_PERSIST_REASON_UNKNOWN_FIELD "unknown_field"
#define APARTMENT_PERSIST_REASON_FIELD_BOUNDS "field_bounds"
#define APARTMENT_PERSIST_REASON_CHILDREN_DENIED "children_denied"
#define APARTMENT_PERSIST_REASON_TOP_LEVEL_CAP "top_level_cap"
#define APARTMENT_PERSIST_REASON_CHILD_CAP "child_cap"
#define APARTMENT_PERSIST_REASON_DEPTH_CAP "depth_cap"
#define APARTMENT_PERSIST_REASON_TOTAL_CAP "total_cap"
#define APARTMENT_PERSIST_REASON_DUPLICATE "duplicate"
#define APARTMENT_PERSIST_REASON_UNLOADING "unloading"

#define APARTMENT_UNLOAD_FAILURE_STALE "stale"
#define APARTMENT_UNLOAD_FAILURE_BUSY "busy"
#define APARTMENT_UNLOAD_FAILURE_CHECKPOINT "checkpoint_failed"
#define APARTMENT_UNLOAD_FAILURE_AUTHORITY "authority_failed"
#define APARTMENT_UNLOAD_FAILURE_PREFLIGHT "physical_preflight_failed"
#define APARTMENT_UNLOAD_FAILURE_EVACUATION "evacuation_failed"
#define APARTMENT_UNLOAD_FAILURE_PHYSICAL "physical_apply_failed"
#define APARTMENT_UNLOAD_FAILURE_QUARANTINED "quarantined"
#define APARTMENT_UNLOAD_FAILURE_PROTECTION "protection_recapture_failed"
#define APARTMENT_UNLOAD_FAILURE_RUNTIME_DETACH "runtime_detach_failed"
#define APARTMENT_UNLOAD_FAILURE_METADATA "metadata_commit_failed"
#define APARTMENT_UNLOAD_FAILURE_ESCROW "content_escrow_failed"

/// Runtime-only phases for the exact snapshot-to-physical-handoff capability. Every tracked object is bound to the
/// same escrow datum, nonce, and phase; only the coordinator may advance the complete tracker set.
#define APARTMENT_ESCROW_PHASE_BOUND "bound"
#define APARTMENT_ESCROW_PHASE_PREFLIGHTED "preflighted"
#define APARTMENT_ESCROW_PHASE_EVACUATING "evacuating"
#define APARTMENT_ESCROW_PHASE_SEIZING "seizing"
#define APARTMENT_ESCROW_PHASE_SEIZED "seized"
#define APARTMENT_ESCROW_PHASE_PHYSICAL "physical"
#define APARTMENT_ESCROW_PHASE_METADATA "metadata"
#define APARTMENT_ESCROW_PHASE_CLEANUP "cleanup"
#define APARTMENT_ESCROW_PHASE_RESTORING "restoring"
#define APARTMENT_ESCROW_PHASE_RESOLVED "resolved"

#define APARTMENT_ESCROW_ACTION_SEIZE "seize"
#define APARTMENT_ESCROW_ACTION_RESTORE "restore"
#define APARTMENT_ESCROW_ACTION_EVACUATION_ABORT_RESTORE "evacuation_abort_restore"
#define APARTMENT_ESCROW_ACTION_POSTPHYSICAL_CONTAIN "postphysical_contain"

/// Global qdel capability states used only while one or more immutable apartment escrow graphs are staged.
#define APARTMENT_TERMINAL_QDEL_NONE 0
#define APARTMENT_TERMINAL_QDEL_STAGED 1
#define APARTMENT_TERMINAL_QDEL_ACTIVE 2
#define APARTMENT_TERMINAL_QDEL_EXPIRED 3

#define APARTMENT_CLAIM_PHASE_TOP_UP "top_up"
#define APARTMENT_CLAIM_PHASE_PUBLISHED "published"
#define APARTMENT_CLAIM_FAILURE_STALE "claim_transition_stale"
#define APARTMENT_CLAIM_FAILURE_ROLLBACK "claim_rollback_mismatch"
#define APARTMENT_CLAIM_FAILURE_COMPLETION "claim_completion_failed"
#define APARTMENT_CLAIM_FAILURE_REGISTRY "claim_spawn_registry_rollback_failed"

/// Ownership states for a yielding protected template load. Before install the result owns its staged roots and
/// shell components; after install the slot owns them and only slot rollback/quarantine may retire them.
#define APARTMENT_PROTECTED_LOAD_CAPTURE_OPEN "capture_open"
#define APARTMENT_PROTECTED_LOAD_LOADED_NOT_INSTALLED "loaded_not_installed"
#define APARTMENT_PROTECTED_LOAD_INSTALLED_SLOT_OWNED "installed_slot_owned"
#define APARTMENT_PROTECTED_LOAD_PUBLISHED "published"

#define APARTMENT_PERSIST_FIELD_TEXT 1
#define APARTMENT_PERSIST_FIELD_COLOR 2
#define APARTMENT_PERSIST_FIELD_NUMBER 3
#define APARTMENT_PERSIST_FIELD_ENUM 4

/// Per-object state bounds for get_save_vars()-owned canonical data.
#define CONDO_PERSISTED_VAR_CAP 64
#define CONDO_PERSISTED_FIELD_NAME_LENGTH_CAP 128
#define CONDO_PERSISTED_TEXT_LENGTH_CAP 16384
#define CONDO_PERSISTED_ICON_STATE_LENGTH_CAP 256
#define CONDO_PERSISTED_COLOR_LENGTH_CAP 128
#define CONDO_PERSISTED_TYPEPATH_LENGTH_CAP 512
#define CONDO_PERSISTED_COLLECTION_CAP 128
#define CONDO_PERSISTED_VALUE_DEPTH_CAP 4
#define CONDO_PERSISTED_VALUE_NODE_CAP 256

#define APARTMENT_AUTOSAVE_QUIET_PERIOD (10 SECONDS)
#define APARTMENT_AUTOSAVE_MAX_DELAY (60 SECONDS)
#define APARTMENT_AUTOSAVE_RETRY_DELAY (30 SECONDS)
/// Canonical in-memory backstop for get_save_vars() implementations that expose no mutation signal.
#define APARTMENT_FINGERPRINT_AUDIT_INTERVAL (10 SECONDS)

/// Maximum raw size of one private apartment authority shard. Checked with length(file(path)) before reading.
#define APARTMENT_AUTHORITY_MAX_INPUT_BYTES (2 * 1024 * 1024)

#define APARTMENT_AUTHORITY_SCHEMA_VERSION 1

#define APARTMENT_CONTENT_STORE_SUCCESS 0
#define APARTMENT_CONTENT_STORE_INVALID_AUTHORITY 1
#define APARTMENT_CONTENT_STORE_PROVISION_FAILED 2
#define APARTMENT_CONTENT_STORE_OVERSIZED 3
#define APARTMENT_CONTENT_STORE_STAGE_FAILED 4
#define APARTMENT_CONTENT_STORE_CURRENT_INVALID 5
#define APARTMENT_CONTENT_STORE_BACKUP_FAILED 6
#define APARTMENT_CONTENT_STORE_MAIN_FAILED 7
#define APARTMENT_CONTENT_STORE_AUTHORITY_FAILED 8
#define APARTMENT_CONTENT_STORE_NO_AUTHENTICATED_GENERATION 9
#define APARTMENT_CONTENT_STORE_MALFORMED 10
#define APARTMENT_CONTENT_STORE_RECOVERY_FAILED 11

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

/// Where an apartment record keeps its environment panel's state - written by the bound snapshot checkpoint,
/// read by /datum/apartment_environment.
#define APARTMENT_RECORD_ENVIRONMENT "environment"

/// Thermostat rails, in kelvin - roughly a fridge at the bottom and a very hot day at the top.
#define APARTMENT_CLIMATE_MIN_TEMP 275.15
#define APARTMENT_CLIMATE_MAX_TEMP 325.15
/// How far one thermostat button press moves the target.
#define APARTMENT_CLIMATE_TEMP_STEP 0.5

/// Shape of the purge-and-fill a player-committed climate change runs through. A load applies its target
/// instantly instead, so these never affect apartment loading.
#define APARTMENT_CLIMATE_STEPS 10
#define APARTMENT_CLIMATE_STEP_TIME (2 SECONDS)

/// Dimmer positions a fixture can be set to, indexing GLOB.apartment_light_levels. Level 0 is not a position:
/// it means no override at all, leaving a fixture at whatever the mapper gave it.
#define APARTMENT_LIGHT_LEVELS 5
