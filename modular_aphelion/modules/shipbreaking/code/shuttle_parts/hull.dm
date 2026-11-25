/obj/structure/hull_plating
	abstract_type = /obj/structure/hull_plating
	icon = 'modular_aphelion/modules/shipbreaking/icons/turfs/walls_misc.dmi'
	density = TRUE
	anchored = FALSE
	drag_slowdown = 1.5
	inertia_force_weight = 2
	/// How much damage we do when we fall on or crash into someone
	var/crush_damage = 40

/obj/structure/hull_plating/Initialize(mapload)
	. = ..()
	ADD_TRAIT(src, TRAIT_RECYCLE_LIKE_ITEM, TRAIT_GENERIC)
	AddElement(/datum/element/falling_hazard, damage = crush_damage, wound_bonus = 20, hardhat_safety = FALSE, crushes = TRUE, impact_sound = 'sound/effects/bang.ogg')

/obj/structure/hull_plating/throw_impact(atom/hit_atom, datum/thrownthing/throwingdatum)
	if(isliving(hit_atom))
		fall_and_crush(get_turf(hit_atom), crush_damage, paralyze_time = 4 SECONDS, rotation = 0)
	return ..()

/obj/structure/hull_plating/handle_deconstruct(disassembled)
	if(obj_flags & NO_DEBRIS_AFTER_DECONSTRUCTION)
		return

/obj/structure/hull_plating/nanocarbon
	name = "nanocarbon panels"
	desc = "A large section of nanocarbon hull that has been cut free, and has considerable mass."
	icon_state = "nanocarbon-2"
	custom_materials = list(
		/datum/material/nanocarbon = SHEET_MATERIAL_AMOUNT * 3,
	)
	crush_damage = 50
	color = COLOR_SILVER

/obj/structure/hull_plating/nanocarbon/ex_act(severity, target)
	var/atom/shard_location = drop_location()
	. = ..()
	if(. && severity >= EXPLODE_HEAVY)
		scatter_nanocarbon_shards(shard_location, 2, color)

/obj/structure/hull_plating/nanocarbon/floor
	name = "nanocarbon panel"
	desc = "A section of nanocarbon hull that has been cut free, and has considerable mass."
	icon_state = "nanocarbon-1"
	custom_materials = list(
		/datum/material/nanocarbon = SHEET_MATERIAL_AMOUNT * 1,
	)

/obj/structure/hull_plating/gold_foil
	name = "roll of gold foil"
	desc = "An industrial scale roll of gold foil, presumably peeled off the nearest ship."
	icon_state = "gold_foil"
	custom_materials = list(
		/datum/material/gold = SHEET_MATERIAL_AMOUNT * 3,
	)

/obj/structure/hull_plating/silver_foil
	name = "roll of silver foil"
	desc = "An industrial scale roll of silver foil, presumably peeled off the nearest ship."
	icon_state = "silver_foil"
	custom_materials = list(
		/datum/material/silver = SHEET_MATERIAL_AMOUNT * 3,
	)

/obj/structure/hull_plating/plastamic_sheets
	name = "plastimic panels"
	desc = "Panels of a complicated plastic compound used to clad the interiors of ships."
	icon_state = "plastic_1"
	base_icon_state = "plastic"
	custom_materials = list(
		/datum/material/plastic = SHEET_MATERIAL_AMOUNT * 3,
		/datum/material/glass = SHEET_MATERIAL_AMOUNT * 1,
	)

/obj/structure/hull_plating/plastamic_sheets/Initialize(mapload)
	. = ..()
	icon_state = "[base_icon_state]_[rand(1, 3)]"
	update_appearance(UPDATE_ICON_STATE)

/obj/structure/hull_plating/armor_panels
	name = "armor panels"
	desc = "High grade armor panels used to protect the exteriors of ships from anything between asteroid impacts \
		to gunfire."
	icon_state = "armor_1"
	base_icon_state = "armor"
	custom_materials = list(
		/datum/material/alloy/plastitanium = SHEET_MATERIAL_AMOUNT * 3,
	)

/obj/structure/hull_plating/armor_panels/Initialize(mapload)
	. = ..()
	icon_state = "[base_icon_state]_[rand(1, 3)]"
	update_appearance(UPDATE_ICON_STATE)

/obj/structure/hull_plating/aluminum
	name = "aluminum panels"
	desc = "A large section of aluminum hull that has been cut free, and has considerable mass."
	icon_state = "aluminum-2"
	custom_materials = list(
		/datum/material/aluminum = SHEET_MATERIAL_AMOUNT * 2,
	)

/obj/structure/hull_plating/aluminum/floor
	name = "aluminum panel"
	desc = "A section of aluminum hull that has been cut free, and has considerable mass."
	icon_state = "aluminum-1"
	custom_materials = list(
		/datum/material/aluminum = SHEET_MATERIAL_AMOUNT,
	)
