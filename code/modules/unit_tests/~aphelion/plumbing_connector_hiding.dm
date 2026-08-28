/// A plumbing machine created after its tile was built never receives COMSIG_OBJ_HIDE, so it has to read the tile
/// itself - otherwise wallmounts restored into an apartment draw their duct connector over an intact floor.
/datum/unit_test/plumbing_connector_hiding/Run()
	var/obj/structure/sink/covered = allocate(/obj/structure/sink, run_loc_floor_bottom_left)
	var/datum/component/plumbing/covered_plumbing = covered.GetComponent(/datum/component/plumbing)
	TEST_ASSERT_NOTNULL(covered_plumbing, "sink gained no plumbing component")
	TEST_ASSERT(covered_plumbing.tile_covered, "sink spawned on an intact floor left its duct connector visible")

	var/turf/exposed_turf = run_loc_floor_top_right
	var/old_accessibility = exposed_turf.underfloor_accessibility
	exposed_turf.underfloor_accessibility = UNDERFLOOR_INTERACTABLE
	var/obj/structure/sink/exposed = allocate(/obj/structure/sink, exposed_turf)
	exposed_turf.underfloor_accessibility = old_accessibility

	var/datum/component/plumbing/exposed_plumbing = exposed.GetComponent(/datum/component/plumbing)
	TEST_ASSERT_NOTNULL(exposed_plumbing, "sink gained no plumbing component")
	TEST_ASSERT(!exposed_plumbing.tile_covered, "sink spawned on exposed plating hid its duct connector")
