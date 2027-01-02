// Which lists show their styles as pictures, and how each is framed: the way the body faces, then the view's left, bottom,
// width and height in the body's own pixels. With them, what the character has to wear or take off for the style to show.

/datum/preference/choiced/mutant_choice
	style_sheet = /datum/asset/spritesheet_batched/part_styles

/datum/preference/choiced/mutant_choice/tail
	style_view = list(NORTH, 1, 1, 32, 32)

/datum/preference/choiced/mutant_choice/wings
	style_view = list(NORTH, 1, 1, 32, 32)

/datum/preference/choiced/mutant_choice/neck_acc
	style_view = list(NORTH, 1, 1, 32, 32)

/datum/preference/choiced/mutant_choice/taur
	style_view = list(EAST, -15, 1, 48, 32)

/datum/preference/choiced/mutant_choice/horns
	style_view = list(SOUTH, 1, 9, 32, 32)

/datum/preference/choiced/mutant_choice/ears
	style_view = list(SOUTH, 1, 9, 32, 32)

/datum/preference/choiced/mutant_choice/caps
	style_view = list(SOUTH, 1, 9, 32, 32)

/datum/preference/choiced/mutant_choice/head_acc
	style_view = list(SOUTH, 1, 9, 32, 32)

/datum/preference/choiced/mutant_choice/snout
	style_view = list(EAST, 9, 16, 17, 17)

/datum/preference/choiced/mutant_choice/frills
	style_view = list(SOUTH, 6, 13, 22, 22)

/datum/preference/choiced/mutant_choice/moth_antennae
	style_view = list(SOUTH, 6, 13, 22, 22)

/datum/preference/choiced/mutant_choice/synth_antenna
	style_view = list(SOUTH, 6, 13, 22, 22)

/datum/preference/choiced/mutant_choice/skrell_hair
	style_view = list(SOUTH, 6, 11, 22, 22)

/datum/preference/choiced/mutant_choice/fluff
	style_view = list(SOUTH, 6, 9, 22, 22)

/datum/preference/choiced/mutant_choice/spines
	style_view = list(EAST, 4, 11, 22, 22)

/datum/preference/choiced/mutant_choice/xenohead
	style_view = list(EAST, 4, 13, 22, 22)

/datum/preference/choiced/mutant_choice/xenodorsal
	style_view = list(NORTH, 6, 9, 22, 22)

/datum/preference/choiced/hairstyle
	style_sheet = /datum/asset/spritesheet_batched/part_styles
	style_view = list(SOUTH, 6, 12, 22, 22)
	restyles = TRUE

/datum/preference/choiced/hairstyle/get_style(name)
	return SSaccessories.hairstyles_list[name]

/datum/preference/choiced/facial_hairstyle
	style_sheet = /datum/asset/spritesheet_batched/part_styles
	style_view = list(SOUTH, 8, 15, 17, 17)
	restyles = TRUE

/datum/preference/choiced/facial_hairstyle/get_style(name)
	return SSaccessories.facial_hairstyles_list[name]

/datum/preference/choiced/body_hair
	style_sheet = /datum/asset/spritesheet_batched/part_styles
	style_view = list(SOUTH, 6, 7, 22, 22)
	style_area = CHEST

/datum/preference/choiced/body_hair/get_style(name)
	return SSaccessories.sprite_accessories[feature_key][name]

/datum/preference/choiced/body_hair/pubes
	style_sheet = /datum/asset/spritesheet_batched/part_styles/erp
	style_view = list(SOUTH, 6, 1, 22, 22)
	style_outfit = PREVIEW_PREF_NAKED

/datum/preference/choiced/genital
	style_sheet = /datum/asset/spritesheet_batched/part_styles/erp
	style_outfit = PREVIEW_PREF_NAKED

/datum/preference/choiced/genital/butt
	style_view = list(NORTH, 1, 1, 32, 32)

/datum/preference/choiced/genital/vagina
	style_view = list(SOUTH, 6, 1, 22, 22)

// The game draws neither on the body.
/datum/preference/choiced/genital/womb
	style_sheet = null

/datum/preference/choiced/genital/anus
	style_sheet = null

/datum/preference/choiced/penis_sheath
	style_sheet = /datum/asset/spritesheet_batched/part_styles/erp
	style_view = list(SOUTH, 6, 1, 22, 22)
	style_outfit = PREVIEW_PREF_NAKED

/datum/preference/choiced/penis_sheath/get_style(name)
	return SSaccessories.sprite_accessories[FEATURE_SHEATH][name]

/datum/preference/choiced/underwear
	style_area = GROIN
	restyles = TRUE

/datum/preference/choiced/undershirt
	style_area = CHEST
	restyles = TRUE

/datum/preference/choiced/bra
	style_area = CHEST
	restyles = TRUE

/datum/preference/choiced/socks
	style_area = LEGS | FEET
	restyles = TRUE

/datum/preference/choiced/jumpsuit
	style_outfit = PREVIEW_PREF_JOB

/datum/preference/choiced/backpack
	style_outfit = PREVIEW_PREF_JOB
