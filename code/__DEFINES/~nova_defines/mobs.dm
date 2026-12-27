#define BLOOD_VOLUME_OVERSIZED 1120

#define PULL_OVERSIZED_SLOWDOWN 2

#define HUMAN_HEALTH_MODIFIER 1.35

#define HUMAN_MAXHEALTH MAX_LIVING_HEALTH * HUMAN_HEALTH_MODIFIER

#define UNDERWEAR_HIDE_SOCKS (1<<0)
#define UNDERWEAR_HIDE_SHIRT (1<<1)
#define UNDERWEAR_HIDE_UNDIES (1<<2)
#define UNDERWEAR_HIDE_BRA (1<<3)
#define UNDERWEAR_HIDE_ALL (UNDERWEAR_HIDE_SOCKS | UNDERWEAR_HIDE_SHIRT | UNDERWEAR_HIDE_UNDIES | UNDERWEAR_HIDE_BRA)

#define ICON_KEY_DIGI "digi"

/// The species always has digitigrade legs. See /datum/species/var/digitigrade_customization
#define DIGITIGRADE_FORCED 2

///Defines for icons used for modular bodyparts, created to make it easier to relocate the module or files if necessary.
#define BODYPART_ICON_HUMAN 'modular/features/bodyparts/icons/human_parts_greyscale.dmi'
#define BODYPART_ICON_HUMANOID 'modular/features/bodyparts/icons/humanoid_parts_greyscale.dmi'
#define BODYPART_ICON_MAMMAL 'modular/features/bodyparts/icons/mammal_parts_greyscale.dmi'
#define BODYPART_ICON_AKULA 'modular/features/bodyparts/icons/akula_parts_greyscale.dmi'
#define BODYPART_ICON_AQUATIC 'modular/features/bodyparts/icons/aquatic_parts_greyscale.dmi'
#define BODYPART_ICON_GHOUL 'modular/features/bodyparts/icons/ghoul_bodyparts.dmi'
#define BODYPART_ICON_INSECT 'modular/features/bodyparts/icons/insect_parts_greyscale.dmi'
#define BODYPART_ICON_LIZARD 'modular/features/bodyparts/icons/lizard_parts_greyscale.dmi'
#define BODYPART_ICON_MOTH 'modular/features/bodyparts/icons/moth_parts_greyscale.dmi'
#define BODYPART_ICON_ROUNDSTARTSLIME 'modular/features/bodyparts/icons/slime_parts_greyscale.dmi'
#define BODYPART_ICON_SKRELL 'modular/features/bodyparts/icons/skrell_parts_greyscale.dmi'
#define BODYPART_ICON_TAUR 'modular/features/bodyparts/icons/taur_invisible_legs.dmi'
#define BODYPART_ICON_TESHARI 'modular/features/bodyparts/icons/teshari_parts_greyscale.dmi'
#define BODYPART_ICON_VOX 'modular/features/bodyparts/icons/vox_parts_greyscale.dmi'
#define BODYPART_ICON_XENO 'modular/features/bodyparts/icons/xeno_parts_greyscale.dmi'
#define BODYPART_ICON_SYNTHMAMMAL 'modular/features/bodyparts/icons/synthmammal_parts_greyscale.dmi'
#define BODYPART_ICON_IPC 'modular/features/bodyparts/icons/ipc_parts.dmi'
#define BODYPART_ICON_SYNTHLIZARD 'modular/features/bodyparts/icons/synthliz_parts_greyscale.dmi'
#define BODYPART_ICON_SNAIL 'modular/features/bodyparts/icons/snail_parts_greyscale.dmi'
#define BODYPART_ICON_RAMATAE 'modular/features/bodyparts/icons/ramatae_parts_greyscale.dmi'
#define BODYPART_ICON_INSECTOID 'modular/features/bodyparts/icons/insectoid_parts_greyscale.dmi'
///Defines for special modular bodypart variants, like harpy legs.
#define BODYPART_ICON_HARPY 'modular/features/bodyparts/icons/bespoke/harpy_parts_greyscale.dmi'
#define BODYPART_ICON_HARPY_HUMAN 'modular/features/bodyparts/icons/bespoke/harpy_parts_skintone.dmi'
#define BODYPART_ICON_HUMAN_CRITTER 'modular/features/bodyparts/icons/bespoke/mutant_parts_skintone.dmi'

/// Worn icon rendering macros and defines
/// Should do nothing with the icon.
#define TAUR_VARIATION_NONE 0
/// Should crop the bottom half off this clothing icon
#define TAUR_VARIATION_CROP 1
/// Should generate a big legs mask for this clothing icon
#define TAUR_VARIATION_BIG_LEGS 2

/// Derives which taur handling applies for ITEM on a SHAPE-shaped wearer.
/// SHAPE should have taur bits pre-masked if the rendered file is already taur-fitted.
#define GET_TAUR_VARIATION(ITEM, SHAPE) ( \
	((SHAPE) & BODYSHAPE_TAUR_BIG_LEGS_ALL) ? ( \
		(((ITEM).supports_variations_flags & CLOTHING_BIG_LEGS_MASK) && !((ITEM).supports_variations_flags & CLOTHING_BIG_LEGS_VARIATION)) \
			? TAUR_VARIATION_BIG_LEGS \
			: TAUR_VARIATION_NONE \
	) : ( \
		(((SHAPE) & BODYSHAPE_TAUR) && (ITEM).gets_cropped_on_taurs) \
			? TAUR_VARIATION_CROP \
			: TAUR_VARIATION_NONE \
	) \
)
