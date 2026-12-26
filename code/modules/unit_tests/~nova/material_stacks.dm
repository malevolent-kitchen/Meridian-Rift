/datum/unit_test/chair_material_return/Run()
	var/obj/structure/chair/comfy/brown/chair = allocate(/obj/structure/chair/comfy/brown)
	chair.buildstackamount = 0
	chair.deconstruct(FALSE)
	TEST_ASSERT_NULL(locate(/obj/item/stack/sheet/iron) in run_loc_floor_bottom_left, "A no-salvage chair produced iron.")
	chair = allocate(/obj/structure/chair/comfy/brown)
	chair.deconstruct(TRUE)
	var/obj/item/stack/sheet/iron/sheets = locate() in run_loc_floor_bottom_left
	TEST_ASSERT_EQUAL(sheets?.amount, 2, "A normal chair should return two sheets.")

/// Sand has no sheet type, so a chair made of sand gives its sand back as a pile.
/datum/unit_test/sand_chair_material_return/Run()
	var/obj/structure/chair/greyscale/chair = EASY_ALLOCATE()
	chair.set_custom_materials(list(SSmaterials.get_material(/datum/material/sand) = SHEET_MATERIAL_AMOUNT))
	chair.deconstruct(TRUE)
	var/obj/item/stack/ore/glass/sand = locate() in run_loc_floor_bottom_left
	TEST_ASSERT_EQUAL(sand?.amount, 1, "A sand chair should return one pile of sand.")

/datum/unit_test/throw_stack_from_pile
	var/drops = 0

/datum/unit_test/throw_stack_from_pile/proc/count_drop()
	SIGNAL_HANDLER
	drops++

/datum/unit_test/throw_stack_from_pile/Run()
	var/mob/living/carbon/human/consistent/thrower = EASY_ALLOCATE()
	var/obj/item/stack/sheet/mineral/snow/snow = EASY_ALLOCATE()
	thrower.put_in_active_hand(snow)
	RegisterSignal(snow, COMSIG_ITEM_POST_UNEQUIP, PROC_REF(count_drop))
	var/obj/item/stack/sheet/mineral/snow/pile = EASY_ALLOCATE()
	var/turf/destination = get_step(run_loc_floor_bottom_left, EAST)
	thrower.throw_item(destination)
	TEST_ASSERT_EQUAL(drops, 1, "A throw must only drop the held item once.")
	TEST_ASSERT_EQUAL(pile.amount, 1, "The thrown snow merged before leaving the thrower's tile.")
	TEST_ASSERT(!QDELETED(snow) && (snow.throwing || snow.loc == destination), "The snow did not leave the thrower's tile.")

/// These throws finish without ever moving the stack past the initial drop.
/datum/unit_test/throw_stack_onto_own_tile/Run()
	var/mob/living/carbon/human/consistent/thrower = EASY_ALLOCATE()
	var/obj/item/stack/sheet/mineral/snow/snow = EASY_ALLOCATE()
	thrower.put_in_active_hand(snow)
	var/obj/item/stack/sheet/mineral/snow/pile = EASY_ALLOCATE()
	thrower.throw_item(run_loc_floor_bottom_left)
	TEST_ASSERT_EQUAL(pile.amount, 2, "A stack thrown onto the thrower's own tile did not join the pile there.")
	snow = allocate(/obj/item/stack/sheet/mineral/snow, thrower)
	thrower.put_in_active_hand(snow)
	RegisterSignal(snow, COMSIG_MOVABLE_PRE_THROW, PROC_REF(cancel_throw))
	thrower.throw_item(get_step(run_loc_floor_bottom_left, EAST))
	TEST_ASSERT_EQUAL(pile.amount, 3, "A refused throw left a loose stack.")
	snow = allocate(/obj/item/stack/sheet/mineral/snow, thrower)
	thrower.put_in_active_hand(snow)
	ADD_TRAIT(thrower, TRAIT_PACIFISM, TRAIT_SOURCE_UNIT_TESTS)
	thrower.throw_item(get_step(run_loc_floor_bottom_left, EAST))
	TEST_ASSERT_EQUAL(pile.amount, 4, "A pacifist setting the stack down left a loose stack.")

/datum/unit_test/throw_stack_onto_own_tile/proc/cancel_throw()
	SIGNAL_HANDLER
	return COMPONENT_CANCEL_THROW

/// A bat ends a throw early, so a stack can merge into a pile before the bat sends it back.
/datum/unit_test/bat_merged_stack/Run()
	var/mob/living/carbon/human/consistent/batter = EASY_ALLOCATE()
	var/obj/item/melee/baseball_bat/bat = EASY_ALLOCATE()
	var/obj/item/stack/sheet/mineral/snow/snow = EASY_ALLOCATE()
	snow.throw_at(get_step(run_loc_floor_bottom_left, EAST), 1, 1)
	allocate(/obj/item/stack/sheet/mineral/snow, get_turf(snow), 1, FALSE)
	TEST_ASSERT(bat.try_launch(snow, batter), "The bat missed the thrown stack.")
	TEST_ASSERT(QDELETED(snow), "The stack did not merge when the bat ended its throw.")
	bat.launch_back(snow, batter, run_loc_floor_bottom_left, 1)
	TEST_ASSERT(!length(bat.thrown_datums), "The bat threw a stack that no longer exists.")
