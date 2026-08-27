/// Shared hallway/lobby floor inside a district block - static, stable, breathable air via planetary_atmos rather
/// than active per-tile simulation.
/turf/open/district_hallway_floor
	name = "hallway floor"
	planetary_atmos = TRUE
	initial_gas_mix = OPENTURF_DEFAULT_ATMOS

/// "Sky" backdrop for a district z-level, replacing black space at its edges - same breathable air as
/// district_hallway_floor. Abstract base only; each named district uses its own colored subtype below.
/turf/open/district_sky
	name = "open sky"
	desc = "A wide, unbroken sky stretches out here."
	icon = 'icons/turf/space.dmi'
	icon_state = "space"
	plane = PLANE_SPACE
	baseturfs = /turf/open/district_sky
	planetary_atmos = TRUE
	initial_gas_mix = OPENTURF_DEFAULT_ATMOS

/// Placeholder tints pending custom art per district - baseturfs re-pointed at the subtype itself so reverting
/// keeps that district's own color rather than falling through to the untinted base.
/turf/open/district_sky/lower
	color = "#79ABE0"
	baseturfs = /turf/open/district_sky/lower

/turf/open/district_sky/upper
	color = "#C9A7E8"
	baseturfs = /turf/open/district_sky/upper

/turf/open/district_sky/center
	color = "#E8B87A"
	baseturfs = /turf/open/district_sky/center

/// Upper-floor counterpart to district_sky. Openspace rather than solid ground, so stepping off a balcony or
/// crowbarring through an upper floor drops you to the storey below instead of leaving you standing on air. Used as
/// ZTRAIT_BASETURF for every floor above the ground one; districts wanting their own look subtype this.
/turf/open/openspace/district_sky
	name = "open sky"
	desc = "A wide, unbroken sky stretches out below."
	baseturfs = /turf/open/openspace/district_sky
	planetary_atmos = TRUE
	initial_gas_mix = OPENTURF_DEFAULT_ATMOS
