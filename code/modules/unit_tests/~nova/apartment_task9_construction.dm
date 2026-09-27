/obj/structure/chair/wood/apartment_construction_probe/Initialize(mapload)
	. = ..()
	var/datum/unit_test/apartment_construction_boundary/test = GLOB.current_test
	if(istype(test))
		test.products += src

/obj/machinery/mailsorter/apartment_construction_probe
	name = "construction test machine"
	var/reject_final_state = FALSE
	var/saved_payload

/obj/machinery/mailsorter/apartment_construction_probe/Initialize(mapload)
	. = ..()
	var/datum/unit_test/apartment_construction_boundary/test = GLOB.current_test
	if(istype(test))
		test.products += src

/obj/machinery/mailsorter/apartment_construction_probe/on_construction(mob/user)
	. = ..()
	if(reject_final_state)
		saved_payload = repeat_string(CONDO_PERSISTED_TEXT_LENGTH_CAP + 1, "x")

/obj/machinery/mailsorter/apartment_construction_probe/get_save_vars()
	return ..() + NAMEOF(src, saved_payload)

/obj/machinery/mailsorter/apartment_construction_probe/oversized
	reject_final_state = TRUE

/obj/item/circuitboard/machine/apartment_construction_probe
	build_path = /obj/machinery/mailsorter/apartment_construction_probe
	// A real flatpack board must take the component-transfer path, even with no additional parts.
	req_components = list(/obj/item/reagent_containers/cup/beaker = 1)

/obj/item/flatpack/apartment_construction_probe
	board = /obj/item/circuitboard/machine/apartment_construction_probe

/// Replace only the delay, never creation, resource use, placement, or the production family entrypoint.
/obj/item/construction/rcd/apartment_construction_probe
	matter = 160
	var/delay_calls = 0
	var/fill_destination_during_delay = FALSE

/obj/item/construction/rcd/apartment_construction_probe/build_delay(mob/user, delay, atom/target)
	delay_calls++
	if(fill_destination_during_delay)
		var/datum/unit_test/apartment_construction_boundary/test = GLOB.current_test
		test.fill_root_budget()
	return TRUE

/datum/unit_test/apartment_construction_boundary
	abstract_type = /datum/unit_test/apartment_construction_boundary
	parent_type = /datum/unit_test/apartment_envelope_boundary
	normal_floor_required = TRUE
	var/list/products = list()

/datum/unit_test/apartment_construction_boundary/Destroy()
	for(var/obj/product as anything in products)
		track_atom(product)
	products.Cut()
	return ..()

/datum/unit_test/apartment_construction_boundary/proc/make_construction_fixture()
	var/list/fixture = make_live_escrow_slot("construction")
	if(!fixture)
		return null
	var/datum/district_slot/slot = fixture["slot"]
	var/datum/apartment_save_state/state = fixture["state"]
	fixture_turf = fixture["turf"]
	original_fixture_area = fixture_turf.loc
	fixture_area = new
	fixture_area.owner_ckey = state.owner_ckey
	fixture_area.owner_slot_index = state.owner_slot_index
	fixture_area.owning_slot = slot
	fixture_turf.change_area(original_fixture_area, fixture_area)
	fixture_turf = fixture_turf.ChangeTurf(/turf/open/floor/carpet, list(/turf/open/floor/plating/apartment_structural))
	return fixture

/datum/unit_test/apartment_construction_boundary/proc/fill_root_budget(count = CONDO_APARTMENT_OBJECT_CAP)
	for(var/index in 1 to count)
		var/obj/apartment_policy_test_node/filler = new(fixture_turf)
		track_atom(filler)

/// These expectations replace the old ownership-only refusal. Native RED/GREEN is pending the parent's batch.
/datum/unit_test/apartment_stack_construction_admits_and_preserves_denied_source
	parent_type = /datum/unit_test/apartment_construction_boundary

/datum/unit_test/apartment_stack_construction_admits_and_preserves_denied_source/Run()
	TEST_ASSERT(make_construction_fixture(), "Construction must use real owned, governed geometry.")
	var/mob/living/carbon/human/consistent/builder = make_minded_human("ConstructionGuest", 1, fixture_turf)
	var/obj/item/stack/sheet/iron/material = allocate(/obj/item/stack/sheet/iron, builder, 10)
	var/datum/stack_recipe/recipe = new("test chair", /obj/structure/chair/wood/apartment_construction_probe, 1)
	material.recipes = list(recipe)
	var/before_count = length(products)
	var/accepted = material.make_item(builder, recipe)
	TEST_ASSERT(accepted && material.amount == 9 && length(products) == before_count + 1, "An admitted chair recipe must build inside the apartment and charge exactly one sheet.")
	if(length(products) != before_count + 1)
		qdel(recipe)
		return
	var/obj/product = products[length(products)]
	TEST_ASSERT(product.loc == fixture_turf, "Successful construction must publish the actual finalized object on the requested turf.")
	qdel(product)
	fill_root_budget()
	before_count = length(products)
	TEST_ASSERT(!material.make_item(builder, recipe), "A recipe must reject when the apartment root cap is full.")
	TEST_ASSERT(!QDELETED(material) && material.amount == 9 && length(products) == before_count, "A known-full destination must preserve the exact material stack and create no result.")
	qdel(recipe)

/datum/unit_test/apartment_rcd_construction_admits_and_rechecks_after_delay
	parent_type = /datum/unit_test/apartment_construction_boundary

/datum/unit_test/apartment_rcd_construction_admits_and_rechecks_after_delay/Run()
	TEST_ASSERT(make_construction_fixture(), "RCD construction must test an approved visible finish, not the intrinsically indestructible base.")
	var/mob/living/carbon/human/consistent/builder = make_minded_human("RcdConstructionGuest", 1, run_loc_floor_bottom_left)
	var/obj/item/construction/rcd/apartment_construction_probe/rcd = allocate(/obj/item/construction/rcd/apartment_construction_probe, builder)
	rcd.mode = RCD_STRUCTURE
	rcd.rcd_design_path = /obj/structure/chair/wood/apartment_construction_probe
	var/before_count = length(products)
	rcd.rcd_create(fixture_turf, builder)
	TEST_ASSERT(rcd.delay_calls == 1 && rcd.matter == 156 && length(products) == before_count + 1, "An admitted RCD furnishing must use the real construction branch and charge its four matter.")
	if(length(products) != before_count + 1)
		return
	var/obj/product = products[length(products)]
	TEST_ASSERT(product.loc == fixture_turf, "An RCD result must be published at its requested destination.")
	qdel(product)
	rcd.rcd_design_path = /obj/structure/chair/wood/apartment_construction_probe/rcd_oversized
	before_count = length(products)
	rcd.rcd_create(fixture_turf, builder)
	TEST_ASSERT(rcd.delay_calls == 2 && rcd.matter == 156 && length(products) == before_count + 1, "A finalized RCD result over the serialized-state bound must reject without charging matter.")
	if(length(products) == before_count + 1)
		var/obj/rejected_product = products[length(products)]
		TEST_ASSERT(QDELETED(rejected_product), "An RCD result rejected by final admission must be disposed, not delivered elsewhere.")
	rcd.rcd_design_path = /obj/structure/chair/wood/apartment_construction_probe
	rcd.fill_destination_during_delay = TRUE
	before_count = length(products)
	rcd.rcd_create(fixture_turf, builder)
	TEST_ASSERT(rcd.delay_calls == 3 && rcd.matter == 156 && length(products) == before_count, "Capacity consumed during the delay must reject before result creation or resource charge.")

/obj/structure/chair/wood/apartment_construction_probe/rcd_oversized
	var/saved_payload

/obj/structure/chair/wood/apartment_construction_probe/rcd_oversized/Initialize(mapload)
	. = ..()
	saved_payload = repeat_string(CONDO_PERSISTED_TEXT_LENGTH_CAP + 1, "x")

/obj/structure/chair/wood/apartment_construction_probe/rcd_oversized/get_save_vars()
	return ..() + NAMEOF(src, saved_payload)

/obj/structure/chair/wood/apartment_construction_probe/oversized
	var/saved_payload

/obj/structure/chair/wood/apartment_construction_probe/oversized/on_craft_completion(list/components, datum/crafting_recipe/current_recipe, atom/crafter)
	. = ..()
	saved_payload = repeat_string(CONDO_PERSISTED_TEXT_LENGTH_CAP + 1, "x")

/obj/structure/chair/wood/apartment_construction_probe/oversized/get_save_vars()
	return ..() + NAMEOF(src, saved_payload)

/datum/unit_test/apartment_stack_construction_final_state_rejection_refunds
	parent_type = /datum/unit_test/apartment_construction_boundary

/datum/unit_test/apartment_stack_construction_final_state_rejection_refunds/Run()
	TEST_ASSERT(make_construction_fixture(), "Construction rejection must use owned geometry.")
	var/mob/living/carbon/human/consistent/builder = make_minded_human("ConstructionRefund", 1, fixture_turf)
	var/obj/item/stack/sheet/iron/material = allocate(/obj/item/stack/sheet/iron, builder, 1)
	var/datum/stack_recipe/recipe = new("oversized chair", /obj/structure/chair/wood/apartment_construction_probe/oversized, 1)
	material.recipes = list(recipe)
	var/before_count = length(products)
	TEST_ASSERT(!material.make_item(builder, recipe), "Finalized get_save_vars state beyond the shared bound must reject the craft.")
	TEST_ASSERT(!QDELETED(material) && material.amount == 1 && material.loc == builder, "Rejected final state must refund the exact exhausted source stack without replacing it.")
	TEST_ASSERT(length(products) == before_count + 1, "The test must exercise actual construction and the actual craft-completion hook.")
	if(length(products) == before_count + 1)
		var/obj/product = products[length(products)]
		TEST_ASSERT(QDELETED(product), "The rejected finalized product must be disposed, not bounced into an inventory or mailbox.")
	qdel(recipe)

/datum/unit_test/apartment_flatpack_construction_preserves_source
	parent_type = /datum/unit_test/apartment_construction_boundary

/datum/unit_test/apartment_flatpack_construction_preserves_source/Run()
	TEST_ASSERT(make_construction_fixture(), "Flatpack deployment must use a governed owned floor.")
	var/mob/living/carbon/human/consistent/builder = make_minded_human("FlatpackConstructionGuest", 1, get_step(fixture_turf, NORTH))
	var/obj/item/flatpack/apartment_construction_probe/pack = allocate(/obj/item/flatpack/apartment_construction_probe, fixture_turf)
	var/obj/item/circuitboard/machine/original_board = pack.board
	var/obj/item/reagent_containers/cup/beaker/original_part = allocate(/obj/item/reagent_containers/cup/beaker, pack)
	var/obj/item/multitool/tool = allocate(/obj/item/multitool, builder)
	original_board.build_path = /obj/machinery/mailsorter/apartment_construction_probe/oversized
	var/before_count = length(products)
	var/result = pack.multitool_act(builder, tool)
	TEST_ASSERT(result == ITEM_INTERACT_BLOCKING, "A deployed machine's oversized final state must reject before retiring its flatpack.")
	TEST_ASSERT(!QDELETED(pack) && pack.board == original_board && original_board.loc == pack \
		&& original_part.loc == pack && !QDELETED(original_part) && isnull(original_board.replacement_parts), "A denied deployment must restore the exact source, board, part, and replacement-parts state.")
	TEST_ASSERT(length(products) == before_count + 1, "The rejection must exercise actual machine initialization and on_construction.")
	if(length(products) != before_count + 1)
		return
	var/obj/rejected_product = products[length(products)]
	TEST_ASSERT(QDELETED(rejected_product), "Rejected deployment must dispose its staged machine without deleting the original board or part.")
	original_board.build_path = /obj/machinery/mailsorter/apartment_construction_probe
	fill_root_budget(CONDO_APARTMENT_OBJECT_CAP - 1)
	TEST_ASSERT(pack.multitool_act(builder, tool) == ITEM_INTERACT_SUCCESS, "A finalized machine must be able to replace its exact flatpack at the root cap without counting the retiring source twice.")
	TEST_ASSERT(QDELETED(pack) && !QDELETED(original_board) && length(products) == before_count + 2, "Admitted deployment must retire the source and publish one real machine.")
	if(length(products) == before_count + 2)
		var/obj/machinery/product = products[length(products)]
		TEST_ASSERT(product.loc == fixture_turf && product.circuit == original_board && original_part.loc == product, "The admitted machine must own the original board and part on the actual destination turf.")
