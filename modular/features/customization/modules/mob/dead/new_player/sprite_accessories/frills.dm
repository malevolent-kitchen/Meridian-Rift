/datum/sprite_accessory/frills
	key = FEATURE_FRILLS
	default_color = DEFAULT_SECONDARY
	organ_type = /obj/item/organ/frills

/datum/sprite_accessory/frills/is_hidden(mob/living/carbon/human/human, datum/bodypart_overlay/mutant/bodypart_overlay)
	return (human.head?.flags_inv & HIDEEARS) || human.try_hide_mutant_parts?[key] || LEWD_ITEM_HIDES_PARTS(human, TRUE, TRUE)

/datum/sprite_accessory/frills/none
	name = SPRITE_ACCESSORY_NONE
	icon_state = "none"
	factual = FALSE
	natural_spawn = FALSE

/datum/sprite_accessory/frills/divinity
	name = "Divinity"
	icon_state = "divinity"
	icon = 'modular/features/customization/icons/mob/sprite_accessory/frills.dmi'

/datum/sprite_accessory/frills/horns
	name = "Horns"
	icon_state = "horns"
	icon = 'modular/features/customization/icons/mob/sprite_accessory/frills.dmi'

/datum/sprite_accessory/frills/hornsdouble
	name = "Horns Double"
	icon_state = "hornsdouble"
	icon = 'modular/features/customization/icons/mob/sprite_accessory/frills.dmi'

/datum/sprite_accessory/frills/big
	name = "Big"
	icon_state = "big"
	icon = 'modular/features/customization/icons/mob/sprite_accessory/frills.dmi'

/datum/sprite_accessory/frills/cobrahood
	name = "Cobra Hood"
	icon_state = "cobrahood"
	icon = 'modular/features/customization/icons/mob/sprite_accessory/frills.dmi'
	color_src = USE_MATRIXED_COLORS

/datum/sprite_accessory/frills/cobrahoodears
	name = "Cobra Hood (Ears)"
	icon_state = "cobraears"
	icon = 'modular/features/customization/icons/mob/sprite_accessory/frills.dmi'
	color_src = USE_MATRIXED_COLORS

/datum/sprite_accessory/frills/neckfrills
	name = "Neck Frills"
	icon_state = "neck"
	icon = 'modular/features/customization/icons/mob/sprite_accessory/frills.dmi'

/datum/sprite_accessory/frills/neckfrillsfuller
	name = "Neck Frills (Fuller)"
	icon_state = "neckfull"
	icon = 'modular/features/customization/icons/mob/sprite_accessory/frills.dmi'

/datum/sprite_accessory/frills/split
	name = "Split"
	icon_state = "split"
	icon = 'modular/features/customization/icons/mob/sprite_accessory/frills.dmi'
