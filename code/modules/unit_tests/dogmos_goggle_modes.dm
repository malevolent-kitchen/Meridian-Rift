#ifdef DOGMOS_IN_PROCESS
/** Verifies station-safe and administrative goggles expose the intended Kennel overlays. */
/datum/unit_test/dogmos_goggle_modes

/datum/unit_test/dogmos_goggle_modes/Run()
	var/obj/item/clothing/glasses/meson/engine/dogmos/station_goggles = allocate(/obj/item/clothing/glasses/meson/engine/dogmos)
	var/obj/item/clothing/glasses/meson/engine/dogmos/admin/admin_goggles = allocate(/obj/item/clothing/glasses/meson/engine/dogmos/admin)

	TEST_ASSERT(DOGMOS_GOGGLE_MODE_BREACHES in station_goggles.modes, \
		"Station-safe Dogmos goggles do not expose breach alerts.")
	TEST_ASSERT(DOGMOS_GOGGLE_MODE_REACTIONS in station_goggles.modes, \
		"Station-safe Dogmos goggles do not expose reaction profiling.")
	TEST_ASSERT(!(DOGMOS_GOGGLE_MODE_HIGH_COST in station_goggles.modes), \
		"Station-safe Dogmos goggles expose the administrative cost profile.")
	TEST_ASSERT(!(DOGMOS_GOGGLE_MODE_STRUCTURES in station_goggles.modes), \
		"Station-safe Dogmos goggles expose administrative structure pins.")

	TEST_ASSERT(DOGMOS_GOGGLE_MODE_HIGH_COST in admin_goggles.modes, \
		"Administrative Dogmos goggles do not expose the cost profile.")
	TEST_ASSERT(DOGMOS_GOGGLE_MODE_STRUCTURES in admin_goggles.modes, \
		"Administrative Dogmos goggles do not expose structure pins.")
	TEST_ASSERT(DOGMOS_GOGGLE_MODE_ALL in admin_goggles.modes, \
		"Administrative Dogmos goggles do not expose the full Kennel overlay mode.")

	station_goggles.mode = DOGMOS_GOGGLE_MODE_BREACHES
	var/list/station_categories = station_goggles.dogmos_overlay_categories()
	TEST_ASSERT_EQUAL(length(station_categories), 1, \
		"Station breach-alert mode exposes [length(station_categories)] categories instead of one.")
	TEST_ASSERT_EQUAL(station_categories[1], KENNEL_OVERLAY_BREACH, \
		"Station breach-alert mode is not mapped to the breach overlay category.")

	admin_goggles.mode = DOGMOS_GOGGLE_MODE_ALL
	var/list/admin_categories = admin_goggles.dogmos_overlay_categories()
	TEST_ASSERT_EQUAL(length(admin_categories), 4, \
		"Full Kennel mode exposes [length(admin_categories)] categories instead of all four.")
	for(var/category in admin_categories)
		TEST_ASSERT(length(GLOB.kennel_overlay_images_by_category[category]), \
			"Full Kennel mode has no initialized image table for category [category].")

/datum/client_interface
	var/list/images = list()

/datum/unit_test/dogmos_goggle_overlays/Run()
	var/mob/living/carbon/human/consistent/wearer = EASY_ALLOCATE()
	var/datum/client_interface/viewer = allocate(/datum/client_interface)
	wearer.mock_client = viewer
	wearer.set_hud_used(new wearer.hud_type(wearer))
	var/obj/item/clothing/glasses/meson/engine/dogmos/worn = EASY_ALLOCATE()
	var/obj/item/clothing/glasses/meson/engine/dogmos/spare = EASY_ALLOCATE()
	var/image/breach = GLOB.kennel_overlay_images_by_category[KENNEL_OVERLAY_BREACH][1]
	var/image/reaction = GLOB.kennel_overlay_images_by_category[KENNEL_OVERLAY_REACTION][1]
	worn.mode = DOGMOS_GOGGLE_MODE_BREACHES
	worn.mode_index = worn.modes.Find(worn.mode)
	wearer.equip_to_slot(worn, ITEM_SLOT_EYES)
	TEST_ASSERT(breach in viewer.images, "Equipping breach goggles did not show the selected overlay.")

	wearer.put_in_hands(spare)
	spare.toggle_mode(wearer, TRUE)
	TEST_ASSERT(breach in viewer.images, "Toggling spare goggles cleared the worn pair's overlay.")
	var/obj/machinery/atmospherics/pipe/smart/pipe = EASY_ALLOCATE()
	spare.connection_images[pipe] = list()
	wearer.dropItemToGround(spare)
	TEST_ASSERT_EQUAL(length(spare.connection_images), 0, "Dropped goggles retained cached pipe references.")
	TEST_ASSERT(breach in viewer.images, "Dropping spare goggles cleared the worn pair's overlay.")
	wearer.put_in_hands(spare)
	qdel(spare)
	TEST_ASSERT(breach in viewer.images, "Deleting spare goggles cleared the worn pair's overlay.")

	worn.toggle_mode(wearer, TRUE)
	TEST_ASSERT((reaction in viewer.images) && !(breach in viewer.images), "Changing the worn mode did not replace the overlay.")
	toggle_dogmos_overlays(wearer)
	wearer.dropItemToGround(worn)
	TEST_ASSERT((reaction in viewer.images) && (breach in viewer.images), "Dropping worn goggles cleared the admin overlays.")
	wearer.equip_to_slot(worn, ITEM_SLOT_EYES)
	toggle_dogmos_overlays(wearer)
	TEST_ASSERT((reaction in viewer.images) && !(breach in viewer.images), "Disabling admin overlays did not restore the worn mode.")

	toggle_dogmos_overlays(wearer)
	viewer.images.Cut()
	SSair.diagnostics.on_kennel_login(SSdcs, wearer)
	TEST_ASSERT(!wearer.hud_used.atmos_debug_overlays, "The new client inherited the previous client's debug switch.")
	TEST_ASSERT((reaction in viewer.images) && !(breach in viewer.images), "Login did not restore just the worn goggles' mode.")
	qdel(worn)
	TEST_ASSERT(!(reaction in viewer.images), "Deleting worn goggles left their overlay on the client.")
#endif
