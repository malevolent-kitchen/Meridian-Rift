/// Mapper-placed marker, co-located with a district unit's front door, that sets the unit's entrance_dir via this
/// landmark's own `dir` - register_block_instance() reads it instead of the door's own dir. No marker defaults to
/// SOUTH. Self-consumed once read.
/obj/effect/landmark/district_unit_rotation
	name = "district unit rotation"

/// Mapper-placed marker, co-located with a district unit's front door, marking that unit's interior as mirrored.
/// Presence-only. Self-consumed once read.
/obj/effect/landmark/district_unit_mirror
	name = "district unit mirror"
