/datum/unit_test/icon_metadata_plain_image/Run()
	TEST_ASSERT_NULL(icon_metadata("icons/stamp_icons/large_stamp-hop.png"), "A plain image should have no DMI metadata.")
	var/list/dmi_metadata = icon_metadata('icons/obj/art/artstuff.dmi')
	TEST_ASSERT(islist(dmi_metadata) && islist(dmi_metadata["states"]), "A real DMI should still give its metadata.")
