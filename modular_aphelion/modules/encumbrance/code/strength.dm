/**
 * Returns this mob's strength.
 *
 * STUB: the strength stat does not exist yet, so every mob has STRENGTH_DEFAULT. Replace the body when stats land;
 * everything that scales with strength reads it through here.
 */
/mob/living/proc/get_strength()
	return STRENGTH_DEFAULT

/**
 * Returns how much carry weight this mob holds before encumbrance slows it.
 */
/mob/living/proc/get_carry_capacity()
	return get_strength() * CARRY_CAPACITY_PER_STRENGTH
