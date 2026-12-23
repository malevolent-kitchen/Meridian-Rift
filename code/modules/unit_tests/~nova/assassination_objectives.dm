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

/// The objective follows the mind, including after an admin resets completion.
/datum/unit_test/assassination_second_body/Run()
	var/mob/living/carbon/human/consistent/first_body = EASY_ALLOCATE()
	first_body.mind_initialize()
	var/datum/mind/target_mind = first_body.mind
	var/datum/objective/assassinate/objective = new
	objective.target = target_mind
	objective.update_explanation_text()
	var/mob/living/carbon/human/consistent/second_body = EASY_ALLOCATE()
	target_mind.transfer_to(second_body)
	first_body.death()
	TEST_ASSERT(!objective.completed, "The death of a body the target had left completed the objective.")
	second_body.death()
	TEST_ASSERT(objective.completed, "The target's death in a second body did not complete the objective.")
	var/mob/living/carbon/human/consistent/third_body = EASY_ALLOCATE()
	target_mind.transfer_to(third_body)
	TEST_ASSERT(objective.completed, "Returning to a living body erased the kill.")
	objective.completed = FALSE
	third_body.death()
	TEST_ASSERT(objective.completed, "An objective marked as incomplete ignored the target's next death.")
	qdel(objective)

/// A target who dies while shapeshifted is put back in their own body only after that body has died.
/datum/unit_test/assassination_shapeshifted_death/Run()
	var/mob/living/carbon/human/consistent/target = EASY_ALLOCATE()
	target.mind_initialize()
	var/datum/objective/assassinate/objective = new
	objective.target = target.mind
	objective.update_explanation_text()
	var/datum/action/cooldown/spell/shapeshift/wizard/shift = new(target)
	shift.shapeshift_type = shift.possible_shapes[1]
	shift.Grant(target)
	shift.Trigger()
	var/mob/living/shifted_form = target.loc
	TEST_ASSERT(istype(shifted_form, shift.shapeshift_type), "The target failed to shapeshift.")
	var/mob/living/carbon/human/consistent/other = EASY_ALLOCATE()
	other.death()
	TEST_ASSERT(!objective.completed, "An unrelated death counted while the target was shapeshifted.")
	shifted_form.health = 0
	shifted_form.death()
	TEST_ASSERT_EQUAL(target.stat, DEAD, "The target's own body should die with the shifted form.")
	TEST_ASSERT(objective.completed, "A target who died while shapeshifted was not counted.")
	qdel(shift)
	qdel(objective)

/// Admins pick objectives by name, and other assassinations share the standard one's name.
/datum/unit_test/assassination_admin_list/Run()
	generate_admin_objective_list()
	TEST_ASSERT_EQUAL(GLOB.admin_objective_list["assassinate"], /datum/objective/assassinate, "Admins cannot add or edit a standard assassination objective.")
