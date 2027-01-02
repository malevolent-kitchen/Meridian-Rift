/// How long the recipient has to answer the mirror before it declines for them.
#define CUSTOM_SPRITE_MIRROR_TIMEOUT (120 SECONDS)

/// This body's worn clothing overlays, in layer order. Held items are left out.
/proc/custom_sprite_worn_overlays(mob/living/carbon/human/source)
	. = list()
	for(var/layer in GLOB.worn_overlay_layers)
		if(layer == HANDS_LAYER)
			continue
		var/overlays = source?.overlays_standing?[layer]
		if(overlays)
			. += overlays

/**
 * A body without its hair, so nothing hanging off the head covers the limb being drawn on.
 *
 * A copied appearance holds appearances, not the images they were built from, so subtracting the
 * mob's own hair overlays silently does nothing. Dropping the layer through the mob and putting it
 * straight back does, and nothing else reads the body in between.
 */
/proc/custom_sprite_limb_appearance(mob/living/carbon/human/body)
	var/list/hair = body.overlays_standing[HAIR_LAYER]
	if(!length(hair))
		return new /mutable_appearance(body.appearance)
	body.remove_overlay(HAIR_LAYER)
	var/mutable_appearance/appearance = new(body.appearance)
	body.overlays_standing[HAIR_LAYER] = hair
	body.apply_overlay(HAIR_LAYER)
	return appearance

/**
 * Whether a bodypart overlay hangs over the canvas's paint: every mutant part except the taur body,
 * which carries its own paint, and a moth chest's extra arms. With `parts`, the canvas shows the body
 * parts that take paint, and those carry their own too.
 */
/proc/custom_sprite_obstructing_overlay(datum/bodypart_overlay/part, obj/item/bodypart/limb, mob/living/carbon/human/body, parts = FALSE)
	var/datum/bodypart_overlay/mutant/mutant_part = part
	if(!istype(mutant_part))
		return istype(part, /datum/bodypart_overlay/simple/moth_arms)
	if(istype(mutant_part, /datum/bodypart_overlay/mutant/taur_body))
		return FALSE
	return !parts || !mutant_part.custom_marking_zone() || !mutant_part.shows_custom_paint(limb, body)

/**
 * The looks that can hide paint: the hair, every mutant part drawn on the body, each piece of
 * underwear and, given a `wearer`, each item they have on. Each look carries its images, offset
 * the way get_limb_icon() draws them, the highest layer it draws on and a label for the window;
 * worn items are also marked `worn`. A part's look also lists the zones of the parts the canvas shows that are
 * drawn before it, as `over`: where they share a layer, it covers those. Looks come lowest layer first, so stamping them in order
 * leaves the topmost part at each pixel. Hidden parts, those that carry their own paint (the taur body
 * and, with `parts`, the body parts the canvas shows) and emissive images are left out. `key` collects
 * what each look is drawn from and where it lands, so rows flattened from these looks can be cached by
 * geometry.
 */
/proc/custom_sprite_cover_looks(mob/living/carbon/human/body, list/key, mob/living/carbon/human/wearer, parts = FALSE)
	var/list/looks = list()
	key += body.mob_height
	var/list/hair = body.overlays_standing[HAIR_LAYER]
	if(length(hair))
		var/list/look = custom_sprite_cover_look("hair", hair, key)
		if(look)
			looks += list(look)
		key += custom_sprite_hair_cover_key(body)
	// In the order the body draws its limbs, as custom_sprite_body_parts() goes.
	var/list/drawn_zones = list()
	for(var/limb_zone in body.get_all_limbs())
		var/obj/item/bodypart/limb = body.get_bodypart(limb_zone)
		for(var/datum/bodypart_overlay/part in limb?.bodypart_overlays)
			if(!custom_sprite_obstructing_overlay(part, limb, body, parts))
				var/datum/bodypart_overlay/mutant/shown_part = part
				var/zone = istype(shown_part) && shown_part.custom_marking_zone()
				if(zone)
					drawn_zones += zone
				continue
			if(!part.can_draw_on_bodypart(limb, body))
				continue
			var/datum/bodypart_overlay/mutant/mutant_part = part
			var/label = istype(mutant_part) ? replacetext(mutant_part.feature_key, "_", " ") : "chest arms"
			var/list/look = custom_sprite_cover_look(label, part.get_all_overlays(limb), key, body, part.offset_location)
			if(!look)
				continue
			look["over"] = drawn_zones.Copy()
			looks += list(look)
			// The part's render key names its art; generated icons have no path to key by.
			key += list(json_encode(part.icon_render_key(limb)), "[limb.limb_gender]|[part.offset_location]|[jointext(drawn_zones, ",")]")
	looks += custom_sprite_underwear_looks(body, key)
	if(wearer)
		looks += custom_sprite_worn_looks(wearer, key)
	// Lowest look first: the last one stamped on a pixel is the one on top.
	var/list/sorted = list()
	for(var/list/look as anything in looks)
		var/position = 1
		while(position <= length(sorted))
			var/list/other = sorted[position]
			if(other["layer"] > look["layer"])
				break
			position++
		sorted.Insert(position, list(look))
	return sorted

/// One of custom_sprite_cover_looks()' looks, made of these overlays, or null when all of them are emissive. Given a `body`, its height is applied to each first.
/proc/custom_sprite_cover_look(label, list/overlays, list/key, mob/living/carbon/human/body, body_area)
	var/list/images = list()
	var/top = -INFINITY
	for(var/mutable_appearance/image as anything in overlays)
		if(PLANE_TO_TRUE(image.plane) == EMISSIVE_PLANE)
			continue
		body?.apply_height(image, body_area)
		images += image
		top = max(top, image.layer)
		key += custom_sprite_placement_key(image)
	return length(images) ? list("label" = label, "layer" = top, "images" = images) : null

/// Each piece of underwear the body shows, as a look of its own: underwear, bra, undershirt and socks.
/proc/custom_sprite_underwear_looks(mob/living/carbon/human/body, list/key)
	. = list()
	var/list/pieces = list(
		list("underwear", UNDERWEAR_HIDE_UNDIES, body.underwear, body.underwear_color),
		list("bra", UNDERWEAR_HIDE_BRA, body.bra, body.bra_color),
		list("undershirt", UNDERWEAR_HIDE_SHIRT, body.undershirt, body.undershirt_color),
		list("socks", UNDERWEAR_HIDE_SOCKS, body.socks, body.socks_color),
	)
	var/visibility = body.underwear_visibility
	for(var/list/piece as anything in pieces)
		if(visibility & piece[2])
			continue
		// get_underwear_overlays() draws every piece that isn't hidden, so the rest are hidden while it draws this one.
		body.underwear_visibility = (visibility | UNDERWEAR_HIDE_ALL) & ~piece[2]
		var/list/images = body.get_underwear_overlays()
		body.underwear_visibility = visibility
		var/list/look = custom_sprite_cover_look(piece[1], images, key, body, ENTIRE_BODY)
		if(!look)
			continue
		. += list(look)
		key += list(json_encode(list(piece[1], piece[3], piece[4], body.physique, body.bodyshape)))

/// What the wearer has on, a look for each worn item, labelled by its name. Held items are left out.
/proc/custom_sprite_worn_looks(mob/living/carbon/human/wearer, list/key)
	. = list()
	// Each worn layer and the slot whose item it draws.
	var/static/list/worn_slots = list(
		list(UNIFORM_LAYER, ITEM_SLOT_ICLOTHING),
		list(ID_LAYER, ITEM_SLOT_ID),
		list(GLOVES_LAYER, ITEM_SLOT_GLOVES),
		list(SHOES_LAYER, ITEM_SLOT_FEET),
		list(EARS_LAYER, ITEM_SLOT_EARS),
		list(SUIT_LAYER, ITEM_SLOT_OCLOTHING),
		list(GLASSES_LAYER, ITEM_SLOT_EYES),
		list(BELT_LAYER, ITEM_SLOT_BELT),
		list(SUIT_STORE_LAYER, ITEM_SLOT_SUITSTORE),
		list(NECK_LAYER, ITEM_SLOT_NECK),
		list(BACK_LAYER, ITEM_SLOT_BACK),
		list(FACEMASK_LAYER, ITEM_SLOT_MASK),
		list(HEAD_LAYER, ITEM_SLOT_HEAD),
		list(HANDCUFF_LAYER, ITEM_SLOT_HANDCUFFED),
		list(LEGCUFF_LAYER, ITEM_SLOT_LEGCUFFED),
	)
	for(var/list/slot as anything in worn_slots)
		var/obj/item/item = wearer.get_item_by_slot(slot[2])
		var/worn = wearer.overlays_standing[slot[1]]
		if(!item || !worn)
			continue
		var/list/look = custom_sprite_cover_look("\the [item]", islist(worn) ? worn : list(worn), key)
		if(!look)
			continue
		look["worn"] = TRUE
		. += list(look)
		// Worn overlays are rebuilt whenever the item's look changes, so each one names its own art.
		for(var/image in look["images"])
			key += REF(image)

/// The look the head's hair images were built from: those icons are generated at runtime and can't be keyed by path.
/proc/custom_sprite_hair_cover_key(mob/living/carbon/human/body)
	var/obj/item/bodypart/head/head = body.get_bodypart(BODY_ZONE_HEAD)
	var/list/masks = list()
	for(var/datum/hair_mask/mask as anything in body.hair_masks)
		masks += "[mask.type]"
	var/list/hair_paint = head?.custom_head_drawing("hair")
	var/list/facial_paint = head?.custom_head_drawing("facial_hair")
	return json_encode(list(custom_style_live_hair_context(body, "hair"), custom_style_live_hair_context(body, "facial_hair"), custom_sprite_hash(hair_paint), custom_sprite_hash(facial_paint), masks))

/// An image's icon as text for a key: its path, or its reference when it was made at runtime and has none.
/proc/custom_sprite_icon_key(icon)
	return "[icon]" || REF(icon)

/// Where an image lands when flattened: its offsets and layer. Its art is keyed separately.
/proc/custom_sprite_placement_key(mutable_appearance/image)
	return "[image.pixel_x]|[image.pixel_y]|[image.pixel_w]|[image.pixel_z]|[image.layer]"

/// An image's art and where it lands, as text.
/proc/custom_sprite_image_key(mutable_appearance/image)
	return "[custom_sprite_icon_key(image.icon)]|[image.icon_state]|[custom_sprite_placement_key(image)]"

/// A body's look with worn overlays added, captured so its views can be flattened one at a time.
/proc/custom_sprite_preview_appearance(mob/living/carbon/human/body, list/worn_overlays)
	var/mutable_appearance/appearance = new(body.appearance)
	if(length(worn_overlays))
		appearance.overlays += worn_overlays
	return appearance

/// The canvas width a body's previews are flattened at: a taur organ widens it.
/proc/custom_sprite_preview_width(mob/living/carbon/human/body)
	return custom_sprite_taur_overlay(body) ? CUSTOM_SPRITE_TAUR_WIDTH : 32

/**
 * The canvas a body's markings need, as list(width, height). A taur organ or wings widen it, and ears, horns and head
 * accessories with tall art raise it, even while they're hidden, so it keeps its size.
 */
/proc/custom_sprite_markings_canvas(mob/living/carbon/human/body)
	RETURN_TYPE(/list)
	var/width = custom_sprite_preview_width(body)
	var/height = 32
	for(var/datum/bodypart_overlay/mutant/part as anything in custom_sprite_body_parts(body))
		var/zone = part.custom_marking_zone()
		width = max(width, custom_marking_zone_width(zone))
		if(custom_marking_zone_height(zone) > height && part.sprite_datum?.icon && get_icon_dimensions(part.sprite_datum.icon)["height"] > 32)
			height = custom_marking_zone_height(zone)
	return list(width, height)

/**
 * Front, Back, Right and Left data URLs of a captured look, without flipping any view, from one walk. Each
 * picture's PNG goes through the callback when one is given, in GLOB.cardinals order, and is kept under `name`
 * when one is given; see custom_sprite_draw_recipes().
 */
/proc/custom_sprite_render_views(mutable_appearance/appearance, width, datum/callback/publish, height = 32, name)
	return custom_sprite_draw_recipes(custom_sprite_view_recipes(appearance, width, height), publish, name)

/**
 * The rows a body's pictures need: taller while its hair drawing reaches above the head, and taller
 * again for a hairstyle drawn above it, such as Afro (Huge). `style` names a hairstyle other than
 * the body's own.
 */
/proc/custom_sprite_preview_height(mob/living/carbon/human/body, style)
	var/obj/item/bodypart/head/head = body.get_bodypart(BODY_ZONE_HEAD)
	var/list/lift = custom_sprite_hair_lift(body, style)
	return custom_sprite_height(head?.custom_hair) + max(0, lift[2])

/**
 * The recipient's mirror.
 *
 * In approval mode it shows the live look beside an exact proposed revision. Closing, declining
 * or letting it expire never implies acceptance. Permanent acceptance saves only after successful
 * application. Exporting the reviewed proposal doesn't apply it or change preferences.
 */
/datum/custom_sprite_mirror
	/// Salon session awaiting approval; null in the completed result window.
	var/datum/custom_sprite_salon/session
	/// Account bound to this mirror's approval and save actions.
	var/recipient_ckey
	/// Weak reference to the body being styled.
	var/datum/weakref/recipient_ref
	/// Exact proposal revision that Accept is allowed to approve.
	var/token
	/// Drawing kind shown in this mirror.
	var/target
	/// Region labels the proposal or result changes, for a tattoo.
	var/list/changes
	/// Whether the proposal restores the previous round style.
	var/restoration = FALSE
	/// Display name captured for the recipient's prompt.
	var/artist_name
	/// Direction -> image of the recipient before the proposal.
	var/list/before_urls
	/// Direction -> image of the exact proposed appearance.
	var/list/after_urls
	/// World time when an unanswered proposal expires.
	var/expires_at
	/// Result mode: style key -> each applied package.
	var/list/packages
	/// Recipient's spawned character slot eligible for a permanent save.
	var/slot
	/// Result status shown after a permanent save attempt.
	var/save_state
	/// Explanation accompanying the permanent save result.
	var/save_message
	/// Whether the latest save or export message reports a failure.
	var/message_error = FALSE
	/// Pending redraw after the recipient's look changed while they decide.
	var/refresh_timer
	/// The view the recipient's window shows.
	var/visible_direction = "2"
	/// What this mirror's pictures are kept under; see custom_sprite_draw_recipes().
	var/picture_name
	/// Canvas width the pictures are drawn at.
	var/picture_width = 32
	/// Canvas height the pictures are drawn at: taller when either look has tall hair.
	var/picture_height = 32

/datum/custom_sprite_mirror/New(datum/custom_sprite_salon/session, mob/living/carbon/human/recipient, list/applied_packages, slot)
	var/static/mirrors_made = 0
	picture_name = "mirror[++mirrors_made]"
	recipient_ckey = recipient.ckey
	recipient_ref = WEAKREF(recipient)
	if(!session)
		packages = list()
		for(var/key, package in applied_packages)
			packages[key] = custom_style_copy_package(package)
		var/list/first = packages[packages[1]]
		target = first["target"]
		changes = custom_sprite_salon_changes(packages)
		src.slot = slot
		return
	src.session = session
	token = session.proposal["token"]
	target = session.target
	var/list/proposed = session.proposal["packages"]
	changes = custom_sprite_salon_changes(proposed)
	restoration = !!session.restoration
	var/mob/artist = session.artist()
	artist_name = "[artist || "The artist"]"
	render_proposal(recipient)
	expires_at = world.time + CUSTOM_SPRITE_MIRROR_TIMEOUT
	addtimer(CALLBACK(src, PROC_REF(expire)), CUSTOM_SPRITE_MIRROR_TIMEOUT)

/datum/custom_sprite_mirror/Destroy()
	var/datum/custom_sprite_salon/owner = session
	session = null
	SStgui.close_uis(src)
	owner?.close_mirror()
	custom_sprite_forget_pictures(picture_name)
	return ..()

/// Captures the recipient as they look now and the same body wearing the proposal, and draws every view of both.
/datum/custom_sprite_mirror/proc/render_proposal(mob/living/carbon/human/recipient)
	var/list/worn = custom_sprite_worn_overlays(recipient)
	// With ERP off they don't see their own genitals in the game either.
	var/datum/preferences/preferences = GLOB.preferences_datums[recipient_ckey]
	var/unseen = preferences?.read_preference(/datum/preference/toggle/master_erp_preferences) ? NONE : HIDE_DRAWN_ALL
	var/mob/living/carbon/human/dummy/body = custom_sprite_salon_dummy(recipient, unseen)
	var/mutable_appearance/before_appearance = custom_sprite_preview_appearance(body, worn)
	var/before_height = custom_sprite_preview_height(body)
	custom_sprite_apply_round_styles(body, session.proposal["packages"], session.recipient_emissives)
	var/mutable_appearance/after_appearance = custom_sprite_preview_appearance(body, worn)
	// Tattoos on wings or tall ears need the room their canvas has.
	var/list/canvas = target == "markings" ? custom_sprite_markings_canvas(body) : list(custom_sprite_preview_width(body), 32)
	picture_width = canvas[1]
	picture_height = max(before_height, custom_sprite_preview_height(body), canvas[2])
	qdel(body)
	before_urls = custom_sprite_render_views(before_appearance, picture_width, null, picture_height, "[picture_name]_before")
	after_urls = custom_sprite_render_views(after_appearance, picture_width, null, picture_height, "[picture_name]_after")

/// Redraws both pictures shortly after the recipient's look changes, once for a burst of changes.
/datum/custom_sprite_mirror/proc/schedule_refresh()
	if(session && !refresh_timer)
		refresh_timer = addtimer(CALLBACK(src, PROC_REF(refresh)), 1 SECONDS, TIMER_STOPPABLE)

/// Recaptures both looks, redraws them and sends the pictures to the open window.
/datum/custom_sprite_mirror/proc/refresh()
	refresh_timer = null
	var/mob/living/carbon/human/recipient = recipient()
	if(!session || !recipient)
		return
	render_proposal(recipient)
	update_static_data_for_all_viewers()

/// The countdown ran out: tells the recipient and declines.
/datum/custom_sprite_mirror/proc/expire()
	var/mob/recipient = recipient_ref?.resolve()
	to_chat(recipient, span_warning("The mirror preview expired without approval."))
	session?.decline(null, "didn't respond to")

/// The recipient's body, or null once it's gone or another player controls it.
/datum/custom_sprite_mirror/proc/recipient()
	var/mob/living/carbon/human/recipient = recipient_ref?.resolve()
	return !QDELETED(recipient) && recipient.ckey == recipient_ckey ? recipient : null

/datum/custom_sprite_mirror/ui_state(mob/user)
	return GLOB.always_state

/datum/custom_sprite_mirror/ui_status(mob/user, datum/ui_state/state)
	return user && user == recipient() ? UI_INTERACTIVE : UI_CLOSE

/datum/custom_sprite_mirror/ui_interact(mob/user, datum/tgui/ui)
	if(user != recipient())
		return
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "CustomSpriteMirror", "Mirror")
		ui.set_autoupdate(!!session)
		ui.open()

/datum/custom_sprite_mirror/ui_static_data(mob/user)
	return list(
		"mode" = session ? "approval" : "result",
		"label" = custom_sprite_salon_label(target),
		"changes" = changes,
		"artistName" = artist_name,
		"restoration" = restoration,
		"token" = token,
		"before" = before_urls,
		"after" = after_urls,
	)

/datum/custom_sprite_mirror/ui_data(mob/user)
	return list(
		"timeout" = session ? CLAMP01((expires_at - world.time) / CUSTOM_SPRITE_MIRROR_TIMEOUT) : null,
		"canSave" = !session && save_state != "saved",
		"saveState" = save_state,
		"saveMessage" = save_message,
		"messageError" = message_error,
		"visibleView" = visible_direction,
	)

/datum/custom_sprite_mirror/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(. || ui.user != recipient())
		return
	if(session && world.time >= expires_at)
		expire()
		return TRUE
	switch(action)
		if("setView")
			var/direction = params["dir"]
			if(!session || !(direction in GLOB.custom_style_directions) || direction == visible_direction)
				return FALSE
			visible_direction = direction
			return TRUE
		if("accept", "acceptPermanent")
			if(session && istext(params["token"]) && params["token"] == token)
				session.accept(ui.user, token, save_permanently = action == "acceptPermanent")
			return TRUE
		if("decline")
			session?.decline(ui.user)
			return TRUE
		if("save")
			if(!session)
				save_style(ui.user)
			return TRUE
		if("export")
			if(!session || params["token"] != token || session.proposal?["token"] != token)
				return TRUE
			var/error = session.export_proposal(ui.user.client)
			save_message = error || "Style exported."
			message_error = !!error
			return TRUE
		if("close")
			if(!session)
				qdel(src)
			return TRUE

/datum/custom_sprite_mirror/ui_close(mob/user)
	if(session)
		session.decline(user, "closed the mirror without approving")
	else if(!QDELETED(src))
		qdel(src)

/**
 * Saves the applied styles to the recipient's spawned character slot, in one write.
 *
 * The slot must still be selected and still be this character. Unsaved hair or marking edits in
 * character setup are rejected rather than overwritten. Failure leaves the round appearance applied.
 */
/datum/custom_sprite_mirror/proc/save_style(mob/living/carbon/human/user)
	var/datum/preferences/preferences = GLOB.preferences_datums[recipient_ckey]
	slot = preferences?.default_slot
	var/label = custom_sprite_salon_label(target)
	var/error = custom_style_spawned_slot_problem(user, preferences)
	if(!error)
		for(var/_key, package in packages)
			if(custom_style_package_hash(custom_sprite_live_package(user, package["target"], package["zone"])) != custom_style_package_hash(custom_sprite_live_package_from(package, user)))
				error = "Your [label] changed after it was applied."
				break
	// Character setup keeps one editor per target: every markings region shares the whole-body editor.
	if(!error && preferences.custom_sprite_editors?[target])
		error = "Close the matching custom editor in character setup, then try again."
	if(!error)
		var/list/saved = list()
		for(var/_key, package in packages)
			saved += list(package)
		error = preferences.commit_custom_styles(saved, slot, assoc_to_keys(packages), reject_pending_hair = TRUE, reject_pending_markings = TRUE)
	if(error)
		save_state = "error"
		message_error = TRUE
		save_message = "[error] Your style is still applied this round."
		return FALSE
	save_state = "saved"
	message_error = FALSE
	save_message = "Saved for future rounds."
	log_game("[key_name(user)] saved a salon [label][length(changes) ? " ([jointext(changes, ", ")])" : ""] to character slot [slot].")
	return TRUE

/**
 * Returns why a body's style can't be saved to the selected character slot, or null when it can.
 *
 * Without these checks a save could land on whichever character happens to be selected in
 * character setup instead of the one this body spawned as.
 */
/proc/custom_style_spawned_slot_problem(mob/living/carbon/human/body, datum/preferences/preferences)
	var/datum/client_interface/player = GET_CLIENT(body)
	if(!preferences || player?.prefs != preferences)
		return "Your character preferences aren't loaded."
	// Characters spawned by an admin have no recorded slot, so the saved name decides who this is.
	var/spawned_slot = body.mind?.original_character_slot_index
	if(spawned_slot && spawned_slot != preferences.default_slot)
		return "Select the character slot you spawned with in character setup, then try again."
	if(preferences.read_preference(/datum/preference/name/real_name) != body.real_name)
		return "The selected character slot belongs to a different character."
	return null

/// The live form of an applied package: emission follows the body's current permission.
/proc/custom_sprite_live_package_from(list/package, mob/living/carbon/human/body)
	var/datum/preferences/preferences = GLOB.preferences_datums[body.ckey]
	var/allow_emissives = preferences?.read_preference(/datum/preference/toggle/allow_emissives)
	var/list/drawing = custom_sprite_appearance_drawing(package["drawing"], allow_emissives)
	var/list/markings = package["markings"]
	if(isnull(markings))
		markings = custom_sprite_live_package(body, package["target"], package["zone"])["markings"]
	else if(!allow_emissives)
		markings = custom_style_copy_markings(markings)
		for(var/list/entry as anything in markings)
			entry["emissive"] = FALSE
	return custom_style_package(package["target"], package["zone"], custom_sprite_validate(drawing, allow_appendages = package["target"] == "hair"), package["hair"], markings)

#undef CUSTOM_SPRITE_MIRROR_TIMEOUT
