/// Exercises the real ranged attack signal, ammunition, and burst timers.
/datum/unit_test/ranged_attacks
	abstract_type = /datum/unit_test/ranged_attacks
	/// Retain casings after deletion so we can detect timers added to them afterwards.
	var/list/casings = list()
	/// Number of projectiles that entered their firing path.
	var/projectiles_fired = 0
	/// Number of completed ranged attacks reported by the component.
	var/post_attacks = 0

/datum/unit_test/ranged_attacks/Destroy()
	casings = null
	return ..()

/datum/unit_test/ranged_attacks/proc/fire_at_target(mob/living/basic/firer, expected_shots)
	firer.ai_controller?.force_ai_off()
	RegisterSignal(get_turf(firer), COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZED_ON, PROC_REF(on_casing_initialized))
	RegisterSignal(firer, COMSIG_PROJECTILE_FIRER_BEFORE_FIRE, PROC_REF(on_projectile_fired))
	RegisterSignal(firer, COMSIG_BASICMOB_POST_ATTACK_RANGED, PROC_REF(on_post_attack))
	firer.RangedAttack(run_loc_floor_top_right)
	var/deadline = world.time + 5 SECONDS
	UNTIL(post_attacks >= expected_shots || world.time >= deadline)

/datum/unit_test/ranged_attacks/proc/on_casing_initialized(atom/source, atom/initialized_atom)
	SIGNAL_HANDLER
	if(isammocasing(initialized_atom))
		casings += initialized_atom

/datum/unit_test/ranged_attacks/proc/on_projectile_fired(mob/source, obj/projectile/projectile)
	SIGNAL_HANDLER
	projectiles_fired++

/datum/unit_test/ranged_attacks/proc/on_post_attack(mob/source, atom/target, modifiers)
	SIGNAL_HANDLER
	post_attacks++

/// Caseless ammunition is consumed during fire_casing(), including delayed burst shots.
/datum/unit_test/ranged_attacks/caseless/Run()
	var/mob/living/basic/trooper/cin_soldier/ranged/firer = allocate(/mob/living/basic/trooper/cin_soldier/ranged)
	fire_at_target(firer, 2)

	TEST_ASSERT_EQUAL(projectiles_fired, 2, "The Coalition operative did not fire both rounds of its burst.")
	TEST_ASSERT_EQUAL(post_attacks, 2, "Consuming a caseless round must not suppress the post-attack signal.")
	TEST_ASSERT_EQUAL(length(casings), 2, "The burst did not create one casing per shot.")
	for(var/obj/item/ammo_casing/casing as anything in casings)
		TEST_ASSERT(istype(casing, /obj/item/ammo_casing/c27_54cesarzowa), "The operative used the wrong ammunition.")
		TEST_ASSERT(QDELETED(casing), "A fired caseless round was not consumed.")
		TEST_ASSERT(!length(casing._active_timers), "A deleted caseless round received a new timer after firing.")

/// Ordinary ammunition still leaves a spent casing with its normal fade delay.
/datum/unit_test/ranged_attacks/casing_cleanup/Run()
	var/mob/living/basic/trooper/firer = allocate(/mob/living/basic/trooper)
	firer.AddComponent(/datum/component/ranged_attacks, casing_type = /obj/item/ammo_casing/c9mm)
	fire_at_target(firer, 1)

	TEST_ASSERT_EQUAL(projectiles_fired, 1, "The ordinary round did not fire.")
	TEST_ASSERT_EQUAL(post_attacks, 1, "The ordinary round did not emit its post-attack signal.")
	TEST_ASSERT_EQUAL(length(casings), 1, "The shot did not create one casing.")
	var/obj/item/ammo_casing/casing = casings[1]
	TEST_ASSERT(!QDELETED(casing), "An ordinary spent casing was deleted immediately.")
	TEST_ASSERT_NULL(casing.loaded_projectile, "The fired casing still contains a projectile.")
	TEST_ASSERT_EQUAL(casing.icon_state, initial(casing.icon_state), "The fired casing still looks unspent.")

	TEST_ASSERT_EQUAL(length(casing._active_timers), 1, "The ordinary spent casing did not schedule exactly one fade timer.")
	var/datum/timedevent/fade_timer = casing._active_timers[1]
	TEST_ASSERT_EQUAL(fade_timer.callBack.object, casing, "The fade timer lost its casing owner.")
	TEST_ASSERT_EQUAL(fade_timer.wait, 27 SECONDS, "The spent casing's fade no longer starts three seconds before cleanup.")
