/// Strength every mob has until the stat system exists. See /mob/living/proc/get_strength().
#define STRENGTH_DEFAULT 10
/// Carry capacity per point of strength.
#define CARRY_CAPACITY_PER_STRENGTH 6
/// Carry weight of sub-cell items such as pills, cigarettes and paper.
#define CARRY_WEIGHT_NEGLIGIBLE 0.05
/// Carry weight of very small items such as ammo casings, bulbs and seeds.
#define CARRY_WEIGHT_TRACE 0.1

/// Load-to-capacity ratios above which each encumbrance tier applies.
#define ENCUMBRANCE_TIER_1_RATIO 1
#define ENCUMBRANCE_TIER_2_RATIO 1.25
#define ENCUMBRANCE_TIER_3_RATIO 1.5
#define ENCUMBRANCE_TIER_4_RATIO 2
/// Movement slowdown for each encumbrance tier.
#define ENCUMBRANCE_TIER_1_SLOWDOWN 0.25
#define ENCUMBRANCE_TIER_2_SLOWDOWN 0.5
#define ENCUMBRANCE_TIER_3_SLOWDOWN 1
#define ENCUMBRANCE_TIER_4_SLOWDOWN 2
/// Matches how TRAIT_STURDY_FRAME scales equipment slowdown.
#define ENCUMBRANCE_STURDY_FRAME_MULTIPLIER 0.2

/// Worn clothing slots. Items in them count only for what they store; armour already pays through its own slowdown.
#define ENCUMBRANCE_CLOTHING_SLOTS (ITEM_SLOT_ICLOTHING|ITEM_SLOT_OCLOTHING|ITEM_SLOT_FEET|ITEM_SLOT_GLOVES|ITEM_SLOT_HEAD|ITEM_SLOT_MASK|ITEM_SLOT_EYES|ITEM_SLOT_EARS|ITEM_SLOT_NECK|ITEM_SLOT_ID)

#define ALERT_ENCUMBERED "encumbered"

/// Sent to a living mob when something nested in the storage it carries changes: ()
#define COMSIG_LIVING_CARRIED_LOAD_CHANGED "living_carried_load_changed"
