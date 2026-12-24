/area/christmas_planet/lodge/guesthouse
	name = "Snowbell Lodge"

/area/christmas_planet/lodge/guesthouse/bedroom
	name = "Snowbell Lodge Guest Room"
	base_lighting_alpha = 145

/area/christmas_planet/lodge/guesthouse/bathroom
	name = "Snowbell Lodge Bathroom"

// Use the tier 4 boards without the emagged dispensers. Keep their infinite cells out of salvage.
/obj/machinery/chem_dispenser/drinks/baking_lodge
	circuit = /obj/item/circuitboard/machine/chem_dispenser/drinks/fullupgrade/baking_lodge
	upgrade_reagents = list()
	use_power = NO_POWER_USE
	obj_flags = parent_type::obj_flags | NO_DEBRIS_AFTER_DECONSTRUCTION

/obj/machinery/chem_dispenser/drinks/beer/baking_lodge
	circuit = /obj/item/circuitboard/machine/chem_dispenser/drinks/beer/fullupgrade/baking_lodge
	use_power = NO_POWER_USE
	obj_flags = parent_type::obj_flags | NO_DEBRIS_AFTER_DECONSTRUCTION

/obj/item/circuitboard/machine/chem_dispenser/drinks/fullupgrade/baking_lodge
	build_path = /obj/machinery/chem_dispenser/drinks/baking_lodge
	def_components = list(/obj/item/stock_parts/power_store/cell/bluespace = /obj/item/stock_parts/power_store/cell/infinite)

/obj/item/circuitboard/machine/chem_dispenser/drinks/beer/fullupgrade/baking_lodge
	build_path = /obj/machinery/chem_dispenser/drinks/beer/baking_lodge
	def_components = list(/obj/item/stock_parts/power_store/cell/bluespace = /obj/item/stock_parts/power_store/cell/infinite)

/// Map with dir pointing into the room. Each door has its own inside latch.
/obj/structure/mineral_door/wood/christmas_planet
	name = "guest room door"
	desc = "A heavy pine door with a brass privacy latch."
	interaction_flags_click = FORBID_TELEKINESIS_REACH
	/// Opening the door releases the latch for the next guest.
	var/latched = FALSE

/obj/structure/mineral_door/wood/christmas_planet/Initialize(mapload)
	. = ..()
	register_context()

/obj/structure/mineral_door/wood/christmas_planet/examine(mob/user)
	. = ..()
	. += span_notice("The door is [latched ? "locked" : "unlocked"]. <b>Alt-click</b> the closed door from inside to toggle the latch. Opening it from inside releases the latch.")

/obj/structure/mineral_door/wood/christmas_planet/update_overlays()
	. = ..()
	if(latched)
		var/mutable_appearance/padlock = mutable_appearance('icons/mob/actions/actions_revenant.dmi', "locked")
		// Recolor the red outline to brass.
		padlock.color = list(1, 0.8, 0.4, 0, 0, 0, 0, 0, 0)
		padlock.transform = matrix().Scale(0.5)
		. += padlock

/obj/structure/mineral_door/wood/christmas_planet/proc/room_side(atom/user)
	return IN_GIVEN_RANGE(src, user, 1) && (get_dir(src, user) & dir)

/obj/structure/mineral_door/wood/christmas_planet/add_context(atom/source, list/context, obj/item/held_item, mob/user)
	. = ..()
	if(anchored && !door_opened && !isSwitchingStates && room_side(user))
		context[SCREENTIP_CONTEXT_ALT_LMB] = latched ? "Unlock" : "Lock"
		return CONTEXTUAL_SCREENTIP_SET

/obj/structure/mineral_door/wood/christmas_planet/click_alt(mob/user)
	if(!isliving(user) || !anchored || isSwitchingStates)
		return NONE
	if(!room_side(user))
		to_chat(user, span_notice("The latch is on the inside."))
		return CLICK_ACTION_BLOCKING
	if(door_opened)
		to_chat(user, span_notice("Close the door before setting the latch."))
		return CLICK_ACTION_BLOCKING
	latched = !latched
	playsound(src, 'sound/machines/locktoggle.ogg', 35, TRUE)
	update_appearance(UPDATE_OVERLAYS)
	return CLICK_ACTION_SUCCESS

// Hand, item, silicon and bump interactions all go through this check.
/obj/structure/mineral_door/wood/christmas_planet/TryToSwitchState(atom/user)
	if(latched && !room_side(user))
		return
	return ..()

// Only release the latch once the parent has accepted an actual opening.
/obj/structure/mineral_door/wood/christmas_planet/Open()
	if(latched)
		latched = FALSE
		update_appearance(UPDATE_OVERLAYS)
	return ..()

/obj/effect/decal/christmas_picnic
	name = "tartan picnic blanket"
	icon = 'modular_aphelion/modules/christmas_planet/icons/picnic.dmi'
	icon_state = "blanket"
	pixel_x = -32
	pixel_y = -32
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/// Tall items on the north counter overlap the sill.
/obj/structure/window/reinforced/fulltile/baking_lodge
	layer = BELOW_OBJ_LAYER

/obj/structure/table/wood/baking_lodge
	name = "pine kitchen counter"
	desc = "A smooth wooden worktop with drawers underneath. Right-click to open a drawer or put something away."
	can_flip = FALSE

/obj/structure/table/wood/baking_lodge/Initialize(mapload, obj/structure/table_frame/frame_used, obj/item/stack/stack_used)
	. = ..()
	create_storage(max_slots = 6, max_specific_storage = WEIGHT_CLASS_NORMAL, max_total_storage = 12)
	atom_storage.insert_on_attack = FALSE

/obj/structure/table/wood/baking_lodge/set_smoothed_icon_state(new_junction)
	. = ..()
	update_appearance(UPDATE_OVERLAYS)

/obj/structure/table/wood/baking_lodge/update_overlays()
	. = ..()
	if(smoothing_junction & SOUTH_JUNCTION)
		return

	// The wood tabletop's front lip ends three pixels inside each exposed edge.
	var/left_inset = (smoothing_junction & WEST_JUNCTION) ? 0 : 3
	var/right_inset = (smoothing_junction & EAST_JUNCTION) ? 0 : 3
	var/width = 32 - left_inset - right_inset
	var/static/list/fronts = list()
	var/key = "[dir]-[width]"
	if(!fronts[key])
		var/icon/face = icon('modular_nova/modules/aesthetics/stationobjs/stationobjs.dmi', "dresser")
		if(dir == SOUTH)
			face.Crop(5, 4, 29, 19)
		else
			face.Crop(5, 21, 29, 27)
		face.Scale(width, 16)
		fronts[key] = face
	var/mutable_appearance/front = mutable_appearance(fronts[key])
	front.pixel_x = left_inset
	front.pixel_y = -11
	. += front

/obj/structure/table/wood/baking_lodge/item_interaction_secondary(mob/living/user, obj/item/tool, list/modifiers)
	return atom_storage.item_interact_insert(user, tool)

/obj/structure/sink/kitchen/baking_lodge
	pixel_z = -7

/obj/structure/sink/kitchen/baking_lodge/Initialize(mapload)
	. = ..()
	// The drainpipe runs inside the cabinet.
	var/icon/basin = icon(icon, icon_state)
	basin.DrawBox(null, 1, 1, 32, 17)
	icon = basin

/obj/item/snowman_decorations
	name = "snowman dressing kit"
	desc = "Do you want to build a snowman? Snow not included."
	icon = 'modular_aphelion/modules/christmas_planet/icons/garden.dmi'
	icon_state = "basket"
	w_class = WEIGHT_CLASS_SMALL

/obj/item/snowman_decorations/interact_with_atom(atom/interacting_with, mob/living/user, list/modifiers)
	if(interacting_with.type != /obj/structure/statue/snow/snowman)
		return ..()
	var/obj/structure/statue/snow/snowman/figure = interacting_with
	var/list/outfits = list("caroler", "reindeer", "cat", "king")
	var/current = outfits.Find(figure.icon_state)
	if(current == length(outfits))
		figure.icon = initial(figure.icon)
		figure.icon_state = initial(figure.icon_state)
	else
		figure.icon = icon
		figure.icon_state = outfits[current + 1]
	return ITEM_INTERACT_SUCCESS
