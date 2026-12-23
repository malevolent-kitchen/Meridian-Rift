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

/// Pixel offsets can put the center of a cropped tip beyond the last turf.
/datum/unit_test/beam_map_edge/Run()
	var/turf/edge = locate(1, run_loc_floor_bottom_left.y, run_loc_floor_bottom_left.z)
	var/datum/beam/line = new(edge, edge, icon_state = "lightning1", override_origin_pixel_x = 20, override_target_pixel_x = -20, animate = FALSE)
	line.Start()
	var/obj/effect/ebeam/tip = line.elements[2]
	TEST_ASSERT_EQUAL(tip.loc, edge, "The tip must stay on the edge turf.")
	TEST_ASSERT_EQUAL(tip.pixel_x, -29, "Moving the marker onto the map shifted the sprite.")
	line.Draw()
	TEST_ASSERT_EQUAL(line.elements[2], tip, "The redraw lost a marker sharing the edge turf.")
	qdel(line)

/// Keep a crossing target on every beam tile while drawing just one continuous sprite.
/datum/unit_test/beam_diagonal_joints/Run()
	var/obj/item/wrench/start = EASY_ALLOCATE()
	var/obj/item/wrench/end = allocate(/obj/item/wrench, get_step(run_loc_floor_bottom_left, EAST))
	for(var/state in list("medbeam", "b_beam"))
		var/segment_type = state == "medbeam" ? /obj/effect/ebeam/medical : /obj/effect/ebeam
		var/datum/beam/line = new(start, end, icon_state = state, beam_type = segment_type, animate = FALSE)
		line.Start()
		for(var/list/offset as anything in list(list(256, 64), list(64, 0), list(256, -32), list(-128, 128), list(75, 100), list(384, 0)))
			end.pixel_x = offset[1] - ICON_SIZE_X
			end.pixel_y = offset[2]
			line.Draw()
			var/distance = round(sqrt(offset[1] ** 2 + offset[2] ** 2))
			TEST_ASSERT_EQUAL(length(line.elements), ceil(distance / ICON_SIZE_Y), "[state] lost crossing checks.")
			var/shown = 0
			for(var/obj/effect/ebeam/part as anything in line.elements)
				TEST_ASSERT(istype(part, segment_type) && part.owner == line && isturf(part.loc), "[state] lost a crossing target.")
				shown += length(part.vis_contents)
			TEST_ASSERT_EQUAL(shown, 1, "[state] must have one continuous sprite.")
			var/obj/effect/ebeam/middle = line.elements[ceil(length(line.elements) / 2)]
			var/obj/effect/ebeam/sprite = middle.vis_contents[1]
			var/matrix/pose = sprite.transform
			var/icon/strip = icon(sprite.icon)
			var/half = strip.Height() / 2
			var/center_x = pose.c + (middle.x - start.x) * ICON_SIZE_X
			var/center_y = pose.f + (middle.y - start.y) * ICON_SIZE_Y + sprite.pixel_y + half - ICON_SIZE_Y / 2
			TEST_ASSERT(abs(center_x - pose.b * half) < 1.1 && abs(center_y - pose.e * half) < 1.1, "[state] detached from its origin.")
			TEST_ASSERT(abs(center_x + pose.b * half - offset[1]) < 1.1 && abs(center_y + pose.e * half - offset[2]) < 1.1, "[state] missed its target.")

		var/obj/effect/ebeam/first = line.elements[1]
		end.pixel_x = 12 * ICON_SIZE_X
		end.pixel_y = 0
		line.Draw()
		TEST_ASSERT_EQUAL(line.elements[1], first, "Switching to individual sprites replaced an unmoved segment.")
		for(var/obj/effect/ebeam/part as anything in line.elements)
			TEST_ASSERT_EQUAL(length(part.vis_contents), 1, "A long [state] should be visible beyond the middle tile's view.")
		end.pixel_x = 11 * ICON_SIZE_X
		line.Draw()
		TEST_ASSERT_EQUAL(line.elements[1], first, "Switching back to a strip replaced an unmoved segment.")
		TEST_ASSERT(!length(first.vis_contents) && !first.shared_emissive, "The strip retained a separate segment's visual or emissive.")
		var/obj/effect/ebeam/anchor = line.elements[6]
		TEST_ASSERT(!anchor.pixel_x && !anchor.pixel_y && length(anchor.vis_contents) == 1, "The strip inherited the previous segment's position.")
		end.pixel_x = 0
		line.Draw()
		TEST_ASSERT_EQUAL(line.elements[1], first, "Shrinking to one tile replaced an unmoved segment.")
		var/obj/effect/ebeam/restored = first.vis_contents[1]
		TEST_ASSERT_EQUAL(restored.icon_state, state, "A single tile retained the strip.")
		TEST_ASSERT_EQUAL(restored.pixel_y, 0, "A single tile retained the strip offset.")
		qdel(line)
