/// An optional teaching item. Changing lessons exchanges the granted actions, never the bearer.
/obj/item/rift_primer
	name = "rift primer"
	desc = "A field journal with a moving slit of green light between its pages. Use it in hand to select a discipline or a patron."
	icon = 'modular_aphelion/modules/vinde/icons/primer.dmi'
	icon_state = "primer"
	w_class = WEIGHT_CLASS_SMALL
	action_slots = ITEM_SLOT_HANDS
	/// The selected lesson gives the holder access to its actions.
	var/lesson
	/// When the holder changes lessons, the primer saves each cooldown end time in deciseconds by action type.
	var/list/delays
	/// The primer keeps a separate count of unused favors for each patron.
	var/list/favors = list()
	/// All primers use this list to match each lesson name to its action type.
	var/static/list/lessons = list(
		"Wind" = /datum/action/cooldown/wind,
		"Electricity" = /datum/action/cooldown/rift_art/bridge,
		"Fire" = /datum/action/cooldown/rift_art/heat,
		"Water" = /datum/action/cooldown/rift_art/rime,
		"Earth" = /datum/action/cooldown/rift_art/stone,
		"Telekinesis" = /datum/action/cooldown/rift_art/guide,
		"The Ferryman" = /datum/action/cooldown/rift_art/passage,
		"The Hollow Choir" = /datum/action/cooldown/rift_art/refrain,
		"The Cinder Saint" = /datum/action/cooldown/rift_art/mercy,
	)

/obj/item/rift_primer/Initialize(mapload)
	. = ..()
	attune("Wind")

/obj/item/rift_primer/proc/attune(choice)
	if(!lessons[choice] || lesson == choice)
		return
	lesson = choice
	for(var/datum/action/cooldown/old_action in actions?.Copy())
		if(istype(old_action, /datum/action/cooldown/wind))
			var/datum/action/cooldown/wind/wind = old_action
			if(wind.current)
				qdel(wind.current)
		if(old_action.next_use_time > world.time)
			LAZYSET(delays, old_action.type, old_action.next_use_time)
		remove_item_action(old_action)
	if(choice == "Wind")
		for(var/path in subtypesof(/datum/action/cooldown/wind))
			teach(path)
		return
	if(choice == "Water")
		teach(/datum/action/cooldown/rift_art/gather)
	var/datum/action/cooldown/rift_art/art = teach(lessons[choice])
	if(art.offering && isnull(favors[choice]))
		favors[choice] = 2

/obj/item/rift_primer/proc/teach(path)
	var/datum/action/cooldown/art = add_item_action(path)
	if(delays?[path] > world.time)
		art.StartCooldown(delays[path] - world.time)
	LAZYREMOVE(delays, path)
	return art

/obj/item/rift_primer/attack_self(mob/living/user, list/modifiers)
	. = ..()
	if(.)
		return
	var/choice = tgui_input_list(user, "Choose a kinetic discipline or make a pact with a patron.", "Rift primer", lessons, lesson)
	if(!choice || QDELETED(src) || QDELETED(user) || !user.is_holding(src))
		return
	attune(choice)
	to_chat(user, span_notice("You turn to [lesson]."))
	for(var/datum/action/art as anything in actions)
		to_chat(user, span_notice("[art.name] — [art.desc]"))
	if(!isnull(favors[lesson]))
		to_chat(user, span_notice("[favors[lesson]] of 2 favors remain. Examine the book for the terms of renewal."))
	return TRUE

/obj/item/rift_primer/examine(mob/user)
	. = ..()
	. += span_notice("The book is open to [lesson].")
	var/datum/action/cooldown/rift_art/art = locate() in actions
	if(art?.offering)
		. += span_notice("[favors[lesson]] of 2 favors remain. Alt-click beside a rift to refill them by offering [art.offering].")

/obj/item/rift_primer/click_alt(mob/living/user)
	var/datum/action/cooldown/rift_art/art = locate() in actions
	if(!art?.offering || !user.is_holding(src) || !can_interact(user))
		return CLICK_ACTION_BLOCKING
	if(favors[lesson] >= 2)
		balloon_alert(user, "both favors available")
		return CLICK_ACTION_BLOCKING
	var/obj/effect/portal/wind_rift/gate = locate() in view(1, user)
	if(!gate || !user.Adjacent(gate))
		balloon_alert(user, "stand by a rift")
		return CLICK_ACTION_BLOCKING
	if(!art.pay_toll(user))
		to_chat(user, span_warning("[lesson] requires [art.offering]."))
		return CLICK_ACTION_BLOCKING
	favors[lesson] = 2
	new /obj/effect/temp_visual/rift_cast(gate.loc, art.button_icon_state)
	balloon_alert(user, "pact renewed")
	return CLICK_ACTION_SUCCESS

/// A discipline draws on local material. A patron trades a successful invocation for a favor.
/datum/action/cooldown/rift_art
	button_icon = 'modular_aphelion/modules/vinde/icons/primer.dmi'
	background_icon_state = "bg_default"
	overlay_icon_state = "bg_default_border"
	check_flags = AB_CHECK_CONSCIOUS | AB_CHECK_INCAPACITATED | AB_CHECK_HANDS_BLOCKED
	click_to_activate = TRUE
	cooldown_time = 2 SECONDS
	/// This text shows the cost to renew a pact. A discipline leaves this field empty.
	var/offering

/datum/action/cooldown/rift_art/Activate(atom/target_atom)
	var/obj/item/rift_primer/book = target
	var/turf/open/source = owner?.loc
	var/turf/open/aim = get_turf(target_atom)
	if(!istype(book) || !istype(source) || !owner.is_holding(book) || !istype(aim) || !(aim in view(5, owner)))
		return FALSE
	if(offering && !book.favors[book.lesson])
		owner.balloon_alert(owner, "renew your pact at a rift")
		return FALSE
	if(!invoke(owner, source, aim, target_atom))
		to_chat(owner, span_warning(desc))
		return FALSE
	if(offering)
		book.favors[book.lesson]--
		owner.balloon_alert(owner, "[book.favors[book.lesson]] of 2 favors left")
	draw_effect(source, aim)
	StartCooldown()
	return TRUE

/datum/action/cooldown/rift_art/proc/draw_effect(turf/open/source, turf/open/aim)
	new /obj/effect/temp_visual/rift_cast(aim, button_icon_state)

/datum/action/cooldown/rift_art/proc/invoke(mob/living/user, turf/open/source, turf/open/aim, atom/subject)
	return FALSE

/datum/action/cooldown/rift_art/proc/pay_toll(mob/living/user)
	return FALSE

/// The clicked object must itself be visible on the target tile and in reach.
/datum/action/cooldown/rift_art/proc/can_reach(mob/living/user, turf/open/source, turf/open/aim, atom/movable/subject)
	return istype(subject) && subject.loc == aim && subject.alpha && !subject.invisibility && !(subject.vis_flags & VIS_HIDE) && (subject in view(5, user)) && source.wind_path_to(aim)

/datum/action/cooldown/rift_art/bridge
	name = "Bridge"
	desc = "Hold a charged power cell. Aim at a loose cell across open air to transfer up to 200 joules. Both cells must have finite capacity."
	button_icon_state = "spark"

/datum/action/cooldown/rift_art/bridge/invoke(mob/living/user, turf/open/source, turf/open/aim, atom/subject)
	var/obj/item/stock_parts/power_store/cell/supply = user.is_holding_item_of_type(/obj/item/stock_parts/power_store/cell)
	var/obj/item/stock_parts/power_store/cell/receiver = subject
	if(!supply || !istype(receiver) || receiver.anchored || receiver.pulledby || receiver.throwing || receiver.move_resist == INFINITY)
		return FALSE
	if(!can_reach(user, source, aim, receiver))
		return FALSE
	// Infinite cells report successful use without actually spending any charge.
	if(istype(supply, /obj/item/stock_parts/power_store/cell/infinite) || istype(receiver, /obj/item/stock_parts/power_store/cell/infinite))
		return FALSE
	var/amount = min(200, supply.charge, receiver.used_charge())
	if(amount <= 0)
		return FALSE
	var/transferred = supply.use(amount)
	if(!transferred)
		return FALSE
	receiver.give(transferred)
	supply.update_appearance()
	if(!QDELETED(receiver))
		receiver.update_appearance()
	return TRUE

/datum/action/cooldown/rift_art/bridge/draw_effect(turf/open/source, turf/open/aim)
	if(source != aim)
		new /obj/effect/temp_visual/rift_stream/bridge(source, aim, button_icon_state)
	new /obj/effect/temp_visual/rift_cast/bridge(aim, button_icon_state)

/datum/action/cooldown/rift_art/heat
	name = "Carry Heat"
	desc = "Move up to ten kilojoules through open air. Stand above freezing and aim at another tile cooler than 80 °C."
	button_icon_state = "ember"

/datum/action/cooldown/rift_art/heat/invoke(mob/living/user, turf/open/source, turf/open/aim, atom/subject)
	if(source == aim || !source.wind_path_to(aim) || istype(source.air, /datum/gas_mixture/immutable) || istype(aim.air, /datum/gas_mixture/immutable))
		return FALSE
	var/cold_capacity = source.GetHeatCapacity()
	var/hot_capacity = aim.GetHeatCapacity()
	var/energy = min(10000, (source.GetTemperature() - T0C) * cold_capacity, (T0C + 80 - aim.GetTemperature()) * hot_capacity)
	if(energy <= 0)
		return FALSE
	source.TakeTemperature(-energy / cold_capacity)
	aim.TakeTemperature(energy / hot_capacity)
	return TRUE

/datum/action/cooldown/rift_art/heat/draw_effect(turf/open/source, turf/open/aim)
	new /obj/effect/temp_visual/rift_stream(source, aim, button_icon_state)
	new /obj/effect/temp_visual/rift_cast/heat(aim, button_icon_state)

/datum/action/cooldown/rift_art/gather
	name = "Gather Water"
	desc = "Hold an empty or water-only open cup. Target a visible water tank or open cup of plain water to draw up to ten units."
	button_icon = 'modular_aphelion/modules/vinde/icons/water_action.dmi'
	button_icon_state = "gather"

/datum/action/cooldown/rift_art/gather/invoke(mob/living/user, turf/open/source, turf/open/aim, atom/subject)
	if(!can_reach(user, source, aim, subject))
		return FALSE
	if(istype(subject, /obj/item/reagent_containers/cup))
		if(!subject.is_open_container())
			return FALSE
	else if(!istype(subject, /obj/structure/reagent_dispensers/watertank) || !subject.is_drainable())
		return FALSE
	var/obj/item/reagent_containers/cup/cup = user.is_holding_item_of_type(/obj/item/reagent_containers/cup)
	if(!cup?.is_open_container())
		return FALSE
	// Do not turn a water lesson into a remote chemical filter or mixer.
	for(var/datum/reagents/holder as anything in list(subject.reagents, cup.reagents))
		if(holder.total_volume && (length(holder.reagent_list) != 1 || !holder.has_reagent(/datum/reagent/water)))
			return FALSE
	return subject.reagents.trans_to(cup, 10, target_id = /datum/reagent/water, transferred_by = user) > 0

/datum/action/cooldown/rift_art/gather/draw_effect(turf/open/source, turf/open/aim)
	if(source != aim)
		new /obj/effect/temp_visual/rift_stream/water(aim, source, button_icon_state)
	new /obj/effect/temp_visual/rift_cast/water(source, button_icon_state)

/// Both the ice lesson and the Ferryman take five units from an open cup.
/datum/action/cooldown/rift_art/proc/draw_water(mob/living/user)
	var/obj/item/reagent_containers/cup/cup = user.is_holding_item_of_type(/obj/item/reagent_containers/cup)
	if(!cup?.is_open_container() || !cup.reagents.has_reagent(/datum/reagent/water, 5))
		return FALSE
	cup.reagents.remove_reagent(/datum/reagent/water, 5)
	return TRUE

/datum/action/cooldown/rift_art/rime
	name = "Rime"
	desc = "Hold an open cup with five units of water. Target a floor to lay down a slick of ice."
	button_icon_state = "rime"

/datum/action/cooldown/rift_art/rime/invoke(mob/living/user, turf/open/source, turf/open/aim, atom/subject)
	if(!istype(aim, /turf/open/floor) || !source.wind_path_to(aim) || !draw_water(user))
		return FALSE
	aim.MakeSlippery(TURF_WET_ICE, 12 SECONDS)
	return TRUE

/datum/action/cooldown/rift_art/rime/draw_effect(turf/open/source, turf/open/aim)
	if(source != aim)
		new /obj/effect/temp_visual/rift_stream/water(source, aim, button_icon_state)
	new /obj/effect/temp_visual/rift_cast/water(aim, button_icon_state)

/datum/action/cooldown/rift_art/stone
	name = "Rampart"
	desc = "Hold a sandstone brick and aim at a clear floor. The barrier blocks movement for twelve seconds, then crumbles."
	button_icon_state = "stone"

/datum/action/cooldown/rift_art/stone/invoke(mob/living/user, turf/open/source, turf/open/aim, atom/subject)
	var/obj/item/stack/sheet/mineral/sandstone/stone = user.is_holding_item_of_type(/obj/item/stack/sheet/mineral/sandstone)
	if(!stone || !istype(aim, /turf/open/floor) || aim.is_blocked_turf() || !source.wind_path_to(aim) || !stone.use(1))
		return FALSE
	new /obj/effect/temp_visual/rift_rampart(aim)
	return TRUE

/datum/action/cooldown/rift_art/stone/draw_effect(turf/open/source, turf/open/aim)
	new /obj/effect/temp_visual/rift_stream/stone(source, aim, button_icon_state)

/obj/effect/temp_visual/rift_rampart
	name = "raised sandstone"
	icon = 'modular_aphelion/modules/vinde/icons/earth_rampart.dmi'
	icon_state = "rampart"
	pixel_x = -32
	pixel_y = -32
	duration = 12 SECONDS
	density = TRUE
	can_atmos_pass = ATMOS_PASS_YES
	randomdir = FALSE
	layer = OBJ_LAYER
	blocks_emissive = EMISSIVE_BLOCK_NONE

/obj/effect/temp_visual/rift_rampart/Initialize(mapload)
	. = ..()
	// Everyone sees the last eighteen frames together, even after arriving late.
	addtimer(CALLBACK(src, PROC_REF(crumble)), duration - 0.9 SECONDS)

/obj/effect/temp_visual/rift_rampart/proc/crumble()
	icon_state = "crumble"

/datum/action/cooldown/rift_art/guide
	name = "Guide"
	desc = "Stand still and aim at one loose, small item. It glides up to three steps toward you."
	button_icon_state = "mind"

/datum/action/cooldown/rift_art/guide/invoke(mob/living/user, turf/open/source, turf/open/aim, atom/subject)
	var/obj/item/cargo = subject
	if(!istype(cargo) || source == aim || !IsAvailable() || cargo.GetComponent(/datum/component/rift_guide) || !can_reach(user, source, aim, cargo))
		return FALSE
	var/datum/component/rift_guide/pull = cargo.AddComponent(/datum/component/rift_guide, src)
	return pull.advance(3)

/datum/action/cooldown/rift_art/guide/draw_effect(turf/open/source, turf/open/aim)
	new /obj/effect/temp_visual/rift_cast/guide(source, button_icon_state)

#define GUIDE_STEP_TIME (0.3 SECONDS)

/// One ordinary move per glide. Only this item's current pull owns its speed.
/datum/component/rift_guide
	/// The Guide action links the item to the caster and the primer.
	var/datum/action/cooldown/rift_art/guide/controller
	/// The beam extends from the caster to the item during the pull.
	var/obj/effect/temp_visual/rift_stream/guide/beam
	/// The pull saves the original glide speed in pixels per tick and restores it if no other action changes it.
	var/original_speed
	/// Guide uses this glide speed in pixels per tick for each step.
	var/speed
	/// While this flag is true, Guide ignores the movement signal from its own step.
	var/stepping = FALSE

/datum/component/rift_guide/Initialize(datum/action/cooldown/rift_art/guide/action)
	var/obj/item/cargo = parent
	if(!istype(cargo) || !istype(action))
		return COMPONENT_INCOMPATIBLE
	controller = action
	original_speed = cargo.glide_size
	speed = round(DELAY_TO_GLIDE_SIZE(GUIDE_STEP_TIME))
	beam = new(controller.owner.loc, cargo.loc, controller.button_icon_state)
	RegisterSignal(controller, COMSIG_ACTION_REMOVED, PROC_REF(interrupt))
	RegisterSignal(controller.owner, COMSIG_MOVABLE_MOVED, PROC_REF(interrupt))
	RegisterSignal(cargo, COMSIG_MOVABLE_MOVED, PROC_REF(interrupt))

/datum/component/rift_guide/proc/interrupt(datum/source)
	SIGNAL_HANDLER
	if(source != parent || !stepping)
		qdel(src)

/datum/component/rift_guide/proc/advance(remaining)
	var/obj/item/cargo = parent
	var/mob/living/user = controller.owner
	var/obj/item/rift_primer/book = controller.target
	var/turf/open/ground = cargo.loc
	if(!remaining || QDELETED(beam) || !istype(ground) || ground == beam.loc || !user?.is_holding(book) || !book.can_interact(user))
		qdel(src)
		return FALSE
	if(cargo.w_class > WEIGHT_CLASS_SMALL || cargo.anchored || cargo.pulledby || cargo.throwing || cargo.move_resist == INFINITY || !controller.can_reach(user, beam.loc, ground, cargo))
		qdel(src)
		return FALSE
	var/direction = get_dir(ground, beam.loc)
	var/turf/open/next = get_step(ground, direction)
	stepping = TRUE
	var/moved = istype(next) && cargo.Move(next, direction, speed)
	stepping = FALSE
	if(QDELETED(src))
		return FALSE
	if(!moved || cargo.loc != next)
		qdel(src)
		return FALSE
	animate(beam, transform = beam.aim_at(next), time = GUIDE_STEP_TIME, flags = ANIMATION_LINEAR_TRANSFORM)
	addtimer(CALLBACK(src, PROC_REF(advance), remaining - 1), GUIDE_STEP_TIME)
	return TRUE

/datum/component/rift_guide/Destroy(force)
	var/obj/item/cargo = parent
	if(!QDELETED(cargo) && cargo.glide_size == speed)
		cargo.set_glide_size(original_speed)
	QDEL_NULL(beam)
	controller = null
	return ..()

#undef GUIDE_STEP_TIME

/datum/action/cooldown/rift_art/passage
	name = "Passage"
	desc = "Spend a favor to cross to a clear, visible floor. Local teleport restrictions apply."
	button_icon_state = "ferry"
	offering = "five units of water from a held open cup"

/datum/action/cooldown/rift_art/passage/invoke(mob/living/user, turf/open/source, turf/open/aim, atom/subject)
	return source != aim && istype(aim, /turf/open/floor) && !aim.is_blocked_turf() && do_teleport(user, aim, no_effects = TRUE)

/datum/action/cooldown/rift_art/passage/pay_toll(mob/living/user)
	return draw_water(user)

/datum/action/cooldown/rift_art/refrain
	name = "Refrain"
	desc = "Spend a favor to draw scraps to a point, then let the Choir lift them into a reverse vortex."
	button_icon_state = "choir"
	offering = "one paper scrap from the floor at your feet"

/datum/action/cooldown/rift_art/refrain/invoke(mob/living/user, turf/open/source, turf/open/aim, atom/subject)
	if(!source.cast_wind("draw", aim, TRUE))
		return FALSE
	addtimer(CALLBACK(aim, TYPE_PROC_REF(/turf/open, cast_wind), "vortex", aim, TRUE), 0.65 SECONDS)
	return TRUE

/datum/action/cooldown/rift_art/refrain/pay_toll(mob/living/user)
	var/obj/effect/decal/cleanable/litter/scrap/paper = locate() in user.loc
	if(!paper)
		return FALSE
	qdel(paper)
	return TRUE

/datum/action/cooldown/rift_art/mercy
	name = "Reprieve"
	desc = "Spend a favor to extinguish a burning person in sight."
	button_icon_state = "saint"
	offering = "three degrees of warmth from the air at your feet"

/datum/action/cooldown/rift_art/mercy/invoke(mob/living/user, turf/open/source, turf/open/aim, atom/subject)
	var/mob/living/burning = subject
	if(!istype(burning) || !burning.on_fire || burning.loc != aim)
		return FALSE
	burning.extinguish_mob()
	return !burning.on_fire

/datum/action/cooldown/rift_art/mercy/pay_toll(mob/living/user)
	var/turf/open/room = user.loc
	if(!istype(room) || istype(room.air, /datum/gas_mixture/immutable) || !room.GetHeatCapacity() || room.GetTemperature() < T0C + 3)
		return FALSE
	room.TakeTemperature(-3)
	return TRUE

/// Each 96px animation has its ground contact 24px below center. Play once at 20 fps.
/obj/effect/temp_visual/rift_cast
	icon = 'modular_aphelion/modules/vinde/icons/invocations.dmi'
	icon_state = "ferry"
	pixel_x = -32
	pixel_y = -16
	duration = 2.2 SECONDS
	randomdir = FALSE
	blocks_emissive = EMISSIVE_BLOCK_NONE

/obj/effect/temp_visual/rift_cast/Initialize(mapload, effect_state = icon_state)
	. = ..()
	icon_state = effect_state

/// The splash and the ice stay aligned to the floor at every angle and range.
/obj/effect/temp_visual/rift_cast/water
	icon = 'modular_aphelion/modules/vinde/icons/water_bloom.dmi'
	icon_state = "rime"
	duration = 2.4 SECONDS

/// Keep the lit air rising vertically even when the jet travels north or south.
/obj/effect/temp_visual/rift_cast/heat
	icon = 'modular_aphelion/modules/vinde/icons/fire_bloom.dmi'
	icon_state = "ember"
	duration = 2.4 SECONDS

/obj/effect/temp_visual/rift_cast/bridge
	icon = 'modular_aphelion/modules/vinde/icons/charge_bloom.dmi'
	icon_state = "spark"
	duration = 1.4 SECONDS

/obj/effect/temp_visual/rift_cast/guide
	icon = 'modular_aphelion/modules/vinde/icons/guide_bloom.dmi'
	icon_state = "mind"
	duration = 0.6 SECONDS

/// The stream runs from (-48, 0) to (48, 0) in a 192x128 sprite. Stretch along
/// that axis only. The perpendicular stays one pixel wide at every range.
/obj/effect/temp_visual/rift_stream
	icon = 'modular_aphelion/modules/vinde/icons/fire_cast.dmi'
	icon_state = "ember"
	pixel_x = -80
	pixel_y = -48
	duration = 2.4 SECONDS
	randomdir = FALSE
	blocks_emissive = EMISSIVE_BLOCK_NONE

/obj/effect/temp_visual/rift_stream/Initialize(mapload, turf/open/destination, effect_state)
	. = ..()
	if(!destination || destination == loc)
		return INITIALIZE_HINT_QDEL
	icon_state = effect_state
	appearance_flags &= ~PIXEL_SCALE
	transform = aim_at(destination)

/obj/effect/temp_visual/rift_stream/proc/aim_at(turf/open/destination)
	if(destination == loc)
		return matrix(0, 0, 0, 0, 0, 0)
	var/dx = (destination.x - x) * ICON_SIZE_X
	var/dy = (destination.y - y) * ICON_SIZE_Y
	// Mirror westward casts so the crest still curls upward.
	var/normal = (dx < 0 ? -1 : 1) / sqrt(dx * dx + dy * dy)
	return matrix(dx / 96, -dy * normal, dx / 2, dy / 96, dx * normal, dy / 2)

/obj/effect/temp_visual/rift_stream/water
	icon = 'modular_aphelion/modules/vinde/icons/water_cast.dmi'
	icon_state = "rime"

/obj/effect/temp_visual/rift_stream/bridge
	icon = 'modular_aphelion/modules/vinde/icons/charge_cast.dmi'
	icon_state = "spark"
	duration = 1.4 SECONDS

/obj/effect/temp_visual/rift_stream/stone
	icon = 'modular_aphelion/modules/vinde/icons/earth_cast.dmi'
	icon_state = "stone"
	duration = 0.8 SECONDS

/obj/effect/temp_visual/rift_stream/guide
	icon = 'modular_aphelion/modules/vinde/icons/guide_cast.dmi'
	icon_state = "mind"
	duration = 1 SECONDS
