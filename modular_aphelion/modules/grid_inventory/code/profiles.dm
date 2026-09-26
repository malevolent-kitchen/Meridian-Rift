// Central grid catalog. Anything not listed derives its natural grid from capacity, and kits spawned fuller than that
// are vacuum-sealed; see get_natural_grid_dimensions() and seal_grid_to_contents().

// The smuggler's satchel keeps its pre-grid capacity.
/datum/storage/backpack/satchel_flat
	grid_width = 5
	grid_height = 3

// A 3x3 shell on every round; station-trait extras spawn vacuum-sealed inside it.
/obj/item/storage/box/survival
	grid_profile = list(3, 3)

// Organizers: narrow single-type storage keeps its slot count, one item per cell.
/datum/storage/alifil_pills
	grid_organizer = TRUE

/datum/storage/pillbottle
	grid_organizer = TRUE

/datum/storage/cigarette_box
	grid_organizer = TRUE

/datum/storage/rolling_paper_pack
	grid_organizer = TRUE

/datum/storage/box/match
	grid_organizer = TRUE

/datum/storage/crayons
	grid_organizer = TRUE

/datum/storage/dice
	grid_organizer = TRUE

/datum/storage/box/stickers
	grid_organizer = TRUE

/datum/storage/card_binder
	grid_organizer = TRUE

/datum/storage/test_tube_rack
	grid_organizer = TRUE

/datum/storage/photo_album
	grid_organizer = TRUE

/datum/storage/box/bandages
	grid_organizer = TRUE

/datum/storage/box/lights
	grid_organizer = TRUE

/datum/storage/box/balloon
	grid_organizer = TRUE

/datum/storage/bag/quiver
	grid_organizer = TRUE

/datum/storage/bag/harpoon_quiver
	grid_organizer = TRUE

/datum/storage/bag/rebar_quiver
	grid_organizer = TRUE

