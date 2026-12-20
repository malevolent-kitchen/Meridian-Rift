/// A bulge is the bulge look a covered penis draws: bulge requirements, words and portals follow it.
/// Each change goes through the writers the game uses, which end in the body update that draws (or clears) the look.
/datum/unit_test/portal_test/bulge

/datum/unit_test/portal_test/bulge/Run()
	if(CONFIG_GET(flag/disable_erp_preferences) || CONFIG_GET(flag/disable_lewd_items))
		TEST_NOTICE(src, "Bulges need genitals, which the ERP config disables.")
		return

	var/mob/living/carbon/human/consistent/owner = allocate(/mob/living/carbon/human/consistent)
	var/mob/living/carbon/human/consistent/partner = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/organ/genital/penis/penis = configure_test_penis(owner)
	TEST_ASSERT_NOTNULL(penis, "The test penis could not be set up.")

	var/datum/interaction/rub = allocate(/datum/interaction)
	rub.name = "Rub bulge"
	rub.interaction_requires = list(INTERACTION_REQUIRE_TARGET_BULGE)
	var/datum/interaction/grind = allocate(/datum/interaction)
	grind.name = "Grind your bulge"
	grind.interaction_requires = list(INTERACTION_REQUIRE_SELF_BULGE)
	var/datum/interaction/grope = allocate(/datum/interaction)
	grope.name = "Grope the tip"
	grope.interaction_requires = list(INTERACTION_REQUIRE_TARGET_POKES_OUT)
	var/datum/interaction/flash = allocate(/datum/interaction)
	flash.name = "Flash the tip"
	flash.interaction_requires = list(INTERACTION_REQUIRE_SELF_POKES_OUT)
	var/datum/interaction/stroke = allocate(/datum/interaction)
	stroke.name = "Stroke"
	stroke.target_required_parts = list(ORGAN_SLOT_PENIS)
	var/datum/interaction/squeeze = allocate(/datum/interaction)
	squeeze.name = "Squeeze bulge"
	squeeze.interaction_requires = list(INTERACTION_REQUIRE_TARGET_BULGE, INTERACTION_REQUIRE_TARGET_COVERED)
	var/template = "%TARGET_CROTCH% %TARGET_BULGE_COVER%"

	// Hard but out in the open is no bulge.
	TEST_ASSERT(penis.apply_arousal_label("Very aroused"), "The hard writer was unavailable.")
	TEST_ASSERT(!owner.has_bulge(), "An exposed penis was a bulge.")
	TEST_ASSERT_EQUAL(owner.bulge_pokes_out(), NONE, "An exposed penis poked out of a bulge.")
	TEST_ASSERT(!rub.allow_act(partner, owner), "A bulge interaction was offered on an exposed penis.")

	var/obj/item/clothing/under/color/grey/jumpsuit = allocate(/obj/item/clothing/under/color/grey)
	TEST_ASSERT(owner.equip_to_slot_if_possible(jumpsuit, ITEM_SLOT_ICLOTHING), "Could not dress the test human.")
	TEST_ASSERT(owner.has_bulge(), "A hard penis under a jumpsuit was not a bulge.")
	TEST_ASSERT(rub.allow_act(partner, owner), "A bulge interaction was refused on a bulge.")
	TEST_ASSERT(!rub.allow_act(owner, partner), "A target bulge interaction checked the user's bulge.")
	TEST_ASSERT(grind.allow_act(owner, partner), "A self bulge interaction was refused on the user's bulge.")
	TEST_ASSERT(!grind.allow_act(partner, owner), "A self bulge interaction checked the target's bulge.")
	// The jumpsuit covers all of it: a bulge with nothing poking out.
	TEST_ASSERT_EQUAL(owner.bulge_pokes_out(), NONE, "A penis the jumpsuit covers poked out of it.")
	TEST_ASSERT(!grope.allow_act(partner, owner), "An interaction needing the penis to poke out was offered on a covered bulge.")
	TEST_ASSERT(!flash.allow_act(owner, partner), "An interaction needing the user's penis to poke out was offered on a covered bulge.")
	TEST_ASSERT(squeeze.allow_act(partner, owner), "A cloth-only bulge interaction was refused on a covered bulge.")
	TEST_ASSERT(!penis.is_exposed() && !stroke.allow_act(partner, owner), "A penis interaction reached a penis the jumpsuit covers.")
	TEST_ASSERT_EQUAL(rub.format_message_for(template, partner, owner), "bulge [jumpsuit.name]", "Bulge words under a jumpsuit are wrong.")
	TEST_ASSERT_EQUAL(rub.format_message_for("%TARGET_CROTCH%", owner, partner), "crotch", "Someone without a bulge had one in the words.")

	TEST_ASSERT(penis.apply_arousal_label("Partly aroused"), "The half-hard writer was unavailable.")
	TEST_ASSERT(owner.has_bulge(), "A half-hard penis under a jumpsuit was not a bulge.")
	TEST_ASSERT(penis.apply_arousal_label("Not aroused"), "The soft writer was unavailable.")
	TEST_ASSERT(!owner.has_bulge(), "A soft penis was a bulge.")
	TEST_ASSERT_EQUAL(owner.bulge_pokes_out(), NONE, "A soft penis poked out.")
	TEST_ASSERT_EQUAL(rub.format_message_for("%TARGET_CROTCH%", partner, owner), "crotch", "A soft penis read as a bulge.")
	TEST_ASSERT(penis.apply_arousal_label("Very aroused"), "The hard writer was unavailable.")

	// A suit that hides the bulge leaves none to interact with; one that leaves the groin clear names the garment the
	// bulge is drawn on, and one that is itself the cover names itself.
	var/obj/item/clothing/suit/apron/worn_suit = allocate(/obj/item/clothing/suit/apron)
	TEST_ASSERT(owner.equip_to_slot_if_possible(worn_suit, ITEM_SLOT_OCLOTHING), "Could not put a suit on the test human.")
	TEST_ASSERT(!owner.has_bulge(), "A suit that hides the bulge left one to interact with.")
	TEST_ASSERT(!rub.allow_act(partner, owner), "A bulge interaction was offered under a suit that hides the bulge.")
	owner.dropItemToGround(worn_suit)
	var/obj/item/clothing/suit/armor/hos/trenchcoat/coat = allocate(/obj/item/clothing/suit/armor/hos/trenchcoat)
	TEST_ASSERT(owner.equip_to_slot_if_possible(coat, ITEM_SLOT_OCLOTHING), "Could not put the open coat on.")
	TEST_ASSERT(owner.has_bulge(), "An open coat hid the bulge it leaves clear.")
	TEST_ASSERT_EQUAL(owner.bulge_cover_name(), jumpsuit.name, "A bulge under an open coat was not named for the jumpsuit it is drawn on.")
	owner.dropItemToGround(coat)
	var/obj/item/clothing/suit/apron/overalls/suit = allocate(/obj/item/clothing/suit/apron/overalls)
	TEST_ASSERT(owner.equip_to_slot_if_possible(suit, ITEM_SLOT_OCLOTHING), "Could not put the overalls on.")
	TEST_ASSERT(owner.has_bulge(), "Overalls that are the cover drew no bulge.")
	TEST_ASSERT_EQUAL(owner.bulge_cover_name(), suit.name, "A bulge on the overalls was not named for them.")
	owner.dropItemToGround(suit)
	owner.dropItemToGround(jumpsuit)
	TEST_ASSERT(!owner.has_bulge(), "A bulge stayed after undressing.")

	// A garment over the groin that draws no bulge (the mummy wrapping has no bulge family) leaves none.
	var/obj/item/clothing/under/costume/mummy/uniform = allocate(/obj/item/clothing/under/costume/mummy)
	TEST_ASSERT(owner.equip_to_slot_if_possible(uniform, ITEM_SLOT_ICLOTHING), "Could not put the mummy wrapping on.")
	TEST_ASSERT(uniform.body_parts_covered & GROIN, "The mummy wrapping does not cover the groin: the test needs one that does.")
	TEST_ASSERT(!owner.has_bulge(), "A garment that draws no bulge left one to interact with.")
	owner.dropItemToGround(uniform)

	owner.underwear = "Boxers"
	owner.update_body()
	TEST_ASSERT(owner.has_bulge(), "A hard penis in underwear was not a bulge.")
	TEST_ASSERT_EQUAL(owner.bulge_cover_name(), "underwear", "A bulge in underwear showed through something else.")
	owner.undershirt = "Shirt - Leotard"
	owner.update_body()
	TEST_ASSERT_EQUAL(owner.bulge_cover_name(), "leotard", "A groin-length undershirt did not name the bulge.")
	owner.undershirt = "Nude"
	owner.update_body()

	// Underwear the body does not draw (the trait a species without underwear has) shows no bulge.
	ADD_TRAIT(owner, TRAIT_NO_UNDERWEAR, TRAIT_SOURCE_UNIT_TESTS)
	owner.update_body()
	TEST_ASSERT(!owner.has_bulge(), "Underwear the body does not draw left a bulge to interact with.")
	REMOVE_TRAIT(owner, TRAIT_NO_UNDERWEAR, TRAIT_SOURCE_UNIT_TESTS)
	owner.update_body()
	TEST_ASSERT(owner.has_bulge(), "Underwear drawn again did not bring the bulge back.")

	// Hidden by the underwear, a penis is no penis to interact with. Drawn over clothes it is exposed. Above the underwear
	// it is drawn over its only cover, so it is exposed with no bulge: the penis interactions reach it and the bulge ones
	// do not, until it is layered below the underwear again. Never shown has nothing to show.
	TEST_ASSERT(!penis.is_exposed(), "A penis hidden by the underwear was exposed.")
	TEST_ASSERT(!stroke.allow_act(partner, owner), "A penis interaction reached a penis hidden by the underwear.")
	TEST_ASSERT(penis.apply_visibility_label("Custom") && penis.apply_layering_label("Above all clothing"), "The layering writers were unavailable.")
	TEST_ASSERT(!owner.has_bulge(), "A penis drawn over clothing was a bulge.")
	TEST_ASSERT(penis.is_exposed(), "A penis drawn over clothing was not exposed.")
	TEST_ASSERT(penis.apply_layering_label("Above underwear"), "The layering writer was unavailable.")
	TEST_ASSERT(!owner.has_bulge(), "A penis layered above its only cover, the underwear, was a bulge.")
	TEST_ASSERT(penis.is_exposed(), "A penis layered above its only cover, the underwear, was not exposed.")
	TEST_ASSERT(stroke.allow_act(partner, owner), "A penis interaction was refused on a penis layered above the underwear.")
	TEST_ASSERT(!rub.allow_act(partner, owner), "A bulge interaction was offered on a penis layered above the underwear.")
	// The uniform is checked before the layer: a jumpsuit over the groin still covers it. Set back to Hidden by clothes,
	// it keeps its layer setting, but what counts is the layer it is drawn at, and the underwear covers it again.
	TEST_ASSERT(owner.equip_to_slot_if_possible(jumpsuit, ITEM_SLOT_ICLOTHING), "Could not dress the test human again.")
	TEST_ASSERT(!penis.is_exposed(), "A jumpsuit did not cover a penis layered above the underwear.")
	TEST_ASSERT(!stroke.allow_act(partner, owner), "A penis interaction reached a penis under a jumpsuit, layered above the underwear.")
	owner.dropItemToGround(jumpsuit)
	TEST_ASSERT(penis.apply_visibility_label("Hidden by clothes"), "The visibility writer was unavailable.")
	TEST_ASSERT(!penis.is_exposed(), "The underwear did not cover a penis set back to Hidden by clothes.")
	TEST_ASSERT(penis.apply_visibility_label("Custom"), "The visibility writer was unavailable.")
	TEST_ASSERT(penis.is_exposed(), "A penis set to Custom again was not layered above the underwear.")
	TEST_ASSERT(penis.apply_layering_label("Below underwear"), "The layering writer was unavailable.")
	TEST_ASSERT(owner.has_bulge(), "A penis layered below the underwear was not a bulge.")
	TEST_ASSERT(!penis.is_exposed(), "A penis layered below the underwear was exposed.")
	TEST_ASSERT(!stroke.allow_act(partner, owner), "A penis interaction reached a penis layered below the underwear.")
	TEST_ASSERT(rub.allow_act(partner, owner), "A bulge interaction was refused on a penis layered below the underwear.")
	TEST_ASSERT(penis.apply_layering_label("Normal"), "The layering writer was unavailable.")
	TEST_ASSERT(owner.has_bulge(), "A custom-layered penis under underwear was not a bulge.")
	TEST_ASSERT(penis.apply_visibility_label("Never show"), "The visibility writer was unavailable.")
	TEST_ASSERT(!owner.has_bulge(), "A penis set to never show was a bulge.")
	TEST_ASSERT(penis.apply_visibility_label("Hidden by clothes"), "The visibility writer was unavailable.")

	// A gloryhole relays the penis, so it relays its bulge too, from either side: it holds only one the penis pokes out
	// of (checked below). A wall portal shows the hips and butt: a wall-stuck body draws no bulge (portal_hides_bulge()),
	// so its bulge is offered nowhere, in person or at the relay, and draws it again once out.
	var/list/pair = make_portal_pair("wallstuck")
	var/obj/structure/lewd_portal/portal = pair[1]
	var/datum/interaction/headpat = allocate(/datum/interaction)
	headpat.name = "Headpat"
	TEST_ASSERT(!portal.relays_interaction(rub), "A wall portal relayed a bulge.")
	TEST_ASSERT(!portal.relays_interaction(grind, as_user = TRUE), "A wall portal relayed its occupant's own bulge.")
	TEST_ASSERT(!portal.relays_interaction(headpat), "A wall portal relayed an interaction with no lower body part.")
	TEST_ASSERT(!portal.relays_interaction(grope), "A wall portal relayed what pokes out of a bulge.")
	TEST_ASSERT(!portal.relays_interaction(flash, as_user = TRUE), "A wall portal relayed what pokes out of its occupant's own bulge.")
	TEST_ASSERT(owner.has_bulge() && rub.allow_act(partner, owner), "A bulge interaction was refused before the wall portal, so it can't be checked there.")
	TEST_ASSERT(portal.buckle_mob(owner, force = TRUE, check_loc = FALSE), "The wall portal couldn't start a session.")
	TEST_ASSERT(owner.portal_hides_bulge() && !owner.has_bulge(), "A wall-stuck occupant kept its bulge.")
	TEST_ASSERT(!rub.allow_act(partner, owner), "A bulge interaction was offered on a wall-stuck occupant.")
	portal.unbuckle_mob(owner, force = TRUE, can_fall = FALSE)
	TEST_ASSERT(owner.has_bulge() && rub.allow_act(partner, owner), "The bulge didn't come back once out of the wall portal.")
	portal.portal_mode = "gloryhole"
	TEST_ASSERT(portal.relays_interaction(rub), "A gloryhole did not relay a bulge.")
	TEST_ASSERT(portal.relays_interaction(grind, as_user = TRUE), "A gloryhole did not relay its occupant's own bulge.")
	TEST_ASSERT(!portal.relays_interaction(grind), "A gloryhole relayed the other side's bulge.")
	TEST_ASSERT(portal.relays_interaction(grope), "A gloryhole did not relay what pokes out of a bulge.")
	TEST_ASSERT(portal.relays_interaction(flash, as_user = TRUE), "A gloryhole did not relay what pokes out of its occupant's own bulge.")

	// The penis's own overlay draws the bulge: the jumpsuit's shape, tinted from the jumpsuit's cloth.
	owner.underwear = "Nude"
	var/obj/item/clothing/under/color/grey/pants = allocate(/obj/item/clothing/under/color/grey)
	TEST_ASSERT(owner.equip_to_slot_if_possible(pants, ITEM_SLOT_ICLOTHING), "Could not dress the test human again.")
	penis.set_size(4)
	TEST_ASSERT(penis.apply_arousal_label("Partly aroused"), "The half-hard writer was unavailable.")
	var/missing = bulge_missing(owner, penis, FALSE, 1)
	TEST_ASSERT(!missing, "A half-hard covered penis drew no bulge: [missing]")
	TEST_ASSERT(penis.apply_arousal_label("Very aroused"), "The hard writer was unavailable.")
	missing = bulge_missing(owner, penis, TRUE, 1)
	TEST_ASSERT(!missing, "A hard covered penis drew no bulge: [missing]")
	var/datum/bodypart_overlay/mutant/genital/penis/drawing = penis.bodypart_overlay
	TEST_ASSERT(drawing.bulge_palette?[BULGE_KIND_CLOTH] && drawing.bulge_palette?[BULGE_KIND_CLOTH] != "#808080", "The jumpsuit's colour wasn't sampled.")
	penis.set_size(12)
	missing = bulge_missing(owner, penis, TRUE, 4)
	TEST_ASSERT(!missing, "A long penis did not draw its size 4 bulge: [missing]")
	var/obj/item/clothing/suit/apron/overapron = allocate(/obj/item/clothing/suit/apron)
	TEST_ASSERT(owner.equip_to_slot_if_possible(overapron, ITEM_SLOT_OCLOTHING), "Could not put the apron back on.")
	TEST_ASSERT_NULL(drawing.bulge_key, "A hiding suit left the bulge drawn.")

	// What of the penis a bulge still shows (bulge_pokes_out()), for the interactions that need some of it to: nothing
	// under a hiding suit, nor through the jumpsuit, which covers all of it at size 4.
	TEST_ASSERT_EQUAL(owner.bulge_pokes_out(), NONE, "A penis under a hiding suit poked out.")
	owner.dropItemToGround(overapron)
	TEST_ASSERT(owner.has_bulge() && !owner.bulge_pokes_out(), "A penis the jumpsuit covers at size 4 poked out of it.")
	TEST_ASSERT(!portal.can_relay(owner), "A gloryhole took a penis the jumpsuit covers, which pokes out of nothing.")
	owner.dropItemToGround(pants)
	// Hard jeans at size 6: the tip past the waistband is drawn over the cloth, and the interactions that need it see it
	// on that participant alone.
	var/obj/item/clothing/under/pants/jeans/garment = allocate(/obj/item/clothing/under/pants/jeans)
	TEST_ASSERT(owner.equip_to_slot_if_possible(garment, ITEM_SLOT_ICLOTHING), "Could not put the jeans on.")
	penis.set_size(49)
	TEST_ASSERT_EQUAL(owner.bulge_pokes_out(), BULGE_POKES_PAST_CLOTH, "The tip past hard jeans at size 6 did not poke out over the cloth.")
	TEST_ASSERT(portal.can_relay(owner), "A gloryhole refused a penis poking out of hard jeans.")
	TEST_ASSERT(grope.allow_act(partner, owner), "An interaction needing the target's penis to poke out was refused on one that does.")
	TEST_ASSERT(!grope.allow_act(owner, partner), "A target pokes-out interaction checked the user.")
	TEST_ASSERT(flash.allow_act(owner, partner), "An interaction needing the user's penis to poke out was refused on one that does.")
	TEST_ASSERT(!flash.allow_act(partner, owner), "A self pokes-out interaction checked the target.")
	// Out counts as bare: whatever asks for a bare one reaches it, the bulge stays drawn, and the cloth-only bulge
	// interactions step aside
	TEST_ASSERT(penis.is_exposed() && owner.has_penis(REQUIRE_GENITAL_EXPOSED), "A tip out past hard jeans was not out.")
	TEST_ASSERT(stroke.allow_act(partner, owner), "A penis interaction was refused on a tip out past hard jeans.")
	TEST_ASSERT(owner.has_bulge() && owner.bulge_pokes_out(), "Counting the tip as out cleared the look it is out of.")
	TEST_ASSERT(!squeeze.allow_act(partner, owner), "A cloth-only bulge interaction was offered on a penis that is out.")
	TEST_ASSERT(owner.has_exposed_genitals() && length(owner.get_genital_description_lines()), "Examine did not describe a penis that is out.")
	owner.dropItemToGround(garment)
	// A hard loincloth at size 4 lifts its flap: the penis is drawn behind it, the cover cut away under the drape.
	var/obj/item/clothing/under/costume/loincloth/loincloth = allocate(/obj/item/clothing/under/costume/loincloth)
	TEST_ASSERT(owner.equip_to_slot_if_possible(loincloth, ITEM_SLOT_ICLOTHING), "Could not put the loincloth on.")
	penis.set_size(12)
	TEST_ASSERT_EQUAL(owner.bulge_pokes_out(), BULGE_POKES_UNDER_COVER, "The penis under a hard loincloth's drape did not poke out under the cover.")
	TEST_ASSERT(grope.allow_act(partner, owner), "An interaction needing the penis to poke out was refused under a hard loincloth.")
	TEST_ASSERT(stroke.allow_act(partner, owner), "A penis interaction was refused under a hard loincloth's drape.")
	// Wall-stuck, it draws no look, and the loincloth isn't cut for one.
	var/list/wall_pair = make_portal_pair("wallstuck")
	var/obj/structure/lewd_portal/wall = wall_pair[1]
	TEST_ASSERT(drawing.bulge_wanted_cut(owner, UNIFORM_LAYER), "A hard loincloth isn't cut, so the wall portal can't be checked for it.")
	TEST_ASSERT(wall.buckle_mob(owner, force = TRUE, check_loc = FALSE), "The wall portal couldn't start a session.")
	TEST_ASSERT_NULL(drawing.bulge_wanted_cut(owner, UNIFORM_LAYER), "A wall-stuck body's loincloth is cut for a bulge it doesn't draw.")
	wall.unbuckle_mob(owner, force = TRUE, can_fall = FALSE)
	owner.dropItemToGround(loincloth)
	// A revealing skirt hard at size 4 has its flap cut away: the shaft shows through it and over its cloth. Half hard it
	// is not cut, and the penis drawn behind it is not counted, though some of it can show below the hem: the gap
	// bulge_pokes_out() documents, pinned here.
	var/obj/item/clothing/under/costume/buttondown/skirt/skirt = allocate(/obj/item/clothing/under/costume/buttondown/skirt)
	TEST_ASSERT(owner.equip_to_slot_if_possible(skirt, ITEM_SLOT_ICLOTHING), "Could not put the skirt on.")
	TEST_ASSERT_EQUAL(owner.bulge_pokes_out(), BULGE_POKES_PAST_CLOTH|BULGE_POKES_UNDER_COVER, "The shaft through a hard revealing skirt did not poke out both ways.")
	TEST_ASSERT(stroke.allow_act(partner, owner), "A penis interaction was refused on the shaft through a hard revealing skirt.")
	TEST_ASSERT(penis.apply_arousal_label("Partly aroused"), "The half-hard writer was unavailable.")
	TEST_ASSERT(drawing.bulge_key && drawing.bulge_anatomy_behind && !drawing.bulge_uniform_cut, "The half-hard skirt no longer draws the penis behind it uncut: the gap this pins has changed.")
	TEST_ASSERT_EQUAL(owner.bulge_pokes_out(), NONE, "A penis behind a skirt not cut for it poked out.")
	TEST_ASSERT(!grope.allow_act(partner, owner), "An interaction needing the penis to poke out was offered behind an uncut skirt.")
	TEST_ASSERT(!stroke.allow_act(partner, owner), "A penis interaction reached a penis behind an uncut skirt.")
	owner.dropItemToGround(skirt)

/// What the chest is missing of the jumpsuit's bulge shape for this form and size, in its white kind masks; null when
/// it draws it.
/datum/unit_test/portal_test/bulge/proc/bulge_missing(mob/living/carbon/human/owner, obj/item/organ/genital/penis/penis, hard, size)
	var/datum/bodypart_overlay/mutant/genital/penis/drawing = penis.bodypart_overlay
	var/datum/bulge_print_template/shape = bulge_shape(/datum/bulge_family/jumpsuits, hard, size, FALSE, /datum/sprite_accessory/genital/penis/human, penis.uses_skintones)
	if(!shape)
		return "no jumpsuit shape"
	if(!drawing.bulge_key)
		return "no look"
	if(drawing.bulge_template != shape)
		return "the look's shape is [drawing.bulge_template?.key], not [shape.key]"
	var/list/missing = shape.masks?.Copy()
	missing?.RemoveAll(FALSE)
	if(!length(missing))
		return "the shape has no kind masks"
	for(var/image/drawn as anything in owner.drawn_limb_icons(BODY_ZONE_CHEST))
		missing -= drawn.icon
	if(length(missing))
		return "the chest is missing [length(missing)] kind masks for chest key [owner.icon_render_keys[BODY_ZONE_CHEST]]"
	return null

/// Capture the public emote and the private scent lookup without connected clients.
/mob/living/carbon/human/consistent/scent_test
	var/last_emote
	var/mob/living/carbon/human/last_smelt

/mob/living/carbon/human/consistent/scent_test/audible_message(message, deaf_message, hearing_distance, self_message, audible_message_flags, separation, pref_to_check)
	last_emote = message

/mob/living/carbon/human/consistent/scent_test/can_see_erp_flavor(mob/living/carbon/human/target)
	return TRUE

/mob/living/carbon/human/consistent/scent_test/smell_human(mob/living/carbon/human/target)
	last_smelt = target
	return TRUE

/datum/unit_test/scent_emotes/Run()
	var/mob/living/carbon/human/consistent/scent_test/sniffer = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/faced = allocate(/mob/living/carbon/human/consistent, get_step(sniffer, EAST))
	sniffer.setDir(EAST)
	// Avoid the audio cooldown while testing consecutive emotes.
	ADD_TRAIT(sniffer, TRAIT_MUTE, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(sniffer.emote("sniff", intentional = TRUE), "Could not sniff.")
	TEST_ASSERT_EQUAL(sniffer.last_emote, "sniffs.", "A plain sniff targeted the person in front.")
	TEST_ASSERT_NULL(sniffer.last_smelt, "A plain sniff read someone's scent.")

	sniffer.nextsoundemote = 0
	TEST_ASSERT(sniffer.emote("smell", intentional = TRUE), "Could not use the scent emote.")
	TEST_ASSERT_EQUAL(sniffer.last_emote, "sniffs [faced].", "Smell did not name the person in front.")
	TEST_ASSERT_EQUAL(sniffer.last_smelt, faced, "Smell did not read the faced person's scent.")

	var/mob/living/carbon/human/consistent/pulled = allocate(/mob/living/carbon/human/consistent, get_step(sniffer, NORTH))
	sniffer.start_pulling(pulled)
	sniffer.setDir(EAST)
	sniffer.last_smelt = null
	sniffer.nextsoundemote = 0
	sniffer.emote("sniffs", intentional = TRUE)
	TEST_ASSERT_EQUAL(sniffer.last_emote, "sniffs.", "A plain sniff targeted the person being pulled.")
	TEST_ASSERT_NULL(sniffer.last_smelt, "A plain sniff read the pulled person's scent.")

	sniffer.nextsoundemote = 0
	sniffer.emote("smells", intentional = TRUE)
	TEST_ASSERT_EQUAL(sniffer.last_smelt, pulled, "Smell should prefer the person being pulled.")

	sniffer.last_emote = null
	sniffer.last_smelt = null
	ADD_TRAIT(pulled, TRAIT_QUICKREFLEXES, TRAIT_SOURCE_UNIT_TESTS)
	sniffer.nextsoundemote = 0
	sniffer.emote("smell", intentional = TRUE)
	TEST_ASSERT_NULL(sniffer.last_emote, "A blocked scent emote named a target.")
	TEST_ASSERT_NULL(sniffer.last_smelt, "A blocked scent emote read someone's scent.")
