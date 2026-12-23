/// A red light northeast of the target illuminates the corner encoded in the lighting icon's alpha channel.
/datum/unit_test/camera_lighting
	/// Picture delivered to the camera app before preview or printing.
	var/datum/picture/captured

/datum/unit_test/camera_lighting/proc/on_image_captured(obj/item/camera/source, atom/target, mob/user, datum/picture/picture)
	SIGNAL_HANDLER
	captured = picture

/datum/unit_test/camera_lighting/Run()
	var/turf/target = get_step(run_loc_floor_bottom_left, NORTHEAST)
	var/obj/effect/dummy/lamp = allocate(/obj/effect/dummy, get_step(target, NORTHEAST))
	lamp.set_light(2, 2, COLOR_RED)
	var/deadline = world.time + 5 SECONDS
	UNTIL(islist(target.lighting_object?.color) || world.time >= deadline)
	TEST_ASSERT(islist(target.lighting_object?.color), "The light never reached the target.")

	var/mob/living/carbon/human/photographer = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/camera/app/camera = allocate(/obj/item/camera/app, photographer)
	camera.flash_enabled = FALSE
	RegisterSignal(camera, COMSIG_CAMERA_IMAGE_CAPTURED, PROC_REF(on_image_captured))
	TEST_ASSERT(camera.attempt_picture(target, photographer), "The camera could not start a capture.")
	deadline = world.time + 5 SECONDS
	UNTIL(!camera.blending || world.time >= deadline)
	TEST_ASSERT_NOTNULL(captured?.picture_image, "The camera did not produce a picture.")

	var/icon/photo = captured.picture_image
	TEST_ASSERT_EQUAL(photo.Width(), 3 * ICON_SIZE_X, "Unexpected photo width.")
	TEST_ASSERT_EQUAL(photo.Height(), 3 * ICON_SIZE_Y, "Unexpected photo height.")
	TEST_ASSERT(WEAKREF(photographer) in captured.mobs_seen, "The photographer is missing from the picture.")
	// Sample opposite corners of the center tile in the 3x3 photo.
	var/list/lit = rgb2num(photo.GetPixel(2 * ICON_SIZE_X, 2 * ICON_SIZE_Y))
	TEST_ASSERT(lit[1] > 0 && !lit[2] && !lit[3], "The northeast corner should be lit red.")
	TEST_ASSERT_EQUAL(photo.GetPixel(ICON_SIZE_X + 1, ICON_SIZE_Y + 1), COLOR_BLACK, "The southwest corner should stay dark.")

/datum/unit_test/camera_scaling/Run()
	var/turf/target = get_step(run_loc_floor_bottom_left, NORTHEAST)
	var/obj/item/camera/bug_report/camera = EASY_ALLOCATE()
	var/obj/effect/dummy/marker = allocate(/obj/effect/dummy, target)
	marker.icon = 'icons/hud/screen_gen.dmi'
	marker.icon_state = "flash"
	marker.color = COLOR_RED
	marker.invisibility = 0
	// Draw into the empty tile to the east so the floor and its lighting cannot affect the pixels.
	marker.pixel_x = ICON_SIZE_X
	marker.transform = matrix().Scale(-0.5, 0.5)

	var/obj/effect/dummy/hidden = allocate(/obj/effect/dummy, target)
	hidden.appearance = marker.appearance
	hidden.color = COLOR_BLUE
	hidden.layer = marker.layer + 1
	for(var/matrix/scale as anything in list(matrix().Scale(0, 0), matrix().Scale(0.01, 1), matrix().Scale(1, 0.01)))
		hidden.transform = scale
		var/icon/photo = camera.render_turfs(list(target), target, 3, 3, FALSE)
		TEST_ASSERT_NOTNULL(photo, "The camera failed to render a scaled sprite.")
		TEST_ASSERT_EQUAL(photo.Width(), 3 * ICON_SIZE_X, "Unexpected photo width.")
		TEST_ASSERT_EQUAL(photo.Height(), 3 * ICON_SIZE_Y, "Unexpected photo height.")
		TEST_ASSERT_EQUAL(photo.GetPixel(2.5 * ICON_SIZE_X, 1.5 * ICON_SIZE_Y), LOWER_TEXT(COLOR_RED), "The scaled red marker should be visible.")
		TEST_ASSERT_EQUAL(photo.GetPixel(2 * ICON_SIZE_X + 1, ICON_SIZE_Y + 1), COLOR_BLACK, "The half-size marker should leave the corner clear.")
