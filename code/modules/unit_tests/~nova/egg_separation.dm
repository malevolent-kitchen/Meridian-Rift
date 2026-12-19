/datum/unit_test/separate_egg
	/// Test cooks finish timed actions immediately.
	var/pours = 0
	/// Close this beaker after the pour starts, before the transfer.
	var/obj/item/reagent_containers/cup/beaker/close_during_pour

/datum/unit_test/separate_egg/proc/on_pour()
	SIGNAL_HANDLER
	pours++
	if(close_during_pour)
		close_during_pour.has_lid = TRUE

/datum/unit_test/separate_egg/Run()
	var/mob/living/carbon/human/cook = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/reagent_containers/cup/bowl/bowl = allocate(/obj/item/reagent_containers/cup/bowl)
	var/obj/item/reagent_containers/cup/beaker/beaker = allocate(/obj/item/reagent_containers/cup/beaker)
	var/obj/item/food/egg/organic/egg = allocate(/obj/item/food/egg/organic)
	egg.melee_attack_chain(cook, bowl, list(RIGHT_CLICK = TRUE))
	TEST_ASSERT(!QDELETED(egg) && !cook.get_active_held_item(), "Cracking a remote egg brought it into the cook's hand.")
	cook.put_in_hands(egg)
	RegisterSignal(cook, COMSIG_DO_AFTER_BEGAN, PROC_REF(on_pour))
	beaker.has_lid = TRUE
	egg.melee_attack_chain(cook, beaker, list(RIGHT_CLICK = TRUE))
	TEST_ASSERT_EQUAL(cook.get_active_held_item(), egg, "A sealed beaker cracked the egg.")
	egg.melee_attack_chain(cook, bowl, list(RIGHT_CLICK = TRUE))
	var/obj/item/cracked_egg/shell = cook.get_active_held_item()
	TEST_ASSERT(istype(shell) && QDELETED(egg), "Cracking should replace the egg in hand.")
	TEST_ASSERT_EQUAL(pours, 0, "Cracking should be instant.")
	TEST_ASSERT_EQUAL(bowl.reagents.total_volume, 0, "Cracking poured the egg.")
	TEST_ASSERT_EQUAL(shell.icon_state, "yolk", "The yolk should be visible.")

	beaker.has_lid = FALSE
	shell.melee_attack_chain(cook, beaker)
	TEST_ASSERT_EQUAL(pours, 1, "Separating the yolk should take a moment.")
	TEST_ASSERT_EQUAL(beaker.reagents.get_reagent_amount(/datum/reagent/consumable/eggyolk), 2, "Missing yolk.")
	TEST_ASSERT_EQUAL(beaker.reagents.total_volume, 2, "The whites went with the yolk.")
	TEST_ASSERT_EQUAL(beaker.reagents.get_average_purity(), 1, "Lost the organic egg's purity.")
	TEST_ASSERT_EQUAL(shell.icon_state, "whites", "The shell should show just the whites.")

	bowl.reagents.add_reagent(/datum/reagent/water, bowl.volume - 1)
	shell.melee_attack_chain(cook, bowl)
	TEST_ASSERT_EQUAL(shell.reagents.total_volume, 4, "A nearly full bowl wasted the whites.")
	bowl.reagents.clear_reagents()
	shell.melee_attack_chain(cook, bowl)
	TEST_ASSERT_EQUAL(pours, 1, "Pouring the whites should be instant.")
	TEST_ASSERT_EQUAL(bowl.reagents.get_reagent_amount(/datum/reagent/consumable/eggwhite), 4, "Missing whites.")
	TEST_ASSERT(QDELETED(shell), "The empty shell survived.")

	// Both of these containers also accept solid ingredients.
	var/obj/item/reagent_containers/cup/soup_pot/pot = allocate(/obj/item/reagent_containers/cup/soup_pot)
	var/obj/item/reagent_containers/cup/mortar/mortar = allocate(/obj/item/reagent_containers/cup/mortar)
	egg = allocate(/obj/item/food/egg/organic)
	cook.put_in_hands(egg)
	egg.melee_attack_chain(cook, pot, list(RIGHT_CLICK = TRUE))
	shell = cook.get_active_held_item()
	TEST_ASSERT(istype(shell), "Could not crack an egg over the soup pot.")
	shell.melee_attack_chain(cook, mortar)
	TEST_ASSERT(mortar.reagents.has_reagent(/datum/reagent/consumable/eggyolk, 2) && !mortar.grinded, "The mortar took the shell.")
	shell.melee_attack_chain(cook, pot)
	TEST_ASSERT(pot.reagents.has_reagent(/datum/reagent/consumable/eggwhite, 4) && QDELETED(shell), "The pot took the shell.")

	var/obj/structure/large_mortar/large_mortar = allocate(/obj/structure/large_mortar)
	egg = allocate(/obj/item/food/egg/organic)
	egg.reagents.add_reagent(/datum/reagent/water, 1)
	cook.put_in_hands(egg)
	egg.melee_attack_chain(cook, large_mortar, list(RIGHT_CLICK = TRUE))
	shell = cook.get_active_held_item()
	TEST_ASSERT(istype(shell), "The large mortar took the egg instead of cracking it.")
	close_during_pour = beaker
	shell.melee_attack_chain(cook, beaker)
	close_during_pour = null
	TEST_ASSERT(beaker.has_lid && shell.reagents.total_volume == 7, "Closing the lid during a pour wasted the yolk.")
	bowl.reagents.add_reagent(/datum/reagent/water, bowl.volume - bowl.reagents.total_volume - 1)
	shell.melee_attack_chain(cook, bowl)
	TEST_ASSERT_EQUAL(shell.reagents.total_volume, 7, "A nearly full bowl wasted the yolk.")
	shell.melee_attack_chain(cook, large_mortar)
	TEST_ASSERT_EQUAL(large_mortar.reagents.total_volume, 2, "The large mortar should get just the yolk.")
	shell.melee_attack_chain(cook, pot)
	TEST_ASSERT(pot.reagents.has_reagent(/datum/reagent/water, 1) && QDELETED(shell), "Extra reagents should stay with the whites.")

	var/obj/item/food/egg/rotten/rotten = allocate(/obj/item/food/egg/rotten)
	cook.put_in_hands(rotten)
	rotten.melee_attack_chain(cook, pot, list(RIGHT_CLICK = TRUE))
	TEST_ASSERT_EQUAL(cook.get_active_held_item(), rotten, "Separated an egg with no yolk or whites.")
