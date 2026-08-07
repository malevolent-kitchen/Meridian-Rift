/// Whether this turf type can be built/deconstructed by a player inside an owned apartment (via the game's
/// normal construction tools) and have that change persisted across saves. Not an error to be unflagged - the
/// indestructible perimeter shell every purchasable template bakes in is never condo_constructible, so it's never
/// captured or touched by restore.
/turf/var/condo_constructible = FALSE

// Curated starter set: ordinary walls and floors. Flagging a base type flags all its subtypes too.
// /turf/closed/indestructible is a sibling of /turf/closed/wall, not a subtype, so it's never included here.

/turf/closed/wall
	condo_constructible = TRUE

/turf/open/floor
	condo_constructible = TRUE
