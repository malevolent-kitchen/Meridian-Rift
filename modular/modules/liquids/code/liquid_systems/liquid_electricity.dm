/// Cardinal bits identify adjacent doors. This bit identifies a source on the wet tile itself.
#define LIQUID_POWER_LOCAL (1 << 4)
#define COOLDOWN_LIQUID_SHOCK "liquid_shock"

/datum/controller/subsystem/liquids
	/// Each wet turf maps to possible sources. These include covered equipment and devices without power.
	var/list/power_tiles = list()
	/// Only living mobs in finite liquid enter this list. The contact status identifies each mob.
	var/list/waders = list()
	var/datum/liquid_power_step/currentrun_power

/// Use the depth, entry and adjacency callbacks. A closed airlock can touch water on two faces. Another
/// object can seal either face.
/turf/proc/refresh_liquid_power()
	var/contacts = NONE
	if(!liquids?.immutable && liquids?.liquid_state >= LIQUID_STATE_ANKLES)
		if((locate(/obj/structure/cable) in src) || (locate(/obj/machinery/door/airlock) in src) || (locate(/obj/machinery/power/apc) in src) || (locate(/obj/machinery/power/smes) in src))
			contacts |= LIQUID_POWER_LOCAL
		if((liquids.open_sides & ALL_CARDINALS) != ALL_CARDINALS)
			for(var/direction in GLOB.cardinals)
				if(!(liquids.open_sides & direction) && (locate(/obj/machinery/door/airlock) in get_step(src, direction)))
					contacts |= direction
	if(contacts)
		SSliquids.power_tiles[src] = contacts
	else
		SSliquids.power_tiles -= src

/// Connected fronts share a mixture. After a cut, use only the local holder until the solver divides the
/// mixture.
/turf/proc/liquid_circuit()
	if(lgroup?.split || liquids?.immutable || liquids?.liquid_state < LIQUID_STATE_ANKLES)
		return
	var/datum/liquid_mix/mix = liquids.get_mix()
	if(mix.fractions[/datum/reagent/water])
		return SSliquids.cut_mixes[mix] ? (lgroup || liquids) : mix

/// The APC timer prevents a second pulse during the outage.
/obj/machinery/power/apc/proc/short_in_liquid()
	if(!operating || shorted || failure_timer || (machine_stat & (BROKEN | MAINT)) || !cell?.charge)
		return FALSE
	energy_fail(10) // Seconds.
	return TRUE

/// Trip both breakers once, even in an empty room. The installed cells hold the initial charge.
/obj/machinery/power/smes/proc/short_in_liquid()
	if(!is_operational || !(input_attempt || output_attempt) || !total_charge())
		return FALSE
	input_attempt = FALSE
	output_attempt = FALSE
	inputting = FALSE
	outputting = FALSE
	adjust_charge(-STANDARD_BATTERY_CHARGE)
	update_appearance(UPDATE_OVERLAYS)
	return TRUE

/// A short sends one pulse. Airlocks and exposed cables conduct continuously.
/turf/proc/liquid_power_source(contacts)
	if(contacts & LIQUID_POWER_LOCAL)
		var/obj/machinery/power/apc/panel = locate() in src
		if(panel && liquids.liquid_state >= LIQUID_STATE_SHOULDERS && panel.short_in_liquid())
			. = panel
		var/obj/machinery/power/smes/bank = locate() in src
		if(bank && liquids.liquid_state >= LIQUID_STATE_WAIST && bank.short_in_liquid())
			. = bank
		if(.)
			return
		var/obj/machinery/door/airlock/gate = locate() in src
		if(gate?.isElectrified() && gate.hasPower())
			return gate
		if(underfloor_accessibility >= UNDERFLOOR_INTERACTABLE)
			for(var/obj/structure/cable/wire in src)
				if(wire.avail() > 0)
					return wire
		if(!panel && !bank && !gate && !(locate(/obj/structure/cable) in src))
			refresh_liquid_power()
	if(contacts & ALL_CARDINALS)
		for(var/direction in GLOB.cardinals)
			if(!(contacts & direction))
				continue
			var/turf/side = get_step(src, direction)
			var/obj/machinery/door/airlock/gate = locate() in side
			if(!gate)
				refresh_liquid_power()
			else if(gate.isElectrified() && gate.hasPower() && gate.holds_liquid(side, src))
				return gate

/// After a pause, examine the selected contact again. A breaker emits its pulse at once. A cable or door
/// can lose power later.
/turf/proc/can_conduct_from(obj/source)
	if(QDELETED(source) || !SSliquids.power_tiles[src])
		return FALSE
	if(istype(source, /obj/machinery/door/airlock))
		var/obj/machinery/door/airlock/gate = source
		return gate.isElectrified() && gate.hasPower() && (gate.loc == src || (isturf(gate.loc) && IS_LIQUID_SIDE(src, gate) && gate.holds_liquid(gate.loc, src)))
	if(source.loc != src)
		return FALSE
	if(istype(source, /obj/structure/cable))
		var/obj/structure/cable/wire = source
		return underfloor_accessibility >= UNDERFLOOR_INTERACTABLE && wire.avail() > 0
	return TRUE

/datum/liquid_power_step
	var/list/pending
	var/list/charged = list()
	var/list/targets
	var/index = 1
	var/turf/nearest
	var/distance = INFINITY

/datum/status_effect/water_affected/proc/shock_circuit()
	if(QDELETED(owner) || !isturf(owner.loc) || owner.incorporeal_move || HAS_TRAIT(owner, TRAIT_GODMODE))
		return
	if(!owner.touching_liquid() || TIMER_COOLDOWN_RUNNING(owner, COOLDOWN_LIQUID_SHOCK))
		return
	var/turf/tile = owner.loc
	return tile.liquid_circuit()

/// Record sources and recipients once. Either loop can pause in a crowded pool. Each mob gets at most one
/// shock from the nearest source.
/datum/controller/subsystem/liquids/proc/run_electricity(tick_checked = FALSE, budget = INFINITY)
	if(!currentrun_power)
		if(!length(power_tiles))
			return TRUE
		currentrun_power = new
		currentrun_power.pending = power_tiles.Copy()
	var/datum/liquid_power_step/run = currentrun_power
	while(length(run.pending))
		var/turf/contact = run.pending[length(run.pending)]
		run.pending.len--
		if(power_tiles[contact] && contact.liquid_circuit())
			var/obj/source = contact.liquid_power_source(power_tiles[contact])
			if(source)
				run.charged[contact] = source
		if(--budget <= 0 || (tick_checked && MC_TICK_CHECK))
			return FALSE

	if(length(run.charged) && !run.targets)
		run.targets = waders.Copy()
	while(length(run.targets))
		var/datum/status_effect/water_affected/wading = run.targets[length(run.targets)]
		var/datum/circuit = waders[wading] ? wading.shock_circuit() : null
		if(circuit)
			var/mob/living/target = wading.owner
			var/turf/tile = target.loc
			while(run.index <= length(run.charged))
				var/turf/contact = run.charged[run.index++]
				var/obj/source = run.charged[contact]
				if(power_tiles[contact] && !QDELETED(source) && contact.liquid_circuit() == circuit)
					var/distance = get_dist(source, tile)
					if(distance < run.distance && (!istype(source, /obj/machinery/door/airlock) || !HAS_TRAIT(target, TRAIT_AIRLOCK_SHOCKIMMUNE)))
						run.nearest = contact
						run.distance = distance
				if(--budget <= 0 || (tick_checked && MC_TICK_CHECK))
					return FALSE
			if(run.nearest && power_tiles[run.nearest] && run.nearest.liquid_circuit() == circuit)
				var/obj/source = run.charged[run.nearest]
				if(run.nearest.can_conduct_from(source))
					var/damage = 20 / (1 + get_dist(source, tile) / 2)
					if(target.electrocute_act(damage, source, 1, SHOCK_NOGLOVES | SHOCK_NOSTUN | SHOCK_NO_CHAIN) && !QDELETED(target))
						TIMER_COOLDOWN_START(target, COOLDOWN_LIQUID_SHOCK, 3 SECONDS)
		run.targets.len--
		run.nearest = null
		run.distance = INFINITY
		run.index = 1
		if(--budget <= 0 || (tick_checked && MC_TICK_CHECK))
			return FALSE
	currentrun_power = null
	return TRUE

#undef LIQUID_POWER_LOCAL
#undef COOLDOWN_LIQUID_SHOCK
