/// The search bar must not reveal whether someone is hiding in a previously searched pile.
/datum/unit_test/trash_pile_search
	/// Test humans finish timed actions instantly, so count how many start.
	var/searches = 0

/datum/unit_test/trash_pile_search/Run()
	var/obj/structure/trash_pile/pile = allocate(/obj/structure/trash_pile)
	var/mob/living/carbon/human/searcher = allocate(/mob/living/carbon/human/consistent, get_step(pile, EAST))
	searcher.ckey = "trashpilesearcher"
	pile.searchedby[searcher.ckey] = world.time
	RegisterSignal(searcher, COMSIG_DO_AFTER_BEGAN, PROC_REF(on_timed_search))
	pile.attack_hand(searcher)
	var/empty_searches = searches
	var/mob/living/carbon/human/hider = allocate(/mob/living/carbon/human/consistent, pile)
	pile.attack_hand(searcher)
	searcher.ckey = null
	TEST_ASSERT_EQUAL(empty_searches, 1, "An empty pile answered immediately.")
	TEST_ASSERT_EQUAL(searches, 2, "An occupied pile skipped the search bar.")
	TEST_ASSERT_EQUAL(hider.loc, pile.loc, "The search did not reveal the hidden person.")

/datum/unit_test/trash_pile_search/proc/on_timed_search()
	SIGNAL_HANDLER
	searches++

/// Exercise both loot choices regardless of which one is picked first.
/obj/effect/spawner/random/trash/garbage/test_litter
	loot = list(/obj/effect/spawner/random/trash/litter, /obj/item/shard)
	spawn_all_loot = TRUE

/datum/unit_test/bagged_litter/Run()
	var/obj/item/storage/bag/trash/bag = allocate(/obj/item/storage/bag/trash)
	var/obj/structure/closet/crate/trashcart/cart = allocate(/obj/structure/closet/crate/trashcart)
	new /obj/effect/spawner/random/trash/garbage/test_litter(bag)
	new /obj/effect/spawner/random/trash/garbage/test_litter(cart)
	TEST_ASSERT(locate(/obj/item/shard) in bag, "The bag lost its ordinary trash.")
	TEST_ASSERT(!(locate(/obj/effect/decal/cleanable/litter) in bag), "Litter took up storage slots in the bag.")
	TEST_ASSERT(locate(/obj/effect/decal/cleanable/litter) in cart, "The trash cart lost its loose litter.")
