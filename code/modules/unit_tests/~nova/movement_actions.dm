/// Removing a dash during its first step must release only the actions it disabled.
/datum/unit_test/dash_removed
	var/finished = FALSE
	var/completed

/datum/unit_test/dash_removed/proc/start_dash(datum/action/cooldown/mob_cooldown/dash/dash)
	completed = dash.Trigger(target = run_loc_floor_top_right)
	finished = TRUE

/datum/unit_test/dash_removed/Run()
	var/mob/living/carbon/human/consistent/mover = allocate(__IMPLIED_TYPE__)
	var/datum/action/cooldown/mob_cooldown/dash/dash = allocate(__IMPLIED_TYPE__, mover)
	var/datum/action/cooldown/mob_cooldown/available = allocate(__IMPLIED_TYPE__, mover)
	var/datum/action/cooldown/mob_cooldown/blocked = allocate(__IMPLIED_TYPE__, mover)
	dash.Grant(mover)
	available.Grant(mover)
	blocked.Grant(mover)
	blocked.disable()
	INVOKE_ASYNC(src, PROC_REF(start_dash), dash)
	TEST_ASSERT(!finished && dash.action_disabled && available.action_disabled, "Dash did not pause after its first step.")
	dash.Remove(mover)
	var/deadline = world.time + 3 SECONDS
	UNTIL(finished || world.time >= deadline)
	TEST_ASSERT(finished && !completed && !dash.next_use_time, "A removed dash must cancel without starting a cooldown.")
	TEST_ASSERT(!dash.action_disabled && available.IsAvailable(), "Interrupted dash left an action disabled.")
	TEST_ASSERT(blocked.action_disabled, "Interrupted dash enabled an unrelated disabled action.")
