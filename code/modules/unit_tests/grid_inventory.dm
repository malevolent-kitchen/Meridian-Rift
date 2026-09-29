/// Waits up to 10 ticks for a zero-delay timer to make a condition true. The caller asserts it afterwards.
#define GRID_TEST_WAIT(condition) for(var/_grid_test_tick in 1 to 10) { if(condition) { break }; sleep(world.tick_lag) }

/datum/unit_test/grid_inventory_packing/Run()
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	var/obj/item/item = allocate(/obj/item, run_loc_floor_bottom_left)
	item.storage_footprint = list(2, 3)
	TEST_ASSERT(!grid.fits(item, 7, 1), "Rectangle crossed right edge")
	TEST_ASSERT(!grid.fits(item, 1, 3), "Rectangle crossed top edge")
	TEST_ASSERT(!grid.fits(item, 0, 1), "Zero coordinate accepted")
	TEST_ASSERT(!grid.fits(item, 1.5, 1), "Fractional coordinate accepted")
	TEST_ASSERT(grid.fits(item, 5, 3, TRUE), "Rotated 3x2 should fit at top right")
	TEST_ASSERT(grid.attempt_insert(item, messages = FALSE), "Empty grid rejected fitting item")
	var/datum/grid_placement/placement = grid.placements[item]
	TEST_ASSERT_EQUAL(placement.x, 1, "First-fit column")
	TEST_ASSERT_EQUAL(placement.y, 1, "First-fit row")
	TEST_ASSERT_EQUAL(placement.rotated, FALSE, "Prefer original orientation")
	var/obj/item/other = allocate(/obj/item, run_loc_floor_bottom_left)
	other.storage_footprint = list(1, 1)
	TEST_ASSERT(!grid.fits(other, 2, 3), "Overlap accepted")
	TEST_ASSERT(grid.fits(item, 1, 1), "Move collided with itself")
	// Fill columns 3-6, leaving a 1x3 fragment that only the rotated item can use.
	other.storage_footprint = list(4, 3)
	TEST_ASSERT(grid.attempt_insert(other, messages = FALSE), "Second rectangle failed insertion")
	var/obj/item/last = allocate(/obj/item, run_loc_floor_bottom_left)
	last.storage_footprint = list(3, 1)
	TEST_ASSERT(grid.attempt_insert(last, messages = FALSE), "First fit did not try both orientations")
	placement = grid.placements[last]
	TEST_ASSERT_EQUAL(placement.x, 7, "Fragment column")
	TEST_ASSERT_EQUAL(placement.rotated, TRUE, "Fragment orientation")
	TEST_ASSERT_EQUAL(last.dir, initial(last.dir), "Inventory rotation changed world direction")
	var/obj/item/top_row = allocate(/obj/item, run_loc_floor_bottom_left)
	top_row.storage_footprint = list(7, 1)
	TEST_ASSERT(grid.attempt_insert(top_row, messages = FALSE), "The fourth row did not take a full-width item")
	var/obj/item/no_room = allocate(/obj/item, run_loc_floor_bottom_left)
	TEST_ASSERT(!grid.can_insert(no_room, messages = FALSE), "Full grid admitted another item")
	grid.attempt_remove(other, run_loc_floor_bottom_left, silent = TRUE)
	TEST_ASSERT_EQUAL(grid.placements[last], placement, "Removal repacked another item")

/datum/unit_test/grid_inventory_lifecycle/Run()
	var/obj/item/storage/backpack/grid_samples/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	TEST_ASSERT_EQUAL(length(grid.placements), 4, "Preloaded items were not tracked")
	var/obj/item/crowbar/grid_sample/bar = locate() in bag
	var/datum/grid_placement/original = grid.placements[bar]
	bar.storage_footprint = list(8, 1)
	bar.storage_footprint_changed()
	TEST_ASSERT(bar in grid.overflow, "Unplaceable size change was not retained in overflow")
	TEST_ASSERT_EQUAL(bar.loc, bag, "Resize ejected an item")
	TEST_ASSERT(QDELETED(original), "Old placement leaked")
	var/obj/item/extra = allocate(/obj/item, run_loc_floor_bottom_left)
	TEST_ASSERT(!grid.can_insert(extra, messages = FALSE), "Overflow did not block insertion")
	bar.forceMove(run_loc_floor_bottom_left)
	TEST_ASSERT_EQUAL(length(grid.overflow), 0, "Direct removal did not clear overflow")
	TEST_ASSERT(grid.can_insert(extra, messages = FALSE), "Insertion did not recover after overflow cleared")
	extra.forceMove(bag)
	TEST_ASSERT(grid.placements[extra], "Direct movement was not tracked")
	qdel(extra)
	TEST_ASSERT(!(extra in grid.placements), "Deleted item retained a placement")
	TEST_ASSERT(!(extra in grid.occupancy), "Deleted item retained occupied cells")
	var/obj/item/stack/sheet/iron/stack = allocate(__IMPLIED_TYPE__, bag, 5)
	stack.use(1)
	TEST_ASSERT(grid.placements[stack], "Stack change lost placement")
	stack.update_weight_class(WEIGHT_CLASS_GIGANTIC)
	TEST_ASSERT_NOTEQUAL(stack.loc, bag, "An item grown past the size limit stayed in the backpack")
	TEST_ASSERT(!(stack in grid.overflow), "An item grown past the size limit kept a take-only slot")

/datum/unit_test/grid_inventory_access/Run()
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	var/mob/living/carbon/human/consistent/first = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/mob/living/carbon/human/consistent/second = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	first.active_storage = grid
	second.active_storage = grid
	var/obj/item/item = allocate(/obj/item, bag)
	item.storage_footprint = list(1, 2)
	item.storage_footprint_changed()
	var/revision = grid.revision
	TEST_ASSERT(grid.move_item(first, item, 3, 1, TRUE, revision), "Valid viewer move failed")
	var/datum/grid_placement/moved = grid.placements[item]
	TEST_ASSERT(!grid.move_item(second, item, 5, 1, FALSE, revision), "Stale concurrent move succeeded")
	TEST_ASSERT(!grid.move_item(first, item, 7, 3, TRUE, grid.revision), "Out-of-bounds move succeeded")
	TEST_ASSERT_EQUAL(grid.placements[item], moved, "Invalid move lost original placement")
	grid.set_locked(STORAGE_FULLY_LOCKED)
	TEST_ASSERT(!grid.move_item(first, item, 1, 1, FALSE, grid.revision), "Locked storage allowed a move")
	grid.set_locked(STORAGE_NOT_LOCKED)
	first.active_storage = null
	TEST_ASSERT(!grid.move_item(first, item, 1, 1, FALSE, grid.revision), "Closed viewer moved an item")
	item.forceMove(run_loc_floor_bottom_left)
	TEST_ASSERT(!grid.move_item(second, item, 1, 1, FALSE, grid.revision), "Item outside storage was moved")
	second.active_storage = null

/datum/unit_test/grid_inventory_restrictions/Run()
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	var/obj/item/item = allocate(/obj/item, run_loc_floor_bottom_left)
	item.storage_footprint = list(1, 1)
	grid.max_slots = 1
	grid.max_total_storage = 1
	TEST_ASSERT(grid.can_insert(item, messages = FALSE), "Legacy capacity still limits the grid")
	item.update_weight_class(WEIGHT_CLASS_BULKY)
	TEST_ASSERT(!grid.can_insert(item, messages = FALSE), "Individual weight restriction was bypassed")
	grid.set_holdable(exception_hold_list = /obj/item)
	TEST_ASSERT(grid.can_insert(item, messages = FALSE), "Size exception was lost")
	grid.set_holdable(cant_hold_list = /obj/item)
	TEST_ASSERT(!grid.can_insert(item, messages = FALSE), "Deny list was bypassed")
	grid.set_holdable()
	var/obj/item/storage/backpack/nested = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	grid.max_specific_storage = WEIGHT_CLASS_BULKY
	TEST_ASSERT(!grid.can_insert(nested, messages = FALSE), "Equal-size nesting was allowed")
	TEST_ASSERT(!grid.can_insert(bag, messages = FALSE), "Self insertion was allowed")
	var/datum/storage/ordinary = nested.atom_storage
	ordinary.max_slots = 0
	TEST_ASSERT(!ordinary.can_insert(item, messages = FALSE), "Ordinary storage capacity changed")

/datum/unit_test/grid_inventory_appearance/Run()
	var/obj/item/storage/backpack/grid_samples/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	bag.atom_storage.enable_grid()
	for(var/obj/item/sample in bag)
		var/mutable_appearance/art = sample.get_storage_inventory_appearance()
		TEST_ASSERT_NOTEQUAL(art.icon, sample.icon, "[sample.type] did not use its dedicated art")
		var/atom/movable/screen/grid_inventory_art/sample_display = allocate(__IMPLIED_TYPE__)
		sample_display.bind(sample)
		var/list/footprint = sample.get_storage_footprint()
		var/matrix/quarter_turn
		for(var/rotated in 0 to 3)
			var/width = footprint[rotated % 2 ? 2 : 1]
			var/height = footprint[rotated % 2 ? 1 : 2]
			var/datum/grid_placement/sample_placement = new(1, 1, width, height, rotated)
			sample_display.render(sample_placement)
			var/mutable_appearance/rendered = sample_display.overlays[1]
			var/icon/rendered_icon = icon(rendered.icon)
			TEST_ASSERT_EQUAL(rendered.pixel_x * 2 + rendered_icon.Width(), width * 24, "[sample.type] art is not horizontally centered (rotated=[rotated])")
			TEST_ASSERT_EQUAL(rendered.pixel_y * 2 + rendered_icon.Height(), height * 24, "[sample.type] art is not vertically centered (rotated=[rotated])")
			var/matrix/transform = rendered.transform
			var/fitted_width = abs(transform.a) * rendered_icon.Width() + abs(transform.b) * rendered_icon.Height()
			var/fitted_height = abs(transform.d) * rendered_icon.Width() + abs(transform.e) * rendered_icon.Height()
			TEST_ASSERT(fitted_width <= width * 24 - 3.99 && fitted_height <= height * 24 - 3.99, "[sample.type] art extends outside its footprint")
			TEST_ASSERT(abs(fitted_width - (width * 24 - 4)) < 0.01 || abs(fitted_height - (height * 24 - 4)) < 0.01, "[sample.type] art was shrunk using another icon's dimensions")
			if(rotated == 1)
				quarter_turn = transform
			else if(rotated == 2)
				TEST_ASSERT(transform.a < 0 && transform.e < 0 && abs(transform.b) < 0.01 && abs(transform.d) < 0.01, "[sample.type] half turn did not invert both artwork axes")
			else if(rotated == 3)
				TEST_ASSERT(transform.b * quarter_turn.b < 0 && transform.d * quarter_turn.d < 0, "[sample.type] left and right quarter turns rendered identically")
			qdel(sample_placement)
	var/obj/item/lighter/grid_sample/lighter = locate() in bag
	lighter.lit = TRUE
	lighter.update_appearance()
	var/mutable_appearance/lit_art = lighter.get_storage_inventory_appearance()
	TEST_ASSERT_EQUAL(lit_art.icon, lighter.icon, "Lit lighter did not show its live flame appearance")
	TEST_ASSERT_EQUAL(length(lit_art.overlays), 1, "HUD lost the engraving or retained a world lighting mask")
	var/obj/item/crowbar/grid_sample/item = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	item.color = "#aaccff"
	var/original_appearance = item.appearance
	var/atom/movable/screen/grid_inventory_art/display = allocate(__IMPLIED_TYPE__)
	display.bind(item)
	var/datum/grid_placement/placement = new(1, 1, 3, 1, TRUE)
	display.render(placement)
	TEST_ASSERT_EQUAL(item.appearance, original_appearance, "HUD rendering mutated world appearance")
	TEST_ASSERT_EQUAL(item.screen_loc, null, "World item acquired a HUD location")
	TEST_ASSERT_EQUAL(length(display.overlays), 1, "Inventory display should contain only the item art")
	qdel(placement)

/**
 * Returns the fill at the centre of a grid cell's feedback icon, or null when the cell is unfilled.
 */
/proc/grid_inventory_cell_fill(atom/movable/screen/grid_inventory/cell)
	var/icon/cell_icon = icon(cell.icon)
	return cell_icon.GetPixel(12, 12)

/**
 * Returns every object the client draws for a storage interface, following visual contents down from its screen objects.
 */
/proc/grid_inventory_drawn_objects(datum/storage_interface/interface)
	var/list/objects = list()
	for(var/atom/movable/element in interface.list_ui_elements())
		objects |= element
	for(var/index = 1, index <= length(objects), index++)
		var/atom/movable/element = objects[index]
		objects |= element.vis_contents
	return objects

/**
 * Returns a panel's grid cell at a grid position, counted from 1,1 at the bottom-left.
 */
/proc/grid_inventory_cell_at(datum/storage_interface/grid/panel, cell_x, cell_y)
	return panel.grid_cells[(cell_y - 1) * panel.columns + cell_x]

/**
 * Returns the positions of a panel's cells showing a fill, as "x,y" pairs in cell order separated by spaces.
 *
 * Arguments:
 * - panel: The panel to read.
 * - fill: The fill to look for, as grid_inventory_cell_fill() reads it.
 */
/proc/grid_inventory_filled_cells(datum/storage_interface/grid/panel, fill)
	var/list/filled = list()
	for(var/atom/movable/screen/grid_inventory/cell as anything in panel.grid_cells)
		if(grid_inventory_cell_fill(cell) == fill)
			filled += "[cell.cell_x],[cell.cell_y]"
	return jointext(filled, " ")

/**
 * Moves a viewer's pointer onto a grid cell, as their client would.
 */
/proc/grid_inventory_mouse_enter(mob/user, atom/movable/screen/grid_inventory/cell)
	usr = user
	cell.MouseEntered()

/**
 * Moves a viewer's pointer off a grid cell, as their client would.
 */
/proc/grid_inventory_mouse_exit(mob/user, atom/movable/screen/grid_inventory/cell)
	usr = user
	cell.MouseExited()

/**
 * Waits two ticks, so deferred pointer exits settle. When they rightly keep the hover nothing changes, so there is no
 * condition to wait for.
 */
/proc/grid_inventory_settle_hover()
	var/settled = world.time + 2 * world.tick_lag
	GRID_TEST_WAIT(world.time >= settled)

/**
 * Stamps every cell of some panels with an icon no panel paints, so any later repaint shows; see
 * grid_inventory_repainted_cells(). Returns the stamped cells.
 */
/proc/grid_inventory_stamp_cells(list/panels)
	var/list/cells = list()
	for(var/datum/storage_interface/grid/panel as anything in panels)
		for(var/atom/movable/screen/grid_inventory/cell as anything in panel.grid_cells)
			cell.icon = 'icons/blanks/32x32.dmi'
			cells += cell
	return cells

/**
 * Returns the cells whose icon was replaced since grid_inventory_stamp_cells() stamped them.
 */
/proc/grid_inventory_repainted_cells(list/cells)
	var/list/repainted = list()
	for(var/atom/movable/screen/grid_inventory/cell as anything in cells)
		if(cell.icon != 'icons/blanks/32x32.dmi')
			repainted += cell
	return repainted

/datum/unit_test/grid_inventory_interface/Run()
	var/obj/item/storage/backpack/grid_samples/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage_interface/grid/first = new('icons/hud/screen_midnight.dmi', grid, user)
	var/datum/storage_interface/grid/second = new('icons/hud/screen_retro.dmi', grid, user)
	first.update_position(4, 16, 2, 16, 7, 3, user, bag)
	second.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/icon/original_frame = icon(first.frame.icon)
	TEST_ASSERT_EQUAL(original_frame.Width(), 176, "Seven-column panel is not compact")
	TEST_ASSERT_EQUAL(original_frame.Height(), 128, "Four-row panel is not compact")
	TEST_ASSERT_EQUAL(length(first.item_displays), 4, "Missing preloaded displays")
	var/obj/item/item = bag.contents[1]
	var/atom/movable/screen/grid_inventory_art/display = first.item_displays[item]
	TEST_ASSERT_NOTEQUAL(display, second.item_displays[item], "Viewer displays are shared")
	var/datum/grid_placement/placement = grid.placements[item]
	// Screen objects ignore pixel offsets, so the positioned frame must be drawn through the holder.
	TEST_ASSERT_EQUAL(length(first.list_ui_elements()), 1, "Panel contents joined the client screen instead of the holder")
	TEST_ASSERT(first.frame in first.holder.vis_contents, "The frame is not drawn through its holder")
	TEST_ASSERT(display in first.frame.vis_contents, "Item artwork is not drawn through the frame")
	TEST_ASSERT(first.frame.pixel_x == first.position_x - 32 && first.frame.pixel_y == first.position_y - 32, "The panel position was not applied to its frame")
	var/list/elements = grid_inventory_drawn_objects(first)
	var/panel_objects = length(first.frame.vis_contents)
	first.update_position(4, 16, 2, 16, 7, 3, user, bag)
	TEST_ASSERT_EQUAL(first.item_displays[item], display, "Refresh replaced a display")
	TEST_ASSERT_EQUAL(length(first.frame.vis_contents), panel_objects, "Refresh grew HUD object count")
	first.position_x = 72
	first.position_y = 64
	first.reposition()
	var/frame_x = first.frame.pixel_x
	var/frame_y = first.frame.pixel_y
	var/art_x = display.pixel_x
	var/art_y = display.pixel_y
	first.update_ui_style('icons/hud/screen_retro.dmi')
	var/icon/updated_frame = icon(first.frame.icon)
	TEST_ASSERT_NOTEQUAL(updated_frame.GetPixel(10, 10), original_frame.GetPixel(10, 10), "Theme switch did not change the visible panel background")
	TEST_ASSERT(first.frame.pixel_x == frame_x && first.frame.pixel_y == frame_y, "Theme switch reset the moved panel position")
	TEST_ASSERT_EQUAL(first.item_displays[item], display, "Theme switch replaced an item display")
	TEST_ASSERT(display.pixel_x == art_x && display.pixel_y == art_y, "Theme switch displaced item artwork")
	TEST_ASSERT_EQUAL(length(first.frame.vis_contents), panel_objects, "Theme switch grew HUD object count")
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	session.add_panel(grid, first)
	// Joining the dock moved the panel.
	frame_x = first.frame.pixel_x
	frame_y = first.frame.pixel_y
	session.mouse_down(null, first.titlebar, null, null, "button=left;left=1;screen-loc=3:0,3:0")
	var/list/child_appearances = list()
	for(var/atom/movable/element as anything in first.frame.vis_contents)
		child_appearances[element] = element.appearance
	var/frame_appearance = first.frame.appearance
	session.mouse_drag(null, first.titlebar, null, null, null, null, null, "button=left;left=1;screen-loc=12:0,14:0")
	// The client draws a title drag, so the server changes nothing until release. Released at 384,448, the panel lands
	// more than 48 pixels above the dock's top, out of its reach.
	TEST_ASSERT(first.frame.appearance == frame_appearance, "A title drag moved the panel before release")
	session.mouse_up(null, first.titlebar, null, null, "button=left;left=1;screen-loc=12:0,14:0")
	TEST_ASSERT(first.frame.pixel_x != frame_x || first.frame.pixel_y != frame_y, "Releasing a title drag did not move the panel")
	// The frame carries its contents, so moving it must not resend any of them.
	for(var/atom/movable/element as anything in first.frame.vis_contents)
		TEST_ASSERT(element.appearance == child_appearances[element], "A title drag changed [element.name || element.type] instead of only the frame")
	TEST_ASSERT_EQUAL(length(first.frame.vis_contents), panel_objects, "A title drag allocated new HUD objects")
	session.cancel_drag()
	qdel(session)
	qdel(first)
	for(var/atom/movable/screen/element as anything in elements)
		TEST_ASSERT(QDELETED(element), "Closing the interface retained a screen object")
	TEST_ASSERT_EQUAL(grid.placements[item], placement, "Closing the interface lost placement")
	var/atom/movable/screen/grid_inventory_art/second_display = second.item_displays[item]
	TEST_ASSERT(!QDELETED(second_display), "Closing one viewer deleted another viewer's display")
	qdel(second)

/datum/unit_test/grid_inventory_drag_rotation/Run()
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/item = allocate(/obj/item, run_loc_floor_bottom_left)
	item.storage_footprint = list(1, 2)
	TEST_ASSERT(grid.attempt_insert(item, messages = FALSE), "Drag fixture did not fit")
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', grid, user)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	// A synthetic viewer can exercise the gesture owner without a connected client's screen list.
	session.add_panel(grid, panel)
	session.drag_panel = panel
	session.drag_source = panel.grid_cells[1]
	session.drag_item = item
	session.drag_revision = grid.revision
	TEST_ASSERT(!session.rotate_drag(1), "Rotation consumed input without a held mouse button")
	session.mouse_held = TRUE
	TEST_ASSERT(session.rotate_drag(-1), "Left rotation was not consumed")
	TEST_ASSERT_EQUAL(session.drag_rotation, 3, "Left rotation did not wrap to 270 degrees")
	TEST_ASSERT(session.is_dragging(), "Rotating before pointer movement did not start a drag")
	TEST_ASSERT(panel.preview_display.alpha > 0, "Rotating did not show a placement preview")
	TEST_ASSERT(session.rotate_drag(1), "Right rotation was not consumed")
	TEST_ASSERT_EQUAL(session.drag_rotation, 0, "Opposite rotations did not restore the starting orientation")
	TEST_ASSERT(session.rotate_drag(1), "Second right rotation was not consumed")
	session.pointer_dragged = TRUE
	TEST_ASSERT(session.mouse_up(null, null, null, null, "button=left;left=1") & COMPONENT_CLIENT_MOUSEUP_INTERCEPT, "Drag release did not suppress pickup")
	TEST_ASSERT_EQUAL(panel.preview_display.alpha, 0, "Released drag retained its preview")
	TEST_ASSERT(session.is_dragging() && session.drag_item == item, "MouseUp discarded the pending drop payload")
	TEST_ASSERT(!session.rotate_drag(1), "Released drag still consumed rotation input")
	panel.receive_drop(session.drag_source)
	var/datum/grid_placement/placement = grid.placements[item]
	TEST_ASSERT_EQUAL(placement.rotated, 1, "Same-cell drop lost its pending quarter turn")
	TEST_ASSERT_EQUAL(placement.width, 2, "Quarter turn did not swap footprint width")
	TEST_ASSERT_EQUAL(placement.height, 1, "Quarter turn did not swap footprint height")
	TEST_ASSERT(grid.move_item(user, item, 1, 1, 2, grid.revision), "Half-turn placement failed")
	placement = grid.placements[item]
	TEST_ASSERT_EQUAL(placement.width, 1, "Half turn incorrectly swapped footprint width")
	TEST_ASSERT_EQUAL(placement.height, 2, "Half turn incorrectly swapped footprint height")
	session.cancel_drag()
	TEST_ASSERT(!session.is_dragging() && !session.drag_item && !session.drag_panel, "Cancelled drag retained its payload")
	TEST_ASSERT(!session.rotate_drag(-1), "Cancelled drag consumed rotation input")
	// A stationary rotation has no native MouseDrop event to finish its placement. Pressed on its top cell, the item
	// turns about that cell and stays inside the grid.
	session.drag_panel = panel
	session.drag_source = panel.grid_cells[panel.columns + 1]
	session.drag_item = item
	session.drag_grab = list(0, 1)
	session.drag_revision = grid.revision
	session.drag_rotation = placement.rotated
	session.mouse_held = TRUE
	TEST_ASSERT(session.rotate_drag(-1), "Stationary rotation was not consumed")
	TEST_ASSERT(session.mouse_up(null, null, null, null, "button=left;left=1") & COMPONENT_CLIENT_MOUSEUP_INTERCEPT, "Stationary rotation release did not suppress pickup")
	placement = grid.placements[item]
	TEST_ASSERT_EQUAL(placement.rotated, 1, "Stationary rotation was not committed on MouseUp")
	TEST_ASSERT(!session.is_dragging() && !session.drag_item && !session.drag_panel, "Stationary rotation retained its completed gesture")
	qdel(session)
	TEST_ASSERT_NULL(user.grid_inventory, "Deleted session remained attached to its viewer")
	qdel(panel)

/datum/unit_test/grid_inventory_external_drag/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, user)
	TEST_ASSERT(user.equip_to_slot_if_possible(bag, ITEM_SLOT_BACK), "Could not equip the drag target bag")
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', grid, user)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	session.add_panel(grid, panel)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/obj/item/crowbar/item = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(user.put_in_hands(item), "External drag fixture could not hold its item")
	var/params = "button=left;left=1;screen-loc=5:16,3:16"
	session.mouse_down(null, item, null, null, params)
	TEST_ASSERT_EQUAL(session.drag_item, item, "Inventory item did not become the drag payload")
	var/atom/movable/screen/grid_inventory/target = panel.grid_cells[12]
	session.mouse_drag(null, item, target, null, null, null, null, params)
	TEST_ASSERT(session.dragging && panel.preview_display.alpha, "Inventory drag did not show a placement preview")
	TEST_ASSERT(session.rotate_drag(1), "Inventory drag could not rotate")
	session.mouse_up(null, target, null, null, params)
	panel.receive_drop(target)
	TEST_ASSERT_EQUAL(item.loc, bag, "Inventory drop did not insert into the bag")
	var/datum/grid_placement/placement = grid.placements[item]
	TEST_ASSERT_EQUAL(placement.x, 5, "Inventory drop ignored the target column")
	TEST_ASSERT_EQUAL(placement.y, 2, "Inventory drop ignored the target row")
	TEST_ASSERT_EQUAL(placement.rotated, 1, "Inventory drop lost the preview rotation")
	session.cancel_drag()
	// A worn item follows the same path and must still obey unequip restrictions.
	var/obj/item/clothing/glasses/regular/glasses = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(user.equip_to_slot_if_possible(glasses, ITEM_SLOT_EYES), "Could not equip the drag fixture")
	session.mouse_down(null, glasses, null, null, params)
	session.mouse_drag(null, glasses, panel.grid_cells[1], null, null, null, null, params)
	ADD_TRAIT(glasses, TRAIT_NODROP, TRAIT_GENERIC)
	panel.receive_drop(panel.grid_cells[1])
	TEST_ASSERT_EQUAL(user.get_item_by_slot(ITEM_SLOT_EYES), glasses, "Inventory drag bypassed no-drop")
	REMOVE_TRAIT(glasses, TRAIT_NODROP, TRAIT_GENERIC)
	TEST_ASSERT(session.dragging && session.can_drag_item(), "Worn drag lost its gesture or source access")
	TEST_ASSERT(grid.can_insert(glasses, user, messages = FALSE), "Unlocked glasses failed storage restrictions")
	TEST_ASSERT(grid.fits(glasses, 1, 1, session.drag_rotation), "Glasses do not fit their drop target")
	panel.receive_drop(panel.grid_cells[1])
	TEST_ASSERT_EQUAL(glasses.loc, bag, "Worn inventory item did not transfer")
	TEST_ASSERT_NULL(user.get_item_by_slot(ITEM_SLOT_EYES), "Worn drag left a stale equipment slot")
	session.cancel_drag()
	var/obj/item/crowbar/held = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	user.put_in_hands(held)
	var/atom/movable/screen/inventory/hand/hand = allocate(__IMPLIED_TYPE__)
	// HUD backgrounds and the real item sprite must resolve to the same payload.
	var/datum/hud/test_hud = allocate(/datum/hud, user)
	hand.set_new_hud(test_hud)
	hand.held_index = user.active_hand_index
	session.mouse_down(null, hand, null, null, params)
	TEST_ASSERT_EQUAL(session.drag_item, held, "Hand-slot background did not resolve its held item")
	session.mouse_drag(null, hand, panel.grid_cells[28], null, null, null, null, params)
	panel.receive_drop(panel.grid_cells[28])
	TEST_ASSERT(user.is_holding(held), "Out-of-bounds inventory drop lost its item")
	session.mouse_drag(null, hand, bag, null, null, null, null, params)
	TEST_ASSERT(session.receive_inventory_drop(hand, bag), "Open bag inventory icon did not receive the drop")
	TEST_ASSERT_EQUAL(held.loc, bag, "Open bag inventory icon failed to auto-place the item")
	session.cancel_drag()
	hand.set_new_hud(null)
	qdel(session)
	qdel(panel)
	qdel(test_hud)

/datum/unit_test/grid_inventory_container_drop/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	var/obj/item/storage/grid_inventory_strip_fixture/nested = allocate(__IMPLIED_TYPE__, bag)
	var/datum/storage/inner = nested.atom_storage
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', grid, user)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	session.add_panel(grid, panel)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/atom/movable/screen/grid_inventory/target = panel.grid_cells[1]
	TEST_ASSERT_EQUAL(target.item, nested, "Container drop fixture has no target")
	var/obj/item/crowbar/grid_sample/item = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	user.put_in_hands(item)
	var/params = "button=left;left=1;screen-loc=5:16,3:16"
	session.mouse_down(null, item, null, null, params)
	session.mouse_drag(null, item, target, null, null, null, null, params)
	panel.receive_drop(target)
	TEST_ASSERT_EQUAL(item.loc, nested, "Dropping onto a closed nested container did not insert")
	var/datum/grid_placement/placement = inner.placements[item]
	TEST_ASSERT_EQUAL(placement.height, 1, "Automatic insertion did not rotate to fit")
	TEST_ASSERT_EQUAL(placement.width, 3, "Automatic insertion changed the item footprint")
	session.cancel_drag()
	// Repeat from another grid, with no free hand involved.
	var/obj/item/crowbar/grid_sample/second = allocate(__IMPLIED_TYPE__, bag)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/atom/movable/screen/grid_inventory/source_cell
	for(var/atom/movable/screen/grid_inventory/cell as anything in panel.grid_cells)
		if(cell.item == second)
			source_cell = cell
			break
	session.mouse_down(null, source_cell, null, null, params)
	session.mouse_drag(null, source_cell, target, null, null, null, null, params)
	inner.set_locked(STORAGE_FULLY_LOCKED)
	panel.receive_drop(target)
	TEST_ASSERT_EQUAL(second.loc, bag, "Container drop ignored the destination lock")
	inner.set_locked(STORAGE_NOT_LOCKED)
	panel.receive_drop(target)
	TEST_ASSERT_EQUAL(second.loc, nested, "Grid-to-container drop did not transfer")
	TEST_ASSERT_NULL(grid.placements[second], "Grid-to-container drop retained source occupancy")
	session.cancel_drag()
	var/obj/item/crowbar/grid_sample/third = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	user.put_in_hands(third)
	session.mouse_down(null, third, null, null, params)
	session.mouse_drag(null, third, target, null, null, null, null, params)
	panel.receive_drop(target)
	TEST_ASSERT(user.is_holding(third), "Full destination lost the held item")
	TEST_ASSERT_EQUAL(length(inner.overflow), 0, "Container drop overflowed the grid")
	qdel(session)
	qdel(panel)
	// Ordinary nested storage must reject footprints that cannot fit its fixed cells,
	// even while closed. The slot count alone is not a geometric capacity check.
	var/obj/item/storage/medkit/grid_sample/kit = allocate(__IMPLIED_TYPE__, bag)
	var/obj/item/too_wide = allocate(/obj/item, run_loc_floor_bottom_left)
	too_wide.w_class = WEIGHT_CLASS_SMALL
	too_wide.storage_footprint = list(4, 1)
	TEST_ASSERT(!kit.atom_storage.attempt_insert(too_wide, messages = FALSE), "Closed 3x3 medkit accepted a 4x1 item by expanding its grid")
	var/datum/storage/kit_storage = kit.atom_storage
	TEST_ASSERT(kit_storage.grid_enabled, "Closed nested storage did not acquire packing constraints")
	// Leave only the top row free, so the crowbar has to turn sideways to fit.
	var/obj/item/filler = allocate(/obj/item, run_loc_floor_bottom_left)
	filler.w_class = WEIGHT_CLASS_SMALL
	filler.storage_footprint = list(3, 2)
	TEST_ASSERT(kit_storage.attempt_insert(filler, messages = FALSE), "Medkit fixture rejected its 3x2 filler")
	panel = allocate(/datum/storage_interface/grid, 'icons/hud/screen_midnight.dmi', grid, user)
	session = allocate(/datum/grid_inventory_session, user)
	session.add_panel(grid, panel)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	for(var/atom/movable/screen/grid_inventory/cell as anything in panel.grid_cells)
		if(cell.item == kit)
			target = cell
			break
	session.mouse_down(null, third, null, null, params)
	session.mouse_drag(null, third, target, null, null, null, null, params)
	panel.receive_drop(target)
	TEST_ASSERT_EQUAL(third.loc, kit, "Closed ordinary medkit rejected a fitting container drop")
	placement = kit_storage.placements[third]
	TEST_ASSERT_EQUAL(placement.width, 3, "Ordinary medkit did not auto-rotate the incoming crowbar")
	TEST_ASSERT_EQUAL(placement.height, 1, "Ordinary medkit grew instead of rotating")
	var/obj/item/lighter/grid_sample/no_room = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(!kit_storage.attempt_insert(no_room, messages = FALSE), "Nine occupied cells accepted another item")
	TEST_ASSERT_EQUAL(no_room.loc, run_loc_floor_bottom_left, "Failed ordinary insertion moved its source item")
	TEST_ASSERT_EQUAL(kit_storage.grid_height, 3, "Inserting into ordinary storage expanded its rows")
	TEST_ASSERT_EQUAL(length(kit_storage.overflow), 0, "Normal insertion used forced-content overflow as capacity")
	qdel(session)
	qdel(panel)

/datum/unit_test/grid_inventory_held_preview/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', bag.atom_storage, user)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	session.add_panel(bag.atom_storage, panel)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/obj/item/crowbar/grid_sample/held = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	user.put_in_hands(held)
	// A held item is held by its centre cell, so the crowbar fits around 2,2 upright or turned.
	var/atom/movable/screen/grid_inventory/hovered = panel.grid_cells[panel.columns + 2]
	var/icon/green_icon = icon(grid_inventory_cell_icon("#75bf9160", filled = TRUE))
	var/old_usr = usr
	usr = user
	hovered.MouseEntered()
	usr = old_usr
	TEST_ASSERT(panel.preview_display.alpha > 0, "Hovering with an active-hand item did not show a placement preview")
	TEST_ASSERT(session.rotate_drag(1), "Held-item hover did not support rotation")
	TEST_ASSERT_EQUAL(panel.preview_display.last_width, 3, "Held preview did not rotate its footprint")
	TEST_ASSERT(!session.dragging && !session.mouse_held, "Held preview started a mouse drag")
	var/icon/valid_icon = icon(hovered.icon)
	var/valid_fill = valid_icon.GetPixel(12, 12)
	TEST_ASSERT_EQUAL(valid_fill, green_icon.GetPixel(12, 12), "Held preview did not fill valid cells")
	// Turned and held by its centre, the crowbar hangs off the right edge from 7,1.
	var/atom/movable/screen/grid_inventory/edge = panel.grid_cells[7]
	usr = user
	edge.MouseEntered()
	usr = old_usr
	var/icon/invalid_icon = icon(edge.icon)
	TEST_ASSERT(invalid_icon.GetPixel(12, 12) != valid_fill, "Out-of-bounds held preview stayed green")
	usr = user
	edge.Click(null, null, "button=left;left=1")
	usr = old_usr
	TEST_ASSERT_EQUAL(user.get_active_held_item(), held, "Invalid held placement lost the item")
	session.mouse_down(null, hovered, null, null, "button=left;left=1")
	session.mouse_up(null, hovered, null, null, "button=left;left=1")
	usr = user
	hovered.Click(null, null, "button=left;left=1")
	usr = old_usr
	TEST_ASSERT_EQUAL(held.loc, bag, "Click did not insert the held preview")
	var/datum/grid_placement/placement = bag.atom_storage.placements[held]
	TEST_ASSERT_EQUAL(placement.rotated, 1, "Held-item click discarded the preview rotation")
	user.put_in_hands(held)
	var/obj/item/lighter/grid_sample/stored = allocate(__IMPLIED_TYPE__, bag)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/atom/movable/screen/grid_inventory/cell = panel.grid_cells[1]
	var/atom/movable/screen/grid_inventory/destination = panel.grid_cells[11]
	session.mouse_down(null, cell, null, null, "button=left;left=1")
	session.mouse_drag(null, cell, destination, null, null, null, null, "button=left;left=1")
	TEST_ASSERT_EQUAL(panel.preview_display.item, stored, "A stored-item drag displayed the active-hand item")
	panel.receive_drop(destination)
	placement = bag.atom_storage.placements[stored]
	TEST_ASSERT_EQUAL(placement.x, 4, "Stored-item drag did not reposition while a hand was occupied")
	TEST_ASSERT_EQUAL(user.get_active_held_item(), held, "Stored-item drag moved the held item")
	session.cancel_drag(destination)
	TEST_ASSERT_EQUAL(panel.preview_display.item, held, "Ending a stored-item drag did not restore the held preview")
	var/obj/item/storage/medkit/grid_sample/kit = allocate(__IMPLIED_TYPE__, bag)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/atom/movable/screen/grid_inventory/container_cell
	for(var/atom/movable/screen/grid_inventory/candidate as anything in panel.grid_cells)
		if(candidate.item == kit)
			container_cell = candidate
			break
	usr = user
	container_cell.MouseEntered()
	usr = old_usr
	TEST_ASSERT(panel.preview_display.alpha > 0, "Container hover hid the held item")
	TEST_ASSERT_EQUAL(panel.preview_display.item, held, "Container hover changed the displayed payload")
	for(var/atom/movable/screen/grid_inventory/candidate as anything in panel.grid_cells)
		var/icon/cell_icon = icon(candidate.icon)
		TEST_ASSERT_EQUAL(cell_icon.GetPixel(12, 12), candidate.item == kit ? green_icon.GetPixel(12, 12) : null, "Container hover must fill only the destination footprint")
	// Eligible destinations remain visible even when the held item is outside the panel.
	session.update_preview(null)
	var/icon/blue_icon = icon(grid_inventory_cell_icon("#66b8df60", filled = TRUE))
	for(var/atom/movable/screen/grid_inventory/candidate as anything in panel.grid_cells)
		var/icon/cell_icon = icon(candidate.icon)
		TEST_ASSERT_EQUAL(cell_icon.GetPixel(12, 12), candidate.item == kit ? blue_icon.GetPixel(12, 12) : null, "Eligible container did not receive its blue footprint")
	session.mouse_down(null, user.loc, null, null, "button=left;left=1")
	session.mouse_up(null, user.loc, null, null, "button=left;left=1")
	var/icon/after_click_icon = icon(container_cell.icon)
	TEST_ASSERT_EQUAL(after_click_icon.GetPixel(12, 12), blue_icon.GetPixel(12, 12), "Clicking outside the panel erased eligible containers")
	// Drain equipment/layout timers so the lock must announce its own change.
	sleep(1)
	kit.atom_storage.set_locked(STORAGE_FULLY_LOCKED)
	GRID_TEST_WAIT(!grid_inventory_cell_fill(container_cell))
	TEST_ASSERT_NULL(grid_inventory_cell_fill(container_cell), "Locked container remained blue")
	kit.atom_storage.set_locked(STORAGE_NOT_LOCKED)
	GRID_TEST_WAIT(grid_inventory_cell_fill(container_cell) == blue_icon.GetPixel(12, 12))
	TEST_ASSERT_EQUAL(grid_inventory_cell_fill(container_cell), blue_icon.GetPixel(12, 12), "Unlocking did not restore the eligible container hint")
	// The dragged payload, not the active hand, decides which containers are eligible.
	session.mouse_down(null, destination, null, null, "button=left;left=1")
	session.mouse_drag(null, destination, container_cell, null, null, null, null, "button=left;left=1")
	TEST_ASSERT_EQUAL(panel.preview_display.item, stored, "Container hover displayed the held item instead of the dragged item")
	session.cancel_drag()
	for(var/index in 1 to 3)
		var/obj/item/crowbar/grid_sample/filler = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
		TEST_ASSERT(kit.atom_storage.attempt_insert(filler, messages = FALSE), "Could not fill the container preview fixture")
	GRID_TEST_WAIT(!grid_inventory_cell_fill(container_cell))
	TEST_ASSERT_NULL(grid_inventory_cell_fill(container_cell), "Filling a closed container left its blue hint stale")
	usr = user
	container_cell.MouseExited()
	container_cell.MouseEntered()
	container_cell.Click(null, null, "button=left;left=1")
	usr = old_usr
	TEST_ASSERT(panel.preview_display.alpha > 0, "Rejected container hover hid the held item")
	var/icon/red_icon = icon(grid_inventory_cell_icon("#cf777760", filled = TRUE))
	var/icon/container_icon = icon(container_cell.icon)
	TEST_ASSERT_EQUAL(container_icon.GetPixel(12, 12), red_icon.GetPixel(12, 12), "Rejected container did not receive a red background")
	TEST_ASSERT_EQUAL(user.get_active_held_item(), held, "Blocked container click lost the held item")
	user.swap_hand()
	GRID_TEST_WAIT(!panel.preview_display.alpha)
	TEST_ASSERT_EQUAL(panel.preview_display.alpha, 0, "Swapping to an empty hand retained a held preview")
	TEST_ASSERT(!session.rotate_drag(1), "Rotation was consumed without a held or dragged item")
	// A deliberate rotation must not be undone by the preceding pickup's click record.
	user.next_click = -1
	user.next_move = -1
	usr = user
	container_cell.Click(null, null, "button=left;left=1")
	usr = old_usr
	TEST_ASSERT_EQUAL(user.get_active_held_item(), kit, "Could not pick up the container rotation fixture")
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	// Held by its centre, the kit fits around 2,2, inside its old footprint, where a stale click record would apply.
	session.update_preview(hovered)
	TEST_ASSERT(session.rotate_drag(1), "Picked-up container could not rotate in hover")
	usr = user
	hovered.Click(null, null, "button=left;left=1")
	usr = old_usr
	placement = bag.atom_storage.placements[kit]
	TEST_ASSERT(placement && placement.rotated == 1, "Click rollback replaced the chosen held rotation with the old placement")
	qdel(session)
	qdel(panel)

/datum/unit_test/grid_inventory_highlights/Run()
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/item = allocate(/obj/item, bag)
	item.storage_footprint = list(1, 2)
	item.storage_footprint_changed()
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', grid, user)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	session.add_panel(grid, panel)
	var/atom/movable/screen/grid_inventory/lower = panel.grid_cells[1]
	var/atom/movable/screen/grid_inventory/upper = panel.grid_cells[8]
	var/atom/movable/screen/grid_inventory/empty = panel.grid_cells[2]
	var/old_usr = usr
	usr = user
	lower.MouseEntered()
	usr = old_usr
	var/icon/lower_icon = icon(lower.icon)
	var/hover_fill = lower_icon.GetPixel(12, 12)
	TEST_ASSERT(hover_fill, "Hover did not fill the cell behind the item")
	var/icon/upper_icon = icon(upper.icon)
	TEST_ASSERT_EQUAL(upper_icon.GetPixel(12, 12), hover_fill, "Hover did not fill the whole item footprint")
	var/icon/empty_icon = icon(empty.icon)
	TEST_ASSERT_NULL(empty_icon.GetPixel(12, 12), "Hover highlighted an unrelated empty cell")
	usr = user
	upper.MouseEntered()
	lower.MouseExited()
	usr = old_usr
	upper_icon = icon(upper.icon)
	TEST_ASSERT_EQUAL(upper_icon.GetPixel(12, 12), hover_fill, "A late exit cleared the newly hovered item cell")
	usr = user
	upper.MouseExited()
	usr = old_usr
	GRID_TEST_WAIT(!grid_inventory_cell_fill(upper))
	upper_icon = icon(upper.icon)
	TEST_ASSERT_NULL(upper_icon.GetPixel(12, 12), "Hover fill survived leaving the item")
	session.drag_panel = panel
	session.drag_source = lower
	session.drag_item = item
	session.drag_revision = grid.revision
	session.mouse_held = TRUE
	TEST_ASSERT(session.rotate_drag(1), "Highlight fixture did not start rotating")
	lower_icon = icon(lower.icon)
	var/valid_fill = lower_icon.GetPixel(12, 12)
	TEST_ASSERT(valid_fill && valid_fill != hover_fill, "Valid drag did not replace hover with a filled placement highlight")
	upper_icon = icon(upper.icon)
	TEST_ASSERT_NULL(upper_icon.GetPixel(12, 12), "Rotation left the old footprint highlighted")
	var/atom/movable/screen/grid_inventory/edge = panel.grid_cells[7]
	session.update_preview(edge)
	var/icon/edge_icon = icon(edge.icon)
	var/invalid_fill = edge_icon.GetPixel(12, 12)
	TEST_ASSERT(invalid_fill && invalid_fill != valid_fill, "Out-of-bounds drag did not use the invalid placement fill")
	lower_icon = icon(lower.icon)
	TEST_ASSERT_NULL(lower_icon.GetPixel(12, 12), "Moving the drag left the previous placement highlighted")
	usr = user
	session.pointer_dragged = TRUE
	edge.MouseExited()
	usr = old_usr
	GRID_TEST_WAIT(!panel.preview_display.alpha)
	edge_icon = icon(edge.icon)
	TEST_ASSERT_NULL(edge_icon.GetPixel(12, 12), "Leaving the grid retained the drag fill")
	TEST_ASSERT_EQUAL(panel.preview_display.alpha, 0, "Leaving the grid retained the preview sprite")
	TEST_ASSERT(session.rotate_drag(1), "Rotation outside the grid was not consumed")
	TEST_ASSERT_EQUAL(panel.preview_display.alpha, 0, "Rotation outside the grid resurrected the source preview")
	session.update_preview(empty)
	panel.reposition()
	session.update_preview(empty)
	TEST_ASSERT(panel.preview_display.alpha > 0, "Panel refresh left the same-cell drag preview hidden")
	session.cancel_drag()
	for(var/atom/movable/screen/grid_inventory/cell as anything in panel.grid_cells)
		var/icon/cell_icon = icon(cell.icon)
		TEST_ASSERT_NULL(cell_icon.GetPixel(12, 12), "Cancelling a drag retained a placement highlight")
	var/obj/item/storage/backpack/other_bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage_interface/grid/other_panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', other_bag.atom_storage, user)
	other_panel.update_position(4, 16, 2, 16, 7, 3, user, other_bag)
	session.add_panel(other_bag.atom_storage, other_panel)
	session.drag_panel = panel
	session.drag_item = item
	session.drag_source = lower
	session.dragging = TRUE
	session.mouse_held = TRUE
	session.pointer_dragged = TRUE
	session.update_preview(other_panel.grid_cells[1])
	session.remove_panel(other_bag.atom_storage)
	TEST_ASSERT_NULL(session.hover_cell, "Closing the destination retained its hovered cell")
	qdel(other_panel)
	TEST_ASSERT(session.rotate_drag(1), "Closing the destination incorrectly cancelled the source drag")
	TEST_ASSERT_EQUAL(panel.preview_display.alpha, 0, "Closing the destination redirected its preview to the source")
	session.cancel_drag(lower)
	lower_icon = icon(lower.icon)
	TEST_ASSERT_EQUAL(lower_icon.GetPixel(12, 12), hover_fill, "Ending a drag over an item did not restore ordinary hover")
	TEST_ASSERT(!session.dragging && !session.mouse_held, "Restoring hover retained the completed drag")
	qdel(session)
	qdel(panel)

/datum/unit_test/grid_inventory_cross_panel_highlights/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, user)
	bag.atom_storage.enable_grid()
	var/obj/item/storage/medkit/grid_sample/kit = allocate(__IMPLIED_TYPE__, bag)
	var/obj/item/storage/medkit/grid_sample/other_kit = allocate(__IMPLIED_TYPE__, bag)
	var/obj/item/crowbar/grid_sample/bar = allocate(__IMPLIED_TYPE__, kit)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/backpack = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', bag.atom_storage, user)
	session.add_panel(bag.atom_storage, backpack)
	backpack.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/datum/storage_interface/grid/nested = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', kit.atom_storage, user)
	session.add_panel(kit.atom_storage, nested)
	nested.update_position(4, 16, 2, 16, 7, 3, user, kit)
	var/atom/movable/screen/grid_inventory/source_cell = nested.grid_cells[1]
	TEST_ASSERT_EQUAL(source_cell.item, bar, "Cross-panel fixture has no source item")
	var/atom/movable/screen/grid_inventory/kit_cell
	var/atom/movable/screen/grid_inventory/other_kit_cell
	for(var/atom/movable/screen/grid_inventory/cell as anything in backpack.grid_cells)
		if(cell.item == kit)
			kit_cell = cell
		else if(cell.item == other_kit)
			other_kit_cell = cell
	// Drag out of the open medkit and across the backpack that holds it.
	var/params = "button=left;left=1;screen-loc=5:16,3:16"
	session.mouse_down(null, source_cell, null, null, params)
	session.mouse_drag(null, source_cell, backpack.grid_cells[22], null, null, null, null, params)
	var/icon/blue_icon = icon(grid_inventory_cell_icon("#66b8df60", filled = TRUE))
	var/icon/kit_icon = icon(kit_cell.icon)
	TEST_ASSERT_EQUAL(kit_icon.GetPixel(12, 12), blue_icon.GetPixel(12, 12), "The container holding the dragged item was not marked eligible")
	var/icon/other_kit_icon = icon(other_kit_cell.icon)
	TEST_ASSERT_EQUAL(other_kit_icon.GetPixel(12, 12), blue_icon.GetPixel(12, 12), "A container outside the source panel was not marked eligible")
	session.mouse_drag(null, source_cell, kit_cell, null, null, null, null, params)
	var/icon/green_icon = icon(grid_inventory_cell_icon("#75bf9160", filled = TRUE))
	kit_icon = icon(kit_cell.icon)
	TEST_ASSERT_EQUAL(kit_icon.GetPixel(12, 12), green_icon.GetPixel(12, 12), "Hovering the container holding the dragged item rejected it")
	var/revision = kit.atom_storage.revision
	backpack.receive_drop(kit_cell)
	TEST_ASSERT_EQUAL(bar.loc, kit, "Dropping onto its current container moved the item")
	TEST_ASSERT_EQUAL(kit.atom_storage.revision, revision, "Dropping onto its current container reinserted the item")
	session.cancel_drag()
	// A nested panel opens beside its parent, and a sibling never opens on top of it.
	TEST_ASSERT_EQUAL(nested.position_x, backpack.position_x + backpack.panel_width() + 8, "Nested panel did not open beside its parent")
	TEST_ASSERT_EQUAL(nested.frame.pixel_x, nested.position_x - 32, "Nested panel position was not applied to its frame")
	var/datum/storage_interface/grid/sibling = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', other_kit.atom_storage, user)
	session.add_panel(other_kit.atom_storage, sibling)
	sibling.update_position(4, 16, 2, 16, 7, 3, user, other_kit)
	TEST_ASSERT(sibling.z_order > nested.z_order && sibling.z_order > backpack.z_order, "A newly opened panel did not start above the others")
	for(var/datum/storage_interface/grid/other as anything in list(backpack, nested))
		var/overlap_width = min(sibling.position_x + sibling.panel_width(), other.position_x + other.panel_width()) - max(sibling.position_x, other.position_x)
		var/overlap_height = min(sibling.position_y + sibling.panel_height(), other.position_y + other.panel_height()) - max(sibling.position_y, other.position_y)
		TEST_ASSERT(overlap_width <= 0 || overlap_height <= 0, "A second nested panel opened over another panel")
	qdel(session)
	qdel(sibling)
	qdel(nested)
	qdel(backpack)

/datum/unit_test/grid_inventory_slot_proxy/Run()
	var/obj/item/storage/medkit/regular/medkit = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/storage = medkit.atom_storage
	var/original_capacity = storage.max_slots
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', storage, user)
	panel.update_position(4, 16, 2, 16, 7, 3, user, medkit)
	TEST_ASSERT(panel.uses_item_proxies() && panel.grid == storage, "Nested medkit did not retain its original storage owner")
	TEST_ASSERT_EQUAL(length(panel.item_displays), length(medkit.contents), "Medkit contents were missing from its panel")
	TEST_ASSERT_EQUAL(storage.max_slots, original_capacity, "Slot proxy changed ordinary storage capacity")
	var/obj/item/item = medkit.contents[1]
	var/datum/grid_placement/placement = panel.get_placement(item)
	var/list/footprint = item.get_storage_footprint()
	TEST_ASSERT_EQUAL(placement.width * placement.height, footprint[1] * footprint[2], "Nested container squeezed an item's footprint into one cell")
	var/list/elements = grid_inventory_drawn_objects(panel)
	TEST_ASSERT(!(item in elements), "Slot proxy exposed the world item as a screen object")
	TEST_ASSERT_NULL(item.screen_loc, "Slot proxy moved the world item onto the HUD")
	qdel(panel)
	for(var/atom/movable/screen/element as anything in elements)
		TEST_ASSERT(QDELETED(element), "Closing medkit proxy retained a screen object")
	TEST_ASSERT(!QDELETED(placement) && storage.placements[item] == placement, "Closing medkit discarded its physical placement")
	TEST_ASSERT_EQUAL(item.loc, medkit, "Closing medkit proxy moved its contents")
	TEST_ASSERT_EQUAL(medkit.atom_storage, storage, "Closing medkit proxy replaced its storage owner")

	// A long item's artwork must retain its scale when it moves into a smaller container.
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	bag.atom_storage.enable_grid()
	var/obj/item/crowbar/grid_sample/bar = allocate(__IMPLIED_TYPE__, bag)
	var/datum/storage_interface/grid/backpack = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', bag.atom_storage, user)
	backpack.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/atom/movable/screen/grid_inventory_art/display = backpack.item_displays[bar]
	var/mutable_appearance/before = display.overlays[1]
	var/matrix/before_transform = before.transform
	var/before_scale = abs(before_transform.a * before_transform.e - before_transform.b * before_transform.d)
	var/obj/item/storage/grid_inventory_strip_fixture/empty_kit = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	bar.forceMove(empty_kit)
	var/datum/storage_interface/grid/nested = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', empty_kit.atom_storage, user)
	nested.update_position(4, 16, 2, 16, 7, 3, user, empty_kit)
	display = nested.item_displays[bar]
	var/mutable_appearance/after = display.overlays[1]
	var/matrix/after_transform = after.transform
	var/after_scale = abs(after_transform.a * after_transform.e - after_transform.b * after_transform.d)
	TEST_ASSERT(abs(after_scale - before_scale) < 0.001, "Moving a crowbar into a nested container changed its artwork scale")
	var/datum/grid_placement/bar_placement = nested.get_placement(bar)
	TEST_ASSERT_EQUAL(bar_placement.width * bar_placement.height, 3, "Nested crowbar did not occupy three cells")
	TEST_ASSERT_EQUAL(bar_placement.height, 1, "Nested crowbar was not rotated to fit the existing row")
	TEST_ASSERT_EQUAL(nested.rows, 1, "Nested container grew a row to fit the crowbar")
	var/occupied_cells = 0
	for(var/atom/movable/screen/grid_inventory/cell as anything in nested.grid_cells)
		if(cell.item == bar)
			occupied_cells++
	TEST_ASSERT_EQUAL(occupied_cells, 3, "Nested crowbar artwork and mouse targets disagree")
	nested.preview_item(bar, nested.grid_cells[1], 1)
	TEST_ASSERT_EQUAL(nested.preview_display.last_width, 3, "Nested drag preview shrank a rotated crowbar")
	TEST_ASSERT_EQUAL(nested.preview_display.last_height, 1, "Nested drag preview lost the rotated footprint")
	user.active_storage = empty_kit.atom_storage
	TEST_ASSERT(nested.grid.move_item(user, bar, 3, 1, 1, nested.grid.revision), "Could not reposition the nested crowbar")
	nested.update_position(4, 16, 2, 16, 7, 3, user, empty_kit)
	bar_placement = nested.get_placement(bar)
	TEST_ASSERT_EQUAL(bar_placement.x, 3, "Refreshing nested storage moved a manually placed item")
	TEST_ASSERT_EQUAL(bar_placement.rotated, 1, "Refreshing nested storage lost item rotation")
	var/obj/item/lighter/grid_sample/lighter = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(!nested.grid.fits(lighter, 4, 1, 0), "Nested placement accepted an overlap")
	TEST_ASSERT(!nested.grid.fits(bar, 6, 1, 1), "Nested placement crossed the panel edge")
	qdel(nested)
	nested = allocate(/datum/storage_interface/grid, 'icons/hud/screen_midnight.dmi', empty_kit.atom_storage, user)
	nested.update_position(4, 16, 2, 16, 7, 3, user, empty_kit)
	TEST_ASSERT_EQUAL(nested.get_placement(bar), bar_placement, "Reopening nested storage repacked its contents")
	nested.grid.set_real_location(empty_kit)
	TEST_ASSERT_EQUAL(nested.get_placement(bar), bar_placement, "Reassigning the same storage location repacked its contents")
	// Forced contents remain recoverable, but cannot add usable capacity.
	for(var/index in 1 to 15)
		allocate(/obj/item/crowbar/grid_sample, empty_kit)
	nested.update_position(4, 16, 2, 16, 7, 3, user, empty_kit)
	TEST_ASSERT_EQUAL(nested.grid.grid_height, 1, "Forced contents expanded usable storage")
	TEST_ASSERT_EQUAL(length(nested.grid.placements), 1, "Forced contents occupied nonexistent cells")
	TEST_ASSERT(!nested.grid.can_insert(lighter, messages = FALSE), "Overflow allowed another insertion")
	var/list/seen = list()
	for(var/page in 0 to ceil(length(nested.grid.overflow) / nested.columns) - 1)
		nested.overflow_page = page
		nested.update_position(4, 16, 2, 16, 7, 3, user, empty_kit)
		for(var/obj/item/visible as anything in nested.item_displays)
			seen |= visible
		for(var/atom/movable/screen/grid_inventory/cell as anything in nested.grid_cells)
			if(cell.item in nested.grid.overflow)
				TEST_ASSERT(cell.take_only, "Forced contents became a placement destination")
	TEST_ASSERT_EQUAL(length(seen), length(empty_kit.contents), "Nested pagination made an item inaccessible")
	user.active_storage = null

/// Observe open requests without requiring a client; pickup still uses the real item path.
/obj/item/storage/grid_inventory_click_fixture
	storage_type = /datum/storage/grid_inventory_click_fixture
	storage_footprint = list(2, 1)
	w_class = WEIGHT_CLASS_SMALL

/datum/storage/grid_inventory_click_fixture
	grid_width = 2
	grid_height = 1
	var/open_requests = 0

/// A one-row container, for tests where items must turn sideways to fit.
/obj/item/storage/grid_inventory_strip_fixture
	w_class = WEIGHT_CLASS_NORMAL
	storage_type = /datum/storage/grid_inventory_strip_fixture

/datum/storage/grid_inventory_strip_fixture
	grid_width = 7
	grid_height = 1

/// A wallet-sized 2x2 container, narrower than the narrowest panel.
/obj/item/storage/grid_inventory_wallet_fixture
	w_class = WEIGHT_CLASS_SMALL
	storage_type = /datum/storage/grid_inventory_wallet_fixture

/datum/storage/grid_inventory_wallet_fixture
	grid_width = 2
	grid_height = 2

/datum/storage/grid_inventory_click_fixture/open_storage(mob/living/to_show, can_reach_target = parent)
	open_requests++
	return TRUE

/datum/unit_test/grid_inventory_double_click/Run()
	var/plain_click = "button=left;left=1"
	for(var/use_grid in list(TRUE, FALSE))
		for(var/double_before_second in list(TRUE, FALSE))
			var/obj/item/storage/bag = allocate(use_grid ? /obj/item/storage/backpack : /obj/item/storage/medkit/grid_sample, run_loc_floor_bottom_left)
			var/datum/storage/owner = bag.atom_storage
			// The backpack's grid is live before the fixture arrives; the medkit's switches on when its panel opens.
			if(use_grid)
				owner.enable_grid()
			var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
			user.active_storage = owner
			var/obj/item/storage/grid_inventory_click_fixture/container = allocate(__IMPLIED_TYPE__, bag)
			var/datum/storage/grid_inventory_click_fixture/storage = container.atom_storage
			var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', owner, user)
			var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
			session.add_panel(owner, panel)
			panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
			TEST_ASSERT(panel.grid.move_item(user, container, 3, 1, 1, panel.grid.revision), "Could not arrange click fixture")
			panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
			var/cell_index = panel.columns + 3
			var/atom/movable/screen/grid_inventory/cell = panel.grid_cells[cell_index]
			var/old_usr = usr
			usr = user
			cell.Click(null, null, plain_click)
			usr = old_usr
			TEST_ASSERT_EQUAL(user.get_active_held_item(), container, "Single-click pickup waited for a double-click timeout")
			// Reproduce the real removal refresh without moving the second click's target.
			panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
			TEST_ASSERT(panel.rows >= 2 && !QDELETED(cell) && panel.grid_cells[cell_index] == cell, "Pickup destroyed the second click's target")
			TEST_ASSERT_NULL(cell.item, "Pickup refresh left the item in its old cell")
			panel.begin_click(cell, params2list(plain_click))
			usr = user
			if(double_before_second)
				cell.DblClick(null, null, plain_click)
				cell.Click(null, null, plain_click)
			else
				cell.Click(null, null, plain_click)
				cell.DblClick(null, null, plain_click)
			usr = old_usr
			TEST_ASSERT_EQUAL(storage.open_requests, 1, "Double-click order [double_before_second] did not open exactly once")
			TEST_ASSERT_EQUAL(container.loc, bag, "Double-click order [double_before_second] left the container in hand")
			var/datum/grid_placement/restored = panel.get_placement(container)
			TEST_ASSERT_EQUAL(restored.x, 3, "Double-click changed the original anchor")
			TEST_ASSERT_EQUAL(restored.y, 1, "Double-click used the clicked cell as the item's anchor")
			TEST_ASSERT_EQUAL(restored.rotated, 1, "Double-click lost the item's rotation")
			panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
			usr = user
			cell.DblClick(null, null, plain_click)
			cell.Click(null, null, "button=left;left=1;shift=1")
			cell.DblClick(null, null, "button=left;left=1;shift=1")
			usr = old_usr
			TEST_ASSERT_EQUAL(storage.open_requests, 1, "Duplicate double-click or double-examine reopened the container")
			// A new physical click is not swallowed by an arbitrary post-double-click timeout.
			panel.begin_click(cell, params2list(plain_click))
			user.next_click = -1
			user.next_move = -1
			usr = user
			cell.Click(null, null, plain_click)
			usr = old_usr
			TEST_ASSERT_EQUAL(user.get_active_held_item(), container, "A new single click after opening was suppressed")
			user.dropItemToGround(container)
			usr = user
			cell.DblClick(null, null, plain_click)
			usr = old_usr
			TEST_ASSERT_EQUAL(container.loc, run_loc_floor_bottom_left, "Stale double-click reclaimed a dropped item")
			TEST_ASSERT_EQUAL(storage.open_requests, 1, "Stale double-click opened a dropped item")
			qdel(session)
			qdel(panel)

	// Another item may occupy the vacated cells before the second event arrives.
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	user.active_storage = grid
	var/obj/item/storage/grid_inventory_click_fixture/container = allocate(__IMPLIED_TYPE__, bag)
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', grid, user)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/atom/movable/screen/grid_inventory/cell = panel.grid_cells[1]
	panel.item_click(container, plain_click, cell)
	TEST_ASSERT_EQUAL(user.get_active_held_item(), container, "Conflict fixture did not pick up immediately")
	var/obj/item/blocker = allocate(/obj/item, bag)
	TEST_ASSERT(!panel.double_click(cell), "Double-click ignored a newly occupied footprint")
	TEST_ASSERT_EQUAL(user.get_active_held_item(), container, "Failed click rollback lost the held item")
	TEST_ASSERT_EQUAL(blocker.loc, bag, "Failed click rollback displaced another item")
	qdel(panel)
	user.active_storage = null

/datum/unit_test/grid_inventory_container_toggle/Run()
	var/plain_click = "button=left;left=1"
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, user)
	bag.atom_storage.enable_grid()
	var/obj/item/storage/grid_inventory_click_fixture/container = allocate(__IMPLIED_TYPE__, bag)
	var/datum/storage/grid_inventory_click_fixture/storage = container.atom_storage
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', bag.atom_storage, user)
	session.add_panel(bag.atom_storage, panel)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/atom/movable/screen/grid_inventory/cell = panel.grid_cells[1]
	TEST_ASSERT_EQUAL(cell.item, container, "Toggle fixture has no container cell")
	var/datum/storage_interface/grid/nested = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', storage, user)
	session.add_panel(storage, nested)
	// The item menu's second row, Close storage, closes an open container.
	grid_inventory_click_as(user, cell, grid_inventory_right_params(200, 150))
	grid_inventory_click_as(user, grid_inventory_menu_row(session, 2), plain_click)
	TEST_ASSERT_NULL(session.panels[storage], "The item menu's Close storage did not close an open container's panel")
	TEST_ASSERT_EQUAL(container.loc, bag, "Closing a container from its item menu moved it")
	var/old_usr = usr
	// The first click still picks the container up; the double-click puts it back and closes it.
	session.add_panel(storage, nested)
	usr = user
	cell.Click(null, null, plain_click)
	usr = old_usr
	TEST_ASSERT(user.is_holding(container), "Toggle fixture was not picked up by the first click")
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	panel.begin_click(cell, params2list(plain_click))
	usr = user
	cell.DblClick(null, null, plain_click)
	cell.Click(null, null, plain_click)
	usr = old_usr
	TEST_ASSERT_EQUAL(container.loc, bag, "Double-clicking an open container left it in hand")
	TEST_ASSERT_NULL(session.panels[storage], "Double-clicking an open container left its panel open")
	TEST_ASSERT_EQUAL(storage.open_requests, 0, "Double-clicking an open container opened it again")
	qdel(session)
	qdel(nested)
	qdel(panel)

/datum/unit_test/grid_inventory_manual_insert/Run()
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	user.active_storage = grid
	var/obj/item/item = allocate(/obj/item, run_loc_floor_bottom_left)
	item.storage_footprint = list(1, 3)
	TEST_ASSERT(!grid.insert_at(user, item, 4, 2, TRUE), "Manual placement accepted an unheld item")
	user.put_in_hands(item)
	TEST_ASSERT(!grid.insert_at(user, item, 7, 3, TRUE), "Invalid held-item placement succeeded")
	TEST_ASSERT_EQUAL(item, user.get_active_held_item(), "Failed insertion removed held item")
	TEST_ASSERT(grid.insert_at(user, item, 4, 2, TRUE), "Manual held-item placement failed")
	var/datum/grid_placement/placement = grid.placements[item]
	TEST_ASSERT_EQUAL(placement.x, 4, "Manual placement ignored chosen column")
	TEST_ASSERT_EQUAL(placement.y, 2, "Manual placement ignored chosen row")
	TEST_ASSERT_EQUAL(placement.rotated, TRUE, "Manual placement ignored chosen orientation")
	user.forceMove(locate(run_loc_floor_bottom_left.x + 5, run_loc_floor_bottom_left.y, run_loc_floor_bottom_left.z))
	TEST_ASSERT(!grid.move_item(user, item, 1, 1, FALSE, grid.revision), "Out-of-reach viewer moved an item")
	user.active_storage = null

// Opt-in measurements; no timing thresholds or routine CI benchmark load.
#ifdef GRID_INVENTORY_BENCHMARK
/datum/unit_test/grid_inventory_benchmark/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	for(var/bag_type in list(/obj/item/storage/backpack))
		var/obj/item/storage/backpack/bag = allocate(bag_type, run_loc_floor_bottom_left)
		var/datum/storage/storage = bag.atom_storage
		storage.animated = FALSE
		storage.do_rustle = FALSE
		var/obj/item/item = allocate(/obj/item, run_loc_floor_bottom_left)
		var/start = REALTIMEOFDAY
		for(var/index in 1 to 1000)
			TEST_ASSERT(storage.attempt_insert(item, messages = FALSE), "Benchmark insertion failed")
			storage.attempt_remove(item, run_loc_floor_bottom_left, silent = TRUE, visual_updates = FALSE)
		log_world("GRID BENCHMARK [bag_type]: 1000 insert/remove pairs, [(REALTIMEOFDAY - start) * 100] ms")
		storage.attempt_insert(item, messages = FALSE)
		var/list/interfaces = list()
		for(var/index in 1 to 20)
			var/datum/storage_interface/interface = new /datum/storage_interface/grid('icons/hud/screen_midnight.dmi', storage, user)
			interface.update_position(4, 16, 2, 16, 7, 3, user, bag)
			interfaces += interface
		start = REALTIMEOFDAY
		for(var/index in 1 to 100)
			for(var/datum/storage_interface/interface as anything in interfaces)
				interface.update_position(4, 16, 2, 16, 7, 3, user, bag)
		log_world("GRID BENCHMARK [bag_type]: 100 refreshes of 20 synthetic interfaces, [(REALTIMEOFDAY - start) * 100] ms (no clients/network)")
		var/list/elements = list()
		for(var/datum/storage_interface/interface as anything in interfaces)
			elements |= grid_inventory_drawn_objects(interface)
		log_world("GRID BENCHMARK [bag_type]: [length(elements)] HUD objects across 20 synthetic interfaces")
		QDEL_LIST(interfaces)
		var/retained = 0
		for(var/atom/movable/screen/element as anything in elements)
			if(!QDELETED(element))
				retained++
		TEST_ASSERT_EQUAL(retained, 0, "Benchmark close retained HUD objects")

/// Server-side cost of dragging a panel by its title bar: drag steps, which the client draws, and the drop on release.
/// Network traffic and client rendering are not measured.
/datum/unit_test/grid_inventory_drag_benchmark/Run()
	for(var/full in list(FALSE, TRUE))
		var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
		var/obj/item/storage/backpack/bag = allocate(full ? /obj/item/storage/backpack : /obj/item/storage/backpack/grid_samples, user)
		bag.atom_storage.enable_grid()
		if(full)
			for(var/index in 1 to bag.atom_storage.grid_width * bag.atom_storage.grid_height)
				allocate(/obj/item/lighter/grid_sample, bag)
		var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', bag.atom_storage, user)
		var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
		session.add_panel(bag.atom_storage, panel)
		panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
		session.mouse_down(null, panel.titlebar, null, null, "button=left;left=1;screen-loc=3:0,3:0")
		// Alternate between two positions so every step moves the pointer.
		var/list/positions = list("button=left;left=1;screen-loc=4:0,4:0", "button=left;left=1;screen-loc=3:0,3:0")
		session.mouse_drag(null, panel.titlebar, null, null, null, null, null, positions[1])
		var/list/objects = grid_inventory_drawn_objects(panel)
		var/changed = 0
		for(var/step in 1 to 100)
			var/list/before = list()
			for(var/atom/movable/element as anything in objects)
				before[element] = element.appearance
			session.mouse_drag(null, panel.titlebar, null, null, null, null, null, positions[step % 2 + 1])
			for(var/atom/movable/element as anything in objects)
				if(element.appearance != before[element])
					changed++
		TEST_ASSERT(!changed, "Title drag steps changed the panel before release")
		var/start = TICK_USAGE_REAL
		for(var/step in 1 to 1000)
			session.mouse_drag(null, panel.titlebar, null, null, null, null, null, positions[step % 2 + 1])
		var/elapsed = TICK_USAGE_TO_MS(start)
		// Release away from the press point, which would count as a click.
		start = TICK_USAGE_REAL
		session.mouse_up(null, panel.titlebar, null, null, positions[1])
		var/drop_elapsed = TICK_USAGE_TO_MS(start)
		log_world("GRID DRAG BENCHMARK [full ? "full" : "sample"] backpack: [length(objects)] panel objects, [round(elapsed, 0.01)] ms per 1000 drag steps, [round(drop_elapsed, 0.01)] ms for the drop (server only)")
		session.cancel_drag()
		qdel(session)
		qdel(panel)
#endif

/// Exercise invalidation during the real removal callback, including storage-first teardown.
/datum/unit_test/grid_inventory_transfer_lifecycle
	var/datum/storage/invalidated_destination
	var/mob/transfer_user
	var/lock_source = FALSE

/datum/unit_test/grid_inventory_transfer_lifecycle/Destroy()
	invalidated_destination = null
	transfer_user = null
	return ..()

/datum/unit_test/grid_inventory_transfer_lifecycle/proc/invalidate_destination(datum/storage/source)
	SIGNAL_HANDLER
	invalidated_destination.hide_contents(transfer_user)
	if(lock_source)
		source.set_locked(STORAGE_FULLY_LOCKED)

/datum/unit_test/grid_inventory_transfer_lifecycle/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	transfer_user = user
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	var/obj/item/nested = allocate(/obj/item, bag)
	invalidated_destination = nested.create_storage()
	var/obj/item/item = allocate(/obj/item, bag)
	item.storage_footprint = list(1, 2)
	item.storage_footprint_changed()
	var/datum/storage_interface/grid/source_panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', grid, user)
	var/datum/storage_interface/grid/target_panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', invalidated_destination, user)
	source_panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	target_panel.update_position(4, 16, 2, 16, 7, 3, user, nested)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	session.add_panel(grid, source_panel)
	session.add_panel(invalidated_destination, target_panel)
	TEST_ASSERT(grid.move_item(user, item, 5, 2, 1, grid.revision), "Transfer fixture could not place its source item")
	RegisterSignal(grid, COMSIG_STORAGE_REMOVED_ITEM, PROC_REF(invalidate_destination))
	for(var/should_lock in 0 to 1)
		lock_source = should_lock
		session.add_panel(invalidated_destination, target_panel)
		session.drag_panel = source_panel
		session.drag_item = item
		session.drag_rotation = 1
		session.drag_revision = grid.revision
		session.dragging = TRUE
		target_panel.receive_drop(target_panel.grid_cells[1])
		if(should_lock)
			TEST_ASSERT_EQUAL(item.loc, user, "Failed rollback stranded the item outside its owner's hands")
			TEST_ASSERT(user.is_holding(item), "Failed rollback left the item in inaccessible mob contents")
		else
			TEST_ASSERT_EQUAL(item.loc, bag, "Closing the destination during removal did not restore the source item")
			var/datum/grid_placement/restored = grid.placements[item]
			TEST_ASSERT(restored, "Rollback lost the source placement")
			TEST_ASSERT_EQUAL(restored.x, 5, "Rollback changed the original column")
			TEST_ASSERT_EQUAL(restored.y, 2, "Rollback changed the original row")
			TEST_ASSERT_EQUAL(restored.rotated, 1, "Rollback changed the original rotation")
	UnregisterSignal(grid, COMSIG_STORAGE_REMOVED_ITEM)
	// The storage owns its signal sources and must detach its session before clearing them.
	TEST_ASSERT(!QDELETED(session) && session.panels[grid], "Fixture closed its session before storage-first teardown")
	qdel(bag)
	TEST_ASSERT(QDELETED(session), "Deleting storage before its session left the session alive")
	TEST_ASSERT_NULL(user.grid_inventory, "Storage-first deletion retained the viewer's session")
	TEST_ASSERT(!length(session.panels), "Storage-first deletion retained a deleted storage key")

/datum/unit_test/grid_inventory_layout/Run()
	var/list/expected = list(
		"4" = "2x2",
		"6" = "3x2",
		"13" = "7x2",
		"14" = "7x2",
		"18" = "6x3",
		"21" = "7x3",
		"28" = "7x4",
		"30" = "6x5",
		"60" = "6x10",
		"500" = "6x10",
	)
	for(var/cells in expected)
		var/list/layout = grid_inventory_layout(text2num(cells))
		TEST_ASSERT_EQUAL("[layout[1]]x[layout[2]]", expected[cells], "[cells] cells got the wrong layout")
	var/obj/item/storage/box/box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/list/shell = box.atom_storage.get_grid_dimensions()
	TEST_ASSERT_EQUAL("[shell[1]]x[shell[2]]", "3x3", "A box is not capped at the Normal shell")
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT_EQUAL("[bag.atom_storage.grid_width]x[bag.atom_storage.grid_height]", "7x4", "A backpack is not 7x4")

/// Every container that fits in a backpack is an honest shell, and spawned kits fit their own grids.
/datum/unit_test/grid_inventory_catalog
	priority = TEST_LONGER

/datum/unit_test/grid_inventory_catalog/Run()
	var/static/list/fit_exempt = typecacheof(list(
		// Uplink and admin kits whose contents need more than GRID_INVENTORY_MAX_CELLS; opened, never carried packed.
		/obj/item/storage/box/syndicate/bundle_a,
		/obj/item/storage/box/syndie_kit/chameleon,
		/obj/item/storage/box/syndie_kit/demoman,
		/obj/item/storage/box/syndie_kit/pinata,
		/obj/item/storage/box/hug/plushes/nova/donator/all,
		/obj/item/storage/box/skillchips,
		// Head-of-staff garment bags spawn four department bags whose honest shells exceed GRID_INVENTORY_MAX_CELLS; opened as take-only overflow.
		/obj/item/storage/bag/garment/captain,
		/obj/item/storage/bag/garment/chief_medical,
	))
	// Kits spawned fuller than their natural grid are vacuum-sealed; listed for review, not failed.
	var/list/sealed = list()
	var/list/catalog = valid_subtypesof(/obj/item/storage) + valid_subtypesof(/obj/item/clothing) + valid_subtypesof(/obj/item/mod) - uncreatables
	for(var/obj/item/item_type as anything in catalog)
		var/obj/item/container = allocate(item_type, run_loc_floor_bottom_left)
		var/datum/storage/storage = container.atom_storage
		if(!storage)
			continue
		// Admin and debug storage that grows to fit is exempt from honest shells; see get_storage_footprint().
		if(container.w_class <= WEIGHT_CLASS_NORMAL && !storage.grid_organizer && !storage.grid_expands_to_fit)
			var/list/natural = storage.get_natural_grid_dimensions()
			var/list/outer = container.get_storage_footprint()
			if(outer[1] * outer[2] < natural[1] * natural[2])
				TEST_FAIL("[item_type] offers [natural[1]]x[natural[2]] cells inside a [outer[1]]x[outer[2]] shell")
			if(min(outer[1], outer[2]) > GRID_INVENTORY_BACKPACK_HEIGHT || max(outer[1], outer[2]) > 7)
				TEST_FAIL("[item_type]'s [outer[1]]x[outer[2]] shell cannot fit a 7x4 backpack")
		if(storage.is_grid_opaque() || is_type_in_typecache(container, fit_exempt) || !length(storage.real_location.contents))
			continue
		storage.enable_grid()
		if(length(storage.overflow))
			TEST_FAIL("[item_type] spawns [length(storage.overflow)] item(s) that do not fit its [storage.grid_width]x[storage.grid_height] grid: [english_list(storage.overflow)]")
		if(storage.is_grid_sealed())
			sealed += "[item_type] ([storage.grid_width]x[storage.grid_height] in [storage.grid_natural[1]]x[storage.grid_natural[2]])"
	log_test("Vacuum-sealed kits ([length(sealed)]): [english_list(sealed)]")

/// An overfull kit stays compact outside, refuses new items, and shrinks back to its natural grid as items come out.
/datum/unit_test/grid_inventory_vacuum_seal/Run()
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/box/flashbangs/box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/storage = box.atom_storage
	var/list/footprint = box.get_storage_footprint()
	TEST_ASSERT_EQUAL("[footprint[1]]x[footprint[2]]", "3x3", "A vacuum-sealed box grew outside")
	TEST_ASSERT(bag.atom_storage.attempt_insert(box, messages = FALSE), "The backpack rejected the sealed box")
	TEST_ASSERT(storage.grid_enabled && storage.is_grid_sealed(), "Seven flashbangs did not vacuum-seal a 3x3 box")
	TEST_ASSERT(!length(storage.overflow), "The sealed box overflowed")
	var/obj/item/lighter/lighter = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(!storage.can_insert(lighter, messages = FALSE), "A sealed box accepted a new item")
	var/previous_cells = storage.grid_width * storage.grid_height
	var/obj/item/grenade/flashbang/first = locate() in box
	storage.attempt_remove(first, run_loc_floor_bottom_left, silent = TRUE)
	GRID_TEST_WAIT(storage.grid_width * storage.grid_height < previous_cells)
	TEST_ASSERT(storage.grid_width * storage.grid_height < previous_cells, "Removing an item did not shrink the sealed grid")
	TEST_ASSERT(!length(storage.overflow), "Shrinking pushed items into overflow")
	for(var/obj/item/grenade/flashbang/flashbang in box)
		if(length(box.contents) <= 4)
			break
		var/cells = storage.grid_width * storage.grid_height
		storage.attempt_remove(flashbang, run_loc_floor_bottom_left, silent = TRUE)
		GRID_TEST_WAIT(!storage.is_grid_sealed() || storage.grid_width * storage.grid_height < cells)
	TEST_ASSERT(!storage.is_grid_sealed(), "The box did not return to its natural grid")
	TEST_ASSERT_EQUAL("[storage.grid_width]x[storage.grid_height]", "3x3", "The unsealed box is not its natural 3x3")
	TEST_ASSERT(storage.can_insert(lighter, messages = FALSE), "An unsealed box with room refused an item")

/datum/unit_test/grid_inventory_organizers/Run()
	var/obj/item/storage/pill_bottle/bottle = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/storage = bottle.atom_storage
	var/list/footprint = bottle.get_storage_footprint()
	TEST_ASSERT_EQUAL(footprint[1] * footprint[2], 2, "An organizer's shell grew to hold its contents")
	storage.enable_grid()
	TEST_ASSERT_EQUAL(storage.grid_capacity, storage.max_slots, "The organizer grid does not match its slot count")
	for(var/index in 1 to storage.max_slots)
		var/obj/item/reagent_containers/applicator/pill/pill = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
		TEST_ASSERT(storage.attempt_insert(pill, messages = FALSE), "Pill [index] did not fit its bottle")
	var/obj/item/reagent_containers/applicator/pill/extra = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(!storage.attempt_insert(extra, messages = FALSE), "A full pill bottle took another pill")
	var/obj/item/lighter/outsider = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(!storage.can_insert(outsider, messages = FALSE), "An organizer accepted an item outside its allowlist")
	var/obj/item/storage/pill_bottle/other = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	other.atom_storage.enable_grid()
	var/obj/item/food/bait/natural/bait = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(other.atom_storage.attempt_insert(bait, messages = FALSE), "An organizer rejected an allowlisted item")
	var/datum/grid_placement/placement = other.atom_storage.placements[bait]
	TEST_ASSERT(placement.width == 1 && placement.height == 1, "An organizer gave an allowlisted item more than one cell")

/datum/unit_test/grid_inventory_opaque_bags/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/bag/ore/ore_bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	for(var/index in 1 to 5)
		var/obj/item/stack/ore/iron/ore = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left, 50)
		TEST_ASSERT(ore_bag.atom_storage.attempt_insert(ore, messages = FALSE), "The ore bag fixture rejected ore")
	TEST_ASSERT(bag.atom_storage.attempt_insert(ore_bag, messages = FALSE), "The backpack rejected an ore bag")
	var/datum/grid_placement/placement = bag.atom_storage.placements[ore_bag]
	TEST_ASSERT_EQUAL(placement.width * placement.height, 9, "A Normal opaque bag is not a 3x3 shell")
	TEST_ASSERT(!ore_bag.atom_storage.grid_enabled, "An opaque bag started packing its contents")
	TEST_ASSERT_NULL(user.prepare_grid_inventory(ore_bag.atom_storage), "An opaque bag opened inside the grid workspace")

/datum/unit_test/grid_inventory_survival_box/Run()
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/box/survival/box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	bag.atom_storage.enable_grid()
	box.forceMove(bag)
	var/list/footprint = box.get_storage_footprint()
	TEST_ASSERT_EQUAL("[footprint[1]]x[footprint[2]]", "3x3", "The survival box is not a 3x3 shell")
	TEST_ASSERT(box.atom_storage.grid_enabled, "The nested survival box did not start packing")
	TEST_ASSERT(!length(box.atom_storage.overflow), "The survival box overflowed: [english_list(box.atom_storage.overflow)]")
	TEST_ASSERT(!length(bag.atom_storage.overflow), "Survival box extras overflowed the backpack")

/// Each job's spawn gear fits every backpack style, vacuum-sealed when it spawns fuller than the style's grid.
/datum/unit_test/grid_inventory_roundstart_fit/Run()
	var/list/sealed = list()
	for(var/datum/job/job as anything in SSjob.joinable_occupations)
		if(!(job.job_flags & JOB_EQUIP_RANK) || !job.outfit)
			continue
		for(var/style in list(DBACKPACK, DSATCHEL, DDUFFELBAG, DMESSENGER))
			var/mob/living/carbon/human/consistent/human = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
			human.backpack = style
			human.equipOutfit(job.outfit)
			var/obj/item/back = human.get_item_by_slot(ITEM_SLOT_BACK)
			var/datum/storage/storage = back?.atom_storage
			if(!storage || storage.is_grid_opaque())
				continue
			storage.enable_grid()
			if(length(storage.overflow))
				TEST_FAIL("[job.title]'s [back.type] overflows its [storage.grid_width]x[storage.grid_height] grid: [english_list(storage.overflow)]")
			if(storage.is_grid_sealed())
				sealed += "[job.title] ([back.type] at [storage.grid_width]x[storage.grid_height])"
	log_test("Spawn-sealed backpacks ([length(sealed)]): [english_list(sealed)]")

/datum/unit_test/grid_inventory_autosort/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	user.active_storage = grid
	// Two scattered 1x1 items leave no 3x3 gap anywhere in a 7x4 grid.
	for(var/cell_x in list(3, 6))
		var/obj/item/lighter/grid_sample/lighter = allocate(__IMPLIED_TYPE__, bag)
		TEST_ASSERT(grid.move_item(user, lighter, cell_x, 2, 0, grid.revision), "Could not scatter the auto-sort fixture")
	var/obj/item/storage/medkit/grid_sample/kit = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(!grid.can_insert(kit, messages = FALSE), "The scattered fixture still had a 3x3 gap")
	kit.forceMove(bag)
	TEST_ASSERT(kit in grid.overflow, "A forced kit that did not fit was not held in overflow")
	TEST_ASSERT(grid.toggle_grid_autosort(user) && grid.grid_autosort, "Could not switch auto-sort on")
	TEST_ASSERT(!length(grid.overflow), "A complete sort left overflow behind")
	var/datum/grid_placement/kit_placement = grid.placements[kit]
	TEST_ASSERT(kit_placement.x == 1 && kit_placement.y + kit_placement.height - 1 == grid.grid_height, "Sorting did not put the largest item at the top-left")
	// An item that first-fit rejects is accepted when a sorted layout fits it.
	kit.forceMove(run_loc_floor_bottom_left)
	var/obj/item/big = allocate(/obj/item, run_loc_floor_bottom_left)
	big.storage_footprint = list(6, 4)
	TEST_ASSERT_NULL(grid.first_fit(big), "The sorted fixture already had a free 6x4 area")
	TEST_ASSERT(grid.attempt_insert(big, user, messages = FALSE), "An item that fits once sorted was rejected")
	var/datum/grid_placement/big_placement = grid.placements[big]
	TEST_ASSERT(big_placement && big_placement.x == 1 && big_placement.y == 1, "The sort did not make room for the new item")
	// The same contents sort to the same layout, whatever order they arrived in.
	var/obj/item/storage/backpack/other_bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/other_grid = other_bag.atom_storage
	other_grid.enable_grid()
	user.active_storage = other_grid
	TEST_ASSERT(other_grid.toggle_grid_autosort(user), "Could not switch the second grid's auto-sort on")
	var/obj/item/other_big = allocate(/obj/item, run_loc_floor_bottom_left)
	other_big.storage_footprint = list(6, 4)
	TEST_ASSERT(other_grid.attempt_insert(other_big, messages = FALSE), "The second grid rejected the large item")
	for(var/index in 1 to 2)
		allocate(/obj/item/lighter/grid_sample, other_bag)
	var/list/first_layout = list()
	var/list/second_layout = list()
	for(var/obj/item/item as anything in grid.placements)
		var/datum/grid_placement/placement = grid.placements[item]
		first_layout += "[item.type]@[placement.x],[placement.y],[placement.rotated]"
	for(var/obj/item/item as anything in other_grid.placements)
		var/datum/grid_placement/placement = other_grid.placements[item]
		second_layout += "[item.type]@[placement.x],[placement.y],[placement.rotated]"
	TEST_ASSERT_EQUAL(english_list(sort_list(first_layout)), english_list(sort_list(second_layout)), "Insertion order changed the sorted layout")
	// Removal re-sorts on the next tick.
	user.active_storage = grid
	var/obj/item/lighter/grid_sample/top_lighter
	var/obj/item/lighter/grid_sample/lower_lighter
	for(var/obj/item/lighter/grid_sample/lighter in bag)
		var/datum/grid_placement/placement = grid.placements[lighter]
		if(placement.y == grid.grid_height)
			top_lighter = lighter
		else
			lower_lighter = lighter
	TEST_ASSERT(top_lighter && lower_lighter, "The sorted lighters did not stack in the last column")
	grid.attempt_remove(top_lighter, run_loc_floor_bottom_left, silent = TRUE)
	var/datum/grid_placement/lower_placement
	GRID_TEST_WAIT((lower_placement = grid.placements[lower_lighter]) && lower_placement.y == grid.grid_height)
	TEST_ASSERT_EQUAL(lower_placement.y, grid.grid_height, "Removing an item did not re-sort the rest")
	// Moving a stored item by hand switches sorting off; inserting does not.
	TEST_ASSERT(grid.move_item(user, lower_lighter, 7, 1, 0, grid.revision), "Could not move the lighter by hand")
	TEST_ASSERT(!grid.grid_autosort, "A manual move left auto-sort on")
	TEST_ASSERT(grid.toggle_grid_autosort(user) && grid.grid_autosort, "Could not switch auto-sort back on")
	TEST_ASSERT(grid.attempt_insert(top_lighter, user, messages = FALSE), "Could not reinsert the lighter")
	TEST_ASSERT(grid.grid_autosort, "An insertion switched auto-sort off")
	// Previews reuse a cached verdict.
	var/obj/item/lighter/grid_sample/probe = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	GLOB.grid_inventory_previewing = TRUE
	grid.can_fit_after_sort(probe)
	GLOB.grid_inventory_previewing = FALSE
	TEST_ASSERT(!isnull(grid.grid_fit_cache?["1x1"]), "A preview did not cache its verdict")
	// Two 3x3 kits and a 2x2 item never pack into 7x4; the layout must survive the failed search.
	var/obj/item/storage/backpack/crowded_bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/crowded = crowded_bag.atom_storage
	crowded.enable_grid()
	user.active_storage = crowded
	TEST_ASSERT(crowded.toggle_grid_autosort(user), "Could not switch the crowded grid's auto-sort on")
	for(var/index in 1 to 2)
		var/obj/item/storage/medkit/grid_sample/crowd_kit = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
		TEST_ASSERT(crowded.attempt_insert(crowd_kit, messages = FALSE), "The crowded grid rejected kit [index]")
	var/revision = crowded.revision
	var/obj/item/square = allocate(/obj/item, run_loc_floor_bottom_left)
	square.storage_footprint = list(2, 2)
	TEST_ASSERT(!crowded.attempt_insert(square, messages = FALSE), "An impossible packing accepted a 2x2 item")
	TEST_ASSERT_EQUAL(crowded.revision, revision, "A failed sort changed the layout")
	TEST_ASSERT_EQUAL(square.loc, run_loc_floor_bottom_left, "A rejected item moved")
	// During a mass operation the sort waits for the next tick, then runs once.
	var/obj/item/storage/backpack/batch_bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/batch = batch_bag.atom_storage
	batch.enable_grid()
	user.active_storage = batch
	TEST_ASSERT(batch.toggle_grid_autosort(user), "Could not switch the batch grid's auto-sort on")
	for(var/cell_x in list(3, 6))
		var/obj/item/lighter/grid_sample/scattered = allocate(__IMPLIED_TYPE__, batch_bag)
		batch.commit_placement(scattered, batch.make_placement(scattered, cell_x, 2, 0))
	batch.block_insert_remove_updates = TRUE
	var/obj/item/batch_big = allocate(/obj/item, run_loc_floor_bottom_left)
	batch_big.storage_footprint = list(6, 4)
	batch_big.forceMove(batch_bag)
	TEST_ASSERT(batch_big in batch.overflow, "A mass insertion sorted before the operation finished")
	batch.block_insert_remove_updates = FALSE
	GRID_TEST_WAIT(!length(batch.overflow))
	TEST_ASSERT(!length(batch.overflow), "The deferred sort did not run after the mass insertion")
	user.active_storage = null

/// Storage nobody touches packs no grid. Its first capacity check measures what is inside by then.
/datum/unit_test/grid_inventory_lazy_enable/Run()
	var/obj/item/storage/box/flashbangs/box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/storage = box.atom_storage
	TEST_ASSERT(!storage.grid_enabled, "A kit nobody touched planned a grid")
	var/obj/item/lighter/lighter = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(!storage.can_insert(lighter, messages = FALSE), "An overfull kit took an item")
	TEST_ASSERT(storage.grid_enabled, "A capacity check did not switch the grid on")
	TEST_ASSERT(storage.is_grid_sealed(), "The overfull kit did not vacuum-seal when first measured")
	var/obj/item/storage/box/flashbangs/emptied = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	for(var/obj/item/grenade/flashbang/flashbang in emptied)
		if(length(emptied.contents) <= 3)
			break
		flashbang.forceMove(run_loc_floor_bottom_left)
	TEST_ASSERT(emptied.atom_storage.can_insert(lighter, messages = FALSE), "A kit emptied before it was measured refused room it has")
	TEST_ASSERT(!emptied.atom_storage.is_grid_sealed(), "A kit emptied before it was measured sealed around items it no longer holds")

/// A grid sized from its limits re-measures when code changes them, and limits that allow nothing refuse every item.
/datum/unit_test/grid_inventory_capacity_change/Run()
	var/obj/item/storage/toolbox/toolbox = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/storage = toolbox.atom_storage
	storage.enable_grid()
	TEST_ASSERT_EQUAL("[storage.grid_width]x[storage.grid_height]", "7x2", "A 14-weight toolbox is not 7x2")
	storage.max_total_storage = 21
	var/obj/item/lighter/lighter = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(storage.can_insert(lighter, messages = FALSE), "The re-measured toolbox refused a lighter")
	TEST_ASSERT_EQUAL("[storage.grid_width]x[storage.grid_height]", "7x3", "Raising the toolbox's limits did not re-measure its grid")
	var/obj/item/storage/fancy/cigarettes/pack = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	for(var/obj/item/cigarette/cigarette in pack)
		cigarette.forceMove(run_loc_floor_bottom_left)
	var/obj/item/cigarette/returned = locate() in run_loc_floor_bottom_left
	pack.atom_storage.max_slots = 0
	TEST_ASSERT(!pack.atom_storage.can_insert(returned, messages = FALSE), "A torn-open cigarette packet took a cigarette back")

/// Any storage opens in the grid workspace. Opaque stacking bags and a cyborg's module storage keep their own interfaces.
/datum/unit_test/grid_inventory_any_storage/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/belt/utility/belt = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(user.prepare_grid_inventory(belt.atom_storage), "A utility belt did not open in the grid workspace")
	var/obj/item/storage/bag/ore/ore_bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT_NULL(user.prepare_grid_inventory(ore_bag.atom_storage), "An opaque bag opened in the grid workspace")
	TEST_ASSERT_NULL(user.grid_inventory, "Opening an opaque bag left the grid workspace open")
	var/mob/living/silicon/robot/robot = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT_NULL(user.prepare_grid_inventory(robot.model.atom_storage), "A cyborg's module storage opened as a grid")
	var/obj/item/tcgcard_deck/deck = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/list/natural = deck.atom_storage.get_natural_grid_dimensions()
	TEST_ASSERT_EQUAL(natural[1] * natural[2], deck.atom_storage.max_slots, "A card deck's grid holds fewer cards than its slots")

/// Unrelated containers stay open side by side, and walking away closes only the one left behind.
/datum/unit_test/grid_inventory_multiple_roots/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, user)
	var/obj/item/storage/box/box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = user.prepare_grid_inventory(bag.atom_storage)
	TEST_ASSERT(session, "The backpack did not open in the grid workspace")
	var/datum/storage_interface/grid/bag_panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', bag.atom_storage, user)
	session.add_panel(bag.atom_storage, bag_panel)
	bag_panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	TEST_ASSERT_EQUAL(user.prepare_grid_inventory(box.atom_storage), session, "Opening an unrelated container closed the open panels")
	var/datum/storage_interface/grid/box_panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', box.atom_storage, user)
	session.add_panel(box.atom_storage, box_panel)
	box_panel.update_position(4, 16, 2, 16, 7, 3, user, box)
	var/overlap_width = min(bag_panel.position_x + bag_panel.panel_width(), box_panel.position_x + box_panel.panel_width()) - max(bag_panel.position_x, box_panel.position_x)
	var/overlap_height = min(bag_panel.position_y + bag_panel.panel_height(), box_panel.position_y + box_panel.panel_height()) - max(bag_panel.position_y, box_panel.position_y)
	TEST_ASSERT(overlap_width <= 0 || overlap_height <= 0, "The second container's panel covers the first")
	user.forceMove(run_loc_floor_top_right)
	TEST_ASSERT_NULL(session.panels[box.atom_storage], "Walking away left the floor container's panel open")
	TEST_ASSERT(session.panels[bag.atom_storage], "Walking away closed the carried backpack's panel")

/// Spawn gear is never deleted for want of room: the backpack vacuum-seals around it and shrinks back as it empties.
/datum/unit_test/grid_inventory_spawn_seal/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(user.equip_to_slot_if_possible(bag, ITEM_SLOT_BACK), "The fixture could not wear a backpack")
	var/list/gear = list()
	for(var/index in 1 to 10)
		var/obj/item/item = allocate(/obj/item, run_loc_floor_bottom_left)
		item.storage_footprint = list(1, 3)
		gear += item
		TEST_ASSERT(user.equip_to_storage(item, ITEM_SLOT_BACK, indirect_action = TRUE, del_on_fail = TRUE), "Spawn gear [index] did not fit")
	var/datum/storage/storage = bag.atom_storage
	TEST_ASSERT(storage.is_grid_sealed(), "Thirty cells of spawn gear did not vacuum-seal a 7x4 backpack")
	TEST_ASSERT(!length(storage.overflow), "Spawn gear overflowed instead of sealing")
	var/obj/item/lighter/lighter = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(!storage.can_insert(lighter, messages = FALSE), "A spawn-sealed backpack took a new item")
	storage.attempt_remove(gear[1], run_loc_floor_bottom_left, silent = TRUE)
	GRID_TEST_WAIT("[storage.grid_width]x[storage.grid_height]" == "7x4")
	TEST_ASSERT_EQUAL("[storage.grid_width]x[storage.grid_height]", "7x4", "The backpack did not shrink back to 7x4")

/// Worn containers get the planned grids.
/datum/unit_test/grid_inventory_worn_profiles/Run()
	var/static/list/expected = list(
		/obj/item/storage/backpack = "7x4",
		/obj/item/storage/backpack/satchel = "7x4",
		/obj/item/storage/backpack/messenger = "7x4",
		/obj/item/storage/backpack/duffelbag = "8x4",
		/obj/item/storage/backpack/holding = "7x6",
		/obj/item/storage/belt/utility = "7x3",
		/obj/item/storage/belt/security = "7x2",
		/obj/item/storage/belt/mining = "6x3",
		/obj/item/storage/belt/fannypack = "3x2",
		/obj/item/storage/toolbox = "7x2",
		/obj/item/mod/control/pre_equipped/administrative = "10x6",
	)
	for(var/container_type, size in expected)
		var/obj/item/container = allocate(container_type, run_loc_floor_bottom_left)
		var/list/natural = container.atom_storage.get_natural_grid_dimensions()
		if("[natural[1]]x[natural[2]]" != size)
			TEST_FAIL("[container_type] has a [natural[1]]x[natural[2]] grid, expected [size]")

/// Observers only look: moving never closes their panels, and they cannot rearrange anything.
/datum/unit_test/grid_inventory_observer_panels/Run()
	var/mob/dead/observer/ghost = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/box/box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = ghost.prepare_grid_inventory(box.atom_storage)
	TEST_ASSERT(session, "A ghost could not open a box in the grid workspace")
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', box.atom_storage, ghost)
	session.add_panel(box.atom_storage, panel)
	ghost.forceMove(run_loc_floor_top_right)
	TEST_ASSERT(session.panels[box.atom_storage], "Moving closed a ghost's panel")
	TEST_ASSERT(!session.can_interact(box.atom_storage), "A ghost could rearrange a box")

/// Admin storage grows to hold anything put back in, never seals or shrinks, and sorts itself.
/datum/unit_test/grid_inventory_expands_to_fit/Run()
	var/obj/item/storage/belt/utility/admin/full/belt = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/storage = belt.atom_storage
	storage.enable_grid()
	TEST_ASSERT(!storage.is_grid_sealed(), "An admin belt vacuum-sealed")
	TEST_ASSERT(!length(storage.overflow), "An admin belt overflowed: [english_list(storage.overflow)]")
	TEST_ASSERT(storage.grid_autosort, "An admin belt did not start with auto-sort on")
	var/cells = storage.grid_width * storage.grid_height
	var/obj/item/tool = storage.real_location.contents[1]
	storage.attempt_remove(tool, run_loc_floor_bottom_left, silent = TRUE)
	// Nothing should change, so wait for the deferred sort the removal queued rather than the size, which holds at once.
	var/removed_revision = storage.revision
	GRID_TEST_WAIT(storage.revision != removed_revision)
	TEST_ASSERT_EQUAL(storage.grid_width * storage.grid_height, cells, "An admin belt shrank after an item came out")
	TEST_ASSERT(storage.attempt_insert(tool, messages = FALSE), "An admin belt refused an item put back")
	for(var/index in 1 to 20)
		var/obj/item/extra = allocate(/obj/item, run_loc_floor_bottom_left)
		if(!storage.attempt_insert(extra, messages = FALSE))
			TEST_FAIL("An admin belt refused extra item [index]")
	TEST_ASSERT(storage.grid_width * storage.grid_height > cells, "An admin belt did not grow to take more")
	TEST_ASSERT(!length(storage.overflow), "Growing left items in overflow")
	var/list/shell = belt.get_storage_footprint()
	TEST_ASSERT_EQUAL("[shell[1]]x[shell[2]]", "1x1", "A grown admin belt's outer shell grew")
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(bag.atom_storage.attempt_insert(belt, messages = FALSE), "A backpack refused a grown admin belt")
	var/obj/item/mod/control/pre_equipped/debug/suit = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/suit_storage = suit.atom_storage
	suit_storage.enable_grid()
	for(var/index in 1 to 30)
		var/obj/item/extra = allocate(/obj/item, run_loc_floor_bottom_left)
		if(!suit_storage.attempt_insert(extra, messages = FALSE))
			TEST_FAIL("The debug MOD refused extra item [index]")

/// Art scales by the largest whole number at which its visible pixels fit the footprint, and shrinks below 1 only when
/// they do not fit at 1x.
/datum/unit_test/grid_inventory_art_scale/Run()
	var/obj/item/lighter/lighter = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/list/bounds = grid_inventory_visible_bounds(lighter.icon, lighter.icon_state, SOUTH)
	TEST_ASSERT(bounds, "A lighter has no visible pixels")
	var/icon/runtime = icon(lighter.icon, lighter.icon_state)
	TEST_ASSERT_EQUAL(json_encode(grid_inventory_visible_bounds(runtime, lighter.icon_state)), json_encode(bounds), "A runtime copy measured differently from its file")
	runtime.DrawBox(null, 1, 1, runtime.Width(), runtime.Height())
	TEST_ASSERT_NULL(grid_inventory_visible_bounds(runtime, lighter.icon_state), "A runtime icon's bounds were cached")
	var/visible_width = bounds[3] - bounds[1] + 1
	var/visible_height = bounds[4] - bounds[2] + 1
	TEST_ASSERT(visible_width < 32 || visible_height < 32, "Visible bounds did not trim the canvas")
	var/obj/item/storage/backpack/duffelbag/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	// Duffel bags spawn zipped shut.
	bag.set_zipper(FALSE)
	bag.atom_storage.enable_grid()
	lighter.storage_footprint = list(3, 3)
	TEST_ASSERT(bag.atom_storage.attempt_insert(lighter, messages = FALSE), "The fixture lighter did not fit")
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', bag.atom_storage, user)
	panel.update_position(4, 16, 2, 16, 8, 4, user, bag)
	var/atom/movable/screen/grid_inventory_art/display = panel.item_displays[lighter]
	var/mutable_appearance/art = display.overlays[1]
	var/matrix/applied = art.transform
	TEST_ASSERT_EQUAL(applied.a, floor(min(68 / visible_width, 68 / visible_height)), "Art in a 3x3 footprint was not scaled by the largest whole number that fits")
	lighter.storage_footprint = list(1, 1)
	lighter.storage_footprint_changed()
	panel.update_position(4, 16, 2, 16, 8, 4, user, bag)
	art = display.overlays[1]
	applied = art.transform
	if(max(visible_width, visible_height) <= 20)
		TEST_ASSERT_EQUAL(applied.a, floor(min(20 / visible_width, 20 / visible_height)), "Art that fits one cell was not scaled by the largest whole number that fits")
	else
		TEST_ASSERT(applied.a < 1, "Art larger than one cell was not shrunk")
	// 12 pixels fit 68 five and two-thirds times, so the scale rounds down to 5.
	TEST_ASSERT_EQUAL(grid_inventory_art_scale(list(1, 1, 12, 12), 32, 32, 3, 3, 0), 5, "A whole-number scale did not round down")
	// A 30x10 box does not fit a 20x20 cell at 1x, so it shrinks to fit instead of rounding up to 1.
	TEST_ASSERT(abs(grid_inventory_art_scale(list(1, 1, 30, 10), 32, 32, 1, 1, 0) - 20 / 30) < 0.0001, "Art too wide for one cell was not shrunk to fit it")

/// Overlays such as a box's illustration scale with their item as one crisp image, instead of being smoothed alone.
/datum/unit_test/grid_inventory_art_keeps_overlays_crisp/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	bag.atom_storage.enable_grid()
	// Its illustration is an overlay, and a 3x3 shell scales the box up.
	var/obj/item/storage/box/survival/box = allocate(__IMPLIED_TYPE__, bag)
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', bag.atom_storage, user)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/atom/movable/screen/grid_inventory_art/display = panel.item_displays[box]
	var/mutable_appearance/art = display.overlays[1]
	TEST_ASSERT((art.appearance_flags & KEEP_TOGETHER) && (art.appearance_flags & PIXEL_SCALE), "Scaled art does not scale its overlays with it as one crisp image")
	TEST_ASSERT(length(art.overlays), "Scaled art lost its overlays")

/// A title drag moves nothing until release, then drops the panel with its anchor under the pointer.
/datum/unit_test/grid_inventory_title_drop/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', bag.atom_storage, user)
	session.add_panel(bag.atom_storage, panel)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	panel.position_x = 100
	panel.position_y = 100
	panel.reposition()
	var/list/geometry = grid_inventory_panel_drag_geometry(panel.panel_width(), panel.panel_height(), panel.header_height)
	var/list/anchor = geometry["anchor"]
	var/list/canvas = geometry["canvas"]
	var/panel_ghost = grid_inventory_panel_ghost_icon(panel.panel_width(), panel.panel_height(), panel.header_height)
	TEST_ASSERT(isfile(panel_ghost) && panel.titlebar.mouse_drag_pointer == panel_ghost, "The title bar does not drag its panel's ghost")
	TEST_ASSERT(panel.titlebar.mouse_drop_pointer == panel_ghost, "The title bar does not show its panel's ghost over a drop zone, such as a carbon mob")
	var/icon/ghost = icon(panel_ghost)
	TEST_ASSERT(ghost.GetPixel(canvas[1] / 2, canvas[2] / 2), "The drag ghost does not show the panel under its centre")
	// Press on the title bar at 150,215 and release at 257,417, where the panel lands more than 48 pixels above the dock's
	// top, out of its reach.
	session.mouse_down(null, panel.titlebar, null, null, "button=left;left=1;screen-loc=4:22,6:23")
	session.mouse_drag(null, panel.titlebar, null, null, null, null, null, "button=left;left=1;screen-loc=8:1,13:1")
	TEST_ASSERT(panel.position_x == 100 && panel.position_y == 100, "A title drag moved the panel before release")
	TEST_ASSERT(panel.frame.pixel_x == 68 && panel.frame.pixel_y == 68, "A title drag moved the frame before release")
	TEST_ASSERT(session.mouse_up(null, panel.titlebar, null, null, "button=left;left=1;screen-loc=8:1,13:1") & COMPONENT_CLIENT_MOUSEUP_INTERCEPT, "A title drop did not suppress the click")
	TEST_ASSERT_EQUAL(panel.position_x, 257 - anchor[1], "The dropped panel's anchor is not under the pointer horizontally")
	TEST_ASSERT_EQUAL(panel.position_y, 417 - anchor[2], "The dropped panel's anchor is not under the pointer vertically")
	TEST_ASSERT(panel.frame.pixel_x == panel.position_x - 32 && panel.frame.pixel_y == panel.position_y - 32, "The drop was not applied to the frame")
	TEST_ASSERT(!session.is_dragging() && !session.drag_panel, "A finished title drop kept its gesture")
	// Landing within 12 pixels of the view's top edge snaps to it: release at 257,491 for y = 376, 8 pixels below the
	// top at 384. The left edge is the empty left dock's line, whose catch strip runs the view's height, so a plain drop
	// 8 pixels from it docks Left instead.
	session.mouse_down(null, panel.titlebar, null, null, "button=left;left=1;screen-loc=8:1,13:1")
	session.mouse_drag(null, panel.titlebar, null, null, null, null, null, "button=left;left=1;screen-loc=8:1,15:11")
	session.mouse_up(null, panel.titlebar, null, null, "button=left;left=1;screen-loc=8:1,15:11")
	TEST_ASSERT_EQUAL(panel.position_y, 384, "A drop 8 pixels from the view's top edge did not snap to it")
	TEST_ASSERT_EQUAL(panel.position_x, 257 - anchor[1], "Snapping to the top edge moved the panel horizontally")

/// Dropping a panel's title on another panel swaps them. One swapped into a spot it no longer fits is brought back on
/// screen and off the other panel.
/datum/unit_test/grid_inventory_title_swap/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/box/box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/large = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', bag.atom_storage, user)
	session.add_panel(bag.atom_storage, large)
	large.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/datum/storage_interface/grid/small = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', box.atom_storage, user)
	session.add_panel(box.atom_storage, small)
	small.update_position(4, 16, 2, 16, 7, 3, user, box)
	// Floating panels keep Part E's drops.
	session.dock_order.Cut()
	// The box's three columns sit centred in a panel GRID_INVENTORY_MIN_PANEL_COLUMNS wide.
	TEST_ASSERT(large.panel_width() == 176 && large.panel_height() == 128 && small.panel_width() == GRID_INVENTORY_MIN_PANEL_COLUMNS * 24 + 8 && small.panel_height() == 104, "The swap fixtures are not a 7x4 backpack and a 3x3 box")
	large.position_x = 60
	large.position_y = 60
	small.position_x = 260
	small.position_y = 60
	// Press the backpack's title at 138,175 and release inside the box at 300,100.
	session.mouse_down(null, large.titlebar, null, null, "button=left;left=1;screen-loc=4:10,5:15")
	session.mouse_drag(null, large.titlebar, null, null, null, null, null, "button=left;left=1;screen-loc=9:12,3:4")
	session.mouse_up(null, large.titlebar, null, null, "button=left;left=1;screen-loc=9:12,3:4")
	TEST_ASSERT(large.position_x == 260 && large.position_y == 60, "The dropped panel did not take the other panel's spot")
	TEST_ASSERT(small.position_x == 60 && small.position_y == 60, "The other panel did not take the dropped panel's spot")
	// The box starts somewhere the view no longer holds, as after a view change. Swapping the backpack into it pushes
	// it off screen, and clamping it back puts it over the box.
	large.position_x = 300
	small.position_x = 500
	session.mouse_down(null, small.titlebar, null, null, "button=left;left=1;screen-loc=16:18,4:23")
	session.mouse_drag(null, small.titlebar, null, null, null, null, null, "button=left;left=1;screen-loc=12:4,3:28")
	session.mouse_up(null, small.titlebar, null, null, "button=left;left=1;screen-loc=12:4,3:28")
	TEST_ASSERT(small.position_x == 300 && small.position_y == 60, "The dropped box did not take the backpack's spot")
	TEST_ASSERT(large.position_x == 300 && large.position_y == 172, "The swapped backpack was not settled on screen beside the box")

/// A panel dropped partly over another, with the pointer outside it, moves to the nearest spot that covers nothing. A
/// drop near another panel's edge snaps into line with it.
/datum/unit_test/grid_inventory_title_overlap/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/box/box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/large = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', bag.atom_storage, user)
	session.add_panel(bag.atom_storage, large)
	large.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/datum/storage_interface/grid/small = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', box.atom_storage, user)
	session.add_panel(box.atom_storage, small)
	small.update_position(4, 16, 2, 16, 7, 3, user, box)
	// Floating panels keep Part E's drops. They float right of the empty bottom dock's reach, which ends at 192, and
	// left of the empty right docks', which start at 456.
	session.dock_order.Cut()
	large.position_x = 110
	large.position_y = 60
	small.position_x = 310
	small.position_y = 60
	// Release at 278,195, left of the box, would put the backpack at 200,80, over the box.
	session.mouse_down(null, large.titlebar, null, null, "button=left;left=1;screen-loc=5:28,5:15")
	session.mouse_drag(null, large.titlebar, null, null, null, null, null, "button=left;left=1;screen-loc=8:22,6:3")
	session.mouse_up(null, large.titlebar, null, null, "button=left;left=1;screen-loc=8:22,6:3")
	var/overlap_width = min(large.position_x + large.panel_width(), small.position_x + small.panel_width()) - max(large.position_x, small.position_x)
	var/overlap_height = min(large.position_y + large.panel_height(), small.position_y + small.panel_height()) - max(large.position_y, small.position_y)
	TEST_ASSERT(overlap_width <= 0 || overlap_height <= 0, "A dropped panel was left over another panel")
	TEST_ASSERT(large.position_x == 126 && large.position_y == 60, "The dropped panel did not move to the nearest clear spot, 8 pixels left of the box")
	TEST_ASSERT(small.position_x == 310 && small.position_y == 60, "Settling the dropped panel moved another panel")
	// Release at 324,295 would put the backpack at 246,180, within 12 pixels of lining its right edge up with the box's,
	// at 238, and 8 pixels above the box. Lined up with the box's left edge instead, its rect would end 12 pixels short
	// of the empty Top right dock's line and dock Top right.
	session.mouse_down(null, large.titlebar, null, null, "button=left;left=1;screen-loc=6:12,5:15")
	session.mouse_drag(null, large.titlebar, null, null, null, null, null, "button=left;left=1;screen-loc=10:4,9:7")
	session.mouse_up(null, large.titlebar, null, null, "button=left;left=1;screen-loc=10:4,9:7")
	TEST_ASSERT(large.position_x == 238 && large.position_y == 172, "A drop near the box did not snap into line with its right edge, 8 pixels above it: [large.position_x],[large.position_y]")

/// Pressing and releasing a title without moving, or cancelling a drag, leaves the panel where it was.
/datum/unit_test/grid_inventory_title_click/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', bag.atom_storage, user)
	session.add_panel(bag.atom_storage, panel)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	panel.position_x = 100
	panel.position_y = 100
	panel.reposition()
	var/press = "button=left;left=1;screen-loc=4:22,6:23"
	session.mouse_down(null, panel.titlebar, null, null, press)
	session.mouse_up(null, panel.titlebar, null, null, press)
	TEST_ASSERT(panel.position_x == 100 && panel.position_y == 100, "Clicking a title moved its panel")
	// A drag that comes back to where it started is still a click.
	session.mouse_down(null, panel.titlebar, null, null, press)
	session.mouse_drag(null, panel.titlebar, null, null, null, null, null, "button=left;left=1;screen-loc=8:1,8:1")
	session.mouse_up(null, panel.titlebar, null, null, press)
	TEST_ASSERT(panel.position_x == 100 && panel.position_y == 100, "A title drag released where it was pressed moved its panel")
	// A release off the map has no position to drop at.
	session.mouse_down(null, panel.titlebar, null, null, press)
	session.mouse_drag(null, panel.titlebar, null, null, null, null, null, "button=left;left=1;screen-loc=8:1,8:1")
	session.mouse_up(null, panel.titlebar, null, null, "button=left;left=1")
	TEST_ASSERT(panel.position_x == 100 && panel.position_y == 100, "A title drag released off the map moved its panel")
	TEST_ASSERT(!session.is_dragging() && !session.drag_panel, "A title drag released off the map kept its gesture")

/// A placed item's cells drag a ghost of it, turned like its placement, and keep showing it over a drop zone such as a
/// mob. Every other cell drags nothing.
/datum/unit_test/grid_inventory_item_ghosts/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	// A runtime sprite: a 4x10 bar with its top-left pixel marked, so the ghost's turn can be read back.
	var/icon/sprite = icon('icons/blanks/32x32.dmi', "nothing")
	sprite.DrawBox("#ff0000", 11, 5, 14, 14)
	sprite.DrawBox("#0000ff", 11, 14)
	var/obj/item/bar = allocate(/obj/item, run_loc_floor_bottom_left)
	bar.icon = sprite
	bar.icon_state = null
	bar.storage_footprint = list(1, 2)
	TEST_ASSERT(grid.attempt_insert(bar, messages = FALSE), "The ghost fixture did not fit")
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', grid, user)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/atom/movable/screen/grid_inventory/cell = panel.grid_cells[1]
	var/atom/movable/screen/grid_inventory/upper = panel.grid_cells[panel.columns + 1]
	var/atom/movable/screen/grid_inventory/empty = panel.grid_cells[2]
	TEST_ASSERT(cell.item == bar && upper.item == bar && !empty.item, "The ghost fixture is not upright in the first column")
	TEST_ASSERT(isfile(cell.mouse_drag_pointer) && isfile(upper.mouse_drag_pointer), "A cell holding an item has no drag ghost")
	TEST_ASSERT(cell.mouse_drop_pointer == cell.mouse_drag_pointer && upper.mouse_drop_pointer == upper.mouse_drag_pointer, "A cell holding an item does not show its drag ghost over a drop zone, such as a carbon mob")
	TEST_ASSERT(!empty.mouse_drag_pointer, "An empty cell has a drag ghost")
	// Each ghost's canvas is laid out around its own cell, so the sprite is read from its visible pixels.
	var/icon/upright = icon(cell.mouse_drag_pointer)
	var/list/box = grid_inventory_frame_bounds(upright)
	TEST_ASSERT((box[3] - box[1] + 1) * 10 == (box[4] - box[2] + 1) * 4, "The ghost does not show the upright 4x10 sprite")
	var/marker = upright.GetPixel(box[1], box[4])
	TEST_ASSERT(marker && marker != upright.GetPixel(box[1], box[2]), "The ghost lost the fixture's marked corner")
	// A clockwise quarter turn moves the marked top-left corner to the top-right.
	user.active_storage = grid
	TEST_ASSERT(grid.move_item(user, bar, 1, 1, 1, grid.revision), "Could not turn the ghost fixture")
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/icon/turned = icon(cell.mouse_drag_pointer)
	box = grid_inventory_frame_bounds(turned)
	TEST_ASSERT((box[3] - box[1] + 1) * 4 == (box[4] - box[2] + 1) * 10, "A turned placement's ghost was not turned")
	TEST_ASSERT_EQUAL(turned.GetPixel(box[3], box[4]), marker, "The ghost turned the other way from its placement")
	TEST_ASSERT(!upper.mouse_drag_pointer, "A cell the item left kept its drag ghost")
	TEST_ASSERT(!upper.mouse_drop_pointer, "A cell the item left still shows its ghost over a drop zone")
	// Items drawn from the same real file share one cached ghost.
	var/obj/item/lighter/first = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/lighter/second = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(grid.attempt_insert(first, messages = FALSE) && grid.attempt_insert(second, messages = FALSE), "The lighters did not fit")
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/datum/grid_placement/first_placement = grid.placements[first]
	var/datum/grid_placement/second_placement = grid.placements[second]
	var/atom/movable/screen/grid_inventory/first_cell = panel.grid_cells[(first_placement.y - 1) * panel.columns + first_placement.x]
	var/atom/movable/screen/grid_inventory/second_cell = panel.grid_cells[(second_placement.y - 1) * panel.columns + second_placement.x]
	TEST_ASSERT(first_cell.mouse_drag_pointer, "A lighter's cell has no drag ghost")
	TEST_ASSERT_EQUAL(second_cell.mouse_drag_pointer, first_cell.mouse_drag_pointer, "Two lighters did not share their cached ghost")
	user.active_storage = null

/// Moving between a hovered item's cells repaints nothing and keeps its pending tooltip, whether the client reports the
/// exit before or after the entry. Moving to another item repaints only the two items' cells, and never another panel's.
/datum/unit_test/grid_inventory_hover_quiet/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	var/list/squares = list()
	for(var/index in 1 to 2)
		var/obj/item/square = allocate(/obj/item, run_loc_floor_bottom_left)
		square.storage_footprint = list(2, 2)
		TEST_ASSERT(grid.attempt_insert(square, messages = FALSE), "Hover fixture [index] did not fit")
		squares += square
	var/obj/item/storage/box/box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', grid, user)
	session.add_panel(grid, panel)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/datum/storage_interface/grid/box_panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', box.atom_storage, user)
	session.add_panel(box.atom_storage, box_panel)
	box_panel.update_position(4, 16, 2, 16, 7, 3, user, box)
	// The first square covers 1,1 to 2,2 and the second starts at 3,1.
	var/atom/movable/screen/grid_inventory/corner = grid_inventory_cell_at(panel, 1, 1)
	var/atom/movable/screen/grid_inventory/side = grid_inventory_cell_at(panel, 2, 1)
	var/atom/movable/screen/grid_inventory/opposite = grid_inventory_cell_at(panel, 2, 2)
	var/atom/movable/screen/grid_inventory/neighbour = grid_inventory_cell_at(panel, 3, 1)
	grid_inventory_mouse_enter(user, corner)
	var/timer = panel.tooltip_timer
	var/list/cells = grid_inventory_stamp_cells(list(panel, box_panel))
	grid_inventory_mouse_enter(user, opposite)
	grid_inventory_mouse_exit(user, corner)
	grid_inventory_settle_hover()
	var/list/repainted = grid_inventory_repainted_cells(cells)
	TEST_ASSERT(!length(repainted), "Entering another cell of the same item, then leaving the last, repainted [length(repainted)] cell(s)")
	TEST_ASSERT(timer && panel.tooltip_timer == timer && !isnull(timeleft(timer)) && panel.tooltip_item == squares[1], "Entering another cell of the same item, then leaving the last, restarted its tooltip")
	grid_inventory_mouse_exit(user, opposite)
	grid_inventory_mouse_enter(user, side)
	grid_inventory_settle_hover()
	repainted = grid_inventory_repainted_cells(cells)
	TEST_ASSERT(!length(repainted), "Leaving a cell, then entering another of the same item, repainted [length(repainted)] cell(s)")
	TEST_ASSERT(panel.tooltip_timer == timer && !isnull(timeleft(timer)) && panel.tooltip_item == squares[1], "Leaving a cell, then entering another of the same item, restarted its tooltip")
	grid_inventory_mouse_enter(user, neighbour)
	grid_inventory_mouse_exit(user, side)
	grid_inventory_settle_hover()
	repainted = grid_inventory_repainted_cells(cells)
	for(var/atom/movable/screen/grid_inventory/cell as anything in cells)
		var/should_repaint = cell.interface == panel && (cell.item in squares)
		if(should_repaint != (cell in repainted))
			TEST_FAIL("Hovering another item [should_repaint ? "did not repaint" : "repainted"] [cell.interface == panel ? "" : "the box's "]cell [cell.cell_x],[cell.cell_y]")
	TEST_ASSERT(grid_inventory_cell_fill(neighbour) && !grid_inventory_cell_fill(corner), "Hovering another item did not move the hover fill to it")
	TEST_ASSERT(panel.tooltip_item == squares[2] && isnull(timeleft(timer)), "Hovering another item kept the first item's tooltip")

/// A hovered item's tooltip waits for the viewer's tooltip delay. Leaving the item, starting a drag, changing hands or
/// closing the panel cancels it.
/datum/unit_test/grid_inventory_tooltip_timer/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	allocate(/obj/item/lighter, bag)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', grid, user)
	session.add_panel(grid, panel)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/atom/movable/screen/grid_inventory/cell = grid_inventory_cell_at(panel, 1, 1)
	// A viewer without a client has the default preferences: tooltips on, after the default delay.
	var/datum/preference/numeric/tooltip_delay/delay = GLOB.preference_entries[/datum/preference/numeric/tooltip_delay]
	grid_inventory_mouse_enter(user, cell)
	var/timer = panel.tooltip_timer
	TEST_ASSERT(timer, "Hovering an item did not schedule its tooltip")
	TEST_ASSERT(abs(timeleft(timer) - delay.create_default_value() / 100) < world.tick_lag, "The tooltip does not wait for the tooltip delay")
	TEST_ASSERT_EQUAL(panel.tooltip_item, cell.item, "The pending tooltip is not the hovered item's")
	var/due = world.time + timeleft(timer)
	grid_inventory_mouse_exit(user, cell)
	GRID_TEST_WAIT(isnull(timeleft(timer)))
	TEST_ASSERT(isnull(timeleft(timer)) && world.time < due, "Leaving the item left its tooltip pending")
	grid_inventory_mouse_enter(user, cell)
	timer = panel.tooltip_timer
	session.mouse_down(null, cell, null, null, "button=left;left=1")
	session.mouse_drag(null, cell, grid_inventory_cell_at(panel, 4, 2), null, null, null, null, "button=left;left=1")
	TEST_ASSERT(timer && isnull(timeleft(timer)), "Starting a drag left the tooltip pending")
	session.cancel_drag()
	grid_inventory_mouse_enter(user, cell)
	timer = panel.tooltip_timer
	TEST_ASSERT(timer, "Hovering the item after a drag did not schedule its tooltip")
	due = world.time + timeleft(timer)
	user.swap_hand()
	GRID_TEST_WAIT(isnull(timeleft(timer)))
	TEST_ASSERT(isnull(timeleft(timer)) && world.time < due, "Changing hands left the tooltip pending")
	grid_inventory_mouse_enter(user, cell)
	timer = panel.tooltip_timer
	TEST_ASSERT(timer, "Hovering the item after changing hands did not schedule its tooltip")
	session.remove_panel(grid)
	qdel(panel)
	TEST_ASSERT_NULL(timeleft(timer), "Closing the panel left its tooltip pending")

/// A title too wide for its panel is cut at the end, without trailing spaces, and ended with an ellipsis. A title that
/// fits or is not measured yet is kept, and no cut leaves fewer than one character.
/datum/unit_test/grid_inventory_title_truncate/Run()
	TEST_ASSERT_EQUAL(grid_inventory_truncate_title("Toolbox of doom", 90, 90), "Toolbox of doom", "A title exactly as wide as its space was cut")
	TEST_ASSERT_EQUAL(grid_inventory_truncate_title("Toolbox of doom", 90, 0), "Toolbox of doom", "An unmeasured title was cut")
	// 15 characters at 70% of the width keep floor(10.5) - 2 = 8, "Toolbox ", and lose the trailing space.
	TEST_ASSERT_EQUAL(grid_inventory_truncate_title("Toolbox of doom", 70, 100), "Toolbox…", "An overflowing title was not cut to fit")
	TEST_ASSERT_EQUAL(grid_inventory_truncate_title("Toolbox of doom", 1, 100), "T…", "A very narrow panel cut its title to nothing")
	TEST_ASSERT_EQUAL(grid_inventory_truncate_title("X", 5, 10), "X…", "A one-character title was cut to nothing")

/// Hovering the title bar of a title cut to fit starts a delayed tooltip with the container's full name. A title shown
/// whole has none.
/datum/unit_test/grid_inventory_title_tooltip
	/// The title measurement this test seeds, since tests have no client to measure with.
	var/title_key

/datum/unit_test/grid_inventory_title_tooltip/Destroy()
	GLOB.grid_inventory_titles -= title_key
	return ..()

/datum/unit_test/grid_inventory_title_tooltip/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', bag.atom_storage, user)
	session.add_panel(bag.atom_storage, panel)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	grid_inventory_mouse_enter(user, panel.titlebar)
	TEST_ASSERT_NULL(panel.tooltip_timer, "Hovering a title shown whole scheduled a tooltip")
	title_key = "[capitalize(bag.name)]|[panel.titlebar.maptext_width]"
	GLOB.grid_inventory_titles[title_key] = list("Back…", 8)
	panel.update_title()
	grid_inventory_mouse_enter(user, panel.titlebar)
	TEST_ASSERT(panel.tooltip_timer && panel.tooltip_item == bag, "Hovering a cut title did not schedule a tooltip with its full name")

/// A grid narrower than GRID_INVENTORY_MIN_PANEL_COLUMNS sits centred in a panel that wide. Its cells, art and frame lines
/// move with it, and a drop still lands in the cell it was made on.
/datum/unit_test/grid_inventory_min_panel_width/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/grid_inventory_wallet_fixture/wallet = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/grid = wallet.atom_storage
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', grid, user)
	session.add_panel(grid, panel)
	panel.update_position(4, 16, 2, 16, 2, 2, user, wallet)
	TEST_ASSERT_EQUAL(panel.columns, 2, "The wallet fixture is not two columns wide")
	TEST_ASSERT_EQUAL(panel.panel_width(), GRID_INVENTORY_MIN_PANEL_COLUMNS * 24 + 8, "A two-column panel is narrower than the minimum")
	var/atom/movable/screen/grid_inventory/first = grid_inventory_cell_at(panel, 1, 1)
	TEST_ASSERT_EQUAL(first.pixel_x, 4 + (GRID_INVENTORY_MIN_PANEL_COLUMNS - 2) * 12, "The narrow grid is not centred in its panel")
	// The frame draws the grid's lines along the cells, and plain background beside them.
	var/icon/frame = icon(panel.frame.icon)
	var/icon/swatch = icon('icons/blanks/32x32.dmi', "nothing")
	swatch.DrawBox(panel.palette["grid"], 1, 1)
	var/grid_line = swatch.GetPixel(1, 1)
	TEST_ASSERT_EQUAL(frame.GetPixel(first.pixel_x + 1, first.pixel_y + 12), grid_line, "The frame's grid lines do not run along the cells")
	TEST_ASSERT_NOTEQUAL(frame.GetPixel(first.pixel_x, first.pixel_y + 12), grid_line, "The frame drew grid lines beside the narrow grid")
	var/obj/item/lighter/lighter = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	user.put_in_hands(lighter)
	var/atom/movable/screen/grid_inventory/rightmost = grid_inventory_cell_at(panel, 2, 1)
	panel.receive_drop(rightmost, lighter)
	var/datum/grid_placement/placement = grid.placements[lighter]
	TEST_ASSERT(placement?.x == 2 && placement.y == 1, "A drop on the rightmost cell of a centred grid landed elsewhere")
	panel.update_position(4, 16, 2, 16, 2, 2, user, wallet)
	var/atom/movable/screen/grid_inventory_art/display = panel.item_displays[lighter]
	TEST_ASSERT_EQUAL(display.pixel_x, rightmost.pixel_x, "Item art is not drawn on its cell in a centred grid")

/// A dragged item keeps the cell it was grabbed by under the pointer, and turns about that cell. An item from a hand is
/// held by its centre cell.
/datum/unit_test/grid_inventory_grab_anchor/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	var/obj/item/bar = allocate(/obj/item, run_loc_floor_bottom_left)
	bar.storage_footprint = list(3, 1)
	TEST_ASSERT(grid.attempt_insert(bar, messages = FALSE), "The grab fixture did not fit")
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', grid, user)
	session.add_panel(grid, panel)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/icon/green_icon = icon(grid_inventory_cell_icon("#75bf9160", filled = TRUE))
	var/green = green_icon.GetPixel(12, 12)
	var/params = "button=left;left=1"
	// The bar lies flat from 1,1. Grabbed by its right end, it hangs two cells left of the pointer.
	var/atom/movable/screen/grid_inventory/grabbed = grid_inventory_cell_at(panel, 3, 1)
	var/atom/movable/screen/grid_inventory/target = grid_inventory_cell_at(panel, 7, 2)
	session.mouse_down(null, grabbed, null, null, params)
	session.mouse_drag(null, grabbed, target, null, null, null, null, params)
	TEST_ASSERT_EQUAL(grid_inventory_filled_cells(panel, green), "5,2 6,2 7,2", "The preview did not keep the grabbed cell under the pointer")
	var/atom/movable/screen/grid_inventory/origin = grid_inventory_cell_at(panel, 5, 2)
	TEST_ASSERT(panel.preview_display.pixel_x == origin.pixel_x && panel.preview_display.pixel_y == origin.pixel_y, "The preview's art is not drawn where the item would land")
	// A clockwise turn maps the grab dx,dy of a w x h footprint to dy,w-1-dx: 2,0 of 3x1 becomes 0,0 of 1x3.
	TEST_ASSERT(session.rotate_drag(1), "The drag did not turn")
	TEST_ASSERT_EQUAL(grid_inventory_filled_cells(panel, green), "7,2 7,3 7,4", "A clockwise turn did not pivot on the grabbed cell")
	TEST_ASSERT(session.rotate_drag(-1), "The drag did not turn back")
	TEST_ASSERT_EQUAL(grid_inventory_filled_cells(panel, green), "5,2 6,2 7,2", "Turning back did not restore the grab")
	session.mouse_up(null, target, null, null, params)
	panel.receive_drop(target)
	session.cancel_drag()
	var/datum/grid_placement/placement = grid.placements[bar]
	TEST_ASSERT(placement.x == 5 && placement.y == 2 && !placement.rotated, "The drop did not land where it was previewed")
	// Grab the right end again, now at 7,2, and drop it turned.
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	session.mouse_down(null, target, null, null, params)
	session.mouse_drag(null, target, target, null, null, null, null, params)
	session.rotate_drag(1)
	session.mouse_up(null, target, null, null, params)
	panel.receive_drop(target)
	session.cancel_drag()
	placement = grid.placements[bar]
	TEST_ASSERT(placement.x == 7 && placement.y == 2 && placement.rotated == 1, "A turned drop did not pivot on the grabbed cell")
	// A held 3x3 item is held by its centre cell, 1,1, so hovering 4,2 puts it at 3,1.
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/obj/item/crate = allocate(/obj/item, run_loc_floor_bottom_left)
	crate.storage_footprint = list(3, 3)
	user.put_in_hands(crate)
	var/atom/movable/screen/grid_inventory/hovered = grid_inventory_cell_at(panel, 4, 2)
	grid_inventory_mouse_enter(user, hovered)
	TEST_ASSERT_EQUAL(grid_inventory_filled_cells(panel, green), "3,1 4,1 5,1 3,2 4,2 5,2 3,3 4,3 5,3", "A held item's preview is not centred on the pointer")
	var/old_usr = usr
	usr = user
	hovered.Click(null, null, params)
	usr = old_usr
	placement = grid.placements[crate]
	TEST_ASSERT(placement?.x == 3 && placement.y == 1, "A held item did not land where it was previewed")

/// Each cell of a placed item drags its own ghost, held by that cell, so the ghost stays where the item sits.
/datum/unit_test/grid_inventory_cell_ghosts/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	var/obj/item/lighter/lighter = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	lighter.storage_footprint = list(2, 1)
	TEST_ASSERT(grid.attempt_insert(lighter, messages = FALSE), "The ghost fixture did not fit")
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', grid, user)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/atom/movable/screen/grid_inventory/left = grid_inventory_cell_at(panel, 1, 1)
	var/atom/movable/screen/grid_inventory/right = grid_inventory_cell_at(panel, 2, 1)
	TEST_ASSERT(isfile(left.mouse_drag_pointer) && isfile(right.mouse_drag_pointer), "The fixture's cells have no drag ghosts")
	TEST_ASSERT_NOTEQUAL(left.mouse_drag_pointer, right.mouse_drag_pointer, "Two cells of one item drag the same ghost")
	// Each hotspot is its own cell's centre, so the sprite sits a cell further left of the right cell's hotspot.
	var/icon/left_ghost = icon(left.mouse_drag_pointer)
	var/icon/right_ghost = icon(right.mouse_drag_pointer)
	var/list/left_box = grid_inventory_frame_bounds(left_ghost)
	var/list/right_box = grid_inventory_frame_bounds(right_ghost)
	var/list/left_hotspot = grid_inventory_pointer_hotspot(left_ghost.Width(), left_ghost.Height())
	var/list/right_hotspot = grid_inventory_pointer_hotspot(right_ghost.Width(), right_ghost.Height())
	TEST_ASSERT(left_box[1] - left_hotspot[1] - 24 == right_box[1] - right_hotspot[1] && left_box[2] - left_hotspot[2] == right_box[2] - right_hotspot[2], "The two cells' ghosts are not held one cell apart")

/**
 * Returns left-button mouse parameters for a pointer at a screen pixel offset, in the form screen_loc_to_offset() reads.
 *
 * Arguments:
 * - x, y: The pointer's offset, counted as panel positions are: a panel at 32,32 starts at offset 33,33.
 * - modifiers: More parameters, each ending in a semicolon, such as "ctrl=1;".
 */
/proc/grid_inventory_pointer_params(x, y, modifiers = "")
	return "button=left;left=1;[modifiers]screen-loc=[round(x / 32)]:[x % 32],[round(y / 32)]:[y % 32]"

/**
 * Presses the left button on the middle of a panel's title bar, as its viewer's client would.
 *
 * Arguments:
 * - session: The viewer's session.
 * - panel: The panel to press.
 */
/proc/grid_inventory_press_title(datum/grid_inventory_session/session, datum/storage_interface/grid/panel)
	session.mouse_down(null, panel.titlebar, null, null, grid_inventory_pointer_params(panel.position_x + panel.panel_width() / 2, panel.position_y + panel.panel_height() - panel.header_height / 2))

/**
 * Drags a pressed title bar to a pointer offset, as its viewer's client would.
 *
 * Arguments:
 * - session: The viewer's session.
 * - panel: The panel whose title bar is pressed.
 * - x, y: The pointer's offset; see grid_inventory_pointer_params().
 * - modifiers: Keys held at this step, such as "ctrl=1;".
 */
/proc/grid_inventory_drag_title(datum/grid_inventory_session/session, datum/storage_interface/grid/panel, x, y, modifiers = "")
	session.mouse_drag(null, panel.titlebar, null, null, null, null, null, grid_inventory_pointer_params(x, y, modifiers))

/**
 * Releases a dragged title bar at a pointer offset, as its viewer's client would.
 *
 * Arguments:
 * - session: The viewer's session.
 * - panel: The panel whose title bar is dragged.
 * - x, y: The pointer's offset; see grid_inventory_pointer_params().
 * - modifiers: Keys held at the release, such as "ctrl=1;".
 */
/proc/grid_inventory_release_title(datum/grid_inventory_session/session, datum/storage_interface/grid/panel, x, y, modifiers = "")
	session.mouse_up(null, panel.titlebar, null, null, grid_inventory_pointer_params(x, y, modifiers))

/// A panel of any width. A real panel is a whole number of 24-pixel columns plus 8 pixels wide, and in the test's
/// 480-pixel view none can end exactly on the dock's right edge.
/datum/storage_interface/grid/dock_width_fixture
	/// The width this panel reports instead of its own, in pixels.
	var/fixed_width

/datum/storage_interface/grid/dock_width_fixture/panel_width()
	return fixed_width || ..()

/// Root panels dock in a row from the usual storage spot, 8 pixels apart and bottom-aligned, and a panel past the view's
/// right edge wraps above the tallest panel of the row below. Closing a docked panel reflows the rest. Nested panels
/// never dock, and a reset re-docks every root panel in the order it was opened.
/datum/unit_test/grid_inventory_dock_layout/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	// Panels 104 pixels wide and 80, 104 and 56 tall, then a 176-pixel backpack, which the first row of the 480-pixel
	// test view has no room left for.
	var/list/containers = list(
		allocate(/obj/item/storage/grid_inventory_wallet_fixture),
		allocate(/obj/item/storage/box),
		allocate(/obj/item/storage/grid_inventory_click_fixture),
		bag,
	)
	var/list/panels = list()
	for(var/obj/item/container as anything in containers)
		var/datum/storage_interface/grid/panel = allocate(/datum/storage_interface/grid, 'icons/hud/screen_midnight.dmi', container.atom_storage, user)
		session.add_panel(container.atom_storage, panel)
		panel.update_position(4, 16, 2, 16, 7, 3, user, container)
		panels += panel
	var/datum/storage_interface/grid/first = panels[1]
	var/datum/storage_interface/grid/second = panels[2]
	var/datum/storage_interface/grid/third = panels[3]
	var/datum/storage_interface/grid/wide = panels[4]
	// The usual storage spot is 144,80.
	TEST_ASSERT(first.position_x == 144 && second.position_x == 256 && third.position_x == 368, "Root panels did not dock 8 pixels apart from 144: [first.position_x], [second.position_x], [third.position_x]")
	TEST_ASSERT(first.position_y == 80 && second.position_y == 80 && third.position_y == 80, "Docked panels of different heights are not bottom-aligned at 80: [first.position_y], [second.position_y], [third.position_y]")
	// The tallest panel of the row below is the middle one, 104 pixels.
	TEST_ASSERT(wide.position_x == 144 && wide.position_y == 192, "A panel past the view's right edge did not wrap 8 pixels above the tallest panel below: [wide.position_x],[wide.position_y]")
	session.remove_panel(second.parent_storage)
	TEST_ASSERT(third.position_x == 256 && third.position_y == 80, "Closing a docked panel did not move the next one into its place: [third.position_x],[third.position_y]")
	TEST_ASSERT(third.frame.pixel_x == third.position_x - 32 && third.frame.pixel_y == third.position_y - 32, "The reflow did not move the panel's frame")
	TEST_ASSERT(wide.position_x == 144 && wide.position_y == 168, "The wrapped row did not follow the shorter row below it: [wide.position_x],[wide.position_y]")
	var/obj/item/storage/grid_inventory_wallet_fixture/pouch = allocate(__IMPLIED_TYPE__, bag)
	var/datum/storage_interface/grid/nested = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', pouch.atom_storage, user)
	session.add_panel(pouch.atom_storage, nested)
	nested.update_position(4, 16, 2, 16, 7, 3, user, pouch)
	TEST_ASSERT(!(nested in session.dock_order), "A nested panel joined the dock")
	// Shuffle the dock, float one root panel and raise another, which reorders the open panels. The nested panel sits on
	// the backpack, as a reflow can leave it.
	session.dock_order = list(wide, first)
	third.position_x = 300
	third.position_y = 300
	first.raise_panel()
	nested.position_x = wide.position_x
	nested.position_y = wide.position_y
	session.reset_dock()
	TEST_ASSERT(session.dock_order ~= list(first, third, wide), "The reset did not re-dock the root panels in the order they were opened")
	TEST_ASSERT(third.position_x == 256 && third.position_y == 80 && wide.position_y == 168, "The reset did not lay the dock out again")
	TEST_ASSERT(!(nested in session.dock_order) && !session.overlap_area(nested.position_x, nested.position_y, nested.panel_width(), nested.panel_height(), nested), "The reset docked the nested panel or left it over another panel")
	// A panel exactly as wide as the room left in a row stays on it, and one a pixel wider wraps. The backpack spans 144 to
	// 320, so the next panel starts at 328 with 184 pixels left.
	var/mob/living/carbon/human/consistent/other_user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/other_session = allocate(__IMPLIED_TYPE__, other_user)
	var/obj/item/storage/backpack/other_bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage_interface/grid/leader = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', other_bag.atom_storage, other_user)
	other_session.add_panel(other_bag.atom_storage, leader)
	leader.update_position(4, 16, 2, 16, 7, 3, other_user, other_bag)
	var/obj/item/storage/box/other_box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage_interface/grid/dock_width_fixture/follower = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', other_box.atom_storage, other_user)
	follower.fixed_width = 184
	other_session.add_panel(other_box.atom_storage, follower)
	follower.update_position(4, 16, 2, 16, 7, 3, other_user, other_box)
	TEST_ASSERT(follower.position_x == 328 && follower.position_y == 80, "A panel exactly as wide as the room left did not stay on the row: [follower.position_x],[follower.position_y]")
	follower.fixed_width = 185
	follower.update_position(4, 16, 2, 16, 7, 3, other_user, other_box)
	TEST_ASSERT(follower.position_x == 144 && follower.position_y == 216, "A panel a pixel wider than the room left did not wrap above the backpack: [follower.position_x],[follower.position_y]")

/// A title drop on a lit landing marker moves the panel to that place in the dock, one on another docked panel swaps the
/// two, and one anywhere else, or with Ctrl held at the release, floats the panel free. Markers show only during a title
/// drag, repaint only when the lit one changes, and never outlive a change to the dock.
/datum/unit_test/grid_inventory_dock_drops/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	// Panels 104 pixels wide and 104, 80 and 56 tall dock at 144, 256 and 368 with their bottoms at 80. Every drop on a
	// marker is at height 110, level with every panel, and in the 8-pixel gap before or after a docked panel.
	var/list/panels = list()
	for(var/container_type in list(/obj/item/storage/box, /obj/item/storage/grid_inventory_wallet_fixture, /obj/item/storage/grid_inventory_click_fixture))
		var/obj/item/container = allocate(container_type, run_loc_floor_bottom_left)
		var/datum/storage_interface/grid/panel = allocate(/datum/storage_interface/grid, 'icons/hud/screen_midnight.dmi', container.atom_storage, user)
		session.add_panel(container.atom_storage, panel)
		panel.update_position(4, 16, 2, 16, 7, 3, user, container)
		panels += panel
	var/datum/storage_interface/grid/first = panels[1]
	var/datum/storage_interface/grid/second = panels[2]
	var/datum/storage_interface/grid/third = panels[3]
	// The drag starts far above the dock, which marks each insertion point and lights none.
	grid_inventory_press_title(session, third)
	grid_inventory_drag_title(session, third, 300, 400)
	TEST_ASSERT_EQUAL(length(session.dock_markers), 4, "A title drag did not mark each of the dock's insertion points")
	var/list/shown = session.dock_markers.Copy()
	var/list/appearances = list()
	for(var/atom/movable/marker as anything in shown)
		appearances[marker] = marker.appearance
	// Wandering beside the marker before the first panel lights it once, then repaints nothing.
	var/repaints = 0
	var/atom/movable/repainted
	for(var/step in 1 to 100)
		grid_inventory_drag_title(session, third, 131 + step % 20, 100 + step % 19)
		for(var/atom/movable/marker as anything in shown)
			if(marker.appearance != appearances[marker])
				repaints++
				repainted = marker
				appearances[marker] = marker.appearance
	TEST_ASSERT(repaints == 1 && repainted == session.lit_marker, "100 drag events beside one marker repainted markers [repaints] time(s) instead of lighting it once")
	grid_inventory_release_title(session, third, 141, 110)
	TEST_ASSERT(session.dock_order ~= list(third, first, second), "A drop on the marker before the first panel did not move the dragged panel there")
	TEST_ASSERT(third.position_x == 144 && first.position_x == 256 && second.position_x == 368 && second.position_y == 80, "The dock did not reflow after a marker drop")
	TEST_ASSERT(!length(session.dock_holder.vis_contents) && !length(session.dock_markers) && isnull(session.lit_marker), "A drop left markers showing")
	// Dropped on the middle of another docked panel, away from every marker, the two swap.
	grid_inventory_press_title(session, third)
	grid_inventory_drag_title(session, third, 420, 120)
	grid_inventory_release_title(session, third, 420, 120)
	TEST_ASSERT(session.dock_order ~= list(second, first, third), "A drop on another docked panel did not swap the two")
	TEST_ASSERT(second.position_x == 144 && third.position_x == 368, "The dock did not reflow after a swap")
	// Ctrl held at the release floats the panel free, even on a marker, and the dock closes up behind it.
	grid_inventory_press_title(session, first)
	grid_inventory_drag_title(session, first, 141, 110)
	grid_inventory_release_title(session, first, 141, 110, "ctrl=1;")
	TEST_ASSERT(session.dock_order ~= list(second, third), "A Ctrl drop on a marker docked the panel")
	TEST_ASSERT(second.position_x == 144 && third.position_x == 256, "The dock did not close up behind a floated panel")
	TEST_ASSERT(!session.overlap_area(first.position_x, first.position_y, first.panel_width(), first.panel_height(), first), "A floated panel was left over another panel")
	// So does one over a docked panel, with a marker lit 14 pixels away: it neither swaps nor docks, and the wallet keeps
	// its place. The box lands at 198,59, lines up to 198,56 and settles to the nearest clear spot, 256,144.
	grid_inventory_press_title(session, first)
	grid_inventory_drag_title(session, first, 240, 150)
	grid_inventory_release_title(session, first, 240, 150, "ctrl=1;")
	TEST_ASSERT(session.dock_order ~= list(second, third) && second.position_x == 144 && second.position_y == 80, "A Ctrl drop on a docked panel moved it")
	TEST_ASSERT(!session.overlap_area(first.position_x, first.position_y, first.panel_width(), first.panel_height(), first), "A Ctrl drop on a docked panel left the dropped one over another panel")
	TEST_ASSERT(first.position_x == 256 && first.position_y == 144, "A Ctrl drop on a docked panel did not settle from where it landed: [first.position_x],[first.position_y]")
	// Ctrl pressed and let go mid-drag does not count: a plain release on the marker after the last panel docks there.
	grid_inventory_press_title(session, first)
	grid_inventory_drag_title(session, first, 300, 400)
	grid_inventory_drag_title(session, first, 365, 110, "ctrl=1;")
	grid_inventory_drag_title(session, first, 366, 111)
	grid_inventory_release_title(session, first, 365, 110)
	TEST_ASSERT(session.dock_order ~= list(second, third, first) && first.position_x == 368 && first.position_y == 80, "A plain release after Ctrl was pressed mid-drag did not dock the panel")
	// A plain drop away from the dock floats the panel with its anchor under the pointer, at 200,300, clear of every
	// snapping line.
	var/list/geometry = grid_inventory_panel_drag_geometry(first.panel_width(), first.panel_height(), first.header_height)
	var/list/anchor = geometry["anchor"]
	grid_inventory_press_title(session, first)
	grid_inventory_drag_title(session, first, 242, 391)
	grid_inventory_release_title(session, first, 242, 391)
	TEST_ASSERT(session.dock_order ~= list(second, third), "A drop away from the dock left the panel docked")
	TEST_ASSERT(first.position_x == 242 - anchor[1] && first.position_y == 391 - anchor[2], "A drop away from the dock did not land where it was released: [first.position_x],[first.position_y]")
	// Dropped on a docked panel, a floating one trades places with it: it takes the slot, and the other its position.
	grid_inventory_press_title(session, first)
	grid_inventory_drag_title(session, first, 308, 108)
	grid_inventory_release_title(session, first, 308, 108)
	TEST_ASSERT(session.dock_order ~= list(second, first) && first.position_x == 256 && first.position_y == 80, "A floating panel dropped on a docked one did not take its slot")
	TEST_ASSERT(third.position_x == 200 && third.position_y == 300, "A docked panel swapped with a floating one did not take its place: [third.position_x],[third.position_y]")
	// And back: the docked box dropped on the floating fixture.
	grid_inventory_press_title(session, first)
	grid_inventory_drag_title(session, first, 252, 328)
	grid_inventory_release_title(session, first, 252, 328)
	TEST_ASSERT(session.dock_order ~= list(second, third) && third.position_x == 256 && third.position_y == 80, "A floating panel swapped with a docked one did not take its slot")
	TEST_ASSERT(first.position_x == 200 && first.position_y == 300, "A docked panel dropped on a floating one did not take its place: [first.position_x],[first.position_y]")
	// Closing a docked panel mid-drag marks the smaller dock afresh. The lit marker, now far from every insertion point,
	// goes out.
	grid_inventory_press_title(session, first)
	grid_inventory_drag_title(session, first, 365, 110)
	TEST_ASSERT(session.lit_marker, "Dragging beside the marker after the last panel did not light it")
	session.remove_panel(second.parent_storage)
	TEST_ASSERT(isnull(session.lit_marker), "Closing a docked panel mid-drag left a marker lit")
	TEST_ASSERT(length(session.dock_holder.vis_contents) == length(session.dock_order) + 1 && length(session.dock_markers) == length(session.dock_order) + 1, "Closing a docked panel mid-drag did not mark the smaller dock")
	for(var/marker in session.dock_holder.vis_contents)
		if(!(marker in session.dock_markers))
			TEST_FAIL("Closing a docked panel mid-drag left a stale marker showing")
	grid_inventory_drag_title(session, first, 141, 110)
	grid_inventory_release_title(session, first, 141, 110)
	TEST_ASSERT(session.dock_order ~= list(first, third), "A drop on a marker of the smaller dock did not dock the panel there")
	// Closing the dragged panel ends its drag and hides every marker.
	grid_inventory_press_title(session, third)
	grid_inventory_drag_title(session, third, 141, 110)
	TEST_ASSERT(session.lit_marker, "Dragging beside the marker before the first panel did not light it")
	session.remove_panel(third.parent_storage)
	TEST_ASSERT(!length(session.dock_holder.vis_contents) && !length(session.dock_markers) && isnull(session.lit_marker) && !session.is_dragging(), "Closing the dragged panel left markers showing or its drag behind")
	// A lone docked panel dropped on its own markers, before or after itself, stays where it is.
	for(var/list/release as anything in list(list(141, 110), list(253, 110)))
		grid_inventory_press_title(session, first)
		grid_inventory_drag_title(session, first, release[1], release[2])
		grid_inventory_release_title(session, first, release[1], release[2])
		if(first.position_x != 144 || first.position_y != 80 || first.frame.pixel_x != 112 || first.frame.pixel_y != 48 || !(session.dock_order ~= list(first)))
			TEST_FAIL("A lone docked panel dropped on its own marker at [release[1]],[release[2]] moved or left the dock")

/// A landing marker lights while a title drag's pointer is in its hit zone. Sideways, the zone reaches a third of the way
/// into each docked panel beside the marker's gap, leaving every docked panel's middle third to swap on. Rows split the
/// space between them, and only the top row reaches 48 pixels above its tallest panel. A lit marker fills its gap.
/datum/unit_test/grid_inventory_dock_zones/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	// Panels 104 pixels wide and 104, 80 and 56 tall dock at 144, 256 and 368 with their bottoms at 80. The marker before
	// the wallet reaches 34 pixels, a third of a neighbour's width, into each neighbour: from 215 to 290.
	var/list/panels = list()
	for(var/container_type in list(/obj/item/storage/box, /obj/item/storage/grid_inventory_wallet_fixture, /obj/item/storage/grid_inventory_click_fixture))
		var/obj/item/container = allocate(container_type, run_loc_floor_bottom_left)
		var/datum/storage_interface/grid/panel = allocate(/datum/storage_interface/grid, 'icons/hud/screen_midnight.dmi', container.atom_storage, user)
		session.add_panel(container.atom_storage, panel)
		panel.update_position(4, 16, 2, 16, 7, 3, user, container)
		panels += panel
	var/datum/storage_interface/grid/wallet = panels[2]
	var/datum/storage_interface/grid/dragged = panels[3]
	// The drag starts far above the dock, which lights no marker.
	grid_inventory_press_title(session, dragged)
	grid_inventory_drag_title(session, dragged, 300, 400)
	var/atom/movable/screen/grid_inventory_dock_marker/before_wallet = session.dock_markers[2]
	var/unlit_x = before_wallet.pixel_x
	// 32 pixels into the wallet, inside its left third, which ends at 290.
	grid_inventory_drag_title(session, dragged, 288, 110)
	TEST_ASSERT(session.lit_marker == before_wallet, "A title drag 32 pixels into the wallet's left third, at 288,110, lit [session.lit_marker ? "marker [session.lit_marker.index]" : "nothing"], not the marker before the wallet")
	// Lit, the marker fills its 8-pixel gap in the accent at full opacity, from 2 pixels left of its unlit bar.
	var/icon/lit_bar = icon(before_wallet.icon)
	var/icon/swatch = icon('icons/blanks/32x32.dmi', "nothing")
	swatch.DrawBox(dragged.palette["accent"], 1, 1)
	var/accent = swatch.GetPixel(1, 1)
	TEST_ASSERT(lit_bar.Width() == 8 && lit_bar.GetPixel(1, 1) == accent && lit_bar.GetPixel(8, lit_bar.Height()) == accent, "The lit marker is not 8 pixels wide in the accent at full opacity")
	TEST_ASSERT_EQUAL(before_wallet.pixel_x, unlit_x - 2, "The lit marker does not start 2 pixels left of its unlit bar")
	// 41 pixels above the box, the row's tallest panel, whose top is at 184. The dock's only row reaches up to 232.
	grid_inventory_drag_title(session, dragged, 252, 225)
	TEST_ASSERT(session.lit_marker == before_wallet, "A title drag 41 pixels above the dock's only row, at 252,225, did not light the marker before the wallet")
	// Released off the map, the drag moves nothing.
	session.mouse_up(null, dragged.titlebar, null, null, "button=left;left=1")
	// A 7x4 backpack wraps to a second row at 144,192. Row 1's zones then end at 188, 4 pixels below it, and row 2's start
	// there.
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage_interface/grid/backpack = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', bag.atom_storage, user)
	session.add_panel(bag.atom_storage, backpack)
	backpack.update_position(4, 16, 2, 16, 7, 3, user, bag)
	grid_inventory_press_title(session, dragged)
	// 4 pixels into the backpack's middle third, within the before-wallet marker's reach from 215 to 290.
	grid_inventory_drag_title(session, dragged, 232, 196)
	TEST_ASSERT(isnull(session.lit_marker), "A title drag over the backpack, at 232,196, lit marker [session.lit_marker?.index] of the row below")
	// The box's top row of pixels, in its middle third and within the before-backpack marker's reach from 89 to 202.
	grid_inventory_drag_title(session, dragged, 190, 184)
	TEST_ASSERT(isnull(session.lit_marker), "A title drag over the box, at 190,184, lit marker [session.lit_marker?.index] of the row above")
	// The wallet's middle third lights nothing, and a release there swaps the dragged panel with the wallet.
	grid_inventory_drag_title(session, dragged, 308, 110)
	TEST_ASSERT(isnull(session.lit_marker), "A title drag over the wallet's middle third, at 308,110, lit marker [session.lit_marker?.index]")
	grid_inventory_release_title(session, dragged, 308, 110)
	TEST_ASSERT(session.dock_order ~= list(panels[1], dragged, wallet, backpack), "A release over the wallet's middle third did not swap the dragged panel with the wallet")

/// Server cost of a bottom dock of eight panels under a left dock of eight: title drag events sweeping the pointer across
/// the bottom dock, marker drops that reflow both docks, and showing and hiding every dock's markers. Each average must
/// stay within a budget at least five times its local measurement, so CI noise does not fail it. Network traffic and
/// client rendering are not measured.
/datum/unit_test/grid_inventory_dock_benchmark/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	// 7x1 strips, 176 by 56 pixels, dock two to a row in four rows 64 pixels apart.
	for(var/index in 1 to 8)
		var/obj/item/storage/grid_inventory_strip_fixture/strip = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
		var/datum/storage_interface/grid/panel = allocate(/datum/storage_interface/grid, 'icons/hud/screen_midnight.dmi', strip.atom_storage, user)
		session.add_panel(strip.atom_storage, panel)
		panel.update_position(4, 16, 2, 16, 7, 3, user, strip)
	// 104x56 panels dock on the left above the bottom dock, whose top row they keep 8 pixels clear of: two to a column,
	// in four columns.
	for(var/index in 1 to 8)
		session.dock_panel(grid_inventory_open_panel(session, user, /obj/item/storage/grid_inventory_click_fixture), index, "left")
	var/datum/storage_interface/grid/moved = session.dock_order[1]
	// Drag events sweep each row at mid-height, lighting its markers only near its two gaps.
	var/list/sweep = list()
	for(var/step in 0 to 1999)
		sweep += grid_inventory_pointer_params(40 + round((step % 500) * 0.92), 108 + round(step / 500) * 64)
	grid_inventory_press_title(session, moved)
	grid_inventory_drag_title(session, moved, 40, 108)
	TEST_ASSERT_EQUAL(length(session.dock_markers), 9, "The benchmark's drag did not mark 8 docked panels")
	TEST_ASSERT_EQUAL(length(session.side_markers), 11, "The benchmark's drag did not mark 8 panels docked on the left and the two empty right docks")
	var/start = TICK_USAGE_REAL
	for(var/params in sweep)
		session.mouse_drag(null, moved.titlebar, null, null, null, null, null, params)
	var/drag_average = TICK_USAGE_TO_MS(start) / length(sweep)
	session.cancel_drag()
	// Drops alternate between the marker after the last panel and the one before the first, so each moves the panel
	// across the dock and every other panel with it.
	var/drop_total = 0
	for(var/drop in 1 to 200)
		var/to_end = drop % 2
		var/list/point = to_end ? list(508, 300) : list(141, 108)
		grid_inventory_press_title(session, moved)
		grid_inventory_drag_title(session, moved, point[1], point[2])
		var/release = grid_inventory_pointer_params(point[1], point[2])
		start = TICK_USAGE_REAL
		session.mouse_up(null, moved.titlebar, null, null, release)
		drop_total += TICK_USAGE_TO_MS(start)
		if(session.dock_order[to_end ? 8 : 1] != moved)
			TEST_FAIL("Marker drop [drop] did not move the panel to the [to_end ? "end" : "front"] of the dock")
			break
	var/drop_average = drop_total / 200
	grid_inventory_press_title(session, moved)
	start = TICK_USAGE_REAL
	for(var/pair in 1 to 200)
		session.show_dock_markers()
		session.hide_dock_markers()
	var/marker_average = TICK_USAGE_TO_MS(start) / 200
	session.cancel_drag()
	log_test("Dock benchmark, 8 panels docked on the bottom and 8 on the left: [round(drag_average * 1000, 0.01)] us per title drag event, [round(drop_average, 0.001)] ms per marker drop with its reflow, [round(marker_average, 0.001)] ms per marker show and hide")
	// At least five times the local averages of 2026-09-28 for this setup, eight panels on the bottom and eight on the
	// left, over Part M's four runs: 28.6 us per drag event, 0.868 ms per marker drop and 0.590 ms per marker show and
	// hide.
	var/drag_budget = 0.15
	var/drop_budget = 4.5
	var/marker_budget = 3
	TEST_ASSERT(drag_average <= drag_budget, "A title drag event took [drag_average] ms on average, over its [drag_budget] ms budget")
	TEST_ASSERT(drop_average <= drop_budget, "A marker drop with its reflow took [drop_average] ms on average, over its [drop_budget] ms budget")
	TEST_ASSERT(marker_average <= marker_budget, "Showing and hiding the markers took [marker_average] ms on average, over its [marker_budget] ms budget")

/// Server cost of redrawing a full backpack's drag ghosts when the client's map zoom changes: its title bar's ghost and
/// every cell's, at about 2.85x, the takeover client's zoom, on caches that have not seen that zoom, and at about 1x, the
/// size ghosts were before they followed the zoom. A warm refresh, at a zoom already drawn, still redraws the ghosts of
/// runtime icons, which are never cached. Each average must stay within a budget at least five times its local
/// measurement, so CI noise does not fail it. Network traffic and client rendering are not measured.
/datum/unit_test/grid_inventory_ghost_benchmark/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	// Inserted in this order, the survival box's 3x3 shell and the wallet's 2x2 one take the bottom left, the jumpsuit and
	// shoes stand at the right, the book lies along the top row, and the flashlight, radio and photo fill the gaps: 27
	// of the 28 cells.
	var/list/contents = list()
	for(var/item_type in list(/obj/item/storage/box/survival, /obj/item/storage/wallet, /obj/item/clothing/under/color/black, /obj/item/clothing/shoes/sneakers/black, /obj/item/book, /obj/item/flashlight, /obj/item/radio/off))
		contents += allocate(item_type, run_loc_floor_bottom_left)
	// A photo's icon is drawn at runtime from its picture, here one of the backpack, so its ghosts are never cached.
	var/obj/item/photo/photo = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left, new /datum/picture(image = icon(bag.icon, bag.icon_state)))
	contents += photo
	for(var/obj/item/item as anything in contents)
		if(!grid.attempt_insert(item, messages = FALSE))
			TEST_FAIL("The benchmark's backpack did not take the [item.name]")
	var/filled = 0
	for(var/occupant in grid.occupancy)
		if(occupant)
			filled++
	TEST_ASSERT(filled >= 24, "The benchmark's backpack fills only [filled] of its 28 cells")
	TEST_ASSERT(!grid_inventory_icon_key(photo.icon), "The photo's icon has a file name, so the benchmark draws no uncached ghost")
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', grid, user)
	session.add_panel(grid, panel)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	// Ten zooms from 2.792 to 2.909, averaging 2.85, each rounding to its own 0.01 step. None rounds to 2.85, where
	// grid_inventory_ghost_zoom draws this backpack's title ghost.
	var/start
	var/cold_total = 0
	for(var/step in 1 to 10)
		session.map_zoom = 2.779 + 0.013 * step
		start = TICK_USAGE_REAL
		panel.refresh_drag_ghosts()
		cold_total += TICK_USAGE_TO_MS(start)
	var/cold_average = cold_total / 10
	// Ten more, from 1.01 to 1.1.
	var/flat_total = 0
	for(var/step in 1 to 10)
		session.map_zoom = 1 + 0.01 * step
		start = TICK_USAGE_REAL
		panel.refresh_drag_ghosts()
		flat_total += TICK_USAGE_TO_MS(start)
	var/flat_average = flat_total / 10
	// Back at 2.844, drawn above, only the photo's ghost is drawn again.
	session.map_zoom = 2.844
	start = TICK_USAGE_REAL
	for(var/step in 1 to 10)
		panel.refresh_drag_ghosts()
	var/warm_average = TICK_USAGE_TO_MS(start) / 10
	// The ghosts the last refresh gave the cells, and the distinct resources among them.
	var/ghosts = 0
	var/list/resources = list()
	for(var/atom/movable/screen/grid_inventory/cell as anything in panel.grid_cells)
		if(cell.mouse_drag_pointer != initial(cell.mouse_drag_pointer))
			ghosts++
			resources |= cell.mouse_drag_pointer
	var/largest_width = 0
	var/largest_height = 0
	var/bytes = 0
	// length() of a runtime icon resource is not its size in bytes, so each is written to a scratch file and measured.
	var/scratch = "data/grid_inventory_ghost_benchmark.dmi"
	for(var/resource in resources)
		var/icon/canvas = icon(resource)
		if(canvas.Width() * canvas.Height() > largest_width * largest_height)
			largest_width = canvas.Width()
			largest_height = canvas.Height()
		fcopy(resource, scratch)
		bytes += length(file(scratch))
		fdel(scratch)
	log_test("Ghost benchmark, full backpack: [round(cold_average, 0.01)] ms per cold refresh at 2.85x ([ghosts] ghosts, largest [largest_width]x[largest_height], [round(bytes / 1024, 0.1)] KB), [round(flat_average, 0.01)] ms per cold refresh at 1x, [round(warm_average, 0.01)] ms per warm refresh at 2.85x")
	TEST_ASSERT_EQUAL(ghosts, filled, "A refresh at 2.844x gave a ghost to [ghosts] of the backpack's [filled] filled cells")
	// At least five times the local averages of 2026-09-27: 7.15 ms cold at about 2.85x, 5.73 ms cold at about 1x, and
	// 0.68 ms warm.
	var/cold_budget = 40
	var/flat_budget = 30
	var/warm_budget = 4
	TEST_ASSERT(cold_average <= cold_budget, "A cold refresh at about 2.85x took [cold_average] ms on average, over its [cold_budget] ms budget")
	TEST_ASSERT(flat_average <= flat_budget, "A cold refresh at about 1x took [flat_average] ms on average, over its [flat_budget] ms budget")
	TEST_ASSERT(warm_average <= warm_budget, "A warm refresh at 2.844x took [warm_average] ms on average, over its [warm_budget] ms budget")

/// A docked panel whose slot would pass the view's top takes the least covered spot instead of being clamped onto the
/// row below, and stays docked. A title drag still marks every insertion point, and once the dock fits the view again,
/// the panel returns to its slot.
/datum/unit_test/grid_inventory_dock_overflow/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/list/panels = list()
	for(var/index in 1 to 7)
		var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
		var/datum/storage_interface/grid/panel = allocate(/datum/storage_interface/grid, 'icons/hud/screen_midnight.dmi', bag.atom_storage, user)
		session.add_panel(bag.atom_storage, panel)
		panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
		panels += panel
	// 176x128 backpacks dock two to a row, at 144 and 328, in rows 80, 216 and 352.
	for(var/index in 1 to 6)
		var/datum/storage_interface/grid/docked = panels[index]
		var/expected_x = index % 2 ? 144 : 328
		var/expected_y = 80 + floor((index - 1) / 2) * 136
		if(docked.position_x != expected_x || docked.position_y != expected_y)
			TEST_FAIL("Backpack [index] docked at [docked.position_x],[docked.position_y], not [expected_x],[expected_y]")
	// The seventh's slot, 144,488, passes the view's top at 512. Clamped to 144,384, it would cover 176x96 pixels of the
	// backpack below it.
	var/datum/storage_interface/grid/seventh = panels[7]
	var/covered = session.overlap_area(seventh.position_x, seventh.position_y, seventh.panel_width(), seventh.panel_height(), seventh)
	TEST_ASSERT(covered < 176 * 96, "The backpack whose slot passes the view's top covers [covered] square pixels of other panels at [seventh.position_x],[seventh.position_y], no less than its clamped slot would")
	TEST_ASSERT(seventh in session.dock_order, "The backpack whose slot passes the view's top left the dock")
	TEST_ASSERT(seventh.position_x >= 32 && seventh.position_y >= 32 && seventh.position_x + seventh.panel_width() <= 512 && seventh.position_y + seventh.panel_height() <= 512, "The backpack whose slot passes the view's top lies outside the view at [seventh.position_x],[seventh.position_y]")
	var/datum/storage_interface/grid/first = panels[1]
	grid_inventory_press_title(session, first)
	grid_inventory_drag_title(session, first, 40, 40)
	TEST_ASSERT_EQUAL(length(session.dock_markers), length(session.dock_order) + 1, "A title drag over a dock taller than the view did not mark each insertion point")
	// Released off the map, the drag moves nothing.
	session.mouse_up(null, first.titlebar, null, null, "button=left;left=1")
	first.parent_storage.hide_contents(user)
	TEST_ASSERT(seventh.position_x == 328 && seventh.position_y == 352 && (seventh in session.dock_order), "Closing the first backpack did not return the seventh to its slot at 328,352: [seventh.position_x],[seventh.position_y]")

/// Hiding the landing markers keeps only as many idle ones as the dock's next title drag needs, and deletes the rest.
/datum/unit_test/grid_inventory_marker_pool/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/list/panels = list()
	for(var/index in 1 to 3)
		var/obj/item/storage/box/box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
		var/datum/storage_interface/grid/panel = allocate(/datum/storage_interface/grid, 'icons/hud/screen_midnight.dmi', box.atom_storage, user)
		session.add_panel(box.atom_storage, panel)
		panel.update_position(4, 16, 2, 16, 7, 3, user, box)
		panels += panel
	var/datum/storage_interface/grid/first = panels[1]
	// Each drag starts far above the dock and is released off the map, so it moves nothing.
	grid_inventory_press_title(session, first)
	grid_inventory_drag_title(session, first, 300, 400)
	TEST_ASSERT_EQUAL(length(session.dock_markers), 4, "A title drag over three docked panels did not mark four insertion points")
	session.mouse_up(null, first.titlebar, null, null, "button=left;left=1")
	var/list/pooled = session.marker_pool.Copy()
	for(var/index in 2 to 3)
		var/datum/storage_interface/grid/closed = panels[index]
		closed.parent_storage.hide_contents(user)
	grid_inventory_press_title(session, first)
	grid_inventory_drag_title(session, first, 300, 400)
	session.mouse_up(null, first.titlebar, null, null, "button=left;left=1")
	TEST_ASSERT_EQUAL(length(session.marker_pool), length(session.dock_order) + 1, "Hiding the markers of a smaller dock kept more idle markers than its next title drag needs")
	for(var/atom/movable/screen/grid_inventory_dock_marker/marker as anything in pooled)
		if(!(marker in session.marker_pool) && !QDELETED(marker))
			TEST_FAIL("A landing marker trimmed from the pool was not deleted")

/// A cache over its limit drops its oldest entries, keeping its newest in order and no more than its limit. A cache at
/// its limit keeps everything.
/datum/unit_test/grid_inventory_cache_trim/Run()
	var/list/cache = list()
	for(var/index in 1 to 10)
		cache["[index]"] = index
	grid_inventory_trim_cache(cache, 8)
	TEST_ASSERT(length(cache) <= 8, "Trimming a cache of 10 entries to a limit of 8 kept [length(cache)]")
	var/list/newest = list()
	for(var/index in 11 - length(cache) to 10)
		newest += "[index]"
	TEST_ASSERT(length(cache) && jointext(cache, ",") == jointext(newest, ","), "Trimming kept [jointext(cache, ",")] instead of the newest entries in order")
	var/list/full = list("a" = 1, "b" = 2)
	grid_inventory_trim_cache(full, 2)
	TEST_ASSERT_EQUAL(length(full), 2, "Trimming a cache at its limit dropped entries")

/// A full drag ghost cache drops its oldest ghosts when it makes a new one, so a client that keeps changing its map zoom
/// cannot grow either cache past GRID_INVENTORY_GHOST_CACHE_SIZE, and the ghost just made stays cached.
/datum/unit_test/grid_inventory_ghost_cache_limit
	var/list/saved_item_ghosts
	var/list/saved_panel_ghosts

/datum/unit_test/grid_inventory_ghost_cache_limit/Destroy()
	if(saved_item_ghosts)
		GLOB.grid_inventory_item_ghosts = saved_item_ghosts
	if(saved_panel_ghosts)
		GLOB.grid_inventory_panel_ghosts = saved_panel_ghosts
	return ..()

/datum/unit_test/grid_inventory_ghost_cache_limit/Run()
	saved_item_ghosts = GLOB.grid_inventory_item_ghosts
	saved_panel_ghosts = GLOB.grid_inventory_panel_ghosts
	var/list/item_ghosts = list()
	var/list/panel_ghosts = list()
	for(var/index in 1 to GRID_INVENTORY_GHOST_CACHE_SIZE)
		item_ghosts["filler [index]"] = FALSE
		panel_ghosts["filler [index]"] = FALSE
	GLOB.grid_inventory_item_ghosts = item_ghosts
	GLOB.grid_inventory_panel_ghosts = panel_ghosts
	var/obj/item/crowbar/item = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/item_ghost = grid_inventory_item_ghost_icon(item, 1, 2, 0, zoom = 1.37)
	TEST_ASSERT(length(item_ghosts) <= GRID_INVENTORY_GHOST_CACHE_SIZE, "The item ghost cache grew to [length(item_ghosts)] entries, past its limit of [GRID_INVENTORY_GHOST_CACHE_SIZE]")
	TEST_ASSERT(item_ghost && item_ghosts[item_ghosts[length(item_ghosts)]] == item_ghost, "A full item ghost cache did not keep the ghost it had just made")
	var/panel_ghost = grid_inventory_panel_ghost_icon(200, 104, 24, 1.37)
	TEST_ASSERT(length(panel_ghosts) <= GRID_INVENTORY_GHOST_CACHE_SIZE, "The panel ghost cache grew to [length(panel_ghosts)] entries, past its limit of [GRID_INVENTORY_GHOST_CACHE_SIZE]")
	TEST_ASSERT(panel_ghost && panel_ghosts[panel_ghosts[length(panel_ghosts)]] == panel_ghost, "A full panel ghost cache did not keep the ghost it had just made")

/// Runtime-generated icons have no file to key their visible bounds by, so the icon resource itself keys them: an item's
/// runtime icon is measured once, and another runtime icon gets bounds of its own.
/datum/unit_test/grid_inventory_runtime_bounds/Run()
	var/icon/sprite = icon('icons/blanks/32x32.dmi', "nothing")
	sprite.DrawBox("#ff0000", 11, 5, 14, 14)
	var/obj/item/bar = allocate(/obj/item, run_loc_floor_bottom_left)
	bar.icon = sprite
	bar.icon_state = null
	var/list/bounds = grid_inventory_visible_bounds(bar.icon, bar.icon_state)
	TEST_ASSERT(bounds && grid_inventory_visible_bounds(bar.icon, bar.icon_state) == bounds, "An item's runtime icon was measured again instead of reusing its cached bounds")
	// Drawn over, the same sprite makes another runtime icon, whose pixels reach further.
	sprite.DrawBox("#0000ff", 3, 3, 20, 25)
	var/obj/item/block = allocate(/obj/item, run_loc_floor_bottom_left)
	block.icon = sprite
	block.icon_state = null
	TEST_ASSERT_EQUAL(json_encode(grid_inventory_visible_bounds(block.icon, block.icon_state)), json_encode(list(3, 3, 20, 25)), "A different runtime icon took another's cached bounds")

/// A drag ghost scaled up by a whole number draws each sprite pixel as a solid block, as crisp as the panel's art. A
/// sprite that shrinks to fit still gets a ghost, at the size it always had.
/datum/unit_test/grid_inventory_crisp_ghosts/Run()
	// A runtime sprite: a 4x4 checkerboard of two colours from 13,13, which one cell's 20-pixel box fits five times.
	var/icon/sprite = icon('icons/blanks/32x32.dmi', "nothing")
	for(var/offset_x in 0 to 3)
		for(var/offset_y in 0 to 3)
			sprite.DrawBox((offset_x + offset_y) % 2 ? "#ff0000" : "#0000ff", 13 + offset_x, 13 + offset_y)
	var/obj/item/checkers = allocate(/obj/item, run_loc_floor_bottom_left)
	checkers.icon = sprite
	checkers.icon_state = null
	var/icon/ghost = icon(grid_inventory_item_ghost_icon(checkers, 1, 1, 0))
	var/list/box = grid_inventory_frame_bounds(ghost)
	// Each ghost pixel has the colour of the sprite pixel its 5x5 block stands for, and matches the rest of its block.
	var/stray = 0
	for(var/pixel_y in box[2] to box[4])
		for(var/pixel_x in box[1] to box[3])
			var/block_x = floor((pixel_x - box[1]) / 5)
			var/block_y = floor((pixel_y - box[2]) / 5)
			var/pixel = ghost.GetPixel(pixel_x, pixel_y)
			if(copytext(pixel, 1, 8) != sprite.GetPixel(13 + block_x, 13 + block_y) || pixel != ghost.GetPixel(box[1] + block_x * 5, box[2] + block_y * 5))
				stray++
	TEST_ASSERT(box[3] - box[1] == 19 && box[4] - box[2] == 19 && !stray, "A ghost scaled up five times is not 5x5 blocks of its sprite's colours: [stray] of its [box[3] - box[1] + 1]x[box[4] - box[2] + 1] pixels are off")
	// A 30x10 bar does not fit one cell at 1x, so it shrinks by two thirds, to 20x7.
	var/icon/bar_sprite = icon('icons/blanks/32x32.dmi', "nothing")
	bar_sprite.DrawBox("#ff0000", 2, 12, 31, 21)
	var/obj/item/bar = allocate(/obj/item, run_loc_floor_bottom_left)
	bar.icon = bar_sprite
	bar.icon_state = null
	var/shrunk_ghost = grid_inventory_item_ghost_icon(bar, 1, 1, 0)
	TEST_ASSERT(shrunk_ghost, "A sprite that shrinks to fit its footprint has no drag ghost")
	box = grid_inventory_frame_bounds(icon(shrunk_ghost))
	TEST_ASSERT(box[3] - box[1] == 19 && box[4] - box[2] == 6, "A sprite shrunk to fit one cell has a [box[3] - box[1] + 1]x[box[4] - box[2] + 1] ghost, not 20x7")

/// A panel that measures every title as 60x14 pixels, since tests have no client to measure with.
/datum/storage_interface/grid/title_measure_fixture

/datum/storage_interface/grid/title_measure_fixture/measure_title_text(text)
	return list(60, 14)

/// Every panel shares title measurements, but the cache keeps only the newest GRID_INVENTORY_TITLE_CACHE_SIZE of them.
/datum/unit_test/grid_inventory_title_cache
	/// The title cache as it was before this test replaced it.
	var/list/original_titles

/datum/unit_test/grid_inventory_title_cache/Destroy()
	if(original_titles)
		GLOB.grid_inventory_titles = original_titles
	return ..()

/datum/unit_test/grid_inventory_title_cache/Run()
	original_titles = GLOB.grid_inventory_titles
	GLOB.grid_inventory_titles = list()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage_interface/grid/title_measure_fixture/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', bag.atom_storage, user)
	var/measured = GRID_INVENTORY_TITLE_CACHE_SIZE + 8
	var/key
	for(var/index in 1 to measured)
		key = "Title [index]|100"
		panel.title_measurement_key = key
		panel.measure_title(key, "Title [index]", 100)
	TEST_ASSERT(length(GLOB.grid_inventory_titles) <= GRID_INVENTORY_TITLE_CACHE_SIZE, "Measuring [measured] titles grew the title cache to [length(GLOB.grid_inventory_titles)] entries, past its limit of [GRID_INVENTORY_TITLE_CACHE_SIZE]")
	TEST_ASSERT(GLOB.grid_inventory_titles[key], "Trimming the title cache dropped the newest title")

/// A modified or non-left click on an empty cell places a held item as a plain click would: held by its centre cell, in
/// the rotation its preview shows. With auto-sort on, it inserts even where the item could not be held, since the sort
/// chooses the spot.
/datum/unit_test/grid_inventory_modified_click/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage/grid = bag.atom_storage
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', grid, user)
	session.add_panel(grid, panel)
	var/old_usr = usr
	// Each click's parameters and the empty cell it lands on.
	var/list/clicks = list(
		"A Ctrl-click" = list("button=left;left=1;ctrl=1", 3, 2),
		"A right click" = list("button=right;right=1", 5, 3),
	)
	for(var/click_name, click_entry in clicks)
		panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
		var/atom/movable/screen/grid_inventory/cell = grid_inventory_cell_at(panel, click_entry[2], click_entry[3])
		var/obj/item/item = allocate(/obj/item, run_loc_floor_bottom_left)
		item.storage_footprint = list(1, 2)
		user.put_in_hands(item)
		// Turned once in the preview, the 1x2 item lies flat.
		grid_inventory_mouse_enter(user, cell)
		session.rotate_drag(1)
		var/list/origin = panel.drop_origin(cell, item, 1)
		usr = user
		cell.Click(null, null, click_entry[1])
		usr = old_usr
		var/datum/grid_placement/placement = grid.placements[item]
		if(placement?.x != origin[1] || placement.y != origin[2] || placement.rotated != 1)
			TEST_FAIL("[click_name] on an empty cell placed the held item at [placement?.x],[placement?.y] turned [placement?.rotated], not at [origin[1]],[origin[2]] turned 1 as a plain click would")
	// Stood up and held by its centre over the top-right cell, a 1x2 item would pass the grid's top.
	for(var/obj/item/stored in bag)
		stored.forceMove(run_loc_floor_bottom_left)
	grid.set_grid_autosort(TRUE)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/obj/item/sorted = allocate(/obj/item, run_loc_floor_bottom_left)
	sorted.storage_footprint = list(1, 2)
	user.put_in_hands(sorted)
	var/atom/movable/screen/grid_inventory/corner = grid_inventory_cell_at(panel, 7, 4)
	grid_inventory_mouse_enter(user, corner)
	usr = user
	corner.Click(null, null, "button=left;left=1;ctrl=1")
	usr = old_usr
	TEST_ASSERT_EQUAL(sorted.loc, bag, "With auto-sort on, a Ctrl-click on an empty cell did not insert the held item")

/// A grid sized from its limits that re-measures during an insertion keeps the cell chosen for the item. When that cell
/// no longer fits the new grid, the item first-fits inside it.
/datum/unit_test/grid_inventory_remeasure_insert/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/box/box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/storage = box.atom_storage
	storage.enable_grid()
	user.active_storage = storage
	// Four slots of Small items measure 4x2 instead of the box's 3x3, and 3,2 lies in both.
	storage.max_slots = 4
	var/obj/item/lighter/kept = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	user.put_in_hands(kept)
	storage.insert_at(user, kept, 3, 2, 0)
	var/datum/grid_placement/placement = storage.placements[kept]
	TEST_ASSERT(placement?.x == 3 && placement.y == 2, "Re-measuring during an insertion lost the chosen cell, 3,2: the lighter landed at [placement?.x],[placement?.y]")
	TEST_ASSERT_EQUAL("[storage.grid_width]x[storage.grid_height]", "4x2", "The box did not re-measure during the insertion")
	// Two slots measure 2x2, which 4,1 lies outside.
	storage.max_slots = 2
	var/obj/item/lighter/moved = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	user.put_in_hands(moved)
	storage.insert_at(user, moved, 4, 1, 0)
	placement = storage.placements[moved]
	TEST_ASSERT(placement && placement.x + placement.width - 1 <= storage.grid_width && placement.y + placement.height - 1 <= storage.grid_height, "An insertion whose cell the re-measured grid lost did not first-fit inside it: [placement?.x],[placement?.y] in [storage.grid_width]x[storage.grid_height]")
	TEST_ASSERT_EQUAL("[storage.grid_width]x[storage.grid_height]", "2x2", "The box did not re-measure during the second insertion")

/// A title drop over overlapping panels swaps with the topmost of them. Raising a panel puts it on top, so the target
/// follows how the panels are stacked, not the order they were opened in.
/datum/unit_test/grid_inventory_swap_topmost/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/list/panels = list()
	for(var/index in 1 to 3)
		var/obj/item/storage/box/box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
		var/datum/storage_interface/grid/panel = allocate(/datum/storage_interface/grid, 'icons/hud/screen_midnight.dmi', box.atom_storage, user)
		session.add_panel(box.atom_storage, panel)
		panel.update_position(4, 16, 2, 16, 7, 3, user, box)
		panels += panel
	var/datum/storage_interface/grid/older = panels[1]
	var/datum/storage_interface/grid/newer = panels[2]
	var/datum/storage_interface/grid/dropped = panels[3]
	// The first two boxes float above the dock and overlap from 151,331 to 204,404. The newer one, opened later, starts on
	// top there, and the third box docks alone.
	session.dock_order -= list(older, newer)
	older.move_panel(100, 300)
	newer.move_panel(150, 330)
	session.layout_dock()
	older.raise_panel()
	grid_inventory_press_title(session, dropped)
	grid_inventory_drag_title(session, dropped, 180, 370)
	grid_inventory_release_title(session, dropped, 180, 370)
	TEST_ASSERT(session.dock_order ~= list(older) && newer.position_x == 150 && newer.position_y == 330, "A title drop over two overlapping panels did not swap with the raised older one on top")

/// A 7x9 container, whose panel, 248 pixels tall, stands taller than any worn container's. It is Bulky, since its 7x9
/// shell fits no backpack.
/obj/item/storage/grid_inventory_tower_fixture
	w_class = WEIGHT_CLASS_BULKY
	storage_type = /datum/storage/grid_inventory_tower_fixture

/datum/storage/grid_inventory_tower_fixture
	grid_width = 7
	grid_height = 9

/// A panel with no clear spot covers another panel's body rather than its title bar, a panel's only handle: covering a
/// title bar, or having its own covered, counts eight times as much as covering a body.
/datum/unit_test/grid_inventory_place_titles/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/grid_inventory_tower_fixture/tower = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, tower)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/tower_panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', tower.atom_storage, user)
	session.add_panel(tower.atom_storage, tower_panel)
	tower_panel.update_position(4, 16, 2, 16, 7, 3, user, tower)
	// The tower floats at 192,144, 176x248, so its title bar is its top 24 rows, from 368 to 392.
	session.dock_order.Cut()
	tower_panel.move_panel(192, 144)
	// The backpack's panel, 176x128, opens beside the tower's, preferring 336,160, clamped from 376,160. The other spots
	// place_panel() tries are the tower's neighbours, each clamped into the 480-pixel view, and every one covers the tower:
	// - Above it, at 192,384, clamped from 192,400: 176x8 = 1408 square pixels, all of them the tower's title bar. That is
	//   the least area, so today the backpack lands there. Weighted, it is 8 x 1408 = 11264.
	// - Left of it, at 32,144, clamped from 8,144: a 16x128 strip of the tower's body, 2048 square pixels, 16x24 = 384 of
	//   them under the backpack's own title bar. Weighted, it is 2048 + 7 x 384 = 4736, the least.
	// - Right of it, at 336,144, 336,160 or 336,264: 32x128 = 4096, weighted 9472 or more. Below it, at 192,32, clamped
	//   from 192,8: 176x16 = 2816, all under the backpack's own title bar, weighted 22528.
	var/datum/storage_interface/grid/bag_panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', bag.atom_storage, user)
	session.add_panel(bag.atom_storage, bag_panel)
	TEST_ASSERT(bag_panel.position_x == 32 && bag_panel.position_y == 144, "A panel with no clear spot opened at [bag_panel.position_x],[bag_panel.position_y], over the tower's title bar at 192,384, instead of over its body at 32,144")

/// A container that grows to fit, as admin storage does, from an 11x8 grid.
/obj/item/storage/grid_inventory_expanding_fixture
	storage_type = /datum/storage/grid_inventory_expanding_fixture

/datum/storage/grid_inventory_expanding_fixture
	grid_expands_to_fit = TRUE
	grid_width = 11
	grid_height = 8

/// Storage that grows to fit keeps its width as it grows: it adds rows while it stays at most twice as tall as it is wide
/// and within its cells, and only then widens. At its caps it stops growing, and anything more stays take-only.
/datum/unit_test/grid_inventory_expanding_width/Run()
	var/obj/item/storage/grid_inventory_expanding_fixture/crate = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/storage = crate.atom_storage
	storage.enable_grid()
	// The width after each item goes in. The first 88 fill the 11x8 grid; the next 16 need 104 cells.
	var/list/widths = list()
	for(var/index in 1 to 104)
		var/obj/item/single = allocate(/obj/item, run_loc_floor_bottom_left)
		single.storage_footprint = list(1, 1)
		if(!storage.attempt_insert(single, messages = FALSE))
			TEST_FAIL("The growing grid refused item [index]")
		widths += storage.grid_width
	// At 11 wide, 104 cells need 10 rows, within twice the width and 144 cells. The least wasteful shape is 8x13.
	TEST_ASSERT_EQUAL("[storage.grid_width]x[storage.grid_height]", "11x10", "An 11x8 grid that grew to hold 104 cells did not keep its width")
	// It stays 11 wide up to 143 cells, 11x13. At 11 wide, 144 cells would take 14 rows, 154 cells, past the 144 of
	// GRID_INVENTORY_EXPANDING_MAX_CELLS, so the 144th item widens it to 12x12, the GRID_INVENTORY_EXPANDING_MAX_WIDTH.
	for(var/index in 105 to 144)
		var/obj/item/single = allocate(/obj/item, run_loc_floor_bottom_left)
		single.storage_footprint = list(1, 1)
		if(!storage.attempt_insert(single, messages = FALSE))
			TEST_FAIL("The growing grid refused item [index]")
		widths += storage.grid_width
	for(var/index in 2 to length(widths))
		if(widths[index] < widths[index - 1])
			TEST_FAIL("Item [index] narrowed the growing grid from [widths[index - 1]] to [widths[index]] columns")
	TEST_ASSERT_EQUAL("[storage.grid_width]x[storage.grid_height]", "12x12", "A growing grid holding 144 cells is not 12x12")
	// At both caps it stops growing: the next item is refused, and one forced in stays take-only.
	var/obj/item/refused = allocate(/obj/item, run_loc_floor_bottom_left)
	refused.storage_footprint = list(1, 1)
	TEST_ASSERT(!storage.attempt_insert(refused, messages = FALSE), "A growing grid at both caps took another item")
	refused.forceMove(crate)
	TEST_ASSERT((refused in storage.overflow) && length(storage.placements) == 144 && "[storage.grid_width]x[storage.grid_height]" == "12x12", "An item forced into a growing grid at both caps did not stay take-only beside the 144 placed: the grid is [storage.grid_width]x[storage.grid_height]")

/**
 * Returns where an object drawn in a panel's frame shows visible pixels, as list(left, bottom, right, top) in pixel
 * offsets from the frame's bottom-left corner, counted from 0, or null when it shows none.
 *
 * Arguments:
 * - element: An object in the frame's visual contents, drawn by its icon and state without a transform.
 */
/proc/grid_inventory_drawn_box(atom/movable/element)
	var/list/bounds = grid_inventory_visible_bounds(element.icon, element.icon_state)
	return bounds && list(element.pixel_x + bounds[1] - 1, element.pixel_y + bounds[2] - 1, element.pixel_x + bounds[3] - 1, element.pixel_y + bounds[4] - 1)

/// Art whose visible pixels fit its whole footprint at 1x is drawn at 1x, over the 2-pixel margin, whichever way it is
/// turned. Art too big for that still shrinks to fit inside the margin, and dedicated art keeps its canvas fit.
/datum/unit_test/grid_inventory_margin_rule/Run()
	// Runtime sprites 30 pixels tall: one 22 pixels wide, which fits the 24x72 of a 1x3 footprint at 1x but not the 20x68
	// inside its margin, and one 25 pixels wide, which fits neither.
	var/icon/narrow_sprite = icon('icons/blanks/32x32.dmi', "nothing")
	narrow_sprite.DrawBox("#ff0000", 6, 2, 27, 31)
	var/obj/item/narrow = allocate(/obj/item, run_loc_floor_bottom_left)
	narrow.icon = narrow_sprite
	narrow.icon_state = null
	var/icon/wide_sprite = icon('icons/blanks/32x32.dmi', "nothing")
	wide_sprite.DrawBox("#ff0000", 4, 2, 28, 31)
	var/obj/item/wide = allocate(/obj/item, run_loc_floor_bottom_left)
	wide.icon = wide_sprite
	wide.icon_state = null
	var/atom/movable/screen/grid_inventory_art/display = allocate(__IMPLIED_TYPE__)
	display.bind(narrow)
	var/datum/grid_placement/upright = new(1, 1, 1, 3, 0)
	display.render(upright)
	var/mutable_appearance/art = display.overlays[1]
	var/matrix/applied = art.transform
	TEST_ASSERT_EQUAL(applied.a, 1, "Art 22 pixels wide in a 1x3 footprint, which it fits at 1x, was shrunk to fit inside its margin")
	// Turned a quarter in a 3x1 footprint, its 22 pixels lie across the footprint's 24-pixel height.
	var/datum/grid_placement/turned = new(1, 1, 3, 1, 1)
	display.render(turned)
	art = display.overlays[1]
	applied = art.transform
	var/turned_scale = sqrt(abs(applied.a * applied.e - applied.b * applied.d))
	TEST_ASSERT(abs(turned_scale - 1) < 0.0001, "Art 22 pixels wide, turned a quarter in a 3x1 footprint that fits it at 1x, was drawn at [turned_scale]")
	// 25 pixels fit neither the 24 of the footprint nor the 20 inside its margin, so the art shrinks by 20/25.
	display.bind(wide)
	display.render(upright)
	art = display.overlays[1]
	applied = art.transform
	TEST_ASSERT(abs(applied.a - 20 / 25) < 0.0001, "Art 25 pixels wide in a 1x3 footprint, too wide for it at 1x, was drawn at [applied.a] instead of shrinking to fit inside its margin")
	// Dedicated art has no visible bounds to measure, so its whole canvas fits inside the margin.
	TEST_ASSERT(abs(grid_inventory_art_scale(null, 22, 22, 1, 1, 0) - 20 / 22) < 0.0001, "Dedicated art 22 pixels wide was not fitted inside its margin")
	qdel(upright)
	qdel(turned)

/// Every stored item, placed or take-only, sits on a plate covering its footprint 1 pixel inside its cells' outer edge,
/// drawn above the panel's background and below its cells, so cell fills tint it. A plate moves with its item, restyles
/// with the HUD and goes when its item goes.
/datum/unit_test/grid_inventory_plates/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	var/obj/item/bar = allocate(/obj/item, run_loc_floor_bottom_left)
	bar.storage_footprint = list(1, 3)
	grid.attempt_insert(bar, messages = FALSE)
	// Too wide for the 7x4 grid either way, so it is take-only.
	var/obj/item/plank = allocate(/obj/item, run_loc_floor_bottom_left)
	plank.storage_footprint = list(8, 1)
	plank.forceMove(bag)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', grid, user)
	session.add_panel(grid, panel)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/atom/movable/screen/grid_inventory_art/display = panel.item_displays[bar]
	var/atom/movable/screen/grid_inventory_plate/plate = display.plate
	TEST_ASSERT(plate && (plate in panel.frame.vis_contents), "A placed 1x3 item has no plate drawn in its panel")
	// Upright from 1,1, the bar's plate spans its three cells 1 pixel in from their outer edge: 22x70.
	var/atom/movable/screen/grid_inventory/bottom = grid_inventory_cell_at(panel, 1, 1)
	TEST_ASSERT_EQUAL(json_encode(grid_inventory_drawn_box(plate)), json_encode(list(bottom.pixel_x + 1, bottom.pixel_y + 1, bottom.pixel_x + 22, bottom.pixel_y + 70)), "A 1x3 item's plate does not cover its footprint 1 pixel inside its cells")
	TEST_ASSERT(plate.plane == bottom.plane && plate.layer == panel.frame.layer + 0.5, "A plate is not drawn half a layer above its panel's background, on its cells' plane")
	// A take-only item shows in one cell of the take-only row, and its plate covers that cell: 22x22.
	var/atom/movable/screen/grid_inventory_art/plank_display = panel.item_displays[plank]
	var/atom/movable/screen/grid_inventory/take_only = grid_inventory_cell_at(panel, 1, grid.grid_height + 1)
	TEST_ASSERT(plank_display.plate && (plank_display.plate in panel.frame.vis_contents), "A take-only item has no plate drawn in its panel")
	TEST_ASSERT_EQUAL(json_encode(grid_inventory_drawn_box(plank_display.plate)), json_encode(list(take_only.pixel_x + 1, take_only.pixel_y + 1, take_only.pixel_x + 22, take_only.pixel_y + 22)), "A take-only item's plate does not cover its cell 1 pixel inside")
	// Cells draw above plates, so a hover fill on a plated item still shows.
	grid_inventory_mouse_enter(user, bottom)
	TEST_ASSERT(grid_inventory_cell_fill(bottom) && bottom.plane == plate.plane && bottom.layer > plate.layer, "A hover fill on a plated item's cell does not draw above the plate")
	// Moved to 3,2 and turned a quarter, the bar lies 3x1, and its plate follows: 70x22.
	TEST_ASSERT(grid.move_item(user, bar, 3, 2, 1, grid.revision), "Could not move the plated bar")
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	plate = display.plate
	var/atom/movable/screen/grid_inventory/moved_origin = grid_inventory_cell_at(panel, 3, 2)
	TEST_ASSERT_EQUAL(json_encode(grid_inventory_drawn_box(plate)), json_encode(list(moved_origin.pixel_x + 1, moved_origin.pixel_y + 1, moved_origin.pixel_x + 70, moved_origin.pixel_y + 22)), "A moved and turned item's plate did not follow its footprint")
	// Plates take their colours from the HUD style.
	var/list/fill_at = grid_inventory_visible_bounds(plate.icon, plate.icon_state)
	var/icon/midnight_plate = icon(plate.icon)
	var/midnight_fill = midnight_plate.GetPixel(round((fill_at[1] + fill_at[3]) / 2), round((fill_at[2] + fill_at[4]) / 2))
	panel.update_ui_style('icons/hud/screen_retro.dmi')
	var/icon/retro_plate = icon(display.plate.icon)
	TEST_ASSERT(midnight_fill && retro_plate.GetPixel(round((fill_at[1] + fill_at[3]) / 2), round((fill_at[2] + fill_at[4]) / 2)) != midnight_fill, "A plate kept its colours when the HUD style changed")
	// Taken out, the bar's plate goes, and only the take-only item's is left.
	plate = display.plate
	bar.forceMove(run_loc_floor_bottom_left)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/plates = 0
	for(var/atom/movable/screen/grid_inventory_plate/drawn in panel.frame.vis_contents)
		plates++
	TEST_ASSERT(!(plate in panel.frame.vis_contents) && plates == length(panel.item_displays), "A removed item's plate stayed in its panel: [plates] plate(s) for [length(panel.item_displays)] item(s)")

/// A weight class's default footprint lies long side down when its type's art is wider than tall, and stands otherwise.
/// Explicit footprints, containers and types whose art cannot be measured keep their shapes, and an instance's own art
/// never reshapes it.
/datum/unit_test/grid_inventory_orientation/Run()
	var/obj/item/gun/energy/disabler/disabler = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/list/footprint = disabler.get_storage_footprint()
	TEST_ASSERT_EQUAL("[footprint[1]]x[footprint[2]]", "3x1", "A disabler, Normal with 21x14 art, does not lie long side down")
	// An advanced extinguisher's art is 17x28. Drawn with the RPD's 30x15 instead, it still stands, as its type does.
	var/obj/item/extinguisher/advanced/extinguisher = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	extinguisher.icon_state = "rpd"
	footprint = extinguisher.get_storage_footprint()
	TEST_ASSERT_EQUAL("[footprint[1]]x[footprint[2]]", "1x3", "An advanced extinguisher, Normal with 17x28 art, did not stand once drawn with wider art")
	var/obj/item/gun/energy/disabler/shaped = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	shaped.storage_footprint = list(1, 3)
	footprint = shaped.get_storage_footprint()
	TEST_ASSERT_EQUAL("[footprint[1]]x[footprint[2]]", "1x3", "A disabler with an explicit 1x3 footprint was laid long side down")
	// A pocket for one Tiny item holds a 1x1 grid, so the disabler's shell is its weight class's footprint, as it stands.
	var/obj/item/gun/energy/disabler/pocketed = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	pocketed.create_storage(max_slots = 1, max_specific_storage = WEIGHT_CLASS_TINY, max_total_storage = 1)
	footprint = pocketed.get_storage_footprint()
	TEST_ASSERT_EQUAL("[footprint[1]]x[footprint[2]]", "1x3", "A disabler with storage was laid long side down")
	var/obj/item/blank = allocate(/obj/item, run_loc_floor_bottom_left)
	footprint = blank.get_storage_footprint()
	TEST_ASSERT_EQUAL("[footprint[1]]x[footprint[2]]", "1x3", "A Normal item with no art to measure did not stand")

/// A police baton whose type opts out of straightening.
/obj/item/melee/baton/grid_inventory_unstraightened_fixture
	storage_art_straighten = FALSE

/**
 * Returns the size of the visible pixels of the art a grid display draws, before its transform, as list(width, height),
 * or null when it draws nothing visible.
 *
 * Arguments:
 * - display: The display.
 */
/proc/grid_inventory_art_size(atom/movable/screen/grid_inventory_art/display)
	if(!length(display.overlays))
		return null
	var/mutable_appearance/art = display.overlays[1]
	var/list/bounds = grid_inventory_visible_bounds(art.icon, art.icon_state)
	return bounds && list(bounds[3] - bounds[1] + 1, bounds[4] - bounds[2] + 1)

/**
 * Returns the size of the visible pixels of the drag ghost a grid cell carries, as list(width, height), or null when it
 * carries none.
 *
 * Arguments:
 * - cell: The cell.
 */
/proc/grid_inventory_ghost_size(atom/movable/screen/grid_inventory/cell)
	if(!isfile(cell.mouse_drag_pointer))
		return null
	var/list/bounds = grid_inventory_frame_bounds(icon(cell.mouse_drag_pointer))
	return bounds && list(bounds[3] - bounds[1] + 1, bounds[4] - bounds[2] + 1)

/// Art drawn on a diagonal is straightened by RotSprite in the background, and every display showing it re-renders once it
/// is ready. Its first render draws today's art at once. Clothing, art with overlays, runtime icons and types that opt
/// out are never straightened, and the straightened art is made once per sprite.
/datum/unit_test/grid_inventory_straighten
	/// The cache of straightened art as it was before this test replaced it with an empty one.
	var/list/original_straightened

/datum/unit_test/grid_inventory_straighten/Destroy()
	if(original_straightened)
		GLOB.grid_inventory_straightened = original_straightened
	return ..()

/datum/unit_test/grid_inventory_straighten/Run()
	// The police baton's 27x26 art lies along a "/" diagonal: the principal axis of its visible pixels is 38.8 degrees
	// anticlockwise from east, and it is 3.22 times as long as it is wide. Turning it 45 degrees anticlockwise stands it up.
	TEST_ASSERT_EQUAL(grid_inventory_straighten_turn('icons/obj/weapons/baton.dmi', "classic_baton"), -45, "The police baton's diagonal art was not detected")
	var/obj/item/melee/baton/baton = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT_EQUAL(baton.get_storage_art_turn(), -45, "A police baton is not straightened")
	// Straightened, its art stands 13x34, so its Normal footprint stands too.
	var/list/footprint = baton.get_storage_footprint()
	TEST_ASSERT_EQUAL("[footprint[1]]x[footprint[2]]", "1x3", "A police baton, upright once straightened, does not stand")
	// Never straightened, though drawn on a diagonal: clothing, such as the cook's apron, at 56.3 degrees and 2.09 times as
	// long as wide; art with an overlay, which would not turn with it; runtime icons, which no file keys; and opted-out types.
	var/obj/item/clothing/suit/apron/chef/apron = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(grid_inventory_straighten_turn(apron.icon, apron.icon_state) && !apron.get_storage_art_turn(), "A cook's apron, clothing drawn on a diagonal, was straightened")
	var/obj/item/melee/baton/decorated = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	decorated.add_overlay(mutable_appearance('icons/obj/weapons/guns/flashlights.dmi', "flight"))
	TEST_ASSERT(!decorated.get_storage_art_turn(), "A police baton with an overlay was straightened, which would leave its overlay unturned")
	var/obj/item/melee/baton/grid_inventory_unstraightened_fixture/opted_out = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(!opted_out.get_storage_art_turn(), "A police baton whose type turns storage_art_straighten off was straightened")
	var/obj/item/generated = allocate(/obj/item, run_loc_floor_bottom_left)
	generated.icon = icon('icons/obj/weapons/baton.dmi', "classic_baton")
	TEST_ASSERT(!generated.get_storage_art_turn(), "A runtime copy of the police baton's art was straightened")
	// Four batons go in a backpack: two plain, the decorated one and the opted-out one. The plain ones stand from 1,1 and 2,1.
	original_straightened = GLOB.grid_inventory_straightened
	GLOB.grid_inventory_straightened = list()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	var/obj/item/melee/baton/second = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(grid.attempt_insert(baton, messages = FALSE) && grid.attempt_insert(second, messages = FALSE) && grid.attempt_insert(decorated, messages = FALSE) && grid.attempt_insert(opted_out, messages = FALSE), "The backpack did not take four police batons")
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', grid, user)
	session.add_panel(grid, panel)
	// On a cold cache, the first render draws today's art at once and leaves the straightening to the background.
	var/rendered_at = world.time
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	var/atom/movable/screen/grid_inventory_art/first_display = panel.item_displays[baton]
	var/atom/movable/screen/grid_inventory_art/second_display = panel.item_displays[second]
	var/mutable_appearance/first_art = first_display.overlays[1]
	TEST_ASSERT(world.time == rendered_at && first_art.icon == baton.icon, "The police baton's first render, on a cold cache, did not draw its art at once")
	var/list/first_size
	var/list/second_size
	GRID_TEST_WAIT((first_size = grid_inventory_art_size(first_display)) && first_size[2] > first_size[1] && (second_size = grid_inventory_art_size(second_display)) && second_size[2] > second_size[1])
	TEST_ASSERT(first_size && first_size[2] > first_size[1] && second_size && second_size[2] > second_size[1], "Once straightened in the background, the police batons' art is not drawn upright: [json_encode(first_size)] and [json_encode(second_size)]")
	first_art = first_display.overlays[1]
	var/matrix/applied = first_art.transform
	TEST_ASSERT(applied.a >= 1, "The straightened police baton was shrunk to [applied.a] in its 1x3 footprint")
	var/straightened = grid_inventory_straightened_art(baton.icon, baton.icon_state)
	TEST_ASSERT(straightened && first_art.icon == straightened, "The police baton's display does not draw its cached straightened art")
	TEST_ASSERT_EQUAL(grid_inventory_straightened_art(baton.icon, baton.icon_state), straightened, "A second request for the straightened police baton did not return the cached icon")
	var/atom/movable/screen/grid_inventory_art/decorated_display = panel.item_displays[decorated]
	var/mutable_appearance/decorated_art = decorated_display.overlays[1]
	TEST_ASSERT_EQUAL(decorated_art.icon, decorated.icon, "A police baton with an overlay was drawn straightened")
	var/atom/movable/screen/grid_inventory_art/opted_out_display = panel.item_displays[opted_out]
	var/mutable_appearance/opted_out_art = opted_out_display.overlays[1]
	TEST_ASSERT_EQUAL(opted_out_art.icon, opted_out.icon, "A police baton whose type opts out was drawn straightened")
	// A drag carries the straightened art too.
	var/datum/grid_placement/placement = grid.placements[baton]
	var/atom/movable/screen/grid_inventory/held_cell = grid_inventory_cell_at(panel, placement.x, placement.y)
	var/list/ghost_size
	GRID_TEST_WAIT((ghost_size = grid_inventory_ghost_size(held_cell)) && ghost_size[2] > ghost_size[1])
	TEST_ASSERT(ghost_size && ghost_size[2] > ghost_size[1], "The police baton's drag ghost is not its straightened art: [json_encode(ghost_size)]")

/// A title drop lands where it is released, whatever the last drag event lit. DreamSeeker sends a drag event only when
/// the object or tile under the pointer changes, so the pointer can leave a lit zone, or enter one, and be released with
/// no event on the way.
/datum/unit_test/grid_inventory_release_relights/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	// Panels 104 pixels wide and 104, 80 and 56 tall dock at 144, 256 and 368 with their bottoms at 80. The box is the
	// tallest, so the zones reach up to 232, 48 pixels above it.
	var/list/panels = list()
	for(var/container_type in list(/obj/item/storage/box, /obj/item/storage/grid_inventory_wallet_fixture, /obj/item/storage/grid_inventory_click_fixture))
		var/obj/item/container = allocate(container_type, run_loc_floor_bottom_left)
		var/datum/storage_interface/grid/panel = allocate(/datum/storage_interface/grid, 'icons/hud/screen_midnight.dmi', container.atom_storage, user)
		session.add_panel(container.atom_storage, panel)
		panel.update_position(4, 16, 2, 16, 7, 3, user, container)
		panels += panel
	var/datum/storage_interface/grid/first = panels[1]
	var/datum/storage_interface/grid/second = panels[2]
	var/datum/storage_interface/grid/third = panels[3]
	// A drag event at 141,110, in the gap before the box, lights the marker there. The pointer then leaves every zone
	// with no event, as it does over the empty map, and the release comes at 242,391, above the zones.
	grid_inventory_press_title(session, third)
	grid_inventory_drag_title(session, third, 141, 110)
	grid_inventory_release_title(session, third, 242, 391)
	// The 104x56 click fixture's anchor is its title bar's centre, 42,43, so it floats to 200,348. That covers no panel,
	// and is more than 12 pixels from every line it could snap to: the nearest are 144 and 256 across, and 456 up.
	TEST_ASSERT(session.dock_order ~= list(first, second) && third.position_x == 200 && third.position_y == 348, "A release outside every zone, after a drag event lit the marker before the box, left the panel [(third in session.dock_order) ? "docked" : "floating"] at [third.position_x],[third.position_y], not floating at 200,348")
	// The reverse: a drag event at 300,400 lights nothing, and the release comes at 141,110, in the zone of the marker
	// before the box, which runs from 89 to 178 across and from 65 to 232 up, with no event there.
	grid_inventory_press_title(session, third)
	grid_inventory_drag_title(session, third, 300, 400)
	grid_inventory_release_title(session, third, 141, 110)
	TEST_ASSERT(session.dock_order ~= list(third, first, second) && third.position_x == 144 && third.position_y == 80, "A release in the zone of the marker before the box, after a drag event lit nothing, left the panel [(third in session.dock_order) ? "docked" : "floating"] at [third.position_x],[third.position_y], not docked first at 144,80")

/// A session whose client's map is 1440x960 pixels, so its 480-pixel view is drawn at 2x, the smaller of 1440/480 and
/// 960/480. It answers map size queries itself, and counts them.
/datum/grid_inventory_session/zoom_fixture
	/// How many map size queries this session has answered.
	var/queries = 0

/datum/grid_inventory_session/zoom_fixture/query_map_size()
	queries++
	return list(1440, 960)

/// Drag ghosts are drawn at the client's map zoom, so they show a panel or an item at the size the map draws it. Without
/// a client the zoom is 1 and every ghost is as it was. A title ghost's outline is its panel scaled, with the pointer
/// still on the title bar's centre, and one too big for 1024 pixels shrinks to fit. An item ghost is its sprite scaled
/// nearest, with the pointer on the held cell's centre. Drops still land in game pixels, and measuring the zoom queries
/// the client at most once every 2 seconds.
/datum/unit_test/grid_inventory_ghost_zoom/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', bag.atom_storage, user)
	session.add_panel(bag.atom_storage, panel)
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	// Without a client there is no map to measure, so the zoom stays 1, and the backpack's title ghost is the one it always
	// was: a 176x128 outline on a 196x230 canvas.
	session.measure_map_zoom()
	var/icon/ghost = icon(panel.titlebar.mouse_drag_pointer)
	var/list/box = grid_inventory_frame_bounds(ghost)
	TEST_ASSERT(session.map_zoom == 1 && panel.titlebar.mouse_drag_pointer == grid_inventory_panel_ghost_icon(176, 128, 24) && ghost.Width() == 196 && ghost.Height() == 230 && box[3] - box[1] == 175 && box[4] - box[2] == 127, "Without a client, the zoom is [session.map_zoom] and the backpack's title ghost is not its 1x one")
	// At 2.851x, the zoom of the takeover's client, the outline is round(176 x 2.851) x round(128 x 2.851) = 502x365. The
	// pointer, at the canvas centre, falls on the title bar's centre: 78,115 of the panel at 1x, or 222.4,327.9 of the outline.
	session.map_zoom = 2.851
	panel.update_position(4, 16, 2, 16, 7, 3, user, bag)
	ghost = icon(panel.titlebar.mouse_drag_pointer)
	box = grid_inventory_frame_bounds(ghost)
	var/list/hotspot = grid_inventory_pointer_hotspot(ghost.Width(), ghost.Height())
	var/box_width = box[3] - box[1] + 1
	var/box_height = box[4] - box[2] + 1
	var/pointer_x = hotspot[1] - box[1] + 1
	var/pointer_y = hotspot[2] - box[2] + 1
	TEST_ASSERT(abs(box_width - 502) <= 1 && abs(box_height - 365) <= 1 && abs(pointer_x - 78 * 2.851) <= 1 && abs(pointer_y - 115 * 2.851) <= 1, "At zoom 2.851, the backpack's title ghost outlines [box_width]x[box_height] with its pointer [pointer_x],[pointer_y] into it, not 502x365 with it at 222,328")
	// A drop still lands in game pixels, at the release point minus the title bar's centre: released at 330,470, above
	// the zones, which reach up to 256, and more than 12 pixels from the view's edges at 336 and 384, the backpack floats
	// to 252,355.
	grid_inventory_press_title(session, panel)
	grid_inventory_drag_title(session, panel, 330, 470)
	grid_inventory_release_title(session, panel, 330, 470)
	TEST_ASSERT(panel.position_x == 252 && panel.position_y == 355, "At zoom 2.851, a title drop released at 330,470 landed at [panel.position_x],[panel.position_y], not at 252,355")
	// The admin-sized 11x8 panel is 272x224, with its title bar's centre at 126,211. At 2.851x its ghost's canvas would be
	// 1204 pixels tall, twice the 602 from the outline's bottom to the pointer, so it shrinks to fit 1024, keeping the
	// outline's proportions and the pointer on the title bar's centre.
	var/obj/item/storage/grid_inventory_expanding_fixture/crate = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage_interface/grid/admin_panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', crate.atom_storage, user)
	session.add_panel(crate.atom_storage, admin_panel)
	admin_panel.update_position(4, 16, 2, 16, 7, 3, user, crate)
	ghost = icon(admin_panel.titlebar.mouse_drag_pointer)
	box = grid_inventory_frame_bounds(ghost)
	hotspot = grid_inventory_pointer_hotspot(ghost.Width(), ghost.Height())
	box_width = box[3] - box[1] + 1
	box_height = box[4] - box[2] + 1
	pointer_x = hotspot[1] - box[1] + 1
	pointer_y = hotspot[2] - box[2] + 1
	TEST_ASSERT(ghost.Width() <= 1024 && ghost.Height() <= 1024 && max(ghost.Width(), ghost.Height()) >= 1000 && abs(box_width / 272 - box_height / 224) < 0.01 && abs(pointer_x - 126 * box_width / 272) <= 1.5 && abs(pointer_y - 211 * box_height / 224) <= 1.5, "At zoom 2.851, the 11x8 admin panel's title ghost is [ghost.Width()]x[ghost.Height()], outlining [box_width]x[box_height] with its pointer [pointer_x],[pointer_y] into it, not shrunk to fit 1024 with the pointer on its title bar's centre")
	// A client whose map is 1440x960 pixels shows the 480-pixel view at 2x. Measuring asks it once, and asking again within
	// 2 seconds sends nothing.
	var/mob/living/carbon/human/consistent/zoom_user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/zoom_bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	zoom_bag.atom_storage.enable_grid()
	// A 16x16 checkerboard of 1-pixel squares, which one cell draws at 1x: 16 pixels fit its 20, but twice that does not.
	var/icon/sprite = icon('icons/blanks/32x32.dmi', "nothing")
	for(var/offset_x in 0 to 15)
		for(var/offset_y in 0 to 15)
			sprite.DrawBox((offset_x + offset_y) % 2 ? "#ff0000" : "#0000ff", 9 + offset_x, 9 + offset_y)
	var/obj/item/checkers = allocate(/obj/item, run_loc_floor_bottom_left)
	checkers.icon = sprite
	checkers.icon_state = null
	checkers.storage_footprint = list(1, 1)
	zoom_bag.atom_storage.attempt_insert(checkers, messages = FALSE)
	var/datum/grid_inventory_session/zoom_fixture/zoomed = allocate(__IMPLIED_TYPE__, zoom_user)
	var/datum/storage_interface/grid/zoomed_panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', zoom_bag.atom_storage, zoom_user)
	zoomed.add_panel(zoom_bag.atom_storage, zoomed_panel)
	zoomed_panel.update_position(4, 16, 2, 16, 7, 3, zoom_user, zoom_bag)
	var/atom/movable/screen/grid_inventory/checkers_cell = grid_inventory_cell_at(zoomed_panel, 1, 1)
	zoomed.measure_map_zoom()
	var/list/zoomed_size
	GRID_TEST_WAIT(zoomed.map_zoom == 2 && (zoomed_size = grid_inventory_ghost_size(checkers_cell)) && zoomed_size[1] == 32)
	TEST_ASSERT(zoomed.map_zoom == 2 && zoomed.queries == 1, "Measuring a 1440x960 map for a 480-pixel view gave zoom [zoomed.map_zoom] after [zoomed.queries] queries, not 2 after 1")
	zoomed.measure_map_zoom()
	TEST_ASSERT_EQUAL(zoomed.queries, 1, "Measuring the zoom again within 2 seconds queried the client again")
	// The new zoom reached the open panel: its title ghost outlines 352x256, twice the panel.
	ghost = icon(zoomed_panel.titlebar.mouse_drag_pointer)
	box = grid_inventory_frame_bounds(ghost)
	TEST_ASSERT(box[3] - box[1] == 351 && box[4] - box[2] == 255, "At zoom 2, the backpack's title ghost outlines [box[3] - box[1] + 1]x[box[4] - box[2] + 1], not 352x256")
	// The session measured before the panel opened, so the panel's layout drew that ghost. Laid out at a stale 1x instead,
	// the panel gets its 2x ghost from refresh_drag_ghosts(), which must make it the drop pointer too.
	zoomed.map_zoom = 1
	zoomed_panel.reposition()
	zoomed.update_map_zoom()
	TEST_ASSERT(zoomed_panel.titlebar.mouse_drag_pointer == grid_inventory_panel_ghost_icon(176, 128, 24, 2) && zoomed_panel.titlebar.mouse_drop_pointer == zoomed_panel.titlebar.mouse_drag_pointer, "A zoom change did not give the backpack's title bar its 2x ghost, both to drag and to show over a drop zone such as a carbon mob")
	// At 1x the cell's ghost is the 16x16 sprite with the pointer at 8,8, on the cell's centre. At 2x every pixel is a
	// 2x2 block: 32x32, with the pointer at 16,16.
	var/icon/single = icon(grid_inventory_item_ghost_icon(checkers, 1, 1, 0))
	var/icon/double = icon(checkers_cell.mouse_drag_pointer)
	var/list/single_box = grid_inventory_frame_bounds(single)
	var/list/double_box = grid_inventory_frame_bounds(double)
	var/list/double_hotspot = grid_inventory_pointer_hotspot(double.Width(), double.Height())
	var/stray = 0
	for(var/offset_y in 0 to 31)
		for(var/offset_x in 0 to 31)
			if(double.GetPixel(double_box[1] + offset_x, double_box[2] + offset_y) != single.GetPixel(single_box[1] + floor(offset_x / 2), single_box[2] + floor(offset_y / 2)))
				stray++
	TEST_ASSERT(double_box[3] - double_box[1] == 31 && double_box[4] - double_box[2] == 31 && !stray && double_hotspot[1] - double_box[1] + 1 == 16 && double_hotspot[2] - double_box[2] + 1 == 16, "At zoom 2, a 1x1 item's ghost is [double_box[3] - double_box[1] + 1]x[double_box[4] - double_box[2] + 1] with [stray] pixel(s) off its 1x ghost's 2x2 blocks and its pointer at [double_hotspot[1] - double_box[1] + 1],[double_hotspot[2] - double_box[2] + 1], not 32x32 with it at 16,16")

/// A HUD with nothing on it, which a test fills with its own screen objects. Unlike a real one, it makes no screen
/// objects, plane masters or action groups of its own, so only the test's buttons are reserved.
/datum/hud/grid_inventory_reserved_fixture

/datum/hud/grid_inventory_reserved_fixture/New(mob/owner)
	mymob = owner

/// A HUD button drawn over its whole 32x32 tile, placed by the screen_loc its HUD gives it.
/atom/movable/screen/grid_inventory_reserved_fixture
	icon = 'icons/hud/screen_midnight.dmi'
	icon_state = "template"

/// A HUD button that draws only the bottom 10 rows of its tile, 1,1 to 32,10, as the drop and swap buttons do.
/atom/movable/screen/grid_inventory_reserved_fixture/sliver
	icon_state = "act_drop"

/// A panel of any size, for placement that no real grid's size can test.
/datum/storage_interface/grid/panel_size_fixture
	/// The size this panel reports instead of its own, as list(width, height) in pixels.
	var/list/fixed_size

/datum/storage_interface/grid/panel_size_fixture/panel_width()
	return fixed_size ? fixed_size[1] : ..()

/datum/storage_interface/grid/panel_size_fixture/panel_height()
	return fixed_size ? fixed_size[2] : ..()

/**
 * Gives a mob with no client a HUD with nothing on it in place of any it has, and returns the HUD. A grid session takes
 * its viewer's HUD when it opens, so this comes first. The mob deletes the HUD with itself, and the HUD its screen
 * objects.
 *
 * Arguments:
 * - user: The mob.
 */
/proc/grid_inventory_bare_hud(mob/user)
	// A replaced HUD would keep a reference to the mob.
	QDEL_NULL(user.hud_used)
	var/datum/hud/grid_inventory_reserved_fixture/hud = new(user)
	user.hud_used = hud
	return hud

/**
 * Adds a button to one of a HUD's screen groups at a screen_loc, as a HUD adds its own, and returns it.
 *
 * Arguments:
 * - hud: The HUD.
 * - screen_loc: Where the button sits.
 * - group: The HUD_GROUP_* screen group it joins.
 * - button_type: The button's type, by default one drawn over its whole 32x32 tile.
 */
/proc/grid_inventory_hud_button(datum/hud/hud, screen_loc, group = HUD_GROUP_STATIC, button_type = /atom/movable/screen/grid_inventory_reserved_fixture)
	return hud.add_screen_object(button_type, null, group, null, screen_loc)

/**
 * Returns reserved rects as text, one "left,bottom,right,top,edge" entry per rect, its first five entries, sorted, so
 * that lists compare whatever order they were built in.
 *
 * Arguments:
 * - rects: Rects as /datum/grid_inventory_session/proc/reserved_rects() returns them.
 */
/proc/grid_inventory_rects_text(list/rects)
	var/list/entries = list()
	for(var/list/rect as anything in rects)
		entries += jointext(rect.Copy(1, 6), ",")
	sortTim(entries, GLOBAL_PROC_REF(cmp_text_asc))
	return jointext(entries, " ")

/**
 * Returns the five screen-alert slots' rects, each list(left, bottom, right, top), in a view 480 pixels tall: slot i
 * sits at EAST-1:28,CENTER+[6 - i]:[29 - 2i], tile 14 - i up plus 29 - 2i, so the five run from 443 to 475 down to 307
 * to 339, each a tile; see /datum/grid_inventory_session/proc/reserved_rects().
 *
 * Arguments:
 * - left: The slots' left edge: tile 14 across plus 28, which is 476 in a view 480 pixels wide.
 */
/proc/grid_inventory_alert_rects(left = 476)
	. = list()
	for(var/index in 1 to 5)
		var/bottom = (14 - index) * 32 + 29 - 2 * index
		. += list(list(left, bottom, left + 32, bottom + 32))

/**
 * Returns the five screen-alert slots' rects as grid_inventory_rects_text() lists them, each anchored to the right edge,
 * sorted; see grid_inventory_alert_rects(). They sort together, since they share a left edge.
 *
 * Arguments:
 * - left: The slots' left edge; see grid_inventory_alert_rects().
 */
/proc/grid_inventory_alert_text(left = 476)
	var/list/entries = list()
	for(var/list/rect as anything in grid_inventory_alert_rects(left))
		entries += "[jointext(rect, ",")],right"
	sortTim(entries, GLOBAL_PROC_REF(cmp_text_asc))
	return jointext(entries, " ")

/**
 * Gives a mob a bare HUD with the right-hand fixtures of Part Q2's dock tests, and returns the HUD: a cluster of
 * whole-tile buttons anchored to the bottom-right corner, EAST-3,SOUTH to EAST,SOUTH and EAST-3,SOUTH+1 to
 * EAST,SOUTH+1, covering x 384 to 512 and y 32 to 96 in the 480-pixel test view, and a status column at EAST,CENTER-2
 * to EAST,CENTER+1, covering x 480 to 512 and y 192 to 320. The HUD is standard, so the five alert slots, x 476 to 508
 * and y 307 to 475, are reserved as well; see /datum/grid_inventory_session/proc/reserved_rects().
 *
 * Arguments:
 * - user: The mob.
 */
/proc/grid_inventory_right_hud(mob/user)
	var/datum/hud/hud = grid_inventory_bare_hud(user)
	for(var/screen_loc in list("EAST-3,SOUTH", "EAST-2,SOUTH", "EAST-1,SOUTH", "EAST,SOUTH", "EAST-3,SOUTH+1", "EAST-2,SOUTH+1", "EAST-1,SOUTH+1", "EAST,SOUTH+1", "EAST,CENTER-2", "EAST,CENTER-1", "EAST,CENTER", "EAST,CENTER+1"))
		grid_inventory_hud_button(hud, screen_loc)
	return hud

/**
 * Returns the area a box covers of some rects, each grown by GRID_INVENTORY_RESERVED_GAP on every side, summed. Tests
 * work it out here rather than with the code they test.
 *
 * Arguments:
 * - x, y: The box's bottom-left corner, as a panel position.
 * - width, height: The box's size in pixels.
 * - rects: Rects as list(left, bottom, right, top), in panel position coordinates.
 */
/proc/grid_inventory_grown_overlap(x, y, width, height, list/rects)
	. = 0
	for(var/list/rect as anything in rects)
		var/covered_width = min(x + width, rect[3] + GRID_INVENTORY_RESERVED_GAP) - max(x, rect[1] - GRID_INVENTORY_RESERVED_GAP)
		var/covered_height = min(y + height, rect[4] + GRID_INVENTORY_RESERVED_GAP) - max(y, rect[2] - GRID_INVENTORY_RESERVED_GAP)
		if(covered_width > 0 && covered_height > 0)
			. += covered_width * covered_height

/**
 * Opens a new container in a viewer's grid session, as its storage would, and returns its panel. A root panel docks.
 *
 * Arguments:
 * - session: The viewer's session.
 * - user: The viewer.
 * - container_type: The container's /obj/item/storage type, made where the test runs.
 */
/datum/unit_test/proc/grid_inventory_open_panel(datum/grid_inventory_session/session, mob/user, container_type)
	return grid_inventory_show_panel(session, user, allocate(container_type, run_loc_floor_bottom_left))

/**
 * Opens a container in a viewer's grid session, as its storage would, and returns its panel. A root panel docks at its
 * container's recorded side, or else the session's default. A container can open again in a later session.
 *
 * Arguments:
 * - session: The viewer's session.
 * - user: The viewer.
 * - container: The container, which has storage.
 */
/datum/unit_test/proc/grid_inventory_show_panel(datum/grid_inventory_session/session, mob/user, obj/item/container)
	var/datum/storage_interface/grid/panel = allocate(/datum/storage_interface/grid, 'icons/hud/screen_midnight.dmi', container.atom_storage, user)
	session.add_panel(container.atom_storage, panel)
	panel.update_position(4, 16, 2, 16, 7, 3, user, container)
	return panel

/**
 * Opens a new box in a viewer's grid session with a panel of a fixed size, for sizes no real grid has, and returns the
 * panel. A root panel docks.
 *
 * Arguments:
 * - session: The viewer's session.
 * - user: The viewer.
 * - width, height: The panel's size in pixels.
 */
/datum/unit_test/proc/grid_inventory_open_sized_panel(datum/grid_inventory_session/session, mob/user, width, height)
	var/obj/item/storage/box/container = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage_interface/grid/panel_size_fixture/panel = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', container.atom_storage, user)
	panel.fixed_size = list(width, height)
	session.add_panel(container.atom_storage, panel)
	return panel

/// Panels keep off the HUD's buttons. Each button shown reserves its rect, marked with the screen edge its screen_loc
/// anchors it to, and a standard HUD reserves the five screen-alert slots beside them, which move with the view's right
/// edge. Toggleable inventory counts only while shown, and mouse-transparent buttons and screen overlays never do. The
/// rects are kept until the HUD's version or toggles, the view, or an action button's screen_loc changes, and a box's
/// overlap with them counts a 4-pixel margin around each.
/datum/unit_test/grid_inventory_reserved_areas/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/hud/hud = grid_inventory_bare_hud(user)
	// In the 480x480 test view, a button at WEST+3,SOUTH has its bottom-left corner at 128,32, per screen_loc_to_offset().
	var/list/buttons = list(
		grid_inventory_hud_button(hud, "WEST+3,SOUTH"),
		grid_inventory_hud_button(hud, "EAST-1,SOUTH+1"),
		grid_inventory_hud_button(hud, "WEST,NORTH-1"),
		grid_inventory_hud_button(hud, "WEST+8,SOUTH", HUD_GROUP_TOGGLEABLE_INVENTORY),
		grid_inventory_hud_button(hud, "WEST+12,SOUTH", HUD_GROUP_SCREEN_OVERLAYS),
	)
	var/atom/movable/screen/transparent = grid_inventory_hud_button(hud, "WEST+10,SOUTH")
	transparent.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	var/atom/movable/screen/movable/action_button/action = new(null, hud)
	// A bare action button has no state and draws nothing, so it takes the whole-tile fixture's art.
	action.icon = 'icons/hud/screen_midnight.dmi'
	action.icon_state = "template"
	action.screen_loc = "WEST+1,NORTH-2"
	hud.floating_actions = list(action)
	buttons += list(transparent, action)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	// The toggleable inventory is hidden, so the static buttons and the action button reserve their rects, beside the alert
	// slots: the one anchored to the east edge is "right", those to the north "top", and the one to the south "bottom".
	var/list/rects = session.reserved_rects()
	var/reserved_text = grid_inventory_rects_text(rects)
	var/expected = "128,32,160,64,bottom 32,448,64,480,top 448,64,480,96,right [grid_inventory_alert_text()] 64,416,96,448,top"
	TEST_ASSERT(reserved_text == expected, "The HUD's shown buttons reserve [reserved_text || "nothing"], not [expected]")
	TEST_ASSERT(session.reserved_rects() == rects && session.reserved_rects() ~= rects, "A second call with nothing changed did not return the kept rects")
	// The WEST+3,SOUTH button's 4-pixel margin reaches from its right edge, 160, to 164. A 24x24 box from 162 covers the
	// margin's last 2 columns by all 24 of its rows, 48 square pixels.
	TEST_ASSERT_EQUAL(session.reserved_overlap(162, 32, 24, 24), 48, "A box 2 pixels from a button did not count its 4-pixel margin")
	hud.inventory_shown = TRUE
	reserved_text = grid_inventory_rects_text(session.reserved_rects())
	expected = "128,32,160,64,bottom 288,32,320,64,bottom 32,448,64,480,top 448,64,480,96,right [grid_inventory_alert_text()] 64,416,96,448,top"
	TEST_ASSERT(reserved_text == expected, "With the inventory shown, the HUD's buttons reserve [reserved_text], not [expected]")
	action.screen_loc = "WEST+1,NORTH-3"
	reserved_text = grid_inventory_rects_text(session.reserved_rects())
	expected = "128,32,160,64,bottom 288,32,320,64,bottom 32,448,64,480,top 448,64,480,96,right [grid_inventory_alert_text()] 64,384,96,416,top"
	TEST_ASSERT(reserved_text == expected, "After the action button moved down a tile, the HUD's buttons reserve [reserved_text], not [expected]")
	hud.hud_version = HUD_STYLE_NOHUD
	reserved_text = grid_inventory_rects_text(session.reserved_rects())
	TEST_ASSERT(!reserved_text, "With the HUD hidden, its buttons still reserve [reserved_text]")
	hud.hud_version = HUD_STYLE_STANDARD
	// A client, whose screen shows every button, widens its view to 17x15. The world's view cannot change, so a mock client
	// stands in. The view's east edge moves from 480 to 544, and the button anchored to it and the alert slots move with
	// it, the slots to 540.
	var/datum/client_interface/mock = allocate(__IMPLIED_TYPE__)
	mock.view = "17x15"
	mock.screen = buttons.Copy()
	session.viewer_client = mock
	reserved_text = grid_inventory_rects_text(session.reserved_rects())
	session.viewer_client = null
	expected = "128,32,160,64,bottom 288,32,320,64,bottom 32,448,64,480,top 512,64,544,96,right [grid_inventory_alert_text(540)] 64,384,96,416,top"
	TEST_ASSERT(reserved_text == expected, "With a client's view widened to 17x15, the HUD's buttons reserve [reserved_text], not [expected]")

/// The dock and placement keep panels 4 pixels clear of the HUD's buttons. The dock rises above buttons anchored to the
/// bottom edge under it, though not above one beside it, ends its rows before those anchored to the right edge, and
/// sends a row reaching those anchored to the top edge to overflow placement. Placement, and settling after a free drop, take a spot that covers no reserved area, or
/// failing that the least. With the HUD hidden, nothing is reserved.
/datum/unit_test/grid_inventory_reserved_placement/Run()
	// Hotbar: a button with its top edge at 88, under the dock, lifts the dock's first row 4 pixels above it, to 92.
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/hud/hud = grid_inventory_bare_hud(user)
	grid_inventory_hud_button(hud, "WEST+4,SOUTH:24")
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/box = grid_inventory_open_panel(session, user, /obj/item/storage/box)
	TEST_ASSERT(box.position_x == 144 && box.position_y == 92, "Above a hotbar whose top edge is at 88, a dock's only panel took slot [box.position_x],[box.position_y], not 144,92")
	// HUD hidden: the same dock's slots are the usual ones, from 144,80.
	hud.hud_version = HUD_STYLE_NOHUD
	var/list/hidden_slots = session.plan_dock()
	TEST_ASSERT(json_encode(hidden_slots) == json_encode(list(list(144, 80), list(256, 80))), "With the HUD hidden, the dock's slots are [json_encode(hidden_slots)], not a HUD without buttons' [json_encode(list(list(144, 80), list(256, 80)))]")
	// Beside the dock: a button at 106,105, where the pop-up inventory's ears go, ends 6 pixels short of the dock's origin.
	// Its top edge, at 137, is above the dock, but it is not under it, so the dock stays at 80.
	var/mob/living/carbon/human/consistent/beside_user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	grid_inventory_hud_button(grid_inventory_bare_hud(beside_user), "WEST+2:10,SOUTH+2:9")
	var/datum/grid_inventory_session/beside_session = allocate(__IMPLIED_TYPE__, beside_user)
	var/datum/storage_interface/grid/beside = grid_inventory_open_panel(beside_session, beside_user, /obj/item/storage/box)
	TEST_ASSERT(beside.position_x == 144 && beside.position_y == 80, "A button beside the dock, ending at 138, moved the dock's only panel to [beside.position_x],[beside.position_y], not left it at 144,80")
	// Right column: three buttons stacked up the right edge from the bottom, beside the first row. They leave the row at 80
	// and end it 4 pixels short of them, at 444, so a third 104-pixel panel, which would span 368 to 472, wraps.
	var/mob/living/carbon/human/consistent/column_user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/hud/column_hud = grid_inventory_bare_hud(column_user)
	for(var/button_loc in list("EAST-1,SOUTH", "EAST-1,SOUTH+1", "EAST-1,SOUTH+2"))
		grid_inventory_hud_button(column_hud, button_loc)
	var/datum/grid_inventory_session/column_session = allocate(__IMPLIED_TYPE__, column_user)
	var/datum/storage_interface/grid/first = grid_inventory_open_panel(column_session, column_user, /obj/item/storage/box)
	var/datum/storage_interface/grid/second = grid_inventory_open_panel(column_session, column_user, /obj/item/storage/grid_inventory_wallet_fixture)
	var/datum/storage_interface/grid/third = grid_inventory_open_panel(column_session, column_user, /obj/item/storage/grid_inventory_click_fixture)
	TEST_ASSERT(first.position_y == 80 && second.position_x == 256 && second.position_y == 80, "Buttons on the right edge moved the dock's first row: its panels are at [first.position_x],[first.position_y] and [second.position_x],[second.position_y]")
	TEST_ASSERT(third.position_x == 144 && third.position_y == 192, "A panel that would reach the buttons on the right edge docked at [third.position_x],[third.position_y], not wrapped to 144,192")
	// Action buttons: a button on the top edge at 192,480, whose margin starts at 476, over six 176x128 backpacks. The
	// alert slots, 307 to 475 up, end the rows beside them at 472, so the second and third rows hold one backpack each,
	// and the fourth backpack's slot, 144,352, reaches 480, under the button. It stays docked but is placed clear. The
	// fifth and sixth, whose row passes the view's top, overflow too.
	var/mob/living/carbon/human/consistent/top_user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/hud/top_hud = grid_inventory_bare_hud(top_user)
	grid_inventory_hud_button(top_hud, "WEST+5,NORTH")
	var/datum/grid_inventory_session/top_session = allocate(__IMPLIED_TYPE__, top_user)
	var/list/backpacks = list()
	for(var/index in 1 to 6)
		backpacks += grid_inventory_open_panel(top_session, top_user, /obj/item/storage/backpack)
	var/datum/storage_interface/grid/fourth = backpacks[4]
	var/list/top_button = list(list(192, 480, 224, 512))
	TEST_ASSERT((fourth in top_session.dock_order) && (fourth.position_x != 144 || fourth.position_y != 352) && !grid_inventory_grown_overlap(fourth.position_x, fourth.position_y, 176, 128, top_button), "The docked backpack in a row reaching the top edge's button is at [fourth.position_x],[fourth.position_y], not overflowed clear of the button")
	TEST_ASSERT(fourth.position_x >= 32 && fourth.position_y >= 32 && fourth.position_x + 176 <= 512 && fourth.position_y + 128 <= 512, "The overflowed backpack left the view at [fourth.position_x],[fourth.position_y]")
	// Placement: a panel preferring 200,200, over a button at 256,224, moves the shortest way clear of it: to 4 pixels left
	// of it, at the same height.
	var/mob/living/carbon/human/consistent/place_user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/hud/place_hud = grid_inventory_bare_hud(place_user)
	grid_inventory_hud_button(place_hud, "WEST+7,7")
	var/datum/grid_inventory_session/place_session = allocate(__IMPLIED_TYPE__, place_user)
	var/datum/storage_interface/grid/placed = grid_inventory_open_panel(place_session, place_user, /obj/item/storage/box)
	place_session.place_panel(placed, preferred_x = 200, preferred_y = 200)
	TEST_ASSERT(placed.position_x == 148 && placed.position_y == 200, "A panel preferring 200,200, over the button at 256,224, was placed at [placed.position_x],[placed.position_y], not 4 pixels left of the button at 148,200")
	// Free drop: back in its slot, the box is dropped free with Ctrl at 300,330. Held by its title bar's centre, 42,91, it
	// lands at 258,239, within the button's margin, and moves the shortest way clear: 21 pixels up, to 258,260, 4 pixels
	// above the button's top at 256.
	place_session.layout_dock()
	grid_inventory_press_title(place_session, placed)
	grid_inventory_drag_title(place_session, placed, 300, 330)
	grid_inventory_release_title(place_session, placed, 300, 330, "ctrl=1;")
	TEST_ASSERT(!(placed in place_session.dock_order) && placed.position_x == 258 && placed.position_y == 260, "A Ctrl drop landing at 258,239, within a button's margin, left the panel [(placed in place_session.dock_order) ? "docked" : "floating"] at [placed.position_x],[placed.position_y], not nudged clear to 258,260")
	// Too big: a 448x448 panel covers the button on the bottom edge or the two on the top edge, and the alert slots'
	// margin, wherever it goes in the view. It still lands in view, covering the least of their margins that any spot in
	// view does: preferring 32,48, at the left edge where the alert slots' margin costs least, it moves down to 32,32,
	// where the bottom button's margin costs less than the two top buttons'.
	var/mob/living/carbon/human/consistent/big_user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/hud/big_hud = grid_inventory_bare_hud(big_user)
	for(var/button_loc in list("WEST+7,SOUTH", "WEST+7,NORTH", "WEST+9,NORTH"))
		grid_inventory_hud_button(big_hud, button_loc)
	var/datum/grid_inventory_session/big_session = allocate(__IMPLIED_TYPE__, big_user)
	var/obj/item/storage/box/crate = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage_interface/grid/panel_size_fixture/big = allocate(__IMPLIED_TYPE__, 'icons/hud/screen_midnight.dmi', crate.atom_storage, big_user)
	big.fixed_size = list(448, 448)
	big_session.add_panel(crate.atom_storage, big)
	big_session.place_panel(big, preferred_x = 32, preferred_y = 48)
	var/list/buttons = list(list(256, 32, 288, 64), list(256, 480, 288, 512), list(320, 480, 352, 512)) + grid_inventory_alert_rects()
	var/least
	for(var/spot_x in 32 to 64)
		for(var/spot_y in 32 to 64)
			var/covered = grid_inventory_grown_overlap(spot_x, spot_y, 448, 448, buttons)
			if(isnull(least) || covered < least)
				least = covered
	var/big_covered = grid_inventory_grown_overlap(big.position_x, big.position_y, 448, 448, buttons)
	TEST_ASSERT(big.position_x >= 32 && big.position_x <= 64 && big.position_y >= 32 && big.position_y <= 64 && big_covered == least, "A panel too big to clear every button was placed at [big.position_x],[big.position_y], covering [big_covered] square pixels of their margins, not in view covering the least, [least]")

/// A title drag whose pointer lights no marker by its zones falls back to the landing rect: the dragged panel's frame
/// where a release would put it. Once that rect's bottom edge comes within 48 pixels of the dock's top row, the marker
/// in the row whose band holds that edge, with its slot nearest the rect's left edge, lights, and a release docks there.
/// A pointer over another panel still lights nothing, so its release swaps.
/datum/unit_test/grid_inventory_sticky_dock/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	// A 104x104 box and a 104x80 wallet dock at 144 and 256 with their bottoms at 80: the dock's one row has its top at 184,
	// and its zones reach up to 232. The 176x248 tower, held by its title bar's centre, 78,235, floats clear of them.
	var/datum/storage_interface/grid/box = grid_inventory_open_panel(session, user, /obj/item/storage/box)
	var/datum/storage_interface/grid/wallet = grid_inventory_open_panel(session, user, /obj/item/storage/grid_inventory_wallet_fixture)
	var/datum/storage_interface/grid/tower = grid_inventory_open_panel(session, user, /obj/item/storage/grid_inventory_tower_fixture)
	session.dock_order -= tower
	tower.move_panel(336, 264)
	session.layout_dock()
	// Engages: with the pointer at 228,449, far above every zone, the rect spans 150 to 326 with its bottom at 214, 30 pixels
	// above the row. The box's slot, at 144, is the nearest to its left edge.
	grid_inventory_press_title(session, tower)
	grid_inventory_drag_title(session, tower, 228, 449)
	TEST_ASSERT(session.lit_marker?.index == 1, "With its landing rect's bottom 30 pixels above the dock and its left edge 6 pixels from the box's slot, a title drag lit [session.lit_marker ? "marker [session.lit_marker.index]" : "nothing"], not the marker before the box")
	grid_inventory_release_title(session, tower, 228, 449)
	TEST_ASSERT(session.dock_order ~= list(tower, box, wallet), "A release with the landing rect 30 pixels above the dock did not dock the panel before the box")
	// Too far: with the pointer at 228,479, the rect's bottom is at 244, 60 pixels above the row. Nothing lights, and the
	// release floats the panel.
	session.dock_order = list(box, wallet)
	tower.move_panel(336, 264)
	session.layout_dock()
	grid_inventory_press_title(session, tower)
	grid_inventory_drag_title(session, tower, 228, 479)
	TEST_ASSERT(isnull(session.lit_marker), "With its landing rect's bottom 60 pixels above the dock, a title drag lit marker [session.lit_marker?.index]")
	grid_inventory_release_title(session, tower, 228, 479)
	TEST_ASSERT(!(tower in session.dock_order), "A release with the landing rect 60 pixels above the dock docked the panel")
	// Left edge between slots: with the pointer at 288,449, the rect's left edge, 210, is 46 pixels from the wallet's slot
	// and 66 from the box's.
	grid_inventory_press_title(session, tower)
	grid_inventory_drag_title(session, tower, 288, 449)
	TEST_ASSERT(session.lit_marker?.index == 2, "With its landing rect's left edge nearer the wallet's slot than the box's, a title drag lit [session.lit_marker ? "marker [session.lit_marker.index]" : "nothing"], not the marker before the wallet")
	session.cancel_drag()
	// Swap: at 196,130, over the box's middle third, the pointer lights nothing, though the rect reaches the dock, and the
	// release swaps the two.
	grid_inventory_press_title(session, tower)
	grid_inventory_drag_title(session, tower, 196, 130)
	TEST_ASSERT(isnull(session.lit_marker), "Over the box's middle third, with the landing rect reaching the dock, a title drag lit marker [session.lit_marker?.index]")
	grid_inventory_release_title(session, tower, 196, 130)
	TEST_ASSERT(session.dock_order ~= list(tower, wallet), "A release over the box's middle third did not swap the panel with the box")
	// Two rows: a 176x128 backpack after the box and the wallet wraps to a second row at 144,192, whose zones run from 189
	// to 368. With the pointer at 378,485, the rect's bottom edge, 250, lies in that band, and its left edge, 300, is nearest
	// the slot after the backpack, at 328.
	var/mob/living/carbon/human/consistent/rows_user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/rows_session = allocate(__IMPLIED_TYPE__, rows_user)
	for(var/container_type in list(/obj/item/storage/box, /obj/item/storage/grid_inventory_wallet_fixture, /obj/item/storage/backpack))
		grid_inventory_open_panel(rows_session, rows_user, container_type)
	var/datum/storage_interface/grid/rows_tower = grid_inventory_open_panel(rows_session, rows_user, /obj/item/storage/grid_inventory_tower_fixture)
	rows_session.dock_order -= rows_tower
	rows_tower.move_panel(336, 264)
	rows_session.layout_dock()
	grid_inventory_press_title(rows_session, rows_tower)
	grid_inventory_drag_title(rows_session, rows_tower, 378, 485)
	TEST_ASSERT(rows_session.lit_marker?.index == 4, "With its landing rect's bottom edge in the second row's band, a title drag lit [rows_session.lit_marker ? "marker [rows_session.lit_marker.index]" : "nothing"], not the marker after the backpack in that row")
	rows_session.cancel_drag()

/// Shift, like Ctrl, drops a title-dragged panel free: it floats where it is released, settled, and neither docks on a
/// lit marker nor swaps with the panel under the pointer.
/datum/unit_test/grid_inventory_shift_free_drop/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	// Panels 104 pixels wide and 104, 80 and 56 tall dock at 144, 256 and 368 with their bottoms at 80.
	var/datum/storage_interface/grid/box = grid_inventory_open_panel(session, user, /obj/item/storage/box)
	var/datum/storage_interface/grid/wallet = grid_inventory_open_panel(session, user, /obj/item/storage/grid_inventory_wallet_fixture)
	var/datum/storage_interface/grid/dropped = grid_inventory_open_panel(session, user, /obj/item/storage/grid_inventory_click_fixture)
	// At 100,228 the pointer is in the zone of the marker before the box. Released there with Shift, the 104x56 panel, held
	// by its title bar's centre, 42,43, floats to 58,185, and lines up 8 pixels above the box, at 58,192.
	grid_inventory_press_title(session, dropped)
	grid_inventory_drag_title(session, dropped, 100, 228)
	TEST_ASSERT(session.lit_marker?.index == 1, "A title drag to 100,228 did not light the marker before the box")
	grid_inventory_release_title(session, dropped, 100, 228, "shift=1;")
	TEST_ASSERT(!(dropped in session.dock_order) && dropped.position_x == 58 && dropped.position_y == 192, "A Shift release on the lit marker before the box left the panel [(dropped in session.dock_order) ? "docked" : "floating"] at [dropped.position_x],[dropped.position_y], not floating at 58,192")
	// Released with Shift at 308,120, over the wallet's middle third, the panel floats to 266,77, lines up with the wallet at
	// 256,80, and settles clear of it, 8 pixels above, at 256,168. The wallet keeps its slot.
	grid_inventory_press_title(session, dropped)
	grid_inventory_drag_title(session, dropped, 308, 120)
	grid_inventory_release_title(session, dropped, 308, 120, "shift=1;")
	TEST_ASSERT(session.dock_order ~= list(box, wallet) && wallet.position_x == 256 && wallet.position_y == 80, "A Shift release over the docked wallet swapped the two")
	TEST_ASSERT(dropped.position_x == 256 && dropped.position_y == 168, "A Shift release over the docked wallet left the panel at [dropped.position_x],[dropped.position_y], not settled clear of it at 256,168")

/// The dock is laid out again, unanimated, as soon as the HUD buttons it keeps clear of change, so no docked panel sits
/// on them even for a moment: at every HUD refresh, as F12 sends, and at hud_buttons_changed(), which the pop-up
/// inventory and hotkey toggles call since they send none. Floating panels stay where they are.
/datum/unit_test/grid_inventory_dock_hud_refresh/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/hud/hud = grid_inventory_bare_hud(user)
	// A button under the dock at 192,32, whose margin ends at 68, leaves the dock at 80. Another sits at 32,320, far left
	// of the floating panel.
	var/atom/movable/screen/hotbar = grid_inventory_hud_button(hud, "WEST+5,SOUTH")
	var/atom/movable/screen/roaming = grid_inventory_hud_button(hud, "WEST,NORTH-5")
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/docked = grid_inventory_open_panel(session, user, /obj/item/storage/box)
	var/datum/storage_interface/grid/floating = grid_inventory_open_panel(session, user, /obj/item/storage/box)
	session.dock_order -= floating
	floating.move_panel(380, 300)
	// The first button rises a tile, its top edge to 96, and the other moves under the floating panel, to 416,320. A HUD
	// refresh lifts the dock to 100 at once, and leaves the floating panel over the button.
	hotbar.screen_loc = "WEST+5,SOUTH+1"
	roaming.screen_loc = "WEST+12,NORTH-5"
	SEND_SIGNAL(user, COMSIG_MOB_HUD_REFRESHED, hud)
	TEST_ASSERT(docked.position_y == 100 && docked.frame.pixel_y == 68, "After a HUD refresh raised the button under the dock to a top edge of 96, the dock's panel is at [docked.position_y] with its frame at [docked.frame.pixel_y], not at 100 with its frame at 68")
	TEST_ASSERT(floating.position_x == 380 && floating.position_y == 300, "A HUD refresh moved a floating panel from over a button to [floating.position_x],[floating.position_y]")
	// Another tile, its top edge to 128: the toggles' call lifts the dock to 132 at once.
	hotbar.screen_loc = "WEST+5,SOUTH+2"
	session.hud_buttons_changed()
	TEST_ASSERT(docked.position_y == 132 && docked.frame.pixel_y == 100, "After a HUD toggle raised the button under the dock to a top edge of 128, the dock's panel is at [docked.position_y] with its frame at [docked.frame.pixel_y], not at 132 with its frame at 100")

/// Panels dock along the left and right edges too. The left dock starts 8 pixels in from the view's left edge and 4
/// below the buttons along the top edge above it. Its panels flow down, left-aligned, and one that would pass the view's
/// bottom starts a new column 8 pixels right of the widest panel before it. Top right mirrors it, hanging from the
/// top-right corner beside the right-hand column: right-aligned, with columns wrapping leftward. A panel no column can hold stays docked, placed
/// clear of the buttons. A title drag whose landing rect comes near the left dock docks the panel there, and panels put
/// back on the bottom take Part L1's slots.
/datum/unit_test/grid_inventory_side_docks/Run()
	// Left: buttons along the top edge from 32 to 352 have their bottoms at 448, so the dock's top is at 444. A 176x128
	// backpack, a 104x104 box and a 104x80 wallet flow down from there, 8 pixels apart, with their tops at 444, 308 and
	// 196.
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/hud/hud = grid_inventory_bare_hud(user)
	for(var/column in 0 to 9)
		grid_inventory_hud_button(hud, "WEST+[column],NORTH-1")
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/list/left_panels = list(
		grid_inventory_open_panel(session, user, /obj/item/storage/backpack),
		grid_inventory_open_panel(session, user, /obj/item/storage/box),
		grid_inventory_open_panel(session, user, /obj/item/storage/grid_inventory_wallet_fixture),
		grid_inventory_open_sized_panel(session, user, 104, 200),
	)
	for(var/index in 1 to length(left_panels))
		session.dock_panel(left_panels[index], index, "left")
	var/list/spots = list()
	for(var/datum/storage_interface/grid/panel as anything in left_panels)
		spots += "[panel.position_x],[panel.position_y]"
	var/placed = jointext(spots.Copy(1, 4), " ")
	TEST_ASSERT(placed == "40,316 40,204 40,116", "Three panels docked Left are at [placed], not down the left edge at 40,316 40,204 40,116")
	// The 104x200 panel's top would be at 108 and its bottom, at -92, below the floor, so it starts a second column 8
	// pixels right of the backpack, at 224, with its top at 444.
	TEST_ASSERT(spots[4] == "224,244", "A panel too tall for the rest of the left dock's first column is at [spots[4]], not atop a second column at 224,244")
	// Crowded: a 104x420 panel fits no column under the buttons. It stays docked Left, but is placed in view, clear of the
	// buttons' 8-pixel margins.
	var/datum/storage_interface/grid/crowded = grid_inventory_open_sized_panel(session, user, 104, 420)
	session.dock_panel(crowded, 5, "left")
	var/list/top_buttons = list()
	for(var/column in 0 to 9)
		top_buttons += list(list(32 + column * 32, 448, 64 + column * 32, 480))
	TEST_ASSERT(session.dock_side_of(crowded) == "left" && crowded.position_x >= 32 && crowded.position_y >= 32 && crowded.position_x + 104 <= 512 && crowded.position_y + 420 <= 512 && !grid_inventory_grown_overlap(crowded.position_x, crowded.position_y, 104, 420, top_buttons), "A panel too tall for any column of the left dock is [session.dock_side_of(crowded) || "floating"] at [crowded.position_x],[crowded.position_y], not docked Left and placed in view clear of the buttons")
	// Right: the right-hand column's buttons run up the right edge from 32 to 448 with their left sides at 448, under a row
	// along the top edge from 128 to 480. Right-aligned 4 pixels short of the column, the backpack's left side is at 268
	// and the others' at 340, with the same tops as on the left. The 200-pixel panel wraps leftward, 8 pixels left of the
	// backpack, at 156.
	var/mob/living/carbon/human/consistent/right_user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/hud/right_hud = grid_inventory_bare_hud(right_user)
	for(var/row in 0 to 12)
		grid_inventory_hud_button(right_hud, "EAST-1,SOUTH+[row]")
	for(var/column in 3 to 13)
		grid_inventory_hud_button(right_hud, "WEST+[column],NORTH-1")
	var/datum/grid_inventory_session/right_session = allocate(__IMPLIED_TYPE__, right_user)
	var/list/right_panels = list(
		grid_inventory_open_panel(right_session, right_user, /obj/item/storage/backpack),
		grid_inventory_open_panel(right_session, right_user, /obj/item/storage/box),
		grid_inventory_open_panel(right_session, right_user, /obj/item/storage/grid_inventory_wallet_fixture),
		grid_inventory_open_sized_panel(right_session, right_user, 104, 200),
	)
	for(var/index in 1 to length(right_panels))
		right_session.dock_panel(right_panels[index], index, "top_right")
	spots.Cut()
	for(var/datum/storage_interface/grid/panel as anything in right_panels)
		spots += "[panel.position_x],[panel.position_y]"
	placed = jointext(spots, " ")
	TEST_ASSERT(placed == "268,316 340,204 340,116 156,244", "Four panels docked Top right are at [placed], not right-aligned beside the right-hand column at 268,316 340,204 340,116, with the fourth wrapped leftward to 156,244")
	// Sticky: a backpack and a box down the left edge, at 40,316 and 40,204, and a wallet alone on the bottom, at 144,80.
	// Held by its title bar's centre, 42,67, the wallet dragged to 270,340 has its landing rect's left edge at 228, 12
	// pixels right of the backpack, and its top edge at 353, nearest the slot between the backpack and the box, whose top
	// is at 308. The pointer is over no panel and in no marker's zone, and the rect is out of the other docks' reach.
	var/mob/living/carbon/human/consistent/sticky_user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/hud/sticky_hud = grid_inventory_bare_hud(sticky_user)
	for(var/column in 0 to 9)
		grid_inventory_hud_button(sticky_hud, "WEST+[column],NORTH-1")
	var/datum/grid_inventory_session/sticky_session = allocate(__IMPLIED_TYPE__, sticky_user)
	var/datum/storage_interface/grid/backpack = grid_inventory_open_panel(sticky_session, sticky_user, /obj/item/storage/backpack)
	var/datum/storage_interface/grid/box = grid_inventory_open_panel(sticky_session, sticky_user, /obj/item/storage/box)
	var/datum/storage_interface/grid/wallet = grid_inventory_open_panel(sticky_session, sticky_user, /obj/item/storage/grid_inventory_wallet_fixture)
	sticky_session.dock_panel(backpack, 1, "left")
	sticky_session.dock_panel(box, 2, "left")
	grid_inventory_press_title(sticky_session, wallet)
	grid_inventory_drag_title(sticky_session, wallet, 270, 340)
	TEST_ASSERT(sticky_session.lit_marker?.side == "left" && sticky_session.lit_marker.index == 2, "With its landing rect 12 pixels right of the left dock and its top edge nearest the slot between the backpack and the box, a title drag lit [sticky_session.lit_marker ? "[sticky_session.lit_marker.side || "unsided"] marker [sticky_session.lit_marker.index]" : "nothing"], not the left dock's marker 2")
	grid_inventory_release_title(sticky_session, wallet, 270, 340)
	TEST_ASSERT(sticky_session.dock_side_of(wallet) == "left" && sticky_session.dock_list("left") ~= list(backpack, wallet, box) && wallet.position_x == 40 && wallet.position_y == 228, "A release on the left dock's marker 2 left the wallet [sticky_session.dock_side_of(wallet) || "floating"] at [wallet.position_x],[wallet.position_y], not docked Left between the backpack and the box, at 40,228")
	// Back on the bottom, in the order backpack, wallet, box, the panels take Part L1's slots: 144,80 and 328,80, with the
	// box wrapped to 144,216.
	sticky_session.dock_panel(backpack, 1, "bottom")
	sticky_session.dock_panel(wallet, 2, "bottom")
	sticky_session.dock_panel(box, 3, "bottom")
	TEST_ASSERT(!length(sticky_session.dock_list("left")) && backpack.position_x == 144 && backpack.position_y == 80 && wallet.position_x == 328 && wallet.position_y == 80 && box.position_x == 144 && box.position_y == 216, "Put back on the bottom, the panels are at [backpack.position_x],[backpack.position_y], [wallet.position_x],[wallet.position_y] and [box.position_x],[box.position_y], with [length(sticky_session.dock_list("left"))] left on the left dock, not at Part L1's slots, 144,80, 328,80 and 144,216")

/// Docks never overlap. The bottom dock is planned first, and a side dock's columns keep 8 pixels above its panels, as
/// they keep above buttons on the bottom edge. A column that would reach the bottom dock's first panel ends above it, and
/// a panel that no longer fits wraps to the next column, or overflows as usual.
/datum/unit_test/grid_inventory_docks_apart/Run()
	// A box docked on the bottom at 144,80 has its top at 184, so a left column reaching past x 144 ends at 192. Down the
	// left edge from 444, a box and a wallet fit, with their bottoms at 340 and 252. A 176x128 backpack after them would
	// span 40 to 216 with its bottom at 116, over the bottom dock's box, so it starts a second column 8 pixels right of
	// the first, at 152, with its top at 444.
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/hud/hud = grid_inventory_bare_hud(user)
	for(var/column in 0 to 9)
		grid_inventory_hud_button(hud, "WEST+[column],NORTH-1")
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/bottom_box = grid_inventory_open_panel(session, user, /obj/item/storage/box)
	var/list/left_panels = list(
		grid_inventory_open_panel(session, user, /obj/item/storage/box),
		grid_inventory_open_panel(session, user, /obj/item/storage/grid_inventory_wallet_fixture),
		grid_inventory_open_panel(session, user, /obj/item/storage/backpack),
	)
	for(var/index in 1 to length(left_panels))
		session.dock_panel(left_panels[index], index, "left")
	var/list/spots = list()
	for(var/datum/storage_interface/grid/panel as anything in left_panels)
		spots += "[panel.position_x],[panel.position_y]"
	var/placed = jointext(spots, " ")
	TEST_ASSERT(placed == "40,340 40,252 152,316" && bottom_box.position_x == 144 && bottom_box.position_y == 80, "With a box docked on the bottom at [bottom_box.position_x],[bottom_box.position_y], a box, a wallet and a backpack docked Left are at [placed], not at 40,340 40,252 and 152,316, clear of the bottom dock's box at 144,80")

/// When a title drag's landing rect engages two docks at once, the one whose reach it overlaps most lights. The bottom
/// dock, holding a box at 144,80, reaches from 96 to 304 and up to 232. The left dock, holding a box at 40,340, reaches
/// 48 pixels past its column, to 192, and down to its column's floor, 192, 8 pixels above the bottom dock's box. A box
/// held by its title bar's centre, 42,91, and dragged to 202,316 has its landing rect from 160 to 264 and 225 to 329:
/// 728 square pixels of the bottom dock's reach and 3328 of the left dock's. The pointer is over no panel and in no
/// marker's zone, so the left dock's marker whose slot is nearest the rect's top edge, the one after the box at 332,
/// lights, and the release docks the panel there.
/datum/unit_test/grid_inventory_docks_contested/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/hud/hud = grid_inventory_bare_hud(user)
	for(var/column in 0 to 9)
		grid_inventory_hud_button(hud, "WEST+[column],NORTH-1")
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/left_box = grid_inventory_open_panel(session, user, /obj/item/storage/box)
	var/datum/storage_interface/grid/bottom_box = grid_inventory_open_panel(session, user, /obj/item/storage/box)
	var/datum/storage_interface/grid/dragged = grid_inventory_open_panel(session, user, /obj/item/storage/box)
	session.dock_panel(left_box, 1, "left")
	session.dock_order -= dragged
	dragged.move_panel(380, 300)
	session.layout_dock()
	grid_inventory_press_title(session, dragged)
	grid_inventory_drag_title(session, dragged, 202, 316)
	TEST_ASSERT(session.lit_marker?.side == "left" && session.lit_marker.index == 2, "With its landing rect over more of the left dock's reach than the bottom dock's, a title drag lit [session.lit_marker ? "[session.lit_marker.side || "unsided"] marker [session.lit_marker.index]" : "nothing"], not the left dock's marker 2")
	grid_inventory_release_title(session, dragged, 202, 316)
	TEST_ASSERT(session.dock_list("left") ~= list(left_box, dragged) && dragged.position_x == 40 && dragged.position_y == 228 && bottom_box.position_x == 144 && bottom_box.position_y == 80, "The release left the panel [session.dock_side_of(dragged) || "floating"] at [dragged.position_x],[dragged.position_y], not docked Left after the box, at 40,228, with the bottom dock's box still at 144,80")

/// A dock reaches GRID_INVENTORY_DOCK_SNAP_DISTANCE past its real panels, or past an empty dock's base line, and the
/// dragged panel never grows that reach. An empty bottom dock does not take a tall panel whose landing rect's bottom is
/// 100 pixels above its baseline, though it takes one 40 pixels above it. An empty Top right dock does not take a panel
/// whose landing rect's right edge is 100 pixels short of its line, though it takes one 30 pixels short.
/datum/unit_test/grid_inventory_dock_reach/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/hud/hud = grid_inventory_bare_hud(user)
	// Buttons along the top edge from 256 to 512 put Top right's column top at 444. The tower's slot there, 196 to 444,
	// is beside the alert slots, so its line is 4 pixels left of them, at 472, and the empty dock reaches across from 48
	// pixels short of that, 424, to 488. Nothing is over the left dock, so its top is higher, at 504, and its zone and
	// reach end 48 pixels past its line, at 88, short of every pointer and landing rect below.
	for(var/column in 7 to 14)
		grid_inventory_hud_button(hud, "WEST+[column],NORTH-1")
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	// A 176x248 tower, held by its title bar's centre, 78,235, floats, so every dock is empty.
	var/datum/storage_interface/grid/tower = grid_inventory_open_panel(session, user, /obj/item/storage/grid_inventory_tower_fixture)
	session.dock_order -= tower
	tower.move_panel(300, 60)
	session.layout_dock()
	grid_inventory_press_title(session, tower)
	// Bottom: at 198,415 the rect spans 120 to 296, over the empty dock's span from 96 to 192, with its bottom at 180. The
	// dock reaches 48 pixels above its baseline, 80, to 128. The old reach, grown by the tower's height, went to 376.
	grid_inventory_drag_title(session, tower, 198, 415)
	TEST_ASSERT(isnull(session.lit_marker), "With a tall panel's landing rect 100 pixels above the empty bottom dock's baseline, a title drag lit [session.lit_marker?.side] marker [session.lit_marker?.index]")
	grid_inventory_drag_title(session, tower, 198, 355)
	TEST_ASSERT(session.lit_marker?.side == "bottom", "With a tall panel's landing rect 40 pixels above the empty bottom dock's baseline, a title drag lit [session.lit_marker ? "[session.lit_marker.side] marker [session.lit_marker.index]" : "nothing"], not the bottom dock's marker")
	// Top right: at 274,504 the rect spans 196 to 372, 100 pixels short of the line, beyond the empty dock's reach, which
	// starts at 424. At 344,504 it spans 266 to 442, 30 pixels short, within it. Empty Bottom right, standing on the
	// view's bottom at 40 and reaching from 456 across, takes neither. The pointer is above Top right's zone, which ends
	// at 500.
	grid_inventory_drag_title(session, tower, 274, 504)
	TEST_ASSERT(isnull(session.lit_marker), "With a panel's landing rect ending 100 pixels short of the empty Top right dock's line, a title drag lit [session.lit_marker?.side] marker [session.lit_marker?.index]")
	grid_inventory_drag_title(session, tower, 344, 504)
	TEST_ASSERT(session.lit_marker?.side == "top_right", "With a panel's landing rect ending 30 pixels short of the empty Top right dock's line, a title drag lit [session.lit_marker ? "[session.lit_marker.side] marker [session.lit_marker.index]" : "nothing"], not Top right's marker")
	session.cancel_drag()

/// Each player's containers keep their dock side for the round, by the player's ckey. A title release on a dock's marker
/// records that dock and one that floats the panel records floating, but a free drop with Ctrl or Shift leaves the record
/// alone. A container opened again, even in a later session, docks at its recorded side, and two containers keep their
/// own. Resetting the layout forgets the open containers' sides. Without a ckey, a record lasts only as long as the
/// session.
/datum/unit_test/grid_inventory_dock_memory
	/// The test's player, whose key the round's dock memory is kept by.
	var/mob/living/carbon/human/consistent/player

/datum/unit_test/grid_inventory_dock_memory/Run()
	player = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	player.key = "GridInventoryDockMemory"
	// Buttons along the top edge from 32 to 352 put the left dock's top at 444.
	var/datum/hud/hud = grid_inventory_bare_hud(player)
	for(var/column in 0 to 9)
		grid_inventory_hud_button(hud, "WEST+[column],NORTH-1")
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, player)
	var/obj/item/storage/box/left_box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/box/floated_box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/grid_inventory_wallet_fixture/wallet = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage_interface/grid/left_panel = grid_inventory_show_panel(session, player, left_box)
	var/datum/storage_interface/grid/floated_panel = grid_inventory_show_panel(session, player, floated_box)
	var/datum/storage_interface/grid/wallet_panel = grid_inventory_show_panel(session, player, wallet)
	// The first box docks Left: held by its title bar's centre, 42,91, and released at 82,427, it lands on the empty left
	// dock's slot, with its top-left corner at 40,444.
	grid_inventory_press_title(session, left_panel)
	grid_inventory_drag_title(session, left_panel, 82, 427)
	grid_inventory_release_title(session, left_panel, 82, 427)
	// The second box floats: released at 262,341, it lands at 220,250, out of every dock's reach.
	grid_inventory_press_title(session, floated_panel)
	grid_inventory_drag_title(session, floated_panel, 262, 341)
	grid_inventory_release_title(session, floated_panel, 262, 341)
	// The wallet docks Left under the first box, with its top-left corner at 40,332, then is dropped free with Ctrl.
	grid_inventory_press_title(session, wallet_panel)
	grid_inventory_drag_title(session, wallet_panel, 82, 315)
	grid_inventory_release_title(session, wallet_panel, 82, 315)
	grid_inventory_press_title(session, wallet_panel)
	grid_inventory_drag_title(session, wallet_panel, 300, 200, "ctrl=1;")
	grid_inventory_release_title(session, wallet_panel, 300, 200, "ctrl=1;")
	// The session ends, and a new one opens all three again.
	session.close_all()
	var/datum/grid_inventory_session/reopened = allocate(__IMPLIED_TYPE__, player)
	var/datum/storage_interface/grid/left_again = grid_inventory_show_panel(reopened, player, left_box)
	var/datum/storage_interface/grid/floated_again = grid_inventory_show_panel(reopened, player, floated_box)
	var/datum/storage_interface/grid/wallet_again = grid_inventory_show_panel(reopened, player, wallet)
	TEST_ASSERT(reopened.dock_side_of(left_again) == "left", "A box released on the left dock reopened in a new session [reopened.dock_side_of(left_again) ? "docked [reopened.dock_side_of(left_again)]" : "floating"], not docked Left")
	TEST_ASSERT(isnull(reopened.dock_side_of(floated_again)), "A box released out of every dock's reach reopened docked [reopened.dock_side_of(floated_again)], not floating")
	TEST_ASSERT(reopened.dock_side_of(wallet_again) == "left", "A wallet docked Left and then dropped free with Ctrl reopened [reopened.dock_side_of(wallet_again) ? "docked [reopened.dock_side_of(wallet_again)]" : "floating"], not docked Left")
	// Resetting the layout forgets the open containers' sides and docks them all at the default, Bottom, the box
	// recorded floating among them.
	reopened.reset_dock()
	TEST_ASSERT(reopened.dock_side_of(floated_again) == "bottom" && isnull(reopened.memory.dock_side(floated_box)), "After a layout reset, the box recorded floating is [reopened.dock_side_of(floated_again) || "floating"] with its record [reopened.memory.dock_side(floated_box) || "cleared"], not docked Bottom with its record cleared")
	// Without a ckey, a side recorded in one session is gone in the next, which docks the box at the default, Bottom.
	var/mob/living/carbon/human/consistent/keyless = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/box/keyless_box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/keyless_session = allocate(__IMPLIED_TYPE__, keyless)
	grid_inventory_show_panel(keyless_session, keyless, keyless_box)
	keyless_session.memory.set_dock_side(keyless_box, "left")
	keyless_session.close_all()
	var/datum/grid_inventory_session/keyless_reopened = allocate(__IMPLIED_TYPE__, keyless)
	var/datum/storage_interface/grid/keyless_again = grid_inventory_show_panel(keyless_reopened, keyless, keyless_box)
	TEST_ASSERT(keyless_reopened.dock_side_of(keyless_again) == "bottom", "Without a ckey, a box recorded Left in an ended session reopened [keyless_reopened.dock_side_of(keyless_again) ? "docked [keyless_reopened.dock_side_of(keyless_again)]" : "floating"], not at the default, Bottom")

/datum/unit_test/grid_inventory_dock_memory/Destroy()
	if(player)
		GLOB.grid_inventory_memories -= player.ckey
		player.key = null
	player = null
	return ..()

/// The "Inventory dock" preference sets the side a panel docks to when its container has no recorded side, or turns
/// docking off. Without a client, the test sets it through the session, as the preference does. Off is absolute: it
/// floats every docked panel where it is, recorded or not, and nothing docks as it opens. While it is on, a title drag
/// shows no markers, and a release floats the panel and records nothing. Turning a side on again re-docks every open
/// panel at its recorded side, or else the new default. Between sides, only docked panels with no recorded side move.
/datum/unit_test/grid_inventory_dock_preference/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	// Off: a new box floats.
	session.set_default_dock_side("none")
	var/datum/storage_interface/grid/box = grid_inventory_open_panel(session, user, /obj/item/storage/box)
	TEST_ASSERT(isnull(session.dock_side_of(box)), "With the preference Off, a new panel docked [session.dock_side_of(box)]")
	// A title drag shows no markers. Released at 200,160, where the empty bottom dock would take it, the box floats with
	// its title bar's centre, 42,91, under the pointer, at 158,69.
	grid_inventory_press_title(session, box)
	grid_inventory_drag_title(session, box, 200, 160)
	TEST_ASSERT(!length(session.dock_markers), "With the preference Off, a title drag showed [length(session.dock_markers)] landing markers")
	grid_inventory_release_title(session, box, 200, 160)
	TEST_ASSERT(isnull(session.dock_side_of(box)) && box.position_x == 158 && box.position_y == 69, "With the preference Off, a release where the bottom dock would take the box left it [session.dock_side_of(box) ? "docked [session.dock_side_of(box)]" : "floating"] at [box.position_x],[box.position_y], not floating at 158,69")
	// Left: the release under Off recorded nothing, so the box re-docks at the new default, Left, 8 pixels in from the
	// view's left edge. A new wallet docks Left after it.
	session.set_default_dock_side("left")
	var/datum/storage_interface/grid/wallet = grid_inventory_open_panel(session, user, /obj/item/storage/grid_inventory_wallet_fixture)
	TEST_ASSERT(session.dock_list("left") ~= list(box, wallet) && box.position_x == 40 && wallet.position_x == 40, "With the preference turned from Off to Left, the box released under Off is [session.dock_side_of(box) || "floating"] at x [box.position_x] and a new wallet is [session.dock_side_of(wallet) || "floating"] at x [wallet.position_x], not both docked Left at x 40, the box first")
	// Between sides: a box and a wallet on the bottom, the wallet's side recorded as Bottom. Left moves the box, which has
	// no record, to the left dock at once, and leaves the wallet, which closes up to the bottom's first slot.
	var/mob/living/carbon/human/consistent/change_user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/change_session = allocate(__IMPLIED_TYPE__, change_user)
	var/obj/item/storage/grid_inventory_wallet_fixture/kept_wallet = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage_interface/grid/moved = grid_inventory_open_panel(change_session, change_user, /obj/item/storage/box)
	var/datum/storage_interface/grid/kept = grid_inventory_show_panel(change_session, change_user, kept_wallet)
	change_session.memory.set_dock_side(kept_wallet, "bottom")
	change_session.set_default_dock_side("left")
	TEST_ASSERT(change_session.dock_side_of(moved) == "left" && moved.position_x == 40 && change_session.dock_side_of(kept) == "bottom" && kept.position_x == 144 && kept.position_y == 80, "After the default changed to Left, the unrecorded box is [change_session.dock_side_of(moved) || "floating"] at [moved.position_x],[moved.position_y] and the wallet recorded Bottom is [change_session.dock_side_of(kept) || "floating"] at [kept.position_x],[kept.position_y], not the box docked Left at x 40 and the wallet docked Bottom at 144,80")
	// Off floats both where they are, recorded or not.
	var/list/left_spot = list(moved.position_x, moved.position_y)
	change_session.set_default_dock_side("none")
	TEST_ASSERT(isnull(change_session.dock_side_of(moved)) && moved.position_x == left_spot[1] && moved.position_y == left_spot[2] && isnull(change_session.dock_side_of(kept)) && kept.position_x == 144 && kept.position_y == 80, "After the default changed to Off, the unrecorded box is [change_session.dock_side_of(moved) || "floating"] at [moved.position_x],[moved.position_y] and the wallet recorded Bottom is [change_session.dock_side_of(kept) || "floating"] at [kept.position_x],[kept.position_y], not both floating where they were, at [left_spot[1]],[left_spot[2]] and 144,80")
	// Under Off, the wallet opened again floats, though it is recorded Bottom.
	kept_wallet.atom_storage.hide_contents(change_user)
	var/datum/storage_interface/grid/reopened = grid_inventory_show_panel(change_session, change_user, kept_wallet)
	TEST_ASSERT(isnull(change_session.dock_side_of(reopened)), "With the preference Off, a wallet recorded Bottom opened docked [change_session.dock_side_of(reopened)]")
	// Left again: the wallet re-docks at its recorded side, Bottom, and the box at the new default, Left.
	change_session.set_default_dock_side("left")
	TEST_ASSERT(change_session.dock_side_of(reopened) == "bottom" && reopened.position_x == 144 && reopened.position_y == 80 && change_session.dock_side_of(moved) == "left" && moved.position_x == 40, "With the preference turned from Off to Left, the wallet recorded Bottom is [change_session.dock_side_of(reopened) || "floating"] at [reopened.position_x],[reopened.position_y] and the unrecorded box is [change_session.dock_side_of(moved) || "floating"] at x [moved.position_x], not the wallet docked Bottom at 144,80 and the box docked Left at x 40")

/**
 * Clicks a screen object as a viewer's client would, with some mouse parameters.
 *
 * Arguments:
 * - user: The viewer.
 * - target: The screen object clicked.
 * - params: The mouse parameters.
 */
/proc/grid_inventory_click_as(mob/user, atom/target, params)
	var/old_usr = usr
	usr = user
	target.Click(null, null, params)
	usr = old_usr

/**
 * Moves a viewer's pointer onto a screen object, as their client would.
 *
 * Arguments:
 * - user: The viewer.
 * - target: The screen object entered.
 */
/proc/grid_inventory_hover_as(mob/user, atom/target)
	var/old_usr = usr
	usr = user
	target.MouseEntered()
	usr = old_usr

/**
 * Returns right-button mouse parameters for a pointer at a screen pixel offset, as a client sends them.
 *
 * Arguments:
 * - x, y: The pointer's offset; see grid_inventory_pointer_params().
 */
/proc/grid_inventory_right_params(x, y)
	return "button=right;right=1;screen-loc=[round(x / 32)]:[x % 32],[round(y / 32)]:[y % 32]"

/**
 * Returns the first cell of a panel that shows an item, or null.
 *
 * Arguments:
 * - panel: The panel.
 * - item: The item.
 */
/proc/grid_inventory_item_cell(datum/storage_interface/grid/panel, obj/item/item)
	for(var/atom/movable/screen/grid_inventory/cell as anything in panel.grid_cells)
		if(cell.item == item)
			return cell

/**
 * Returns the glyph names of a menu's rows, top to bottom, as text, or "" without a menu.
 *
 * Arguments:
 * - menu: The menu, or null.
 */
/proc/grid_inventory_menu_glyphs(atom/movable/screen/grid_inventory_menu/menu)
	var/list/glyphs = list()
	for(var/atom/movable/screen/grid_inventory_menu_row/row as anything in menu?.rows)
		glyphs += row.glyph
	return jointext(glyphs, " ")

/**
 * Returns a row of the session's open menu, or of its open submenu.
 *
 * Arguments:
 * - session: The viewer's session.
 * - index: The row, from the top.
 * - submenu: Whether to take the row from the open submenu.
 */
/proc/grid_inventory_menu_row(datum/grid_inventory_session/session, index, submenu = FALSE)
	var/atom/movable/screen/grid_inventory_menu/menu = submenu ? session.menu.submenu : session.menu
	return menu.rows[index]

/**
 * Returns the check marks of a session's open submenu, top to bottom, as text: "x" for a checked row and "-" for any
 * other, or "" without a submenu.
 *
 * Arguments:
 * - session: The viewer's session.
 */
/proc/grid_inventory_dock_checks(datum/grid_inventory_session/session)
	var/list/checks = list()
	for(var/atom/movable/screen/grid_inventory_menu_row/row as anything in session.menu?.submenu?.rows)
		checks += row.checked ? "x" : "-"
	return jointext(checks, "")

/// Docks keep 8 pixels apart. A side dock's column counts a bottom dock panel within 8 pixels of it, as well as one under
/// it, so a left column beside the bottom dock's first panel ends 8 pixels above that panel's top.
/datum/unit_test/grid_inventory_dock_gap/Run()
	// Buttons along the top edge from 32 to 352 put the left dock's top at 444. A box docked on the bottom at 144,80 ends
	// at 184, and a 104-pixel left column, from 40 to 144, stands right beside it, so the column ends at 192. A box and a
	// wallet fit, with their bottoms at 340 and 252, but a 104x56 panel, whose bottom would be at 188, starts a second
	// column at 152, with its top at 444.
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/hud/hud = grid_inventory_bare_hud(user)
	for(var/column in 0 to 9)
		grid_inventory_hud_button(hud, "WEST+[column],NORTH-1")
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/bottom_box = grid_inventory_open_panel(session, user, /obj/item/storage/box)
	var/list/left_panels = list(
		grid_inventory_open_panel(session, user, /obj/item/storage/box),
		grid_inventory_open_panel(session, user, /obj/item/storage/grid_inventory_wallet_fixture),
		grid_inventory_open_panel(session, user, /obj/item/storage/grid_inventory_click_fixture),
	)
	for(var/index in 1 to length(left_panels))
		session.dock_panel(left_panels[index], index, "left")
	var/list/spots = list()
	for(var/datum/storage_interface/grid/panel as anything in left_panels)
		spots += "[panel.position_x],[panel.position_y]"
	var/placed = jointext(spots, " ")
	TEST_ASSERT(placed == "40,340 40,252 152,388" && bottom_box.position_x == 144 && bottom_box.position_y == 80, "Beside a box docked on the bottom at [bottom_box.position_x],[bottom_box.position_y], a box, a wallet and a 104x56 panel docked Left are at [placed], not at 40,340 40,252 and 152,388, 8 pixels clear of it")

/// Top right keeps 8 pixels clear of the left dock, which is planned before it. In a view 288 pixels wide, a box docked
/// Left stands at 40,400, and five boxes docked Top right fill a column at 208. The fifth's column would stand over the
/// left dock's box, so it overflows, still docked, to the nearest spot that covers no other panel, 96,288.
/datum/unit_test/grid_inventory_side_docks_apart/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/left_box = grid_inventory_open_panel(session, user, /obj/item/storage/box)
	var/list/right_boxes = list()
	for(var/index in 1 to 5)
		right_boxes += grid_inventory_open_panel(session, user, /obj/item/storage/box)
	// The world's view cannot change, so a client whose view is 9 tiles wide stands in.
	var/datum/client_interface/mock = allocate(__IMPLIED_TYPE__)
	mock.view = "9x15"
	session.viewer_client = mock
	session.dock_panel(left_box, 1, "left")
	for(var/index in 1 to 5)
		session.dock_panel(right_boxes[index], index, "top_right")
	session.viewer_client = null
	var/list/spots = list()
	for(var/datum/storage_interface/grid/panel as anything in right_boxes)
		spots += "[panel.position_x],[panel.position_y]"
	var/placed = jointext(spots, " ")
	var/datum/storage_interface/grid/fifth = right_boxes[5]
	TEST_ASSERT(placed == "208,400 208,288 208,176 208,64 96,288" && session.dock_side_of(fifth) == "top_right" && left_box.position_x == 40 && left_box.position_y == 400, "Beside a box docked Left at [left_box.position_x],[left_box.position_y], five boxes docked Top right in a 288-pixel view are at [placed], the fifth [session.dock_side_of(fifth) || "floating"], not at 208,400 208,288 208,176 208,64 and 96,288, the fifth overflowed but docked Top right")

/// The session's right-click menu: rows of a glyph and a label, 18 pixels tall, 2 pixels inside a 1-pixel border, drawn
/// in the panel's palette, which opens with its top-left at the pointer and flips to stay in view. Hovering a row fills
/// it with the accent, at the panel hover's alpha, and hovering a submenu row opens its submenu beside it. Clicking an
/// action row runs it once and closes the menu. A press outside it, its panel closing, a HUD refresh, a view change, a
/// style change or the session ending closes it, and a new menu replaces the old.
/datum/unit_test/grid_inventory_menu
	/// How many times the menu's action rows ran.
	var/picks = 0

/// Counts a pick of one of the menu's action rows.
/datum/unit_test/grid_inventory_menu/proc/count_pick()
	picks++

/datum/unit_test/grid_inventory_menu/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/panel = grid_inventory_open_panel(session, user, /obj/item/storage/box)
	// Another panel keeps the session open when the first closes.
	grid_inventory_open_panel(session, user, /obj/item/storage/box)
	var/list/entries = list(
		list("label" = "Pin", "glyph" = "pin", "action" = CALLBACK(src, PROC_REF(count_pick))),
		list("label" = "Dock", "glyph" = "gear", "action" = list(
			list("label" = "Bottom", "action" = CALLBACK(src, PROC_REF(count_pick)), "checked" = TRUE),
			list("label" = "Left", "action" = CALLBACK(src, PROC_REF(count_pick))),
		)),
		list("label" = "Close this very long label", "glyph" = "close", "action" = CALLBACK(src, PROC_REF(count_pick))),
	)
	var/midnight = 'icons/hud/screen_midnight.dmi'
	// Opened at 200,300. Three 18-pixel rows, 2 pixels of padding and a 1-pixel border make it 60 tall, from 241 to 300,
	// with row tops at 297, 279 and 261. The longest label, 26 characters at 6 pixels, with 3 pixels of border and padding
	// each side, the 16-pixel glyph, a 4-pixel gap and the 12-pixel arrow column, makes it 194 wide, from 200 to 393.
	session.open_menu(entries, list(200, 300), midnight, panel)
	var/atom/movable/screen/grid_inventory_menu/menu = session.menu
	TEST_ASSERT(length(menu?.rows) == 3, "Opening a menu of three entries showed [length(menu?.rows)] rows")
	TEST_ASSERT(menu.left == 200 && menu.right == 393 && menu.top == 300 && menu.bottom == 241, "A menu of three rows opened at 200,300 spans [menu.left] to [menu.right] and [menu.bottom] to [menu.top], not 200 to 393 and 241 to 300")
	var/list/tops = list()
	for(var/atom/movable/screen/grid_inventory_menu_row/row as anything in menu.rows)
		tops += row.top
	TEST_ASSERT(jointext(tops, ",") == "297,279,261", "A menu opened at 200,300 has its rows' tops at [jointext(tops, ",")], not 297,279,261")
	// Midnight's palette: the border, the background, the text for labels and glyphs, and when a row is hovered, the
	// accent at the panel hover's alpha, 30. A row is 188 wide and 18 tall; its glyph stands at its left, 1 pixel up.
	var/list/palette = grid_inventory_theme(midnight)
	var/icon/frame = icon(menu.icon)
	var/atom/movable/screen/grid_inventory_menu_row/pin_row = menu.rows[1]
	var/atom/movable/screen/grid_inventory_menu_row/close_row = menu.rows[3]
	var/icon/close_icon = icon(close_row.icon)
	TEST_ASSERT(frame.GetPixel(1, 1) == palette["border"] && frame.GetPixel(2, 2) == palette["background"] && findtext(pin_row.maptext, palette["text"]) && close_icon.GetPixel(4, 5) == palette["text"], "A Midnight menu's border, background, label or close glyph is not Midnight's border, background and text")
	grid_inventory_hover_as(user, pin_row)
	var/icon/hovered_icon = icon(pin_row.icon)
	TEST_ASSERT(pin_row.hovered && hovered_icon.GetPixel(188, 1) == "[palette["accent"]]30", "Hovering a Midnight menu row filled it with [hovered_icon.GetPixel(188, 1)], not Midnight's accent at the hover alpha")
	// The Dock row's submenu opens beside it: its left 1 pixel past the menu's right, its first row level with the Dock
	// row. Only one submenu shows, and hovering another row closes it.
	var/atom/movable/screen/grid_inventory_menu_row/dock_row = menu.rows[2]
	grid_inventory_hover_as(user, dock_row)
	var/atom/movable/screen/grid_inventory_menu/submenu = menu.submenu
	TEST_ASSERT(length(submenu?.rows) == 2 && submenu.left == 394 && submenu.top == 282, "Hovering the Dock row opened [submenu ? "a submenu of [length(submenu.rows)] rows at [submenu.left],[submenu.top]" : "no submenu"], not one of 2 rows with its top-left at 394,282")
	var/atom/movable/screen/grid_inventory_menu_row/bottom_row = submenu.rows[1]
	TEST_ASSERT(bottom_row.checked, "The submenu's checked entry is not checked")
	grid_inventory_hover_as(user, pin_row)
	TEST_ASSERT(isnull(menu.submenu) && QDELETED(submenu), "Hovering another row left the Dock row's submenu open")
	// Operative's palette, whose text is grey.
	var/operative = 'icons/hud/screen_operative.dmi'
	session.open_menu(entries, list(200, 300), operative, panel)
	palette = grid_inventory_theme(operative)
	menu = session.menu
	frame = icon(menu.icon)
	pin_row = menu.rows[1]
	close_row = menu.rows[3]
	close_icon = icon(close_row.icon)
	grid_inventory_hover_as(user, pin_row)
	hovered_icon = icon(pin_row.icon)
	TEST_ASSERT(frame.GetPixel(1, 1) == palette["border"] && frame.GetPixel(2, 2) == palette["background"] && findtext(pin_row.maptext, palette["text"]) && close_icon.GetPixel(4, 5) == palette["text"] && hovered_icon.GetPixel(188, 1) == "[palette["accent"]]30", "An Operative menu is not drawn in Operative's border, background, text and accent")
	// At the view's top-right corner, 512,512, it flips left: its top-right at the pointer, from 319 to 512 and 453 to
	// 512. Its submenu, with no room to the right, opens to its left, ending at 318.
	session.open_menu(entries, list(512, 512), midnight, panel)
	menu = session.menu
	TEST_ASSERT(menu.left == 319 && menu.right == 512 && menu.top == 512 && menu.bottom == 453, "A menu opened at the view's top-right corner spans [menu.left] to [menu.right] and [menu.bottom] to [menu.top], not 319 to 512 and 453 to 512")
	grid_inventory_hover_as(user, menu.rows[2])
	TEST_ASSERT(menu.submenu?.right == 318, "A submenu with no room right of its menu ends at [menu.submenu?.right], not 318, left of the menu")
	// Clicking an action row runs it once, then closes the menu.
	grid_inventory_click_as(user, menu.rows[1], "button=left;left=1")
	TEST_ASSERT(picks == 1 && isnull(session.menu) && QDELETED(menu), "Clicking an action row ran it [picks] times and left the menu [session.menu ? "open" : "closed"], not once and closed")
	// A second menu replaces the first.
	session.open_menu(entries, list(200, 300), midnight, panel)
	var/atom/movable/screen/grid_inventory_menu/first = session.menu
	session.open_menu(entries, list(250, 350), midnight, panel)
	TEST_ASSERT(session.menu && session.menu != first && QDELETED(first), "A second menu did not replace the first")
	// A press outside it closes it.
	session.mouse_down(null, run_loc_floor_bottom_left, null, null, "button=left;left=1")
	TEST_ASSERT(isnull(session.menu), "A press outside the menu left it open")
	// So do its panel closing, a HUD refresh, a view change and a style change.
	session.open_menu(entries, list(200, 300), midnight, panel)
	panel.parent_storage.hide_contents(user)
	TEST_ASSERT(isnull(session.menu), "Closing the menu's panel left it open")
	session.open_menu(entries, list(200, 300), midnight)
	SEND_SIGNAL(user, COMSIG_MOB_HUD_REFRESHED, null)
	TEST_ASSERT(isnull(session.menu), "A HUD refresh left the menu open")
	session.open_menu(entries, list(200, 300), midnight)
	session.view_changed()
	TEST_ASSERT(isnull(session.menu), "A view change left the menu open")
	session.open_menu(entries, list(200, 300), midnight)
	session.update_ui_style('icons/hud/screen_retro.dmi')
	TEST_ASSERT(isnull(session.menu), "A HUD style change left the menu open")
	// The session ending deletes it.
	session.open_menu(entries, list(200, 300), midnight)
	menu = session.menu
	qdel(session)
	TEST_ASSERT(QDELETED(menu), "The session ending left its menu")

/// Right-clicking a panel's title bar, its frame or a header button opens the panel menu at the pointer, in place of the
/// object's usual right-click: Pin, Dock and Close. Dock's submenu checks the panel's side, and Left docks it on the left
/// and records the side. Pin pins it, and the entry then reads Unpin. Close closes the panel.
/datum/unit_test/grid_inventory_panel_menu/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/obj/item/storage/box/box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage_interface/grid/panel = grid_inventory_show_panel(session, user, box)
	// Another panel keeps the session open when the first closes.
	grid_inventory_open_panel(session, user, /obj/item/storage/box)
	grid_inventory_click_as(user, panel.titlebar, grid_inventory_right_params(200, 170))
	TEST_ASSERT(grid_inventory_menu_glyphs(session.menu) == "pin gear close", "Right-clicking a panel's title bar opened a menu of [grid_inventory_menu_glyphs(session.menu) || "nothing"], not pin, gear and close")
	TEST_ASSERT(session.menu.left == 200 && session.menu.top == 170, "The panel menu opened at [session.menu.left],[session.menu.top], not at the pointer, 200,170")
	// Dock's submenu: Bottom, Left, Top right, Bottom right and Don't dock, in that order, with Bottom, the panel's side,
	// checked. Left docks it there.
	grid_inventory_hover_as(user, grid_inventory_menu_row(session, 2))
	var/list/labels = list()
	var/list/checks = list()
	for(var/atom/movable/screen/grid_inventory_menu_row/row as anything in session.menu.submenu?.rows)
		labels += row.label
		checks += row.checked ? "x" : "-"
	TEST_ASSERT(jointext(labels, ", ") == "Bottom, Left, Top right, Bottom right, Don't dock", "The Dock submenu offers [jointext(labels, ", ") || "nothing"], not Bottom, Left, Top right, Bottom right and Don't dock")
	TEST_ASSERT(jointext(checks, "") == "x----", "The Dock submenu of a panel docked Bottom checks [jointext(checks, "")], not x----")
	grid_inventory_click_as(user, grid_inventory_menu_row(session, 2, submenu = TRUE), "button=left;left=1")
	TEST_ASSERT(session.dock_side_of(panel) == "left" && session.memory.dock_side(box) == "left" && isnull(session.menu), "Dock, Left left the panel [session.dock_side_of(panel) || "floating"] with its side recorded as [session.memory.dock_side(box) || "nothing"], not docked Left and recorded Left, with the menu closed")
	// The frame and every header button open the same menu. The close button does not close the panel.
	for(var/atom/movable/screen/grid_inventory/element as anything in list(panel.frame, panel.close_button, panel.sort_button))
		session.close_menu()
		grid_inventory_click_as(user, element, grid_inventory_right_params(100, 400))
		if(grid_inventory_menu_glyphs(session.menu) != "pin gear close")
			TEST_FAIL("Right-clicking the panel's [element.action || "unnamed"] element opened a menu of [grid_inventory_menu_glyphs(session.menu) || "nothing"], not pin, gear and close")
	TEST_ASSERT(session.panels[box.atom_storage] == panel, "Right-clicking the close button closed the panel")
	// Pin pins it, and the entry then reads Unpin.
	grid_inventory_click_as(user, grid_inventory_menu_row(session, 1), "button=left;left=1")
	grid_inventory_click_as(user, panel.titlebar, grid_inventory_right_params(100, 400))
	var/atom/movable/screen/grid_inventory_menu_row/pin_row = grid_inventory_menu_row(session, 1)
	TEST_ASSERT(panel.pinned && pin_row.label == "Unpin", "Pin left the panel [panel.pinned ? "pinned" : "unpinned"], and its entry reads [pin_row.label], not Unpin")
	// Close closes it.
	grid_inventory_click_as(user, grid_inventory_menu_row(session, 3), "button=left;left=1")
	TEST_ASSERT(isnull(session.panels[box.atom_storage]), "Close left the panel open")

/// A pinned panel stays where its player pinned it for the round. It leaves every dock, and the dock flows around it:
/// the other panels keep their slots while it is open, and close up when it closes. Opened again, it is at its pin.
/// No reflow, other panel's placement or view change moves it, beyond keeping it in view, which never changes the pin.
/// Its own title drag shows no markers and floats it at the release, moving the pin and recording no dock side.
/// Unpinning leaves it floating where it is.
/datum/unit_test/grid_inventory_pins/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/obj/item/storage/box/pinned_box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage_interface/grid/pinned = grid_inventory_show_panel(session, user, pinned_box)
	var/datum/storage_interface/grid/second = grid_inventory_open_panel(session, user, /obj/item/storage/box)
	var/datum/storage_interface/grid/third = grid_inventory_open_panel(session, user, /obj/item/storage/box)
	// Pinning the first of three docked boxes, at 144,80, takes it out of the dock. The dock flows around it, so the other
	// two keep their slots, at 256 and 368.
	session.pin_panel(pinned)
	TEST_ASSERT(pinned.pinned && !session.dock_side_of(pinned) && pinned.position_x == 144 && pinned.position_y == 80 && json_encode(session.memory.pin(pinned_box)) == json_encode(list(144, 80)), "Pinning the first docked box left it [pinned.pinned ? "pinned" : "unpinned"] and [session.dock_side_of(pinned) || "floating"] at [pinned.position_x],[pinned.position_y] with its pin at [json_encode(session.memory.pin(pinned_box))], not pinned out of the dock at 144,80")
	TEST_ASSERT(second.position_x == 256 && third.position_x == 368, "Pinning the first docked box moved the others to [second.position_x] and [third.position_x], not kept them at 256 and 368 around it")
	// Closed, it leaves the dock free to close up, to 144 and 256.
	pinned_box.atom_storage.hide_contents(user)
	TEST_ASSERT(second.position_x == 144 && third.position_x == 256, "Closing the pinned box left the dock at [second.position_x] and [third.position_x], not closed up to 144 and 256")
	// Opened again, it is at its pin, and the dock flows around it once more.
	pinned = grid_inventory_show_panel(session, user, pinned_box)
	TEST_ASSERT(pinned.pinned && !session.dock_side_of(pinned) && pinned.position_x == 144 && pinned.position_y == 80 && second.position_x == 256 && third.position_x == 368, "The pinned box opened again [session.dock_side_of(pinned) || "floating"] at [pinned.position_x],[pinned.position_y], with the dock at [second.position_x] and [third.position_x], not at its pin, 144,80, with the dock at 256 and 368")
	// A reflow, and another panel's placement preferring its spot, leave it where it is.
	session.layout_dock()
	var/datum/storage_interface/grid/floating = grid_inventory_open_panel(session, user, /obj/item/storage/box)
	session.undock(floating)
	session.place_panel(floating, preferred_x = 144, preferred_y = 80)
	TEST_ASSERT(pinned.position_x == 144 && pinned.position_y == 80 && (floating.position_x != 144 || floating.position_y != 80), "A reflow and another panel's placement left the pinned box at [pinned.position_x],[pinned.position_y] and the other at [floating.position_x],[floating.position_y], not the pinned box at 144,80 and the other elsewhere")
	// Its title drag shows no markers. Held by its title bar's centre, 42,91, and released at 300,400 with Ctrl, it floats
	// at 258,309, and the pin moves there. No dock side is recorded.
	grid_inventory_press_title(session, pinned)
	grid_inventory_drag_title(session, pinned, 300, 400)
	TEST_ASSERT(!length(session.dock_markers) && !length(session.side_markers) && isnull(session.lit_marker), "A pinned panel's title drag showed landing markers")
	grid_inventory_release_title(session, pinned, 300, 400, "ctrl=1;")
	TEST_ASSERT(pinned.pinned && pinned.position_x == 258 && pinned.position_y == 309 && json_encode(session.memory.pin(pinned_box)) == json_encode(list(258, 309)) && isnull(session.memory.dock_side(pinned_box)), "A pinned panel dropped at 300,400 is at [pinned.position_x],[pinned.position_y], pinned at [json_encode(session.memory.pin(pinned_box))] with its side recorded as [session.memory.dock_side(pinned_box) || "nothing"], not pinned and floating at 258,309, with no side recorded")
	// Unpinned, it stays where it is, floating, and its side is recorded as floating.
	session.unpin_panel(pinned)
	TEST_ASSERT(!pinned.pinned && isnull(session.memory.pin(pinned_box)) && !session.dock_side_of(pinned) && pinned.position_x == 258 && pinned.position_y == 309 && session.memory.dock_side(pinned_box) == "none", "Unpinning left the box [pinned.pinned ? "pinned" : "unpinned"] and [session.dock_side_of(pinned) || "floating"] at [pinned.position_x],[pinned.position_y] with its side recorded as [session.memory.dock_side(pinned_box) || "nothing"], not unpinned and floating where it was, recorded as floating")
	// A pin beyond the view, as one made before the view shrank, opens clamped into view, 104 pixels short of its right
	// edge, at 408. So does a view change, and neither changes the pin.
	session.pin_panel(pinned)
	session.memory.set_pin(pinned_box, list(600, 309))
	pinned_box.atom_storage.hide_contents(user)
	pinned = grid_inventory_show_panel(session, user, pinned_box)
	TEST_ASSERT(pinned.position_x == 408 && pinned.position_y == 309 && json_encode(session.memory.pin(pinned_box)) == json_encode(list(600, 309)), "A box pinned at 600,309 opened at [pinned.position_x],[pinned.position_y] with its pin at [json_encode(session.memory.pin(pinned_box))], not clamped to 408,309 with its pin unchanged")
	pinned.position_x = 600
	session.view_changed()
	TEST_ASSERT(pinned.position_x == 408 && json_encode(session.memory.pin(pinned_box)) == json_encode(list(600, 309)), "A view change left the pinned box at x [pinned.position_x] with its pin at [json_encode(session.memory.pin(pinned_box))], not clamped to 408 with its pin unchanged")

/// Right-clicking an item's cell opens the item menu in place of the old right-click: Put in hand, Open or Close
/// storage for a container, Examine and Point. Put in hand takes the item into the active hand, but does nothing with
/// both hands full, or once the item has left the storage. Open storage opens a container as a right-click did, and the
/// entry then reads Close storage, which closes it. Examine and Point reach the viewer's examine and point handling, and
/// pointing at an item on the viewer, even nested, shows the point bubble.
/datum/unit_test/grid_inventory_item_menu
	/// What the viewer last examined.
	var/atom/examined
	/// What the viewer last pointed at.
	var/atom/pointed

/// Records what the viewer examined.
/datum/unit_test/grid_inventory_item_menu/proc/on_examinate(datum/source, atom/target)
	SIGNAL_HANDLER
	examined = target

/// Records what the viewer pointed at.
/datum/unit_test/grid_inventory_item_menu/proc/on_pointed(datum/source, atom/target)
	SIGNAL_HANDLER
	pointed = target

/datum/unit_test/grid_inventory_item_menu/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	bag.atom_storage.enable_grid()
	var/obj/item/storage/grid_inventory_click_fixture/container = allocate(__IMPLIED_TYPE__, bag)
	var/obj/item/crowbar/crowbar = allocate(__IMPLIED_TYPE__, bag)
	var/obj/item/wrench/wrench = allocate(__IMPLIED_TYPE__, bag)
	var/obj/item/screwdriver/screwdriver = allocate(__IMPLIED_TYPE__, bag)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/panel = grid_inventory_show_panel(session, user, bag)
	var/right_click = grid_inventory_right_params(200, 150)
	var/left_click = "button=left;left=1"
	// A container gets four rows, and a crowbar three.
	grid_inventory_click_as(user, grid_inventory_item_cell(panel, container), right_click)
	TEST_ASSERT(grid_inventory_menu_glyphs(session.menu) == "hand open eye point", "Right-clicking a container's cell opened a menu of [grid_inventory_menu_glyphs(session.menu) || "nothing"], not hand, open, eye and point")
	grid_inventory_click_as(user, grid_inventory_item_cell(panel, crowbar), right_click)
	TEST_ASSERT(grid_inventory_menu_glyphs(session.menu) == "hand eye point", "Right-clicking a crowbar's cell opened a menu of [grid_inventory_menu_glyphs(session.menu) || "nothing"], not hand, eye and point")
	// Put in hand takes the crowbar into the active hand.
	grid_inventory_click_as(user, grid_inventory_menu_row(session, 1), left_click)
	TEST_ASSERT(user.get_active_held_item() == crowbar, "Put in hand left the crowbar in [crowbar.loc], not the active hand")
	// With both hands full, it leaves the wrench where it is.
	var/obj/item/filler = allocate(/obj/item, run_loc_floor_bottom_left)
	user.put_in_hands(filler)
	grid_inventory_click_as(user, grid_inventory_item_cell(panel, wrench), right_click)
	grid_inventory_click_as(user, grid_inventory_menu_row(session, 1), left_click)
	TEST_ASSERT(wrench.loc == bag && user.get_active_held_item() == crowbar && user.is_holding(filler), "Put in hand with both hands full moved the wrench to [wrench.loc] or a held item")
	// Open storage opens the container as a right-click did. With its panel open, the entry reads Close storage, which
	// closes it.
	var/datum/storage/grid_inventory_click_fixture/fixture_storage = container.atom_storage
	grid_inventory_click_as(user, grid_inventory_item_cell(panel, container), right_click)
	grid_inventory_click_as(user, grid_inventory_menu_row(session, 2), left_click)
	TEST_ASSERT_EQUAL(fixture_storage.open_requests, 1, "Open storage did not open the container")
	var/datum/storage_interface/grid/nested = allocate(/datum/storage_interface/grid, 'icons/hud/screen_midnight.dmi', fixture_storage, user)
	session.add_panel(fixture_storage, nested)
	grid_inventory_click_as(user, grid_inventory_item_cell(panel, container), right_click)
	var/atom/movable/screen/grid_inventory_menu_row/storage_row = grid_inventory_menu_row(session, 2)
	TEST_ASSERT(storage_row.label == "Close storage", "With the container's panel open, its storage entry reads [storage_row.label], not Close storage")
	grid_inventory_click_as(user, storage_row, left_click)
	TEST_ASSERT_NULL(session.panels[fixture_storage], "Close storage left the container's panel open")
	// Examine and Point reach the viewer's examine and point handling.
	RegisterSignal(user, COMSIG_MOB_EXAMINATE, PROC_REF(on_examinate))
	RegisterSignal(user, COMSIG_MOVABLE_POINTED, PROC_REF(on_pointed))
	grid_inventory_click_as(user, grid_inventory_item_cell(panel, screwdriver), right_click)
	grid_inventory_click_as(user, grid_inventory_menu_row(session, 2), left_click)
	TEST_ASSERT_EQUAL(examined, screwdriver, "Examine did not examine the screwdriver")
	grid_inventory_click_as(user, grid_inventory_item_cell(panel, screwdriver), right_click)
	grid_inventory_click_as(user, grid_inventory_menu_row(session, 3), left_click)
	TEST_ASSERT_EQUAL(pointed, screwdriver, "Point did not point at the screwdriver")
	// A wrench taken out while its menu is open is not taken into a hand.
	user.dropItemToGround(filler)
	grid_inventory_click_as(user, grid_inventory_item_cell(panel, wrench), right_click)
	wrench.forceMove(run_loc_floor_bottom_left)
	grid_inventory_click_as(user, grid_inventory_menu_row(session, 1), left_click)
	TEST_ASSERT(!user.is_holding(wrench) && wrench.loc == run_loc_floor_bottom_left, "Put in hand took a wrench that had left the storage")
	// Pointing at the screwdriver, nested in the bag in the viewer's hand, shows the point bubble over the viewer.
	user.put_in_hands(bag)
	var/bubbles = LAZYLEN(user.update_overlays_on_z)
	grid_inventory_click_as(user, grid_inventory_item_cell(panel, screwdriver), right_click)
	grid_inventory_click_as(user, grid_inventory_menu_row(session, 3), left_click)
	TEST_ASSERT(LAZYLEN(user.update_overlays_on_z) > bubbles, "Pointing at an item nested in a held bag showed no point bubble")

/// Server cost of a panel's right-click menu: opening it, as a right-click on its title bar does, then closing it, and a
/// hover repaint, as the pointer moves from one row to another. Each average must stay within a budget at least five
/// times its local measurement, so CI noise does not fail it. Network traffic and client rendering are not measured.
/datum/unit_test/grid_inventory_menu_benchmark/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/panel = grid_inventory_open_panel(session, user, /obj/item/storage/box)
	var/params = grid_inventory_right_params(200, 300)
	var/start = TICK_USAGE_REAL
	for(var/index in 1 to 200)
		panel.open_panel_menu(params)
		session.close_menu()
	var/open_average = TICK_USAGE_TO_MS(start) / 200
	panel.open_panel_menu(params)
	var/list/rows = session.menu?.rows
	TEST_ASSERT_EQUAL(length(rows), 3, "The benchmark's panel menu did not open with its three rows")
	// Hovers alternate between Pin and Close, so each repaints both rows.
	start = TICK_USAGE_REAL
	for(var/index in 1 to 1000)
		session.hover_menu_row(rows[index % 2 ? 1 : 3])
	var/hover_average = TICK_USAGE_TO_MS(start) / 1000
	session.close_menu()
	log_test("Menu benchmark: [round(open_average, 0.001)] ms per panel menu open and close, [round(hover_average * 1000, 0.01)] us per hover repaint")
	// At least five times the local averages of 2026-09-28: 0.348 ms per open and close, and 0.0175 ms per hover repaint.
	var/open_budget = 2
	var/hover_budget = 0.1
	TEST_ASSERT(open_average <= open_budget, "Opening and closing the panel menu took [open_average] ms on average, over its [open_budget] ms budget")
	TEST_ASSERT(hover_average <= hover_budget, "A menu hover repaint took [hover_average] ms on average, over its [hover_budget] ms budget")

/// An item that counts the pickups a plain click starts.
/obj/item/grid_inventory_pickup_fixture
	/// How many times attempt_pickup() ran.
	var/pickups = 0

/obj/item/grid_inventory_pickup_fixture/attempt_pickup(mob/living/user, skip_grav = FALSE)
	pickups++
	return ..()

/// The item menu's Put in hand is a plain click's pickup. With the active hand empty, it is attempt_pickup() itself. With
/// only the other hand free, the item lands there, after the delay heavy gravity gives a click's pickup. With both hands
/// full, nothing moves.
/datum/unit_test/grid_inventory_put_in_hand/Run()
	// The slow dummy's do_afters take a tenth of their time, where the plain one's are instant.
	var/mob/living/carbon/human/consistent/slow/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	bag.atom_storage.enable_grid()
	var/obj/item/grid_inventory_pickup_fixture/fixture = allocate(__IMPLIED_TYPE__, bag)
	var/obj/item/crowbar/crowbar = allocate(__IMPLIED_TYPE__, bag)
	var/obj/item/wrench/wrench = allocate(__IMPLIED_TYPE__, bag)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/panel = grid_inventory_show_panel(session, user, bag)
	var/right_click = grid_inventory_right_params(200, 150)
	var/left_click = "button=left;left=1"
	// With the active hand empty, it is a plain click's pickup.
	grid_inventory_click_as(user, grid_inventory_item_cell(panel, fixture), right_click)
	grid_inventory_click_as(user, grid_inventory_menu_row(session, 1), left_click)
	TEST_ASSERT(fixture.pickups == 1 && user.get_active_held_item() == fixture, "Put in hand with the active hand empty ran attempt_pickup() [fixture.pickups] times and left the item in [fixture.loc], not once, into the active hand")
	// With the active hand full, the crowbar lands in the other.
	grid_inventory_click_as(user, grid_inventory_item_cell(panel, crowbar), right_click)
	grid_inventory_click_as(user, grid_inventory_menu_row(session, 1), left_click)
	TEST_ASSERT(user.get_inactive_held_item() == crowbar && user.get_active_held_item() == fixture, "Put in hand with the active hand full left the crowbar in [crowbar.loc], not the other hand")
	// With both hands full, the wrench stays where it is.
	grid_inventory_click_as(user, grid_inventory_item_cell(panel, wrench), right_click)
	grid_inventory_click_as(user, grid_inventory_menu_row(session, 1), left_click)
	TEST_ASSERT(wrench.loc == bag && user.get_active_held_item() == fixture && user.get_inactive_held_item() == crowbar, "Put in hand with both hands full moved the wrench to [wrench.loc] or a held item")
	// Heavy gravity delays a click's pickup 3 seconds for each unit of gravity past standard, so under 1.5 the other
	// hand's pickup takes 1.5 seconds, scaled by the dummy's action speed.
	user.dropItemToGround(crowbar)
	user.AddElement(/datum/element/forced_gravity, 1.5)
	var/started = world.time
	INVOKE_ASYNC(panel, TYPE_PROC_REF(/datum/storage_interface/grid, take_to_hand), WEAKREF(wrench))
	TEST_ASSERT(wrench.loc == bag, "Under heavy gravity, Put in hand took the wrench at once")
	var/deadline = world.time + 5 SECONDS
	while(!user.is_holding(wrench) && world.time < deadline)
		sleep(world.tick_lag)
	user.RemoveElement(/datum/element/forced_gravity, 1.5)
	var/delay = 1.5 SECONDS * user.cached_multiplicative_actions_slowdown
	TEST_ASSERT(user.get_inactive_held_item() == wrench && world.time - started >= delay, "Under heavy gravity, Put in hand left the wrench in [wrench.loc] after [world.time - started] deciseconds, not in the other hand after at least [delay]")

/**
 * Returns a grid's layout as text: each placed item as "type@x,y,rotated", sorted, then how many items overflow.
 * Identical items read the same, so two layouts compare whatever order their items arrived in.
 *
 * Arguments:
 * - storage: The grid's storage.
 */
/proc/grid_inventory_layout_text(datum/storage/storage)
	var/list/entries = list()
	for(var/obj/item/item, placement_entry in storage.placements)
		var/datum/grid_placement/placement = placement_entry
		entries += "[item.type]@[placement.x],[placement.y],[placement.rotated]"
	sortTim(entries, GLOBAL_PROC_REF(cmp_text_asc))
	return "[jointext(entries, " ")], [length(storage.overflow)] overflowing"

/**
 * Returns the layout the auto-sort planner gives a grid's items, placed and overflowing, as grid_inventory_layout_text()
 * writes it, or null when nothing packs them all. The grid does not change.
 *
 * Arguments:
 * - storage: The grid's storage.
 */
/proc/grid_inventory_planned_text(datum/storage/storage)
	var/list/items = list()
	for(var/obj/item/item as anything in storage.placements)
		items += item
	items += storage.overflow
	var/list/layout = storage.plan_grid_layout(items)
	if(!layout)
		return null
	var/list/entries = list()
	for(var/obj/item/item, placement_entry in layout)
		var/datum/grid_placement/placement = placement_entry
		entries += "[item.type]@[placement.x],[placement.y],[placement.rotated]"
	QDEL_LIST_ASSOC_VAL(layout)
	sortTim(entries, GLOBAL_PROC_REF(cmp_text_asc))
	return "[jointext(entries, " ")], 0 overflowing"

/// Organize sorts a grid once a do_after ends: a second, and a fifth of a second for each item, at most six. Moving, or
/// moving the container, cancels it and leaves the grid as it was, and a second Organize while the first runs starts
/// nothing. The sort packs what the grid holds when the wait ends, an item put in meanwhile included. When nothing
/// packs it all, the grid stays as it was. Someone out of reach can't organize it.
/datum/unit_test/grid_inventory_organize
	/// What the organize_grid() that organize() started returned, or null while it runs.
	var/organize_result

/**
 * Organizes a grid as a user and keeps what it returns, for a test that starts it with INVOKE_ASYNC.
 *
 * Arguments:
 * - storage: The grid's storage.
 * - user: The mob organizing.
 */
/datum/unit_test/grid_inventory_organize/proc/organize(datum/storage/storage, mob/user)
	organize_result = null
	organize_result = storage.organize_grid(user)

/// Waits up to eight seconds for the organize that organize() started to end.
/datum/unit_test/grid_inventory_organize/proc/await_organize()
	var/deadline = world.time + 8 SECONDS
	while(isnull(organize_result) && world.time < deadline)
		sleep(world.tick_lag)

/**
 * Puts a grid's two sample lighters at 3,2 and 6,2, out of the planner's layout, which leaves no 3x3 gap in a 7x4 grid.
 *
 * Arguments:
 * - storage: The grid's storage.
 */
/datum/unit_test/grid_inventory_organize/proc/scatter(datum/storage/storage)
	var/list/columns = list(3, 6)
	for(var/obj/item/lighter/grid_sample/lighter in storage.real_location)
		storage.commit_placement(lighter, storage.make_placement(lighter, columns[1], 2, 0))
		columns.Cut(1, 2)

/datum/unit_test/grid_inventory_organize/Run()
	TEST_ASSERT(grid_inventory_organize_time(1) == 1.2 SECONDS && grid_inventory_organize_time(40) == 6 SECONDS, "Organizing takes [grid_inventory_organize_time(1)] deciseconds for 1 item and [grid_inventory_organize_time(40)] for 40, not 12, and the cap of 60")
	// The slow dummy's do_afters take a tenth of their time, where the plain one's are instant.
	var/mob/living/carbon/human/consistent/slow/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	user.active_storage = grid
	for(var/index in 1 to 2)
		allocate(/obj/item/lighter/grid_sample, bag)
	scatter(grid)
	var/scattered = grid_inventory_layout_text(grid)
	TEST_ASSERT(scattered != grid_inventory_planned_text(grid), "The scattered lighters are already in the planner's layout")
	// It sorts once the wait ends, and not before.
	INVOKE_ASYNC(src, PROC_REF(organize), grid, user)
	TEST_ASSERT(isnull(organize_result) && grid_inventory_layout_text(grid) == scattered, "Organize finished or sorted at once, with no wait")
	await_organize()
	TEST_ASSERT(organize_result && grid_inventory_layout_text(grid) == grid_inventory_planned_text(grid), "Organize returned [organize_result] and left the grid as [grid_inventory_layout_text(grid)], not sorted as the planner's [grid_inventory_planned_text(grid)]")
	// Moving cancels it, and the grid stays as it was.
	scatter(grid)
	INVOKE_ASYNC(src, PROC_REF(organize), grid, user)
	user.forceMove(locate(run_loc_floor_bottom_left.x + 1, run_loc_floor_bottom_left.y, run_loc_floor_bottom_left.z))
	await_organize()
	TEST_ASSERT(!isnull(organize_result) && !organize_result && grid_inventory_layout_text(grid) == scattered, "Moving mid-organize returned [organize_result] and left the grid as [grid_inventory_layout_text(grid)], not cancelled with the grid as it was")
	// So does moving the backpack, which the do_after keeps as a target.
	INVOKE_ASYNC(src, PROC_REF(organize), grid, user)
	bag.forceMove(locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y, run_loc_floor_bottom_left.z))
	await_organize()
	TEST_ASSERT(!isnull(organize_result) && !organize_result && grid_inventory_layout_text(grid) == scattered, "Moving the backpack mid-organize returned [organize_result] and left the grid as [grid_inventory_layout_text(grid)], not cancelled with the grid as it was")
	// A second Organize while the first runs returns at once and starts nothing. A kit put in mid-wait, with no room
	// for it, is packed by the final sort.
	INVOKE_ASYNC(src, PROC_REF(organize), grid, user)
	var/started = world.time
	TEST_ASSERT(!grid.organize_grid(user) && world.time == started, "A second Organize while the first ran did not return FALSE at once")
	var/obj/item/storage/medkit/grid_sample/kit = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	kit.forceMove(bag)
	TEST_ASSERT(kit in grid.overflow, "The kit put in mid-organize found room without a sort")
	await_organize()
	TEST_ASSERT(organize_result && grid.placements[kit] && grid_inventory_layout_text(grid) == grid_inventory_planned_text(grid), "An organize with a kit put in mid-wait returned [organize_result] and left the grid as [grid_inventory_layout_text(grid)], not sorted with the kit placed")
	// When nothing packs it all, the grid stays as it was: two 3x3 kits and a 2x2 item never pack into 7x4.
	var/obj/item/storage/backpack/crowded_bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage/crowded = crowded_bag.atom_storage
	crowded.enable_grid()
	for(var/index in 1 to 2)
		allocate(/obj/item/storage/medkit/grid_sample, crowded_bag)
	var/obj/item/square = allocate(/obj/item, run_loc_floor_bottom_left)
	square.storage_footprint = list(2, 2)
	square.forceMove(crowded_bag)
	var/crowded_layout = grid_inventory_layout_text(crowded)
	user.active_storage = crowded
	INVOKE_ASYNC(src, PROC_REF(organize), crowded, user)
	await_organize()
	TEST_ASSERT(!isnull(organize_result) && !organize_result && grid_inventory_layout_text(crowded) == crowded_layout && (square in crowded.overflow), "Organizing a grid that nothing packs returned [organize_result] and left it as [grid_inventory_layout_text(crowded)], not unchanged with the 2x2 item overflowing")
	// Someone out of reach can't organize it.
	user.forceMove(locate(run_loc_floor_bottom_left.x + 5, run_loc_floor_bottom_left.y, run_loc_floor_bottom_left.z))
	started = world.time
	TEST_ASSERT(!crowded.organize_grid(user) && world.time == started, "Someone out of reach organized a grid, or waited to be refused")
	user.active_storage = null

/// A panel's Sort button organizes a player's grid, over Organize's wait, and toggles auto-sort on admin storage as it
/// did, a debug MOD's included, whose storage module turns auto-sort on at install. Others read an organize as the
/// outermost container they can see: a box in a worn backpack reads as the backpack, and a box on the floor as itself.
/datum/unit_test/grid_inventory_organize_button/Run()
	// The slow dummy's do_afters take a tenth of their time, where the plain one's are instant.
	var/mob/living/carbon/human/consistent/slow/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(user.equip_to_slot_if_possible(bag, ITEM_SLOT_BACK), "The fixture could not wear a backpack")
	var/obj/item/storage/box/inner_box = allocate(__IMPLIED_TYPE__, bag)
	var/obj/item/storage/box/floor_box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/atom/inner_seen = inner_box.atom_storage.grid_visible_container()
	var/atom/floor_seen = floor_box.atom_storage.grid_visible_container()
	TEST_ASSERT(inner_seen == bag && floor_seen == floor_box, "A box in a worn backpack reads as [inner_seen || "nothing"] and a box on the floor as [floor_seen || "nothing"], not the backpack and itself")
	// Sort on a player's backpack organizes it: auto-sort stays off, and the grid sorts once Organize's wait ends.
	var/datum/storage/grid = bag.atom_storage
	grid.enable_grid()
	for(var/index in 1 to 2)
		allocate(/obj/item/lighter/grid_sample, bag)
	TEST_ASSERT(grid_inventory_layout_text(grid) != grid_inventory_planned_text(grid), "The worn backpack's first-fit layout is already the planner's")
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/panel = grid_inventory_show_panel(session, user, bag)
	var/left_click = "button=left;left=1"
	var/revision = grid.revision
	var/started = world.time
	grid_inventory_click_as(user, panel.sort_button, left_click)
	TEST_ASSERT(!grid.grid_autosort, "Sort on a player's backpack switched auto-sort on")
	var/deadline = world.time + 8 SECONDS
	while(grid.revision == revision && world.time < deadline)
		sleep(world.tick_lag)
	var/wait = grid_inventory_organize_time(3) * user.cached_multiplicative_actions_slowdown
	TEST_ASSERT(grid_inventory_layout_text(grid) == grid_inventory_planned_text(grid) && world.time - started >= wait, "Sort on a player's backpack left it as [grid_inventory_layout_text(grid)] after [world.time - started] deciseconds, not sorted after Organize's wait of [wait]")
	// Sort on admin storage toggles auto-sort, as it did, and so it does on a debug MOD's storage.
	var/obj/item/storage/belt/utility/admin/full/belt = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	belt.atom_storage.enable_grid()
	var/datum/storage_interface/grid/belt_panel = grid_inventory_show_panel(session, user, belt)
	grid_inventory_click_as(user, belt_panel.sort_button, left_click)
	var/switched_off = !belt.atom_storage.grid_autosort
	grid_inventory_click_as(user, belt_panel.sort_button, left_click)
	TEST_ASSERT(switched_off && belt.atom_storage.grid_autosort, "Sort on an admin belt did not switch its auto-sort off and on again")
	var/obj/item/mod/control/pre_equipped/debug/suit = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	suit.atom_storage.enable_grid()
	var/datum/storage_interface/grid/suit_panel = grid_inventory_show_panel(session, user, suit)
	grid_inventory_click_as(user, suit_panel.sort_button, left_click)
	TEST_ASSERT(!suit.atom_storage.grid_autosort, "Sort on a debug MOD's storage did not switch its auto-sort off")

/// Server cost of reserved areas with a full human HUD: reserved_rects() worked out afresh, as after a view change, and
/// read from its cache, as every dock layout and placement reads it, and place_panel() weighing them for a panel that
/// prefers a spot over the hands. Each average must stay within a budget at least five times its local measurement, so
/// CI noise does not fail it. Network traffic and client rendering are not measured.
/datum/unit_test/grid_inventory_reserved_benchmark/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	user.set_hud_used(new user.hud_type(user))
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/list/rects = session.reserved_rects()
	TEST_ASSERT(length(rects), "A full human HUD reserved nothing")
	// Three docked panels, and a floating box, placed over and over from a spot over the hands.
	for(var/container_type in list(/obj/item/storage/backpack, /obj/item/storage/box, /obj/item/storage/grid_inventory_wallet_fixture))
		grid_inventory_open_panel(session, user, container_type)
	var/datum/storage_interface/grid/floating = grid_inventory_open_panel(session, user, /obj/item/storage/box)
	session.dock_order -= floating
	session.layout_dock()
	var/list/slots = session.plan_dock()
	var/list/first_slot = slots[1]
	var/start = TICK_USAGE_REAL
	for(var/index in 1 to 200)
		session.reserved_cache = null
		session.reserved_rects()
	var/cold_average = TICK_USAGE_TO_MS(start) / 200
	start = TICK_USAGE_REAL
	for(var/index in 1 to 2000)
		session.reserved_rects()
	var/cached_average = TICK_USAGE_TO_MS(start) / 2000
	start = TICK_USAGE_REAL
	for(var/index in 1 to 200)
		session.place_panel(floating, preferred_x = 200, preferred_y = 40)
	var/place_average = TICK_USAGE_TO_MS(start) / 200
	log_test("Reserved benchmark, full human HUD with [length(rects)] rects: [round(cold_average, 0.001)] ms per reserved_rects() worked out, [round(cached_average * 1000, 0.01)] us per cached call, [round(place_average, 0.001)] ms per place_panel() over them; the dock's first slot is [first_slot[1]],[first_slot[2]]")
	// At least five times the local averages of 2026-09-28: 1.098 ms worked out, 0.0046 ms cached, and 1.372 ms per
	// placement.
	var/cold_budget = 6
	var/cached_budget = 0.025
	var/place_budget = 7
	TEST_ASSERT(cold_average <= cold_budget, "Working out the reserved rects took [cold_average] ms on average, over its [cold_budget] ms budget")
	TEST_ASSERT(cached_average <= cached_budget, "A cached reserved_rects() call took [cached_average] ms on average, over its [cached_budget] ms budget")
	TEST_ASSERT(place_average <= place_budget, "place_panel() over the reserved rects took [place_average] ms on average, over its [place_budget] ms budget")

/// A HUD button reserves only what it draws: the visible pixels of its icon state and of each overlay, moved by the
/// overlay's pixel offsets. Panels keep 4 pixels from what a button draws, so the dock stands 4 pixels above a sliver
/// of art, where it stood 8 above the sliver's whole tile. A button that draws nothing reserves its whole tile, since a
/// blank state can turn visible without refreshing the rects.
/datum/unit_test/grid_inventory_visible_rects/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/hud/hud = grid_inventory_bare_hud(user)
	// The sliver draws rows 1 to 10 of its tile. At WEST+3,SOUTH+2, offset 128,96, it reserves 128 to 160 across and 96 to
	// 106 up, where its whole tile reached 128. The standard HUD reserves the five alert slots beside it throughout.
	var/atom/movable/screen/sliver = grid_inventory_hud_button(hud, "WEST+3,SOUTH+2", button_type = /atom/movable/screen/grid_inventory_reserved_fixture/sliver)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/alerts = grid_inventory_alert_text()
	var/reserved_text = grid_inventory_rects_text(session.reserved_rects())
	TEST_ASSERT(reserved_text == "128,96,160,106,bottom [alerts]", "A sliver button reserves [reserved_text || "nothing"] beside the alert slots, not its visible rows alone, 128,96,160,106,bottom")
	// A 20x20 box at x 130 covers the sliver's 4-pixel margin with its bottom 3 pixels above the sliver's top, at 109, and
	// covers nothing 4 pixels above it, at 110.
	var/near = session.reserved_overlap(130, 109, 20, 20)
	var/clear = session.reserved_overlap(130, 110, 20, 20)
	TEST_ASSERT(near > 0 && !clear, "A 20x20 box 3 pixels above the sliver's top covers [near] square pixels of its margin, and one 4 pixels above covers [clear], not some and none")
	// The dock's only panel stands 4 pixels above the sliver's art, at 110, where it stood 8 above its tile, at 136.
	var/datum/storage_interface/grid/box = grid_inventory_open_panel(session, user, /obj/item/storage/box)
	TEST_ASSERT(box.position_x == 144 && box.position_y == 110, "Above a sliver button whose art ends at 106, the dock's only panel took slot [box.position_x],[box.position_y], not 144,110")
	// A button showing the blank "nothing" state, at WEST+8,SOUTH+2, offset 288,96, reserves its whole tile, 288 to 320
	// across and 96 to 128 up. It lies under the dock's strip, so the dock rises 4 pixels above it, to 132.
	var/atom/movable/screen/blank = grid_inventory_hud_button(hud, "WEST+8,SOUTH+2")
	blank.icon = 'icons/blanks/32x32.dmi'
	blank.icon_state = "nothing"
	session.hud_buttons_changed()
	reserved_text = grid_inventory_rects_text(session.reserved_rects())
	TEST_ASSERT(reserved_text == "128,96,160,106,bottom 288,96,320,128,bottom [alerts]", "A sliver button and a blank one reserve [reserved_text || "nothing"] beside the alert slots, not the sliver's visible rows and the blank one's whole tile, 128,96,160,106,bottom 288,96,320,128,bottom")
	TEST_ASSERT(box.position_x == 144 && box.position_y == 132, "Above a blank button whose tile ends at 128, the dock's only panel took slot [box.position_x],[box.position_y], not 144,132")
	// An overlay of the sliver's own state at pixel_y 16 draws rows 17 to 26, so after a HUD refresh the button reserves
	// up to 122.
	var/mutable_appearance/raised = mutable_appearance(sliver.icon, sliver.icon_state)
	raised.pixel_y = 16
	sliver.add_overlay(raised)
	session.hud_buttons_changed()
	reserved_text = grid_inventory_rects_text(session.reserved_rects())
	TEST_ASSERT(reserved_text == "128,96,160,122,bottom 288,96,320,128,bottom [alerts]", "With an overlay of its own state 16 pixels up, the sliver reserves [reserved_text || "nothing"] beside the blank tile and the alert slots, not rows 1 to 26 of its tile, 128,96,160,122,bottom")

/// A side dock catches a title drag's landing rect anywhere down its free strip: from its first column's floor, which
/// is whatever stands under the column, to 48 pixels above its column top, and from 16 pixels outside its line to 48
/// past its outermost column of panels. Its extra slot's zone reaches down to that floor too. A rect dropped below the
/// last panel of the column it is in joins the end of the dock, not the front of that column.
/datum/unit_test/grid_inventory_side_strip/Run()
	// On a bare HUD, the left dock's line is 8 pixels in from the view's left edge, at 40, and its column top 8 pixels
	// below the view's top, at 504. A backpack docked on the bottom at 144,80 has its top at 208, and its span grown by 8,
	// 136 to 328, reaches a left column from 40 to 144, so that column's floor is 8 pixels above it, at 216. The dragged
	// 104x200 panel floats clear of both docks.
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	grid_inventory_bare_hud(user)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/datum/storage_interface/grid/backpack = grid_inventory_open_panel(session, user, /obj/item/storage/backpack)
	var/datum/storage_interface/grid/dragged = grid_inventory_open_sized_panel(session, user, 104, 200)
	session.dock_order -= dragged
	dragged.move_panel(300, 300)
	session.layout_dock()
	// Held by its title bar's centre, 42,187, the panel lands with that pixel under the pointer, so each pointer below is
	// a landing rect's bottom-left corner plus it.
	var/list/geometry = grid_inventory_panel_drag_geometry(dragged.panel_width(), dragged.panel_height(), dragged.header_height)
	var/list/anchor = geometry["anchor"]
	// Low on the empty left dock: a rect from 60 across and 226 up covers 28x200 of the left dock's reach, 24 to 88 across
	// and 216 to 552 up, and 68x30 of the bottom dock's, 96 to 376 and 64 to 256. The pointer is in no marker's zone and
	// over no panel, so the left dock lights, and the release docks the panel there, hanging from 40,504.
	grid_inventory_press_title(session, dragged)
	grid_inventory_drag_title(session, dragged, 60 + anchor[1], 226 + anchor[2])
	TEST_ASSERT(backpack.position_x == 144 && backpack.position_y == 80 && session.lit_marker?.side == "left" && session.lit_marker.index == 1, "With the backpack docked at [backpack.position_x],[backpack.position_y] and a landing rect low on the empty left dock's strip, a title drag lit [session.lit_marker ? "[session.lit_marker.side || "unsided"] marker [session.lit_marker.index]" : "nothing"], not the left dock's marker 1")
	grid_inventory_release_title(session, dragged, 60 + anchor[1], 226 + anchor[2])
	TEST_ASSERT(session.dock_side_of(dragged) == "left" && dragged.position_x == 40 && dragged.position_y == 304, "A release low on the empty left dock's strip left the panel [session.dock_side_of(dragged) || "floating"] at [dragged.position_x],[dragged.position_y], not docked Left at 40,304")
	// Floating again, the left dock is empty. Too far across: a rect from 100 across, beyond the empty dock's reach, which
	// ends 48 past its line, at 88, and 300 up, above the bottom dock's reach, lights nothing, and the release floats.
	session.undock(dragged)
	dragged.move_panel(300, 300)
	session.layout_dock()
	grid_inventory_press_title(session, dragged)
	grid_inventory_drag_title(session, dragged, 100 + anchor[1], 300 + anchor[2])
	TEST_ASSERT(isnull(session.lit_marker), "With its landing rect 12 pixels beyond the empty left dock's reach, a title drag lit [session.lit_marker?.side] marker [session.lit_marker?.index]")
	grid_inventory_release_title(session, dragged, 100 + anchor[1], 300 + anchor[2])
	TEST_ASSERT(!session.dock_side_of(dragged), "A release beyond every dock's reach docked the panel [session.dock_side_of(dragged)]")
	// Below the floor: a rect from 60 across whose top edge is at 210, 6 pixels below the floor, does not light the left
	// dock. The bottom dock may.
	grid_inventory_press_title(session, dragged)
	grid_inventory_drag_title(session, dragged, 60 + anchor[1], 10 + anchor[2])
	TEST_ASSERT(session.lit_marker?.side != "left", "With its landing rect's top edge below the left column's floor, a title drag lit the left dock's marker [session.lit_marker?.index]")
	session.cancel_drag()
	// In the zone: the empty dock's only marker, its extra slot, has a zone reaching down to the floor, so a pointer at
	// 50,230, over no panel, lights it. Its zone used to end 48 pixels below the column top, at 457.
	grid_inventory_press_title(session, dragged)
	grid_inventory_drag_title(session, dragged, 50, 230)
	TEST_ASSERT(session.lit_marker?.side == "left" && session.lit_marker.index == 1, "With the pointer at 50,230, above the left column's floor, a title drag lit [session.lit_marker ? "[session.lit_marker.side || "unsided"] marker [session.lit_marker.index]" : "nothing"], not the left dock's only marker")
	session.cancel_drag()
	// Below a full column: with no bottom dock, a column stands on a floor 8 pixels above the view's bottom, at 40. A
	// 104x280 panel docked Left hangs from 504 down to 224, and a 104x200 panel no longer fits under it.
	var/mob/living/carbon/human/consistent/column_user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	grid_inventory_bare_hud(column_user)
	var/datum/grid_inventory_session/column_session = allocate(__IMPLIED_TYPE__, column_user)
	var/datum/storage_interface/grid/tall = grid_inventory_open_sized_panel(column_session, column_user, 104, 280)
	column_session.dock_panel(tall, 1, "left")
	var/datum/storage_interface/grid/second = grid_inventory_open_sized_panel(column_session, column_user, 104, 200)
	column_session.dock_order -= second
	second.move_panel(300, 300)
	column_session.layout_dock()
	// The gap after the tall panel, from 216, is still above the floor, so the dock's extra slot sits under it, at 40,216,
	// and its marker's zone reaches the floor. The pointer, at 102,207, lights it by its zone, and the release docks the
	// panel after the tall one. It no longer fits under it, so the layout wraps it to a second column 8 pixels right of
	// the first, at 152,304.
	grid_inventory_press_title(column_session, second)
	grid_inventory_drag_title(column_session, second, 60 + anchor[1], 20 + anchor[2])
	TEST_ASSERT(tall.position_x == 40 && tall.position_y == 224 && column_session.lit_marker?.side == "left" && column_session.lit_marker.index == 2, "With the tall panel docked Left at [tall.position_x],[tall.position_y] and a landing rect below it, a title drag lit [column_session.lit_marker ? "[column_session.lit_marker.side || "unsided"] marker [column_session.lit_marker.index]" : "nothing"], not the left dock's last marker, 2")
	grid_inventory_release_title(column_session, second, 60 + anchor[1], 20 + anchor[2])
	TEST_ASSERT(column_session.dock_list("left") ~= list(tall, second) && second.position_x == 152 && second.position_y == 304, "A release below the full column left the panel [column_session.dock_side_of(second) || "floating"] at [second.position_x],[second.position_y], not docked Left after the tall panel, atop a second column at 152,304")

/// Don't dock is its own recorded side, "never". Such a panel floats, and its menu checks Don't dock, while a merely
/// floating panel's menu checks nothing. Its title drags show no markers, light nothing, and float it where released,
/// and no panel swaps with it, either way. It opens floating, and its record stays through pinning and through the
/// preference going Off and on again, until a side is picked in its menu or the layout is reset.
/datum/unit_test/grid_inventory_dont_dock/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	// Two boxes dock on the bottom, at 144,80 and 256,80.
	var/obj/item/storage/box/never_box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/storage/box/docked_box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage_interface/grid/never = grid_inventory_show_panel(session, user, never_box)
	var/datum/storage_interface/grid/docked = grid_inventory_show_panel(session, user, docked_box)
	// Don't dock, the Dock submenu's fifth row, records "never" and floats the first box, and its menu then checks it.
	grid_inventory_click_as(user, never.titlebar, grid_inventory_right_params(200, 300))
	grid_inventory_hover_as(user, grid_inventory_menu_row(session, 2))
	grid_inventory_click_as(user, grid_inventory_menu_row(session, 5, submenu = TRUE), "button=left;left=1")
	TEST_ASSERT(session.memory.dock_side(never_box) == "never" && session.refuses_dock(never) && !session.dock_side_of(never), "Don't dock left the box [session.dock_side_of(never) || "floating"] with its side recorded as [session.memory.dock_side(never_box) || "nothing"], not floating and recorded never")
	grid_inventory_click_as(user, never.titlebar, grid_inventory_right_params(200, 300))
	grid_inventory_hover_as(user, grid_inventory_menu_row(session, 2))
	var/checks = grid_inventory_dock_checks(session)
	TEST_ASSERT(checks == "----x", "The Dock submenu of a box recorded never checks [checks], not Don't dock alone, ----x")
	session.close_menu()
	// A plain drop out of every dock's reach floats the other box and records it floating, and its menu checks nothing.
	grid_inventory_press_title(session, docked)
	grid_inventory_drag_title(session, docked, 300, 400)
	grid_inventory_release_title(session, docked, 300, 400)
	grid_inventory_click_as(user, docked.titlebar, grid_inventory_right_params(200, 300))
	grid_inventory_hover_as(user, grid_inventory_menu_row(session, 2))
	checks = grid_inventory_dock_checks(session)
	TEST_ASSERT(!session.dock_side_of(docked) && session.memory.dock_side(docked_box) == "none" && checks == "-----", "A plain drop out of every dock's reach left the other box [session.dock_side_of(docked) || "floating"], recorded [session.memory.dock_side(docked_box) || "nothing"], with its Dock submenu checking [checks], not floating, recorded none, and checking nothing")
	session.close_menu()
	// Docked on the bottom again, the other box is at 144,80, where the bottom dock's marker before it is a bar from 139
	// to 142 across and 81 to 184 up. The never box's title drag shows no markers, and nothing lights with the pointer
	// on that bar, at 140,130. Released there, it floats and stays recorded never.
	session.dock_panel(docked, 1, "bottom")
	grid_inventory_press_title(session, never)
	grid_inventory_drag_title(session, never, 140, 130)
	TEST_ASSERT(!length(session.dock_markers) && !length(session.side_markers) && isnull(session.lit_marker), "A never box's title drag showed [length(session.dock_markers) + length(session.side_markers)] landing markers and lit [session.lit_marker ? "marker [session.lit_marker.index]" : "nothing"], not none and nothing")
	grid_inventory_release_title(session, never, 140, 130)
	TEST_ASSERT(!session.dock_side_of(never) && session.memory.dock_side(never_box) == "never" && session.dock_order ~= list(docked) && docked.position_x == 144 && docked.position_y == 80, "A never box released on a marker's bar is [session.dock_side_of(never) || "floating"], recorded [session.memory.dock_side(never_box) || "nothing"], with the other box [session.dock_side_of(docked) || "floating"] at [docked.position_x],[docked.position_y], not floating and still recorded never, with the other box docked at 144,80")
	// Released over the docked box's middle, at 196,132, it floats again: no swap, and the box keeps its slot.
	grid_inventory_press_title(session, never)
	grid_inventory_drag_title(session, never, 196, 132)
	grid_inventory_release_title(session, never, 196, 132)
	TEST_ASSERT(!session.dock_side_of(never) && session.dock_order ~= list(docked) && docked.position_x == 144 && docked.position_y == 80, "A never box released over a docked box left itself [session.dock_side_of(never) || "floating"] and the other box [session.dock_side_of(docked) || "floating"] at [docked.position_x],[docked.position_y], not a floating never box and the other box still docked at 144,80")
	// The docked box released over the never box, moved to 300,300, at its middle, 352,352, does not swap either: the
	// docked box floats, settled clear of it, and the never box stays put.
	never.move_panel(300, 300)
	grid_inventory_press_title(session, docked)
	grid_inventory_drag_title(session, docked, 352, 352)
	grid_inventory_release_title(session, docked, 352, 352)
	var/covered = session.overlap_area(docked.position_x, docked.position_y, docked.panel_width(), docked.panel_height(), docked)
	TEST_ASSERT(!session.dock_side_of(docked) && !session.dock_side_of(never) && never.position_x == 300 && never.position_y == 300 && !covered, "A docked box released over a never box left the two [session.dock_side_of(docked) || "floating"] and [session.dock_side_of(never) || "floating"], the never box at [never.position_x],[never.position_y], covering [covered] square pixels of panels, not both floating, with the never box still at 300,300 and the other clear of it")
	// Closed and opened again, it opens floating.
	never_box.atom_storage.hide_contents(user)
	never = grid_inventory_show_panel(session, user, never_box)
	TEST_ASSERT(!session.dock_side_of(never) && session.memory.dock_side(never_box) == "never", "A box recorded never opened again [session.dock_side_of(never) || "floating"], recorded [session.memory.dock_side(never_box) || "nothing"], not floating and still recorded never")
	// Pinned, then unpinned, it keeps its record.
	session.pin_panel(never)
	session.unpin_panel(never)
	TEST_ASSERT(!never.pinned && !session.dock_side_of(never) && session.memory.dock_side(never_box) == "never", "A never box pinned and unpinned is [session.dock_side_of(never) || "floating"], recorded [session.memory.dock_side(never_box) || "nothing"], not floating and still recorded never")
	// With the preference Off, then Bottom, it stays floating and recorded never.
	session.set_default_dock_side("none")
	session.set_default_dock_side("bottom")
	TEST_ASSERT(!session.dock_side_of(never) && session.memory.dock_side(never_box) == "never", "With the preference Off, then Bottom, a never box is [session.dock_side_of(never) || "floating"], recorded [session.memory.dock_side(never_box) || "nothing"], not floating and still recorded never")
	// Bottom, picked in its menu, docks it and records Bottom.
	grid_inventory_click_as(user, never.titlebar, grid_inventory_right_params(200, 300))
	grid_inventory_hover_as(user, grid_inventory_menu_row(session, 2))
	grid_inventory_click_as(user, grid_inventory_menu_row(session, 1, submenu = TRUE), "button=left;left=1")
	TEST_ASSERT(session.dock_side_of(never) == "bottom" && session.memory.dock_side(never_box) == "bottom", "Dock, Bottom left a never box [session.dock_side_of(never) || "floating"], recorded [session.memory.dock_side(never_box) || "nothing"], not docked Bottom and recorded Bottom")
	// Don't dock again, then a layout reset: the reset clears the record and docks it at the default, Bottom.
	grid_inventory_click_as(user, never.titlebar, grid_inventory_right_params(200, 300))
	grid_inventory_hover_as(user, grid_inventory_menu_row(session, 2))
	grid_inventory_click_as(user, grid_inventory_menu_row(session, 5, submenu = TRUE), "button=left;left=1")
	session.reset_dock()
	TEST_ASSERT(session.dock_side_of(never) == "bottom" && isnull(session.memory.dock_side(never_box)), "After Don't dock and a layout reset, the box is [session.dock_side_of(never) || "floating"], recorded [session.memory.dock_side(never_box) || "nothing"], not docked at the default, Bottom, with its record cleared")

/// The docks are Bottom, Left, Top right and Bottom right. The menu's Dock entries and the preference's default take the
/// two right sides, the preference's values stand for them, and a "Right" saved before the right dock split loads as Top
/// right.
/datum/unit_test/grid_inventory_dock_sides/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	var/obj/item/storage/box/box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/storage_interface/grid/panel = grid_inventory_show_panel(session, user, box)
	// Dock, Top right and Dock, Bottom right each move the box to that dock and record the side.
	for(var/side in list("top_right", "bottom_right"))
		session.choose_dock_side(panel, side)
		if(session.dock_side_of(panel) != side || !(panel in session.dock_list(side)) || session.memory.dock_side(box) != side)
			TEST_FAIL("Dock, [side] left the box [session.dock_side_of(panel) || "floating"], recorded [session.memory.dock_side(box) || "nothing"], not docked [side] and recorded [side]")
	// The default changed to Bottom right moves a box docked Bottom with no record there.
	var/datum/storage_interface/grid/unrecorded = grid_inventory_open_panel(session, user, /obj/item/storage/box)
	session.set_default_dock_side("bottom_right")
	TEST_ASSERT(session.dock_side_of(unrecorded) == "bottom_right", "With the default changed to Bottom right, a box docked Bottom with no record is [session.dock_side_of(unrecorded) || "floating"], not docked Bottom right")
	// The preference: a saved "Right", from before the right dock split, loads as Top right, and the two right values
	// stand for the two right sides.
	var/datum/preference/choiced/grid_inventory_dock/preference = GLOB.preference_entries[/datum/preference/choiced/grid_inventory_dock]
	var/loaded = preference.deserialize("Right", null)
	TEST_ASSERT(loaded == "Top right", "A saved \"Right\" loaded as [loaded], not Top right")
	TEST_ASSERT(grid_inventory_dock_side_for("Top right") == "top_right" && grid_inventory_dock_side_for("Bottom right") == "bottom_right", "The preference's Top right and Bottom right stand for [grid_inventory_dock_side_for("Top right")] and [grid_inventory_dock_side_for("Bottom right")], not top_right and bottom_right")

/// The status displays on the right edge stay clear. The five screen-alert slots are reserved on a standard HUD whether
/// or not an alert shows, and not on a reduced one. An info display counts even when it is mouse-transparent, as the
/// hunger bar is, while a transparent button of another group still does not. A button's underlays widen its rect as
/// its overlays do.
/datum/unit_test/grid_inventory_status_huds/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/hud/hud = grid_inventory_bare_hud(user)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	// Alert slot i sits at EAST-1:28,CENTER+[6 - i]:[29 - 2i]: tile 14 across plus 28, at x 476 to 508, and tile 14 - i up
	// plus 29 - 2i, so the five stack down from 443 to 475 to 307 to 339, 34 pixels apart, anchored to the right edge.
	var/alerts = grid_inventory_alert_text()
	var/reserved_text = grid_inventory_rects_text(session.reserved_rects())
	TEST_ASSERT(reserved_text == alerts, "With no alert thrown, a standard HUD reserves [reserved_text || "nothing"], not the five alert slots, [alerts]")
	// A reduced HUD shows no alerts, so it reserves none.
	hud.hud_version = HUD_STYLE_REDUCED
	reserved_text = grid_inventory_rects_text(session.reserved_rects())
	TEST_ASSERT(!reserved_text, "A reduced HUD reserves [reserved_text], not nothing")
	hud.hud_version = HUD_STYLE_STANDARD
	// A mouse-transparent info display at WEST+3,SOUTH+2, offset 128,96, reserves its tile, while a transparent button
	// of the static group at WEST+8,SOUTH+2 still reserves nothing.
	var/atom/movable/screen/display = grid_inventory_hud_button(hud, "WEST+3,SOUTH+2", HUD_GROUP_INFO)
	display.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	var/atom/movable/screen/transparent = grid_inventory_hud_button(hud, "WEST+8,SOUTH+2")
	transparent.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	reserved_text = grid_inventory_rects_text(session.reserved_rects())
	TEST_ASSERT(reserved_text == "128,96,160,128,bottom [alerts]", "A transparent info display and a transparent static button reserve [reserved_text || "nothing"] beside the alert slots, not the display's tile alone, 128,96,160,128,bottom")
	// An underlay of the sliver's own state 16 pixels up, on a sliver at WEST+5,SOUTH+2, offset 192,96, draws rows 17 to
	// 26, so after a HUD refresh the button reserves up to 122, as it would with an overlay.
	var/atom/movable/screen/sliver = grid_inventory_hud_button(hud, "WEST+5,SOUTH+2", button_type = /atom/movable/screen/grid_inventory_reserved_fixture/sliver)
	var/mutable_appearance/raised = mutable_appearance(sliver.icon, sliver.icon_state)
	raised.pixel_y = 16
	sliver.underlays += raised
	session.hud_buttons_changed()
	reserved_text = grid_inventory_rects_text(session.reserved_rects())
	TEST_ASSERT(reserved_text == "128,96,160,128,bottom 192,96,224,122,bottom [alerts]", "With an underlay of its own state 16 pixels up, the sliver reserves [reserved_text || "nothing"] beside the display and the alert slots, not rows 1 to 26 of its tile, 192,96,224,122,bottom")
	// A CENTER-anchored button stands where BYOND draws it: EAST,CENTER is the centre tile of the 15-tile view, from 256
	// to 288, not half a tile lower, at 240, where screen_loc_to_offset() alone would put it.
	grid_inventory_hud_button(hud, "EAST,CENTER")
	reserved_text = grid_inventory_rects_text(session.reserved_rects())
	TEST_ASSERT(reserved_text == "128,96,160,128,bottom 192,96,224,122,bottom [alerts] 480,256,512,288,right", "A button at EAST,CENTER reserves [reserved_text || "nothing"] beside the others, not the view's centre tile at the right edge, 480,256,512,288,right")

/// Top right hangs from the top-right corner and stacks down, each panel right-aligned to its own line: 8 pixels in from
/// the view's edge, or 4 pixels left of the right-anchored rects beside its own height. So a panel hugs the corner
/// above the alert slots, and the panels below it step left of the alerts, the status column and the bottom-right
/// cluster where they would overlap them. A panel that would pass its floor starts a new column 8 pixels left of the
/// leftmost panel before it, right-aligned to that column's edge where its own line lies further right.
/datum/unit_test/grid_inventory_top_right_dock/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	grid_inventory_right_hud(user)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	// Hugs the corner: a 104x24 panel hangs from 504, 8 pixels below the view's top, and spans 480 to 504, above the alert
	// slots' top at 475, so its line is the view's edge less 8, 504, and it stands at 400,480.
	var/datum/storage_interface/grid/short = grid_inventory_open_sized_panel(session, user, 104, 24)
	session.dock_panel(short, 1, "top_right")
	TEST_ASSERT(short.position_x == 400 && short.position_y == 480, "A 104x24 panel docked Top right above the alert slots is at [short.position_x],[short.position_y], not at the view's edge, 400,480")
	// Steps left of the alerts: a 104x100 panel hangs from 472 and spans 372 to 472, beside the alert slots, so its line
	// is 4 pixels left of them, 472, and it stands at 368,372. A third, spanning 264 to 364, is beside the alerts and the
	// status column, whose line would be 476, so it takes the lesser, 472, at 368,264. Its floor is 100, the cluster's top
	// plus 4, which it clears.
	var/datum/storage_interface/grid/second = grid_inventory_open_sized_panel(session, user, 104, 100)
	session.dock_panel(second, 2, "top_right")
	var/datum/storage_interface/grid/third = grid_inventory_open_sized_panel(session, user, 104, 100)
	session.dock_panel(third, 3, "top_right")
	TEST_ASSERT(second.position_x == 368 && second.position_y == 372 && third.position_x == 368 && third.position_y == 264, "Two 104x100 panels docked Top right under the first are at [second.position_x],[second.position_y] and [third.position_x],[third.position_y], not stepped left of the alert slots at 368,372 and 368,264")
	// Steps past the cluster: a 104x200 panel hangs from 256 and spans 56 to 256, beside the status column and the
	// cluster, whose left edge is 384, so its line is 380 and it stands at 276,56. Nothing lies under 276 to 380, so its
	// floor is 40 and it fits.
	var/datum/storage_interface/grid/tall = grid_inventory_open_sized_panel(session, user, 104, 200)
	session.dock_panel(tall, 4, "top_right")
	TEST_ASSERT(tall.position_x == 276 && tall.position_y == 56, "A 104x200 panel docked Top right beside the cluster is at [tall.position_x],[tall.position_y], not stepped left of it at 276,56")
	// Wraps: a 104x300 panel in its place would span -44 to 256, below its floor, so it starts a second column 8 pixels
	// left of the leftmost panel of the first, 368, at 360. It hangs from 504 and spans 204 to 504, where its own line
	// would be 472, beside the alerts, but the column's edge, 360, is further left: it stands at 256,204.
	tall.parent_storage.hide_contents(user)
	var/datum/storage_interface/grid/taller = grid_inventory_open_sized_panel(session, user, 104, 300)
	session.dock_panel(taller, 4, "top_right")
	TEST_ASSERT(taller.position_x == 256 && taller.position_y == 204, "A 104x300 panel docked Top right that no longer fits its column is at [taller.position_x],[taller.position_y], not atop a second column at 256,204")

/// Bottom right stands on the bottom-right cluster, the right-anchored rects whose screen_loc names SOUTH, and stacks
/// up, each panel right-aligned to its own line as Top right's are. A panel short enough to sit under the status column
/// stands at the view's edge, the stack above it steps left of the column and the alerts, a wide panel stands on
/// whatever is under it and a second stacks over it (a bottom-dock panel below them caps neither), a wide panel under a
/// high left-dock panel stands on the cluster below it (the lowest clear height, not the highest floor), a panel that
/// would pass its ceiling starts a new column 8 pixels left of the leftmost panel before it, and Top right, planned
/// after it, stands on its panels' tops plus 8.
/datum/unit_test/grid_inventory_bottom_right_dock/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	grid_inventory_right_hud(user)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	// At the edge: the first 104x60 panel stands on the cluster, 4 pixels above its top of 96, and spans 100 to 160, below
	// the status column's bottom of 192, so its line is the view's edge less 8, 504: it stands at 400,100. Steps left:
	// each next panel stands 8 pixels above the one before. The second, 168 to 228, and the third, 236 to 296, are beside
	// the status column, so their line is 476 and they stand at 372. The fourth, 304 to 364, is beside the column and
	// the alerts, and the fifth and sixth, 372 to 432 and 440 to 500, beside the alerts, so their line is 472, at 368.
	var/list/panels = list()
	for(var/index in 1 to 6)
		var/datum/storage_interface/grid/panel = grid_inventory_open_sized_panel(session, user, 104, 60)
		session.dock_panel(panel, index, "bottom_right")
		panels += panel
	var/list/spots = list()
	for(var/datum/storage_interface/grid/panel as anything in panels)
		spots += "[panel.position_x],[panel.position_y]"
	var/placed = jointext(spots, " ")
	TEST_ASSERT(placed == "400,100 372,168 372,236 368,304 368,372 368,440", "Six 104x60 panels docked Bottom right are at [placed], not stacked up the right edge at 400,100 372,168 372,236 368,304 368,372 368,440")
	// Wraps: a seventh would reach 568, past the ceiling of 504, 8 pixels below the view's top, so it starts a second
	// column 8 pixels left of the leftmost panel of the first, 368, at 360. Nothing lies under 256 to 360, so it stands
	// 8 pixels above the view's bottom, at 256,40.
	var/datum/storage_interface/grid/seventh = grid_inventory_open_sized_panel(session, user, 104, 60)
	session.dock_panel(seventh, 7, "bottom_right")
	TEST_ASSERT(seventh.position_x == 256 && seventh.position_y == 40, "A seventh 104x60 panel docked Bottom right, past the ceiling, is at [seventh.position_x],[seventh.position_y], not at the foot of a second column at 256,40")
	// Wide panel: alone, a 240x60 panel stands on the cluster, at 264,100. With a backpack docked on the bottom at 144,80,
	// whose top, 208, lies under its span, it stands 8 pixels above the backpack, at 216, where it is beside the status
	// column: its line is 476, so it stands at 236,216.
	var/mob/living/carbon/human/consistent/wide_user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	grid_inventory_right_hud(wide_user)
	var/datum/grid_inventory_session/wide_session = allocate(__IMPLIED_TYPE__, wide_user)
	var/datum/storage_interface/grid/wide = grid_inventory_open_sized_panel(wide_session, wide_user, 240, 60)
	wide_session.dock_panel(wide, 1, "bottom_right")
	TEST_ASSERT(wide.position_x == 264 && wide.position_y == 100, "A 240x60 panel docked Bottom right alone is at [wide.position_x],[wide.position_y], not on the cluster at 264,100")
	var/datum/storage_interface/grid/backpack = grid_inventory_open_panel(wide_session, wide_user, /obj/item/storage/backpack)
	TEST_ASSERT(backpack.position_x == 144 && backpack.position_y == 80 && wide.position_x == 236 && wide.position_y == 216, "With a backpack docked on the bottom at [backpack.position_x],[backpack.position_y], the 240x60 panel docked Bottom right is at [wide.position_x],[wide.position_y], not 8 pixels above the backpack and beside the status column at 236,216")
	// Stacking over the backpack (fix 1): a second 240x60 panel docked Bottom right stands 8 pixels above the first, at
	// 284, and spans 284 to 344, beside the status column and the lowest alert slot, 307 to 339, so its line is 472 and it
	// stands at 232,284. The backpack, whose top plus 8 is 216, lies wholly below both panels, so it caps neither. Until
	// fix 1 it was the first panel's ceiling, 72, so the first panel overflowed and place_panel() happened to put it at
	// its slot, and a second panel wrapped to a new column.
	var/datum/storage_interface/grid/stacked = grid_inventory_open_sized_panel(wide_session, wide_user, 240, 60)
	wide_session.dock_panel(stacked, 2, "bottom_right")
	TEST_ASSERT(wide.position_x == 236 && wide.position_y == 216, "With a second panel docked Bottom right over it, the first 240x60 panel is at [wide.position_x],[wide.position_y], not at its slot, 236,216, where it now stands as docked, not by overflow")
	TEST_ASSERT(stacked.position_x == 232 && stacked.position_y == 284, "A second 240x60 panel docked Bottom right over the backpack is at [stacked.position_x],[stacked.position_y], not stacked in the same column beside the lowest alert slot at 232,284")
	// High neighbour (fix 1): a backpack docked Left hangs from 504, 8 pixels below the view's top, at 40,376, spanning 40
	// to 216 across and 376 to 504 up, or 32 to 224 and 368 to 512 grown by 8. A 300x60 panel docked Bottom right has its
	// line at 504 and spans 204 to 504 across, under the backpack's grown box, yet stands on the cluster, at 204,100: of
	// the bases to try, 40, the view's bottom plus 8, is on the cluster, 68 on its upper tiles, 100, its top plus 4, is
	// clear, and 512, the backpack's top plus 8, is past the view. Until fix 1 the highest floor over the span, 512, was
	// its base, so it overflowed.
	var/mob/living/carbon/human/consistent/high_user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	grid_inventory_right_hud(high_user)
	var/datum/grid_inventory_session/high_session = allocate(__IMPLIED_TYPE__, high_user)
	var/datum/storage_interface/grid/high = grid_inventory_open_panel(high_session, high_user, /obj/item/storage/backpack)
	high_session.dock_panel(high, 1, "left")
	var/datum/storage_interface/grid/under = grid_inventory_open_sized_panel(high_session, high_user, 300, 60)
	high_session.dock_panel(under, 1, "bottom_right")
	TEST_ASSERT(high.position_x == 40 && high.position_y == 376 && under.position_x == 204 && under.position_y == 100, "Under a backpack docked Left at [high.position_x],[high.position_y], a 300x60 panel docked Bottom right is at [under.position_x],[under.position_y], not on the cluster at 204,100 below the backpack at 40,376")
	// Planning order: Bottom right is planned before Top right, so Top right stands on its panels' tops plus 8. Over a
	// 104x60 panel docked Bottom right at 400,100, Top right panels of 104x100, 104x100 and 104x120 hang from 504, 396
	// and 288: the third spans 168 to 288, and 168 is the Bottom right panel's top plus 8, its floor. A 104x130 third
	// instead would span 158 to 288, past that floor, so it starts a second column at 360, hanging from 504, at 256,374;
	// without the Bottom right panel it would stand at 372,158, above the cluster's top plus 4.
	var/mob/living/carbon/human/consistent/order_user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	grid_inventory_right_hud(order_user)
	var/datum/grid_inventory_session/order_session = allocate(__IMPLIED_TYPE__, order_user)
	var/datum/storage_interface/grid/standing = grid_inventory_open_sized_panel(order_session, order_user, 104, 60)
	order_session.dock_panel(standing, 1, "bottom_right")
	var/list/hanging = list()
	var/list/heights = list(100, 100, 120)
	for(var/index in 1 to 3)
		var/datum/storage_interface/grid/panel = grid_inventory_open_sized_panel(order_session, order_user, 104, heights[index])
		order_session.dock_panel(panel, index, "top_right")
		hanging += panel
	spots.Cut()
	for(var/datum/storage_interface/grid/panel as anything in hanging)
		spots += "[panel.position_x],[panel.position_y]"
	placed = jointext(spots, " ")
	TEST_ASSERT(placed == "368,404 368,296 372,168" && standing.position_x == 400 && standing.position_y == 100, "Over a 104x60 panel docked Bottom right at [standing.position_x],[standing.position_y], three Top right panels are at [placed], not at 368,404 368,296 and 372,168, the third 8 pixels above the Bottom right panel at 400,100")
	var/datum/storage_interface/grid/third = hanging[3]
	third.parent_storage.hide_contents(order_user)
	var/datum/storage_interface/grid/wrapped = grid_inventory_open_sized_panel(order_session, order_user, 104, 130)
	order_session.dock_panel(wrapped, 3, "top_right")
	TEST_ASSERT(wrapped.position_x == 256 && wrapped.position_y == 374, "A 104x130 third Top right panel, which would pass the Bottom right panel's top plus 8, is at [wrapped.position_x],[wrapped.position_y], not atop a second column at 256,374")

/// The right strip is split between Top right and Bottom right, midway between Top right's extra slot top and Bottom
/// right's extra slot bottom: a landing rect above the split docks Top right, one below it docks Bottom right, and one
/// left of both reaches floats. The split moves as a dock grows, and each dock's extra slot's zone reaches it too.
/datum/unit_test/grid_inventory_right_dock_landing/Run()
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	grid_inventory_right_hud(user)
	var/datum/grid_inventory_session/session = allocate(__IMPLIED_TYPE__, user)
	// The dragged 104x100 panel floats at 150,300, clear of every dock's reach. Held by its title bar's centre, 42,87, it
	// lands with that pixel under the pointer, so each pointer below is a landing rect's bottom-left corner plus it.
	var/datum/storage_interface/grid/dragged = grid_inventory_open_sized_panel(session, user, 104, 100)
	session.undock(dragged)
	dragged.move_panel(150, 300)
	session.layout_dock()
	var/list/geometry = grid_inventory_panel_drag_geometry(dragged.panel_width(), dragged.panel_height(), dragged.header_height)
	var/list/anchor = geometry["anchor"]
	// Split: empty Top right's extra slot spans 404 to 504, beside the alerts, so its line is 472 and it reaches across
	// from 424 to 488. Empty Bottom right's extra slot spans 100 to 200 on the cluster, beside the status column, so its
	// line is 476 and it reaches from 428 to 492. The split is midway between 504 and 100, at 302. A rect with its right
	// edge at 482 and its top edge at 480, from 378 across and 380 up, lies above the split: Top right lights, and the
	// release docks the panel there, at 368,404.
	grid_inventory_press_title(session, dragged)
	grid_inventory_drag_title(session, dragged, 378 + anchor[1], 380 + anchor[2])
	TEST_ASSERT(session.lit_marker?.side == "top_right" && session.lit_marker.index == 1, "With its landing rect above the split, at the top right, a title drag lit [session.lit_marker ? "[session.lit_marker.side || "unsided"] marker [session.lit_marker.index]" : "nothing"], not Top right's only marker")
	grid_inventory_release_title(session, dragged, 378 + anchor[1], 380 + anchor[2])
	TEST_ASSERT(session.dock_side_of(dragged) == "top_right" && dragged.position_x == 368 && dragged.position_y == 404, "A release above the split left the panel [session.dock_side_of(dragged) || "floating"] at [dragged.position_x],[dragged.position_y], not docked Top right at 368,404")
	// Floating again, the same rect with its bottom edge at 120, from 120 to 220 up, lies below the split: Bottom right
	// lights, and the release docks the panel there, on the cluster beside the status column, at 372,100.
	session.undock(dragged)
	dragged.move_panel(150, 300)
	session.layout_dock()
	grid_inventory_press_title(session, dragged)
	grid_inventory_drag_title(session, dragged, 378 + anchor[1], 120 + anchor[2])
	TEST_ASSERT(session.lit_marker?.side == "bottom_right" && session.lit_marker.index == 1, "With its landing rect below the split, at the bottom right, a title drag lit [session.lit_marker ? "[session.lit_marker.side || "unsided"] marker [session.lit_marker.index]" : "nothing"], not Bottom right's only marker")
	grid_inventory_release_title(session, dragged, 378 + anchor[1], 120 + anchor[2])
	TEST_ASSERT(session.dock_side_of(dragged) == "bottom_right" && dragged.position_x == 372 && dragged.position_y == 100, "A release below the split left the panel [session.dock_side_of(dragged) || "floating"] at [dragged.position_x],[dragged.position_y], not docked Bottom right at 372,100")
	// Too far in: a rect with its right edge at 400, left of both reaches, and its bottom edge at 140, above the empty
	// bottom dock's reach, which ends at 128, lights nothing, and the release floats.
	session.undock(dragged)
	dragged.move_panel(150, 300)
	session.layout_dock()
	grid_inventory_press_title(session, dragged)
	grid_inventory_drag_title(session, dragged, 296 + anchor[1], 140 + anchor[2])
	TEST_ASSERT(isnull(session.lit_marker), "With its landing rect left of both right docks' reaches and above the bottom dock's, a title drag lit [session.lit_marker?.side] marker [session.lit_marker?.index]")
	grid_inventory_release_title(session, dragged, 296 + anchor[1], 140 + anchor[2])
	TEST_ASSERT(!session.dock_side_of(dragged), "A release left of both right docks' reaches docked the panel [session.dock_side_of(dragged)]")
	// Pointer zones: the empty docks' only markers light by their zones, which reach the split. A pointer at 450,480 is
	// in Top right's, from 424 to 487 across and 303 up, and one at 440,150 in Bottom right's, from 428 to 491 across
	// and up to 302. Neither is over a panel or a reserved rect.
	grid_inventory_press_title(session, dragged)
	grid_inventory_drag_title(session, dragged, 450, 480)
	TEST_ASSERT(session.lit_marker?.side == "top_right" && session.lit_marker.index == 1, "With the pointer at 450,480, a title drag lit [session.lit_marker ? "[session.lit_marker.side || "unsided"] marker [session.lit_marker.index]" : "nothing"], not empty Top right's only marker")
	grid_inventory_drag_title(session, dragged, 440, 150)
	TEST_ASSERT(session.lit_marker?.side == "bottom_right" && session.lit_marker.index == 1, "With the pointer at 440,150, a title drag lit [session.lit_marker ? "[session.lit_marker.side || "unsided"] marker [session.lit_marker.index]" : "nothing"], not empty Bottom right's only marker")
	session.cancel_drag()
	// Grows with a stack: three 104x100 panels docked Top right hang from 504, 396 and 288, the first two beside the
	// alerts at line 472 and the third beside the status column at 476. The extra slot's top is 180, so the split moves
	// midway between 180 and Bottom right's 100, to 140. A rect with its top edge at 184, from 378 across and 84 up, lies
	// above it, and its pointer, 420,171, in the extra slot's zone, which reaches the split: Top right's fourth marker,
	// the slot nearest the rect's top edge, lights.
	for(var/index in 1 to 3)
		session.dock_panel(grid_inventory_open_sized_panel(session, user, 104, 100), index, "top_right")
	dragged.move_panel(150, 300)
	session.layout_dock()
	grid_inventory_press_title(session, dragged)
	grid_inventory_drag_title(session, dragged, 378 + anchor[1], 84 + anchor[2])
	TEST_ASSERT(session.lit_marker?.side == "top_right" && session.lit_marker.index == 4, "With three panels docked Top right and a landing rect just above the moved split, a title drag lit [session.lit_marker ? "[session.lit_marker.side || "unsided"] marker [session.lit_marker.index]" : "nothing"], not Top right's extra slot, marker 4")
	session.cancel_drag()

#undef GRID_TEST_WAIT
