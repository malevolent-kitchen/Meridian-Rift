/datum/unit_test/anomalock_emp/Run()
	var/obj/item/organ/heart/cybernetic/anomalock/heart = EASY_ALLOCATE()
	var/obj/item/assembly/signaler/anomaly/flux/core = EASY_ALLOCATE()
	core.forceMove(heart)
	core.forceMove(run_loc_floor_bottom_left)
	TEST_ASSERT(SEND_SIGNAL(heart, COMSIG_ATOM_PRE_EMP_ACT, 1) & EMP_PROTECT_SELF, "Removing a flux core removed the heart's own protection.")

/// Death can scatter the organs before the brain finishes its life tick.
/datum/unit_test/brain_death_gib/Run()
	var/mob/living/carbon/human/consistent/patient = EASY_ALLOCATE()
	TEST_ASSERT(patient.add_quirk(/datum/quirk/canine_aspect), "Could not add Canidae Traits.")
	var/list/organs = patient.organs.Copy()
	var/list/limbs = patient.bodyparts.Copy()
	var/obj/item/organ/brain/brain = patient.get_organ_slot(ORGAN_SLOT_BRAIN)
	RegisterSignal(patient, COMSIG_ATOM_EXPLODE, PROC_REF(cancel_blast))
	patient.dna.add_mutation(/datum/mutation/martyrdom, "TEST")
	TEST_ASSERT(patient.dna.check_mutation(/datum/mutation/martyrdom), "Could not apply Internal Martyrdom.")
	brain.damage = BRAIN_DAMAGE_DEATH
	brain.on_life(0)
	TEST_ASSERT(QDELETED(patient), "Brain death should have triggered gibbing.")
	TEST_ASSERT(QDELETED(brain), "Martyrdom should have destroyed the brain during its life tick.")
	QDEL_LIST(organs)
	QDEL_LIST(limbs)

/// Keep the mutation's blast out of neighboring tests.
/datum/unit_test/brain_death_gib/proc/cancel_blast()
	SIGNAL_HANDLER
	return COMSIG_CANCEL_EXPLOSION

/datum/unit_test/aspect_tongue_removal/Run()
	var/mob/living/carbon/human/consistent/patient = EASY_ALLOCATE()
	var/list/tongues = list(
		/datum/quirk/canine_aspect = /obj/item/organ/tongue/dog,
		/datum/quirk/feline_aspect = /obj/item/organ/tongue/cat,
		/datum/quirk/avian_aspect = /obj/item/organ/tongue/avian,
	)
	for(var/quirk_type, expected_tongue in tongues)
		TEST_ASSERT(patient.add_quirk(quirk_type), "Could not add [quirk_type].")
		var/obj/item/organ/tongue/tongue = patient.get_organ_slot(ORGAN_SLOT_TONGUE)
		TEST_ASSERT_EQUAL(tongue?.type, expected_tongue, "The quirk should install its own tongue.")
		tongue.liked_foodtypes = FRUIT
		TEST_ASSERT(patient.remove_quirk(quirk_type), "Could not remove [quirk_type].")
		tongue = patient.get_organ_slot(ORGAN_SLOT_TONGUE)
		TEST_ASSERT_EQUAL(tongue.type, patient.dna.species.mutanttongue, "The species tongue should return.")
		TEST_ASSERT_EQUAL(tongue.liked_foodtypes, FRUIT, "Replacing the tongue lost the food preference.")
	TEST_ASSERT(patient.add_quirk(/datum/quirk/canine_aspect), "Could not add Canidae Traits before surgery.")
	var/obj/item/organ/tongue/removed = patient.get_organ_slot(ORGAN_SLOT_TONGUE)
	removed.Remove(patient, special = TRUE)
	TEST_ASSERT(patient.remove_quirk(/datum/quirk/canine_aspect), "Could not remove Canidae Traits after surgery.")
	TEST_ASSERT_NULL(patient.get_organ_slot(ORGAN_SLOT_TONGUE), "Removing a quirk should not regrow a missing tongue.")
	qdel(removed)
