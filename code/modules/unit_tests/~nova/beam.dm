/datum/unit_test/beam_from_container/Run()
	var/obj/structure/closet/container = EASY_ALLOCATE()
	var/obj/item/wrench/tool = allocate(/obj/item/wrench, container)
	var/datum/beam/beam = new(tool, container)
	beam.Start()
	TEST_ASSERT_EQUAL(length(beam.elements), 0, "A beam to the containing machine should start and end on the same tile.")
	qdel(beam)
	var/obj/item/wrench/moving_target = EASY_ALLOCATE()
	beam = new(tool, moving_target)
	beam.Start()
	moving_target.forceMove(get_step(run_loc_floor_bottom_left, NORTH))
	TEST_ASSERT(!QDELETED(beam) && length(beam.elements) == 1, "The beam should follow the target from inside the container.")
	qdel(beam)

/// Movement of a holder matters only while it contains an endpoint.
/datum/unit_test/beam_follows_holder/Run()
	var/obj/structure/closet/holder = EASY_ALLOCATE()
	var/obj/item/storage/backpack/bag = allocate(/obj/item/storage/backpack, holder)
	var/obj/item/wrench/tool = allocate(/obj/item/wrench, bag)
	var/obj/item/wrench/other_end = EASY_ALLOCATE()
	var/datum/beam/beam = new(tool, other_end)
	beam.Start()
	TEST_ASSERT_EQUAL(beam.origin, tool, "Tracking a container replaced the beam's actual origin.")
	holder.forceMove(get_step(run_loc_floor_bottom_left, NORTH))
	TEST_ASSERT_EQUAL(beam.last_origin_y, holder.y, "Moving the outer holder did not move the beam.")
	bag.forceMove(get_step(run_loc_floor_bottom_left, EAST))
	TEST_ASSERT_EQUAL(beam.last_origin_x, bag.x, "Dropping the bag left the beam attached to the closet.")
	var/obj/structure/closet/other_holder = EASY_ALLOCATE()
	holder.forceMove(other_holder)
	TEST_ASSERT(!QDELETED(beam), "The former holder still controls the beam.")
	tool.forceMove(run_loc_floor_bottom_left)
	TEST_ASSERT_EQUAL(length(beam.elements), 0, "The beam did not follow the tool out of the bag.")
	other_end.forceMove(holder)
	TEST_ASSERT(QDELETED(beam), "A beam should end when one of its ends goes inside something.")

/// Shared containers need a single listener until the last endpoint leaves.
/datum/unit_test/beam_shared_holder/Run()
	var/obj/structure/closet/holder = EASY_ALLOCATE()
	var/obj/item/wrench/tool = allocate(/obj/item/wrench, holder)
	var/obj/item/wrench/other = allocate(/obj/item/wrench, holder)
	var/datum/beam/beam = new(tool, other, max_distance = 2)
	beam.Start()
	tool.forceMove(run_loc_floor_bottom_left)
	holder.forceMove(get_step(run_loc_floor_bottom_left, NORTH))
	TEST_ASSERT_EQUAL(beam.last_target_y, holder.y, "The second endpoint lost its holder.")
	holder.forceMove(get_step(holder, NORTH))
	TEST_ASSERT(QDELETED(beam), "Moving the holder past the range limit did not break the beam.")

/// A previously shortened segment must regain the shared visuals when the beam grows.
/datum/unit_test/beam_segment_reuse/Run()
	var/obj/item/wrench/tool = EASY_ALLOCATE()
	var/obj/item/wrench/other = allocate(/obj/item/wrench, get_step(run_loc_floor_bottom_left, NORTH))
	var/datum/beam/beam = new(tool, other, animate = FALSE)
	beam.Start()
	var/obj/effect/ebeam/first = beam.elements[1]
	TEST_ASSERT_EQUAL(length(first.vis_contents), 1, "The full segment is missing its visuals.")
	other.pixel_y = -4
	beam.Draw()
	TEST_ASSERT_EQUAL(beam.elements[1], first, "Shrinking the tip replaced a segment on the same turf.")
	TEST_ASSERT_EQUAL(length(first.vis_contents), 0, "A cropped tip is still showing a full segment.")
	TEST_ASSERT(first.icon != initial(first.icon), "The tip wasn't cropped.")
	other.pixel_y = 0
	beam.Draw()
	TEST_ASSERT_EQUAL(beam.elements[1], first, "Growing the tip replaced a segment on the same turf.")
	TEST_ASSERT_EQUAL(first.icon, initial(first.icon), "The full segment kept its cropped icon.")
	TEST_ASSERT_EQUAL(length(first.vis_contents), 1, "The full segment didn't recover its visuals.")
	qdel(tool)
	TEST_ASSERT(QDELETED(beam) && QDELETED(first), "Deleting an endpoint left a reused segment behind.")

/// Adjacent sprites must share both corners of their common edge, even on shallow diagonals.
/datum/unit_test/beam_diagonal_joints/Run()
	var/obj/item/wrench/start = EASY_ALLOCATE()
	var/obj/item/wrench/end = allocate(/obj/item/wrench, get_step(run_loc_floor_bottom_left, EAST))
	for(var/state in list("medbeam", "b_beam"))
		var/datum/beam/line = new(start, end, icon_state = state, animate = FALSE)
		line.Start()
		for(var/list/offset as anything in list(list(256, 64), list(256, -32), list(-128, 128), list(75, 100)))
			end.pixel_x = offset[1] - ICON_SIZE_X
			end.pixel_y = offset[2]
			line.Draw()
			TEST_ASSERT(length(line.elements) > 1, "Missing segments for [state].")
			var/matrix/previous
			for(var/obj/effect/ebeam/part as anything in line.elements)
				var/matrix/current = part.transform
				current.c += part.x * ICON_SIZE_X + part.pixel_x
				current.f += part.y * ICON_SIZE_Y + part.pixel_y
				if(previous)
					for(var/side in list(-16, 16))
						TEST_ASSERT_EQUAL(previous.c + side * previous.a + 16 * previous.b, current.c + side * current.a - 16 * current.b, "[state] has a horizontal seam.")
						TEST_ASSERT_EQUAL(previous.f + side * previous.d + 16 * previous.e, current.f + side * current.d - 16 * current.e, "[state] has a vertical seam.")
				previous = current
		qdel(line)
