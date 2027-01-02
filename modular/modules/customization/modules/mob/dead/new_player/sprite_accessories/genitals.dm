/// The alternative `dimension_x` to use if it's a taur.
#define TAUR_DIMENSION_X 64

/datum/sprite_accessory/genital
	/// The name that shows in examine descriptions and such, if you want it to be different from the name of the sprite accessory
	var/display_name
	var/associated_organ_slot
	/// If true, then there should be a variant in the icon file that's slightly pinkier to match human base colors.
	var/has_skintone_shading = FALSE
	///Where the genital is on the body. If clothing doesn't cover it, it shows up!
	var/genital_location = GROIN
	/// The biggest size that this sprite accessory goes up to (used for icon_state)
	var/max_sprite_size_affix
	/// The biggest size that this sprite accessory goes up to for the skintone version (used for icon_state)
	var/skintone_max_sprite_size_affix
	/// Icon to render from instead, for a taur with taur mode enabled. Null if this accessory has no taur art.
	var/icon/taur_icon
	/// Size cap to use instead of max_sprite_size_affix while rendering from taur_icon (the taur sheet may not cover the same size range).
	var/taur_max_sprite_size_affix
	/// icon_state to use instead of icon_state while rendering from taur_icon, for cases where the taur sheet names it differently. Null means use icon_state as-is.
	var/taur_icon_state

/// Whether this accessory should currently render from taur_icon for the given mob.
/datum/sprite_accessory/genital/proc/uses_taur_sprite(mob/living/carbon/human/target_mob)
	if(!taur_icon)
		return FALSE

	var/taur_mode = target_mob?.get_taur_mode()
	if(!taur_mode || !target_mob.dna.features["penis_taur_mode"] || taur_mode & BODYSHAPE_TAUR_SNAKE)
		return FALSE

	return TRUE

/datum/sprite_accessory/genital/get_special_icon(mob/living/carbon/human/target_mob, datum/bodypart_overlay/mutant/bodypart_overlay)
	if(!uses_taur_sprite(target_mob))
		return icon

	return taur_icon

/datum/sprite_accessory/genital/get_special_x_dimension(mob/living/carbon/human/target_mob)
	if(!uses_taur_sprite(target_mob))
		return dimension_x

	return TAUR_DIMENSION_X

/**
 * Hides the genital as its visibility preference says. The overlay drawing it asks with itself as `bodypart_overlay`, and
 * examine without one: a genital that shapes the body draws under the underclothes examine reads as covering it
 * (/obj/item/organ/genital/proc/hidden_by_clothing()).
 */
/datum/sprite_accessory/genital/is_hidden(mob/living/carbon/human/target_mob, datum/bodypart_overlay/mutant/bodypart_overlay)
	// get_organ_slot(), read from the slot list itself: this runs for every genital on every body update.
	var/obj/item/organ/genital/badonkers = target_mob?.organs_slot?[associated_organ_slot]
	if(!badonkers)
		return TRUE

	switch(badonkers.visibility_preference)
		if(GENITAL_HIDDEN_BY_CLOTHES)
			// Single source of coverage truth, shared with is_exposed() - render. Examine follows is_exposed() too, and
			// describes a genital shown over its clothing like a bare one
			return badonkers.hidden_by_clothing(target_mob, !isnull(bodypart_overlay)) && (bodypart_overlay || !badonkers.is_shown_over_clothing())
		if(GENITAL_CUSTOM)
			// get_effective_layer_mode(), inline: any custom layer but the normal one draws over clothing.
			var/datum/bodypart_overlay/mutant/genital/overlay = badonkers.bodypart_overlay
			var/layer_mode = overlay?.layer_mode
			if(layer_mode && layer_mode != GENITAL_LAYER_NORMAL)
				return FALSE
			return badonkers.hidden_by_clothing(target_mob, !isnull(bodypart_overlay)) && (bodypart_overlay || !badonkers.is_shown_over_clothing())
	//If not hidden-by-clothes or custom, it defaults to always hidden
	return TRUE

/datum/sprite_accessory/genital/get_sprite_suffix()
	return "[icon_state]_[max_sprite_size_affix]"

/datum/sprite_accessory/genital/penis
	icon = 'modular/modules/customization/icons/mob/sprite_accessory/genitals/penis_onmob.dmi'
	organ_type = /obj/item/organ/genital/penis
	associated_organ_slot = ORGAN_SLOT_PENIS
	key = FEATURE_PENIS
	color_src = USE_MATRIXED_COLORS
	always_color_customizable = TRUE
	center = TRUE
	special_x_dimension = TRUE
	max_sprite_size_affix = 7
	var/can_have_sheath = TRUE

/datum/sprite_accessory/genital/penis/get_sprite_suffix()
	return "[icon_state]_[max_sprite_size_affix]_0" // flaccid variant of the largest size

/datum/sprite_accessory/genital/penis/none
	icon_state = "none"
	name = SPRITE_ACCESSORY_NONE
	factual = FALSE
	natural_spawn = FALSE
	color_src = null

/datum/sprite_accessory/genital/penis/human
	icon_state = "human"
	name = "Human"
	color_src = USE_ONE_COLOR
	default_color = DEFAULT_SKIN_OR_PRIMARY
	has_skintone_shading = TRUE
	can_have_sheath = FALSE

/datum/sprite_accessory/genital/penis/human/alt
	name = parent_type::name + " (Alt)"
	display_name = parent_type::name
	icon = PENIS_ICON_ALT
	icon_state = parent_type::icon_state + "_alt"
	max_sprite_size_affix = 5
	skintone_max_sprite_size_affix = 4

/datum/sprite_accessory/genital/penis/nondescript
	display_name = ""
	icon_state = "nondescript"
	name = "Nondescript"
	has_skintone_shading = TRUE

/datum/sprite_accessory/genital/penis/nondescript/alt
	name = parent_type::name + " (Alt)"
	icon = PENIS_ICON_ALT
	icon_state = parent_type::icon_state + "_alt"
	has_skintone_shading = FALSE
	max_sprite_size_affix = 4

/datum/sprite_accessory/genital/penis/knotted
	icon_state = "knotted"
	name = "Knotted"
	has_skintone_shading = TRUE
	taur_icon = PENIS_ICON_TAUR
	taur_max_sprite_size_affix = 4

/datum/sprite_accessory/genital/penis/knotted/alt
	name = parent_type::name + " (Alt)"
	display_name = parent_type::name
	icon = PENIS_ICON_ALT
	icon_state = parent_type::icon_state + "_alt"
	has_skintone_shading = FALSE
	max_sprite_size_affix = 5
	taur_icon_state = parent_type::icon_state

/datum/sprite_accessory/genital/penis/flared
	icon_state = "flared"
	name = "Flared"
	has_skintone_shading = TRUE
	taur_icon = PENIS_ICON_TAUR
	taur_max_sprite_size_affix = 4

/datum/sprite_accessory/genital/penis/flared/alt
	name = parent_type::name + " (Alt)"
	display_name = parent_type::name
	icon = PENIS_ICON_ALT
	icon_state = parent_type::icon_state + "_alt"
	has_skintone_shading = FALSE
	max_sprite_size_affix = 5
	taur_icon_state = parent_type::icon_state

/datum/sprite_accessory/genital/penis/barbknot
	icon_state = "barbknot"
	name = "Barbed, Knotted"
	has_skintone_shading = TRUE
	taur_icon = PENIS_ICON_TAUR
	taur_max_sprite_size_affix = 4

/datum/sprite_accessory/genital/penis/barbknot/alt
	name = parent_type::name + " (Alt)"
	display_name = parent_type::name
	icon = PENIS_ICON_ALT
	icon_state = parent_type::icon_state + "_alt"
	has_skintone_shading = FALSE
	max_sprite_size_affix = 5
	taur_icon_state = parent_type::icon_state

/datum/sprite_accessory/genital/penis/tapered
	icon_state = "tapered"
	name = "Tapered"
	has_skintone_shading = TRUE
	taur_icon = PENIS_ICON_TAUR
	taur_max_sprite_size_affix = 4

/datum/sprite_accessory/genital/penis/tapered/alt
	name = parent_type::name + " (Alt)"
	display_name = parent_type::name
	icon = PENIS_ICON_ALT
	icon_state = parent_type::icon_state + "_alt"
	has_skintone_shading = FALSE
	max_sprite_size_affix = 5
	taur_icon_state = parent_type::icon_state

/datum/sprite_accessory/genital/penis/tentacle
	icon_state = "tentacle"
	name = "Tentacled"
	has_skintone_shading = TRUE
	taur_icon = PENIS_ICON_TAUR
	taur_max_sprite_size_affix = 4

/datum/sprite_accessory/genital/penis/tentacle/alt
	name = parent_type::name + " (Alt)"
	display_name = parent_type::name
	icon = PENIS_ICON_ALT
	icon_state = parent_type::icon_state + "_alt"
	has_skintone_shading = FALSE
	max_sprite_size_affix = 4
	taur_icon_state = parent_type::icon_state

/datum/sprite_accessory/genital/penis/hemi
	icon_state = "hemi"
	name = "Hemi"
	has_skintone_shading = TRUE

/datum/sprite_accessory/genital/penis/hemi/alt
	name = parent_type::name + " (Alt)"
	display_name = parent_type::name
	icon = PENIS_ICON_ALT
	icon_state = parent_type::icon_state + "_alt"
	has_skintone_shading = FALSE
	max_sprite_size_affix = 5

/datum/sprite_accessory/genital/penis/hemiknot
	icon_state = "hemiknot"
	name = "Knotted Hemi"
	has_skintone_shading = TRUE

/datum/sprite_accessory/genital/penis/hemiknot/alt
	name = parent_type::name + " (Alt)"
	display_name = parent_type::name
	icon = PENIS_ICON_ALT
	icon_state = parent_type::icon_state + "_alt"
	has_skintone_shading = FALSE
	max_sprite_size_affix = 5

/datum/sprite_accessory/genital/breasts
	icon = 'modular/modules/customization/icons/mob/sprite_accessory/genitals/breasts_onmob.dmi'
	organ_type = /obj/item/organ/genital/breasts
	associated_organ_slot = ORGAN_SLOT_BREASTS
	key = FEATURE_BREASTS
	always_color_customizable = TRUE
	default_color = DEFAULT_SKIN_OR_PRIMARY
	has_skintone_shading = TRUE
	genital_location = CHEST
	max_sprite_size_affix = 5
	/// PECS_* flags: muscle shape, big/heavy examine text, and drawn nipples.
	var/pecs_flags = PECS_NIPPLES
	/// Sheet with a bouncing twin of every state in `icon`, drawn instead while the breasts bounce. Null if they can't.
	var/jiggle_icon = BREASTS_ICON_JIGGLE

/datum/sprite_accessory/genital/breasts/get_special_icon(mob/living/carbon/human/target_mob, datum/bodypart_overlay/mutant/genital/breasts/bodypart_overlay)
	return bodypart_overlay?.animation_icon || ..()

// DNA stores these shapes by index. Keep the pec variants in their original order before None.
/datum/sprite_accessory/genital/breasts/pecs
	icon_state = "pecs"
	name = "Pecs"
	max_sprite_size_affix = 0
	natural_spawn = FALSE
	pecs_flags = parent_type::pecs_flags | PECS_SHAPE

/datum/sprite_accessory/genital/breasts/pecs/big
	icon_state = "pecs_big"
	name = "Bigger pecs"
	pecs_flags = parent_type::pecs_flags | PECS_LARGE

/datum/sprite_accessory/genital/breasts/pecs/big/nippleless
	icon_state = "pecs_big_nippleless"
	name = "Bigger pecs (Nippleless)"
	pecs_flags = parent_type::pecs_flags & ~PECS_NIPPLES

/datum/sprite_accessory/genital/breasts/pecs/biggest
	icon_state = "pecs_biggest"
	name = "Biggest pecs"
	pecs_flags = parent_type::pecs_flags | PECS_LARGE

/datum/sprite_accessory/genital/breasts/pecs/biggest/nippleless
	icon_state = "pecs_biggest_nippleless"
	name = "Biggest pecs (Nippleless)"
	pecs_flags = parent_type::pecs_flags & ~PECS_NIPPLES

/datum/sprite_accessory/genital/breasts/pecs/nippleless
	icon_state = "pecs_nippleless"
	name = "Pecs (Nippleless)"
	pecs_flags = parent_type::pecs_flags & ~PECS_NIPPLES

/datum/sprite_accessory/genital/breasts/none
	icon_state = "none"
	name = SPRITE_ACCESSORY_NONE
	factual = FALSE
	natural_spawn = FALSE
	color_src = null
	jiggle_icon = null

/datum/sprite_accessory/genital/breasts/pair
	icon_state = "pair"
	name = "Pair"
	max_sprite_size_affix = 19

/datum/sprite_accessory/genital/breasts/pair/alt
	name = parent_type::name + " (Alt)"
	display_name = parent_type::name
	icon = BREASTS_ICON_ALT
	jiggle_icon = BREASTS_ICON_ALT_JIGGLE
	icon_state = parent_type::icon_state + "_alt"
	color_src = USE_MATRIXED_COLORS

/datum/sprite_accessory/genital/breasts/quad
	icon_state = "quad"
	name = "Quad"

/datum/sprite_accessory/genital/breasts/quad/alt
	name = parent_type::name + " (Alt)"
	display_name = parent_type::name
	icon = BREASTS_ICON_ALT
	jiggle_icon = BREASTS_ICON_ALT_JIGGLE
	icon_state = parent_type::icon_state + "_alt"
	color_src = USE_MATRIXED_COLORS
	max_sprite_size_affix = 19

/datum/sprite_accessory/genital/breasts/sextuple
	icon_state = "sextuple"
	name = "Sextuple"
	max_sprite_size_affix = 15
	skintone_max_sprite_size_affix = 5

/datum/sprite_accessory/genital/breasts/sextuple/alt
	name = parent_type::name + " (Alt)"
	display_name = parent_type::name
	icon = BREASTS_ICON_ALT
	jiggle_icon = BREASTS_ICON_ALT_JIGGLE
	icon_state = parent_type::icon_state + "_alt"
	color_src = USE_MATRIXED_COLORS
	max_sprite_size_affix = 19
	skintone_max_sprite_size_affix = null

/datum/sprite_accessory/genital/sheath
	icon = 'modular/modules/customization/icons/mob/sprite_accessory/genitals/sheath_onmob.dmi'
	key = FEATURE_SHEATH
	feature_key_override = FEATURE_SHEATH
	associated_organ_slot = ORGAN_SLOT_PENIS
	color_src = USE_MATRIXED_COLORS
	always_color_customizable = TRUE
	center = TRUE
	// Needed for taur version
	special_x_dimension = TRUE

/datum/sprite_accessory/genital/sheath/get_sprite_suffix()
	return "[icon_state]_0"

/datum/sprite_accessory/genital/sheath/none
	name = SPRITE_ACCESSORY_NONE
	icon_state = "none"
	factual = FALSE
	natural_spawn = FALSE
	color_src = null

/datum/sprite_accessory/genital/sheath/normal
	name = "Sheath"
	icon_state = "normal"
	taur_icon = 'modular/resources/icons/mob/sprite_accessory/genitals/taur_penis_onmob.dmi'
	taur_icon_state = "sheath"

/datum/sprite_accessory/genital/sheath/slit
	name = "Slit"
	icon_state = "slit"
	taur_icon = PENIS_ICON_TAUR

/datum/sprite_accessory/genital/testicles
	icon = 'modular/resources/icons/mob/sprite_accessory/genitals/testicles_onmob.dmi'
	organ_type = /obj/item/organ/genital/testicles
	associated_organ_slot = ORGAN_SLOT_TESTICLES
	key = FEATURE_TESTICLES
	always_color_customizable = TRUE
	special_x_dimension = TRUE
	center = TRUE
	default_color = DEFAULT_SKIN_OR_PRIMARY
	max_sprite_size_affix = 8
	var/has_size = TRUE

/datum/sprite_accessory/genital/testicles/none
	icon_state = "none"
	name = SPRITE_ACCESSORY_NONE
	factual = FALSE
	natural_spawn = FALSE
	color_src = null

/datum/sprite_accessory/genital/testicles/pair
	name = "Pair"
	icon_state = "pair"
	has_skintone_shading = TRUE
	// taur_testicles_onmob.dmi tops out at pair_6, unlike the normal sheet's pair_8.
	taur_icon = 'modular/modules/customization/icons/mob/sprite_accessory/genitals/taur_testicles_onmob.dmi'
	taur_max_sprite_size_affix = 6

/datum/sprite_accessory/genital/testicles/pair/alt
	name = parent_type::name + " (Alt)"
	display_name = parent_type::name
	icon = TESTICLES_ICON_ALT
	icon_state = parent_type::icon_state + "_alt"
	max_sprite_size_affix = 6

/datum/sprite_accessory/genital/testicles/sheath
	name = "Sheathed Pair"
	icon_state = "sheath"
	has_skintone_shading = TRUE

/datum/sprite_accessory/genital/testicles/sheath/alt
	name = parent_type::name + " (Alt)"
	display_name = parent_type::name
	icon = TESTICLES_ICON_ALT
	icon_state = parent_type::icon_state + "_alt"
	has_skintone_shading = FALSE

/datum/sprite_accessory/genital/testicles/internal
	name = "Internal"
	icon_state = "none"
	color_src = null
	has_size = FALSE

/datum/sprite_accessory/genital/vagina
	icon = 'modular/modules/customization/icons/mob/sprite_accessory/genitals/vagina_onmob.dmi'
	organ_type = /obj/item/organ/genital/vagina
	associated_organ_slot = ORGAN_SLOT_VAGINA
	key = FEATURE_VAGINA
	always_color_customizable = TRUE
	default_color = "#FFCCCC"
	var/alt_aroused = TRUE

/datum/sprite_accessory/genital/vagina/get_sprite_suffix()
	return "[icon_state]_0"

/datum/sprite_accessory/genital/vagina/none
	name = SPRITE_ACCESSORY_NONE
	icon_state = "none"
	factual = FALSE
	natural_spawn = FALSE
	color_src = null

/datum/sprite_accessory/genital/vagina/human
	icon_state = "human"
	name = "Human"

/datum/sprite_accessory/genital/vagina/tentacles
	icon_state = "tentacle"
	name = "Tentacle"

/datum/sprite_accessory/genital/vagina/dentata
	icon_state = "dentata"
	name = "Dentata"

/datum/sprite_accessory/genital/vagina/hairy
	icon_state = "hairy"
	name = "Hairy"
	alt_aroused = FALSE

/datum/sprite_accessory/genital/vagina/spade
	icon_state = "spade"
	name = "Spade"
	alt_aroused = FALSE

/datum/sprite_accessory/genital/vagina/furred
	icon_state = "furred"
	name = "Furred"
	alt_aroused = FALSE

/datum/sprite_accessory/genital/vagina/gaping
	icon_state = "gaping"
	name = "Gaping"

/datum/sprite_accessory/genital/vagina/cloaca
	icon_state = "cloaca"
	name = "Cloaca"

/datum/sprite_accessory/genital/womb
	organ_type = /obj/item/organ/genital/womb
	associated_organ_slot = ORGAN_SLOT_WOMB
	key = FEATURE_WOMB

/datum/sprite_accessory/genital/womb/none
	icon_state = "none"
	name = SPRITE_ACCESSORY_NONE
	factual = FALSE
	natural_spawn = FALSE
	color_src = null

/datum/sprite_accessory/genital/womb/normal
	icon_state = "none"
	name = "Normal"
	color_src = null

/datum/sprite_accessory/genital/anus
	organ_type = /obj/item/organ/genital/anus
	associated_organ_slot = ORGAN_SLOT_ANUS
	key = FEATURE_ANUS

/datum/sprite_accessory/genital/anus/none
	icon_state = "none"
	name = SPRITE_ACCESSORY_NONE
	factual = FALSE
	natural_spawn = FALSE
	color_src = null

/datum/sprite_accessory/genital/anus/normal
	icon_state = "anus"
	name = "Anus"
	color_src = null

/datum/sprite_accessory/genital/anus/donut
	icon = 'modular/modules/customization/icons/mob/sprite_accessory/genitals/anus_onmob.dmi'
	icon_state = "donut"
	name = "Donut"
	color_src = USE_MATRIXED_COLORS
	has_skintone_shading = TRUE
	always_color_customizable = TRUE

/datum/sprite_accessory/genital/anus/squished
	icon = 'modular/modules/customization/icons/mob/sprite_accessory/genitals/anus_onmob.dmi'
	icon_state = "squished"
	name = "Squished"
	color_src = USE_MATRIXED_COLORS
	has_skintone_shading = TRUE
	always_color_customizable = TRUE

// BUTT

/datum/sprite_accessory/genital/butt
	icon = 'modular/modules/customization/icons/mob/sprite_accessory/genitals/butt_onmob.dmi'
	organ_type = /obj/item/organ/genital/butt
	associated_organ_slot = ORGAN_SLOT_BUTT
	key = ORGAN_SLOT_BUTT
	color_src = USE_MATRIXED_COLORS
	always_color_customizable = TRUE
	has_skintone_shading = TRUE
	max_sprite_size_affix = 8

/datum/sprite_accessory/genital/butt/none
	icon_state = "none"
	name = SPRITE_ACCESSORY_NONE
	factual = FALSE
	color_src = null

/datum/sprite_accessory/genital/butt/pair
	icon_state = "pair"
	name = "Pair"

#undef TAUR_DIMENSION_X
