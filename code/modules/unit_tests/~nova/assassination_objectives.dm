/datum/unit_test/assassination_death/Run()
	var/mob/living/carbon/human/consistent/target = EASY_ALLOCATE()
	target.mind_initialize()
	var/datum/objective/assassinate/objective = new
	objective.target = target.mind
	objective.update_explanation_text()
	objective.update_explanation_text()
	var/mob/living/carbon/human/consistent/other = EASY_ALLOCATE()
	other.death()
	TEST_ASSERT(!objective.completed, "An unrelated death completed the objective.")
	var/datum/objective/assassinate/captain_replacement/replace_captain = new
	replace_captain.target = target.mind
	target.death()
	TEST_ASSERT(objective.completed, "The target only needs to die once.")
	TEST_ASSERT(!replace_captain.check_completion(), "Replacing the captain still requires the gold ID.")
	qdel(replace_captain)
	qdel(objective)
