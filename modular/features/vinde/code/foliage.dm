/obj/structure/flora/tree/pine/Initialize(mapload)
	. = ..()
	// style_random chooses its state after the parent Initialize returns.
	var/area/woods = get_area(src)
	if(. == INITIALIZE_HINT_NORMAL && woods?.outdoors)
		return INITIALIZE_HINT_LATELOAD

/obj/structure/flora/tree/pine/LateInitialize()
	var/turf/open/ground = loc
	if(istype(ground) && ground.air?.return_pressure() > 5 && !istype(src, /obj/structure/flora/tree/pine/xmas))
		bend_in_wind(pick(EAST, WEST), 2, ambient = TRUE)

/// A shear displaces every point in proportion to its height above the roots. BYOND's
/// transform origin is the center of the sprite. Its bottom tenth contains the root flare.
/obj/structure/flora/proc/wind_lean(offset)
	var/height = get_icon_dimensions(icon)["height"]
	var/slope = offset / (0.9 * height)
	return transform * matrix(1, slope, slope * 0.4 * height, 0, 1, 0)

/// Interpolate the original sprite in one piece. Point sampling would snap each row to
/// a whole column, and automatic rotation decomposition would move the roots.
/obj/structure/flora/proc/bend_in_wind(direction, strength, ambient = FALSE)
	if(!anchored || !(flora_flags & FLORA_HERBAL) || !icon)
		return
	appearance_flags &= ~PIXEL_SCALE
	var/matrix/rest = transform
	var/lean = (direction & (EAST | NORTH) ? 1 : -1) * (ambient ? rand(12, 18) * 0.1 : strength ? strength * 0.75 : 0.55)
	var/matrix/crown = wind_lean(lean)
	var/matrix/recoil = wind_lean(-lean * (ambient ? 0.6 : 0.2))
	// Let each crown respond on a slightly different beat. A passing gust
	// has its own track so the idle sway keeps its phase under the gust.
	var/beat = ambient ? rand(15, 24) : strength ? rand(12, 19) * 0.1 : rand(5, 7)
	animate(src, transform = crown, time = beat, loop = ambient ? -1 : 1, delay = ambient ? rand(0, 40) : 0, easing = SINE_EASING, flags = ANIMATION_LINEAR_TRANSFORM | ANIMATION_PARALLEL, tag = ambient ? "wind_sway" : "wind_gust")
	animate(transform = recoil, time = beat * 1.8, easing = SINE_EASING, flags = ANIMATION_LINEAR_TRANSFORM)
	animate(transform = rest, time = beat, easing = SINE_EASING, flags = ANIMATION_LINEAR_TRANSFORM)
