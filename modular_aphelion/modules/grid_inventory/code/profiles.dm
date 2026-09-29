// Central grid catalog. Anything not listed derives its natural grid from capacity, and kits spawned fuller than that
// are vacuum-sealed; see get_natural_grid_dimensions() and seal_grid_to_contents().

// The smuggler's satchel keeps its pre-grid capacity.
/datum/storage/backpack/satchel_flat
	grid_width = 5
	grid_height = 3

// Worn containers. A backpack's extra row over its 21 weight pays for the survival box's honest 3x3 shell. Belts,
// toolboxes, fanny packs, holsters and the other MOD storage already derive their planned sizes from capacity.
/datum/storage/backpack
	grid_width = 7
	grid_height = 4

/datum/storage/backpack/santabag
	grid_width = null
	grid_height = null

/datum/storage/backpack/snail
	grid_width = 8
	grid_height = 4

// Eight Bulky rifles, one more than before grids.
/datum/storage/duffel
	grid_width = 8
	grid_height = 4

// Medkits built on duffel storage derive their grids from their own limits.
/datum/storage/duffel/deforest_medkit
	grid_width = null
	grid_height = null

/datum/storage/duffel/deforest_big_surgery
	grid_width = null
	grid_height = null

/datum/storage/duffel/deforest_paramedic
	grid_width = null
	grid_height = null

/datum/storage/duffel/synth_trauma_kit
	grid_width = null
	grid_height = null

// The bag of holding's storage datum is shared with the MOD holding module and the snail shell, so its size sits on the item.
/obj/item/storage/backpack/holding
	grid_profile = list(7, 6)

// Sixty cells, wide rather than tall, once installed. The loose module's own storage is locked and always empty.
/obj/item/mod/module/storage/bluespace/on_install()
	. = ..()
	mod.atom_storage.grid_width = 10
	mod.atom_storage.grid_height = 6

// Admin and debug storage grows to fit and sorts itself, so its Sort button toggles auto-sort instead of organizing.
// Admin bags stack numerically, so they stay opaque.
/datum/storage/admin
	grid_expands_to_fit = TRUE
	grid_autosort = TRUE
	grid_autosort_default = TRUE

/datum/storage/box/debug
	grid_expands_to_fit = TRUE
	grid_autosort = TRUE
	grid_autosort_default = TRUE

/obj/item/mod/control
	/// The storage module installed in this suit grows to fit and sorts itself, like admin storage.
	var/grid_storage_expands_to_fit = FALSE

// The debug suit's bluespace storage starts at 10x6 and grows from there.
/obj/item/mod/control/pre_equipped/debug
	grid_storage_expands_to_fit = TRUE

/obj/item/mod/module/storage/on_install()
	. = ..()
	if(mod.grid_storage_expands_to_fit)
		mod.atom_storage.grid_expands_to_fit = TRUE
		mod.atom_storage.grid_autosort = TRUE
		mod.atom_storage.grid_autosort_default = TRUE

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

// Card decks hold a full deck, one card per cell.
/datum/storage/tcg
	grid_organizer = TRUE

// Exempt: a cyborg's module storage keeps its own interface and rules.
/datum/storage/cyborg_internal_storage
	grid_exempt = TRUE

