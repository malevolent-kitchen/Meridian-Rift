/// Only a pressure difference above this threshold adds stress to a pane.
#define LIQUID_WINDOW_THRESHOLD 5
/// The interval is five seconds at maximum pressure and 25 seconds at the default sea level.
#define LIQUID_WINDOW_STRAIN ((LIQUID_PRESSURE_MAX - LIQUID_WINDOW_THRESHOLD) * 5)

/datum/controller/subsystem/liquids
	/// Each pane accumulates excess head over consecutive seconds of exposure.
	var/list/pressure_windows = list()
	/// After a pause, apply damage only to panes present at the start of this pass.
	var/list/currentrun_windows

/// A directional pane can occupy either tile. If several wet faces touch one window, use the greatest
/// pressure difference for this step.
/datum/controller/subsystem/liquids/proc/collect_pressure_windows(turf/tile, list/windows)
	var/closed = ALL_CARDINALS & ~tile.liquids.open_sides
	for(var/obj/structure/window/pane in tile)
		if(!pane.fulltile && (closed & pane.dir))
			windows[pane] = pressure_windows[pane] || 0
	for(var/direction in GLOB.cardinals)
		if(!(closed & direction))
			continue
		var/turf/side = get_step(tile, direction)
		if(!isopenturf(side) || side.blocks_air)
			continue
		for(var/obj/structure/window/pane in side)
			if(pane.fulltile || pane.dir == REVERSE_DIR(direction))
				windows[pane] = pressure_windows[pane] || 0

/// Exclude only this seal from the air path. The turf version of can_atmos_pass() also changes the LINDA
/// cache for superconductivity.
/obj/proc/holds_liquid(turf/tile, turf/other)
	if(!isopenturf(other) || other.blocks_air || tile.atmos_adjacent_turfs?[other] || CANATMOSPASS(src, other, FALSE))
		return FALSE
	for(var/obj/blocker in tile)
		if(blocker != src && !CANATMOSPASS(blocker, other, FALSE))
			return FALSE
	for(var/obj/blocker in other)
		if(!CANATMOSPASS(blocker, tile, FALSE))
			return FALSE
	return TRUE

/// Only a finite room under pressure can break a pane. Another room, a full front or the sea can support
/// the opposite face.
/obj/structure/window/proc/liquid_pressure_axis(turf/tile, direction)
	var/turf/first = get_step(tile, direction)
	var/turf/second = fulltile ? get_step(tile, REVERSE_DIR(direction)) : tile
	if(!first?.lgroup?.pressure && !second?.lgroup?.pressure)
		return 0
	if(!holds_liquid(tile, first) || (fulltile && !holds_liquid(tile, second)))
		return 0
	if(first.lgroup?.split || second.lgroup?.split)
		return 0
	var/a = first.lgroup?.pressure && first.lgroup.units_at(first) ? first.lgroup.pressure : 0
	var/b = second.lgroup?.pressure && second.lgroup.units_at(second) ? second.lgroup.pressure : 0
	var/turf/opposite = a > b ? second : first
	var/support = min(a, b)
	if(opposite.liquids?.immutable)
		support = max(0, opposite.liquids.get_head(opposite) - LIQUID_HEIGHT_CONSIDER_FULL_TILE)
	else if(!opposite.lgroup)
		support = SSliquids.pressurized_fronts?[opposite] || 0
	return max(0, max(a, b) - support)

/obj/structure/window/proc/liquid_pressure_difference()
	var/turf/tile = loc
	if(!isopenturf(tile) || tile.blocks_air || !anchored || !density || (resistance_flags & INDESTRUCTIBLE))
		return 0
	if(fulltile)
		return max(liquid_pressure_axis(tile, NORTH), liquid_pressure_axis(tile, EAST))
	return (dir in GLOB.cardinals) ? liquid_pressure_axis(tile, dir) : 0

/// A second seal can keep the same air path closed after this pane breaks.
/obj/structure/window/Destroy()
	. = ..()
	SSliquids.pressure_windows -= src
	if(SSliquids.pressure_scan)
		SSliquids.pressure_scan.windows -= src
	if(SSliquids.currentrun_windows)
		SSliquids.currentrun_windows -= src

/obj/structure/window/examine(mob/user)
	. = ..()
	if(!isnull(SSliquids.pressure_windows[src]) && !SSliquids.pressure_dirty && liquid_pressure_difference() > LIQUID_WINDOW_THRESHOLD)
		. += span_warning("The pane is bowing under the water pressure.")
	if(!fulltile && get_integrity() < max_integrity)
		. += span_warning("Cracks run across the pane.")

/// Use the usual armor, cracks, repairs and glass damage code. Each hit exceeds the deflection threshold
/// even for reinforced glass.
/obj/structure/window/proc/liquid_pressure_act(strain)
	var/excess = liquid_pressure_difference() - LIQUID_WINDOW_THRESHOLD
	if(excess <= 0)
		return 0
	strain += excess * LIQUID_STEP_SECONDS
	if(strain >= LIQUID_WINDOW_STRAIN)
		strain -= LIQUID_WINDOW_STRAIN
		if(take_damage(max(max_integrity * 0.5, damage_deflection), BRUTE, MELEE, sound_effect = FALSE) && !QDELETED(src))
			playsound(src, /datum/sound_effect/hull_creaking, 45, TRUE, pressure_affected = FALSE)
	return strain

/// Pool updates supply the head first. A seal, a new path during a pause or a broken pane can invalidate
/// the next pressure sample.
/datum/controller/subsystem/liquids/proc/run_window_pressure(tick_checked = FALSE, budget = INFINITY)
	if(!currentrun_windows)
		if(!length(pressure_windows))
			return TRUE
		currentrun_windows = pressure_windows.Copy()
	while(length(currentrun_windows))
		if(pressure_dirty && !run_pressure(tick_checked, budget))
			return FALSE
		var/obj/structure/window/pane = currentrun_windows[length(currentrun_windows)]
		currentrun_windows.len--
		if(!QDELETED(pane) && !isnull(pressure_windows[pane]))
			var/strain = pane.liquid_pressure_act(pressure_windows[pane])
			if(!QDELETED(pane))
				pressure_windows[pane] = strain
		if(--budget <= 0 || (tick_checked && MC_TICK_CHECK))
			return FALSE
	currentrun_windows = null
	return TRUE

#undef LIQUID_WINDOW_THRESHOLD
#undef LIQUID_WINDOW_STRAIN
