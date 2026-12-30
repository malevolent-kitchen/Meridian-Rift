#define DATUM_PATH_LEN 33

///Checks that all OPFOR items have an `item_type` associated with them
/datum/unit_test/opfor_items

/datum/unit_test/opfor_items/Run()
	var/list/subtype_pre = subtypesof(/datum/opposing_force_equipment)
	var/list/compiled_subtypes = list()
	for(var/datum/opposing_force_equipment/opfor as anything in subtype_pre)
		var/path_string = "[opfor]"
		var/partially_cut = splicetext(path_string, 1, DATUM_PATH_LEN, "") // now looks like `parent` or `parent/opforitem`
		var/result_cut = splicetext(partially_cut, 1, findtext(partially_cut, "/"), "") // now will just be /opforitem
		if(!findtext(result_cut, "/"))
			continue
		compiled_subtypes += opfor

	for(var/datum/opposing_force_equipment/opfor_item as anything in compiled_subtypes)
		if(!initial(opfor_item.item_type))
			TEST_FAIL("Opposing Force equipment datum [opfor_item] lacks an `item_type`.")

#undef DATUM_PATH_LEN

/// Hits on the former wearer must not postpone the new wearer's shield recharge.
/datum/unit_test/heister_shield_transfer/Run()
	var/mob/living/carbon/human/consistent/first = allocate(__IMPLIED_TYPE__)
	var/mob/living/carbon/human/consistent/second = allocate(__IMPLIED_TYPE__)
	var/obj/item/clothing/suit/jacket/det_suit/noir/heister/jacket = allocate(__IMPLIED_TYPE__)
	var/datum/component/shielded/suit/shield = jacket.GetComponent(/datum/component/shielded/suit)
	TEST_ASSERT_NOTNULL(shield, "Missing shield.")
	TEST_ASSERT(first.equip_to_slot_if_possible(jacket, ITEM_SLOT_OCLOTHING), "Could not equip the jacket.")
	TEST_ASSERT_EQUAL(first.check_block(second, 10), SUCCESSFUL_BLOCK, "Jacket did not shield its wearer.")
	TEST_ASSERT_EQUAL(shield.current_charges, shield.max_charges - 1, "Wrong number of charges spent.")
	TEST_ASSERT(first.dropItemToGround(jacket), "Could not drop the jacket.")
	TEST_ASSERT(second.equip_to_slot_if_possible(jacket, ITEM_SLOT_OCLOTHING), "Could not transfer jacket.")
	TEST_ASSERT_EQUAL(shield.wearer, second, "The shield was not transferred.")
	COOLDOWN_RESET(shield, recently_hit_cd)
	TEST_ASSERT_EQUAL(first.check_block(second, 10), FAILED_BLOCK, "Old wearer was still protected.")
	if(!COOLDOWN_FINISHED(shield, recently_hit_cd))
		TEST_FAIL("A hit on the former wearer delayed the current wearer's shield recharge.")
	shield.process(1)
	TEST_ASSERT_EQUAL(shield.current_charges, shield.max_charges, "Shield did not recharge.")
	TEST_ASSERT_EQUAL(second.check_block(first, 10), SUCCESSFUL_BLOCK, "New wearer not protected.")
	TEST_ASSERT(second.dropItemToGround(jacket), "Could not remove the jacket.")
	TEST_ASSERT(first.equip_to_slot_if_possible(jacket, ITEM_SLOT_OCLOTHING), "Could not put the jacket back on.")
	qdel(jacket)
	TEST_ASSERT_EQUAL(first.check_block(second, 10), FAILED_BLOCK, "The deleted jacket still blocked.")
