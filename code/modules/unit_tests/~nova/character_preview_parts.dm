/// The map of the preview's parts has each part the body shows, in the colour that gives its number, and nothing else.
/datum/unit_test/character_preview_parts/Run()
	var/mob/living/carbon/human/dummy/consistent/body = allocate(/mob/living/carbon/human/dummy/consistent)
	body.dna.mutant_bodyparts[FEATURE_HORNS] = build_mutant_part(/datum/sprite_accessory/horns/ram::name)
	var/obj/item/organ/horns/horns = new
	horns.Insert(body, special = TRUE, movement_flags = DELETE_IF_REPLACED)
	body.set_hairstyle("Bedhead")
	body.update_body()

	var/list/shown = count_part_pixels(body)
	for(var/part in list("head", "body", "digitigrade_legs", "eye_color", "hairstyle_name", "feature_horns"))
		TEST_ASSERT(shown[part], "The map of a body with hair and horns doesn't show [part].")

	// A wig's hair has a colour of its own, which must not end up in the map
	body.set_hairstyle("Bald")
	var/list/bald = count_part_pixels(body)
	body.equip_to_slot_or_del(new /obj/item/clothing/head/wig(body), ITEM_SLOT_HEAD)
	var/list/in_wig = count_part_pixels(body)
	TEST_ASSERT(in_wig["head"] > bald["head"], "A wig isn't part of the head.")
	TEST_ASSERT_EQUAL(in_wig["eye_color"], bald["eye_color"], "A wig covers the eyes.")

/// How many pixels of the map each part has, facing south. Fails on a pixel in no part's colour.
/datum/unit_test/character_preview_parts/proc/count_part_pixels(mob/living/carbon/human/dummy/body)
	. = list()
	var/list/parts = list()
	var/mutable_appearance/look = new
	look.overlays = character_preview_part_images(body, parts)
	var/datum/universal_icon/flat = character_preview_flatten(look, SOUTH, FALSE)
	var/icon/drawn = flat.to_icon()
	for(var/x in 1 to drawn.Width())
		for(var/y in 1 to drawn.Height())
			var/pixel = drawn.GetPixel(x, y)
			if(!pixel)
				continue
			var/list/channels = rgb2num(pixel)
			var/number = round(channels[1] / 8, 1)
			// Turning the colour into a matrix and back can be off by one.
			if(number < 1 || number > length(parts) || abs(channels[1] - number * 8) > 1 || abs(channels[2] - (255 - number * 8)) > 1 || abs(channels[3] - 128) > 1)
				TEST_FAIL("The pixel at [x],[y] is [pixel], which is no part's colour.")
				return
			.[parts[number]]++
