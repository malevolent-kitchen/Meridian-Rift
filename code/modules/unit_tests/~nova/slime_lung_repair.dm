/datum/unit_test/slime_lung_repair/Run()
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human/consistent)
	patient.set_species(/datum/species/jelly)
	var/obj/item/organ/lungs/slime/lungs = patient.get_organ_slot(ORGAN_SLOT_LUNGS)
	TEST_ASSERT(istype(lungs), "The patient needs slime lungs")
	var/mob/living/carbon/human/surgeon = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/scalpel/tool = allocate(/obj/item/scalpel)
	var/datum/surgery_operation/organ/repair/lobectomy/operation = GLOB.operations.operations_by_typepath[__IMPLIED_TYPE__]
	UNLINT(operation.success(lungs, surgeon, tool, list()))
	TEST_ASSERT(HAS_TRAIT(lungs, TRAIT_ORGAN_OPERATED_ON), "The repair must prevent a second operation")

	for(var/datum/timedevent/timer as anything in lungs._active_timers)
		if(timer.callBack.delegate != TYPE_PROC_REF(/datum, remove_traits))
			continue
		TEST_ASSERT_EQUAL(timer.wait, 30 SECONDS, "The delay must be 30 seconds")
		timer.callBack.Invoke()
		deltimer(timer)
		TEST_ASSERT(!HAS_TRAIT(lungs, TRAIT_ORGAN_OPERATED_ON), "The timer must permit another repair")
		return
	TEST_FAIL("The repair did not start a timer on the lungs")
