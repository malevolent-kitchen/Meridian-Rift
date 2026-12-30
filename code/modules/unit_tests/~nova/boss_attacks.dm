/// Most bosses are deleted the moment they die, even when they are in the middle of an attack
/datum/unit_test/boss_death_during_attack
	/// How many of the attacks are over
	var/attacks_ended = 0

/datum/unit_test/boss_death_during_attack/proc/use_attack(datum/action/cooldown/attack)
	attack.Trigger(target = run_loc_floor_top_right)
	attacks_ended++

/datum/unit_test/boss_death_during_attack/Run()
	var/list/attacks = list(
		/mob/living/simple_animal/hostile/megafauna/bubblegum = /datum/action/cooldown/mob_cooldown/charge/triple_charge,
		/mob/living/simple_animal/hostile/megafauna/colossus = /datum/action/cooldown/mob_cooldown/projectile_attack/colossus_final,
	)
	for(var/boss_type in attacks)
		var/mob/living/simple_animal/hostile/megafauna/boss = allocate(boss_type)
		boss.toggle_ai(AI_OFF)
		boss.loot = null
		var/datum/action/cooldown/attack = locate(attacks[boss_type]) in boss.actions
		INVOKE_ASYNC(src, PROC_REF(use_attack), attack)
		TEST_ASSERT(attack.action_disabled, "[boss] did not start its attack.")
		boss.set_health(0)
		boss.death()
		TEST_ASSERT(QDELETED(boss), "[boss] is still around after dying.")
	var/deadline = world.time + 10 SECONDS
	UNTIL(attacks_ended == length(attacks) || world.time >= deadline)
	TEST_ASSERT_EQUAL(attacks_ended, length(attacks), "A dead boss never finished its attack.")
