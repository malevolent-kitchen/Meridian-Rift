/datum/unit_test/chair_material_return/Run()
	var/obj/structure/chair/comfy/brown/chair = allocate(/obj/structure/chair/comfy/brown)
	chair.buildstackamount = 0
	chair.deconstruct(FALSE)
	TEST_ASSERT_NULL(locate(/obj/item/stack/sheet/iron) in run_loc_floor_bottom_left, "A no-salvage chair produced iron.")
	chair = allocate(/obj/structure/chair/comfy/brown)
	chair.deconstruct(TRUE)
	var/obj/item/stack/sheet/iron/sheets = locate() in run_loc_floor_bottom_left
	TEST_ASSERT_EQUAL(sheets?.amount, 2, "A normal chair should return two sheets.")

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
