/// Custom parallax backdrop for a district z-level - replaces the default starfield entirely rather than layering
/// alongside it. Abstract base only - each named district uses its own subtype below.
/atom/movable/screen/parallax_layer/district_sky
	icon = 'modular_nova/modules/condo_apartments/icons/district_parallax.dmi'
	speed = 0.6
	layer = 1

/// Placeholder states pending custom art per district.
/atom/movable/screen/parallax_layer/district_sky/lower
	icon_state = "sky1"

/atom/movable/screen/parallax_layer/district_sky/upper
	icon_state = "sky_upper"

/atom/movable/screen/parallax_layer/district_sky/center
	icon_state = "sky_center"
