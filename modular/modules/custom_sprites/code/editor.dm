/// Editing can be disabled without removing any saved appearance.
/datum/config_entry/flag/disallow_custom_sprite_editing

/// Character setup's side of the custom sprite editors: opening them, which markings have a drawing, and putting drawings on the character.
/datum/preference_middleware/custom_sprites
	action_delegations = list("open_custom_sprite_editor" = PROC_REF(open_editor))

/datum/preference_middleware/custom_sprites/get_ui_data(mob/user)
	preferences.load_custom_sprites()
	// An empty canvas saves as no drawing, so any saved drawing has paint on it.
	return list(
		"allow_custom_sprite_editing" = !CONFIG_GET(flag/disallow_custom_sprite_editing),
		"custom_marking_zones" = assoc_to_keys(preferences.custom_limb_markings),
	)

/datum/preference_middleware/custom_sprites/apply_to_human(mob/living/carbon/human/target, datum/preferences/preferences, visuals_only = FALSE)
	preferences.load_custom_sprites()
	var/allow_emissives = preferences.read_preference(/datum/preference/toggle/allow_emissives)
	target.dna.custom_hair = custom_sprite_appearance_drawing(preferences.custom_hair, allow_emissives)
	target.dna.custom_facial_hair = custom_sprite_appearance_drawing(preferences.custom_facial_hair, allow_emissives)
	target.dna.custom_limb_markings = null
	for(var/body_zone, drawing in preferences.custom_limb_markings)
		LAZYSET(target.dna.custom_limb_markings, body_zone, custom_sprite_appearance_drawing(drawing, allow_emissives))
	target.sync_custom_sprite_appearance()

/datum/preference_middleware/custom_sprites/pre_set_preference(mob/user, preference, value)
	// A style/species change must not leave an editor using the old palette or geometry.
	return !preferences.finish_custom_sprite_editors_for_change(user)

/**
 * Setup actions that change the body or its markings outside set_preference save and close open editors first, as
 * preference changes do. Most of those actions send the window only what they change; a drawing saved on the way
 * changes more of it, so then the window gets all of its data again.
 */
/datum/preferences/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	var/static/list/body_actions = list("set_bodypart_aug", "set_bodypart_aug_style", "add_marking", "change_marking", "color_marking", "reset_marking_color", "remove_marking", "change_emissive", "set_preset", "surprise_markings", "randomize_character")
	if(!(action in body_actions))
		return ..()
	var/editors_open = LAZYLEN(custom_sprite_editors)
	if(!finish_custom_sprite_editors_for_change(ui?.user))
		return TRUE
	return ..() || editors_open

/datum/preference_middleware/custom_sprites/on_new_character(mob/user)
	preferences.load_custom_sprites()

/// Character setup's action: opens (or focuses) the editor for a target, after the config and ownership checks.
/datum/preference_middleware/custom_sprites/proc/open_editor(list/params, mob/user)
	if(CONFIG_GET(flag/disallow_custom_sprite_editing) || user?.client != preferences.parent)
		return FALSE
	var/target = params["target"]
	var/body_zone = params["body_zone"]
	if(target == "markings" ? (!istext(body_zone) || !(body_zone in GLOB.custom_marking_zone_labels)) : (!custom_style_hair_target(target) || !isnull(body_zone)))
		return FALSE
	if(open_deferred(target, body_zone, user))
		return TRUE
	if(target == "markings")
		var/datum/custom_sprite_editor/markings/whole_body = markings_editor(body_zone)
		whole_body.ui_interact(user)
		return TRUE
	var/datum/custom_sprite_editor/editor = preferences.custom_sprite_editors?[target]
	if(!editor)
		editor = new(preferences, target)
		LAZYSET(preferences.custom_sprite_editors, target, editor)
	editor.ui_interact(user)
	return TRUE

/// The character's one whole-body markings editor, opened on a limb or moved to it.
/datum/preference_middleware/custom_sprites/proc/markings_editor(body_zone)
	var/datum/custom_sprite_editor/markings/editor = preferences.custom_sprite_editors?["markings"]
	if(editor)
		editor.focus_region(body_zone)
		return editor
	editor = new(preferences, body_zone)
	LAZYSET(preferences.custom_sprite_editors, "markings", editor)
	return editor

/**
 * One draft and its window. This base type is the character preferences context: it is bound
 * to its owner, slot and saved drawing, and saves to the character.
 *
 * Other contexts, such as the salon, reuse the same workspace, tools, palette, history,
 * blending, preview renderer, import and export by overriding the context hooks below.
 */
/datum/custom_sprite_editor
	/// Selects preferences or salon actions and window wording.
	var/context = "preferences"
	/// Optional salon owner; the context stays salon even after this session is detached.
	var/datum/custom_sprite_salon/session
	/// Supplies Custom swatches. In the preferences context it is also the saved character.
	var/datum/preferences/preferences
	/// Editable pixels, palette and undo history for this draft.
	var/datum/sprite_editor_workspace/custom_sprite/workspace
	/// Layer and direction -> list(last codes sent, serial). Empty on a fresh window or a resync.
	var/list/sent_views
	/// Each change of codes gets a fresh serial so the window can detect skipped updates.
	var/view_serial = 0
	/// Key in the data -> the preview picture or glow the window last got under it. Empty on a fresh window or a resync.
	var/list/sent_pictures = list()
	/// Private dummy used to build guides and previews; released on close.
	var/mob/living/carbon/human/dummy/preview_body
	/// Drawing kind: hair, facial_hair or markings. Also this editor's key in the preferences editor registry.
	var/target
	/// Character slot bound when this editor opened.
	var/slot
	/// Appearance identity of the last rendered preview.
	var/preview_hash
	/// Pending preview debounce timer, cancelled when the editor closes.
	var/preview_timer
	/// Prevents actions and duplicate saves during teardown.
	var/closing = FALSE
	/// Successful save counter used for the UI's acknowledgement flash.
	var/save_revision = 0
	/// Failure message from the last attempted save.
	var/save_error
	/// Effective brush color after any Custom color blending.
	var/selected_color
	/// Original Custom swatch, retained when blended colors coincide.
	var/selected_custom_color
	/// Brush blending mode: literal, hair, mutant or tint.
	var/color_mode = "literal"
	/// Chosen multiplier for Blend with color; white has no effect.
	var/custom_tint = "#ffffff"
	/// Direction -> native guide icon for the eyedropper, drawn the first time it's wanted; see guide_icon().
	var/list/guide_icons = list()
	/// Direction -> the iconforge recipe each guide picture was drawn from.
	var/list/guide_recipes
	/// The guide look the guide pictures were drawn from. All four views are drawn together.
	var/mutable_appearance/guides_drawn_for
	/// What this editor's pictures are kept under; see custom_sprite_draw_recipes().
	var/picture_name
	/// Direction -> private guide image sent to the editor.
	var/list/guide_urls = list()
	/// Direction -> private preview image sent to the editor.
	var/list/preview_urls = list()
	/// Colors sampled from the current hair or native markings.
	var/list/sampled_palette
	/// Eyedropper colors retained as literal palette choices.
	var/list/guide_palette = list()
	/// The hair look the current guides and palette were built from.
	var/resources_hair
	/// The native markings the current guides and sampled palette were built from.
	var/resources_markings
	/// Whether guide geometry and images are available for this draft.
	var/resources_ready = FALSE
	/// Increments on every draft change. Dialogs that yield compare it before changing anything.
	var/draft_revision = 0
	/// An import or restoration waiting for the owner to confirm its preview.
	var/list/candidate
	/// Candidate key -> its four previews, kept while the resources they were drawn on last. Restoring the same style twice draws nothing.
	var/list/candidate_cache = list()
	/// Safe import or export failure message for the owner.
	var/transfer_error
	/// A passing message for the owner, such as an import or export finishing. Set through notify().
	var/transfer_notice
	/// Counts notify() calls, so the window shows each notice for a moment, even one that repeats the last.
	var/notice_revision = 0
	/// Whether guides, previews and the sampled palette include the base look's gradient.
	var/show_gradient = TRUE
	/// Drawing bounds as the body allows them, before any views are locked.
	var/list/unlocked_bounds
	/// Whether the body parts that take paint are off a markings canvas, so what is behind them can be painted. Previews always show them.
	var/hide_parts = FALSE
	/// Whether underwear is left out of guides and previews.
	var/hide_underwear = FALSE
	/// Whether a previous saved style differs from the draft, as of the last preview refresh or save.
	var/can_restore_previous = FALSE
	/// Guides, the draw mask or the region map changed since the window last received static data.
	var/static_dirty = FALSE
	/// Part of the static data -> the key it had when the window was last sent it, see needs_static().
	var/list/static_sent = list()
	/// TRUE only while ui_interact() sends static data to an open window, which still has what it was sent before. One that opens or loads again needs all of it.
	var/updates_window = FALSE
	/// The view the window shows.
	var/visible_direction = "2"
	/// The guide's look as the last rebuild captured it.
	var/mutable_appearance/guide_appearance
	/// Hair and parts drawn over the body, captured with the guide, lowest layer first. Paint under them is hidden in game.
	var/list/cover_looks
	/// Direction -> 32 row strings marking which of cover_looks covers each canvas pixel.
	var/list/cover_rows = list()
	/// What cover_looks were built from, so their rows come from the shared cache.
	var/cover_key
	/// Where the hair guide's window sits, list(x, z) pixels from the tile: where custom hair paint is drawn, lifted with its hairstyle.
	var/list/guide_lift
	/// Direction -> TRUE for views whose guide, or its cover rows, predate the last rebuild.
	var/list/stale_guides = list()
	/// The previewed look for preview_hash.
	var/mutable_appearance/preview_appearance
	/// Canvas width previews are drawn at.
	var/preview_width = 32
	/// Canvas height previews are drawn at: taller for the tall hair canvas.
	var/preview_height = 32
	/// Direction -> TRUE for views whose preview predates preview_hash.
	var/list/stale_previews = list()
	/// Direction -> the iconforge recipe of each view of preview_appearance, from one walk.
	var/list/preview_recipes
	/// The preview look preview_recipes were walked from.
	var/mutable_appearance/preview_recipes_for
	/// Whether the window has its preview's lights off, so previews come with what glows in them.
	var/lights_off = FALSE
	/// Direction -> the glow of that view's preview picture, drawn only with the lights off: a data URL, or "" when
	/// nothing in the view glows. A view has none until its glow is drawn, and loses it when its picture is drawn again.
	var/list/glow_urls = list()
	/// Direction -> the iconforge recipe of each view's glow, from one walk of preview_appearance's emissive overlays,
	/// or null when nothing in it glows; see glow.dm.
	var/list/glow_recipes
	/// The preview look glow_recipes were walked from.
	var/mutable_appearance/glow_recipes_for

/datum/custom_sprite_editor/New(datum/preferences/preferences, target)
	var/static/editors_made = 0
	picture_name = "editor[++editors_made]"
	src.preferences = preferences
	src.target = target
	// Start the way character setup is already previewing the character.
	if(can_hide_underwear() && (preferences.preview_pref in list(PREVIEW_PREF_NAKED, PREVIEW_PREF_NAKED_AROUSED)))
		hide_underwear = TRUE
	slot = preferences?.default_slot
	var/list/package = initial_package()
	preview_body = create_preview_body()
	workspace = create_workspace(package)
	workspace.owner_ref = WEAKREF(src)
	rebuild_resources(reuse_body = TRUE)
	selected_color = length(workspace.palette) ? workspace.palette[1] : null
	refresh_preview()

/datum/custom_sprite_editor/Destroy()
	session?.stop_drawing_sounds()
	session = null
	SStgui.close_uis(src)
	SScustom_sprite_work.queue -= src
	pending_work = NONE
	QDEL_NULL(workspace)
	drop_pending_body()
	QDEL_NULL(preview_body)
	preferences = null
	guide_icons = null
	candidate = null
	custom_sprite_forget_pictures(picture_name)
	return ..()

/// Context hook: the package the draft starts from.
/datum/custom_sprite_editor/proc/initial_package()
	return preferences.custom_style_saved_package(target)

/// Context hook: the draft's workspace, built from the starting package.
/datum/custom_sprite_editor/proc/create_workspace(list/package)
	var/datum/sprite_editor_workspace/custom_sprite/new_workspace = new(package["drawing"], list(), null, null, null, custom_sprite_hair_canvas_height(target, package["hair"]))
	new_workspace.hair_context = package["hair"]
	new_workspace.bake_tint()
	if(!package["drawing"])
		new_workspace.tint = "#ffffff"
	return new_workspace

/// Context hook: a private body showing the appearance being drawn on, or null when unavailable.
/datum/custom_sprite_editor/proc/create_preview_body()
	if(context == "salon")
		var/mob/living/carbon/human/recipient = session?.recipient_ref?.resolve()
		if(QDELETED(recipient))
			return null
		session.update_unseen()
		return custom_sprite_salon_dummy(recipient, session.unseen)
	var/mob/living/carbon/human/dummy/drawing/body = new
	preferences.apply_prefs_to(body, TRUE, visuals_only = TRUE)
	return body

/// The body a drawing editor shows, at average height whatever its own. Its pictures leave out the filters that stretch limbs, so parts that moved for a height would leave the pixels they're painted on.
/mob/living/carbon/human/dummy/drawing/stretches_each_image()
	return FALSE

/// Context hook: whether this destination may use emissive paint.
/datum/custom_sprite_editor/proc/emissives_allowed()
	return context == "salon" ? session?.recipient_emissives : preferences.read_preference(/datum/preference/toggle/allow_emissives)

/**
 * Applies the context's current view locks to the drawing bounds.
 *
 * Locks can change while the window is open, so this runs on every update and before every action
 * rather than only when the preview body is rebuilt. So can what a salon artist may see, which has that body made again.
 *
 * Returns TRUE when the locks changed.
 */
/datum/custom_sprite_editor/proc/sync_locked_views(push = TRUE)
	session?.update_unseen()
	if(!length(unlocked_bounds) || !islist(workspace.draw_bounds))
		return FALSE
	var/list/locked = locked_directions()
	var/changed = FALSE
	for(var/direction, bounds in unlocked_bounds)
		var/list/allowed = (direction in locked) ? list(0, 0, -1, -1) : bounds
		var/list/current = workspace.draw_bounds[direction]
		// A view with no drawable pixels has no box at all; none on both sides is no change.
		if(isnull(allowed) ? isnull(current) : compare_list(current, allowed))
			continue
		workspace.draw_bounds[direction] = allowed?.Copy()
		changed = TRUE
	if(changed)
		clear_selection_preview(schedule = TRUE)
	if(changed && push)
		push()
	return changed

/// Context hook: the window's title. BYOND shows it until the interface draws its own, so the two match.
/datum/custom_sprite_editor/proc/window_title()
	var/static/list/titles = list("hair" = "Custom Hair", "facial_hair" = "Custom Facial Hair")
	return titles[target] || "Custom Markings"

/// Context hook: views that can't be painted right now, beyond the drawing's own bounds.
/datum/custom_sprite_editor/proc/locked_directions()
	return session?.locked_directions()

/// Context hook: whether this context may change the base hair look from inside the editor.
/datum/custom_sprite_editor/proc/can_change_hair()
	return custom_style_hair_target(target) && !!preferences

/// Context hook: why an imported hair look can't be used here, or null.
/datum/custom_sprite_editor/proc/hair_context_problem(list/hair)
	return preferences.custom_style_hair_problem(hair, target)

/// Context hook: the appearance guides render. A markings guide leaves out the hair, which takes no markings and hides what does.
/datum/custom_sprite_editor/proc/render_appearance(mob/living/carbon/human/body)
	return custom_style_hair_target(target) ? body : custom_sprite_limb_appearance(body)

/// Context hook: whether body parts can be taken off the canvas, to paint the body behind them.
/datum/custom_sprite_editor/proc/can_hide_parts()
	return FALSE

/// Context hook: whether underwear can be left out of guides and previews.
/datum/custom_sprite_editor/proc/can_hide_underwear()
	return context != "salon" && target == "markings"

/**
 * Takes tails and other parts that hang over the canvas's paint off the preview body while the guide is drawn. Parts the
 * canvas shows stay.
 *
 * Only the guide leaves them out: rebuild_resources() puts them back once the guides are rendered,
 * so previews still show the whole look. A taur body carries its own drawing, so it always stays.
 *
 * Returns the removed overlays, each mapped to the limb it came off, or null when nothing was removed. The caller
 * redraws the body.
 */
/datum/custom_sprite_editor/proc/hide_obstructing_parts()
	var/list/hidden
	for(var/obj/item/bodypart/limb as anything in preview_body.bodyparts)
		for(var/datum/bodypart_overlay/part in LAZYCOPY(limb.bodypart_overlays))
			if(!custom_sprite_obstructing_overlay(part, limb, preview_body, !hide_parts))
				continue
			limb.remove_bodypart_overlay(part, FALSE)
			LAZYSET(hidden, part, limb)
	return hidden

/// Takes the paint off the preview body's parts while the guide is drawn. Returns each painted part mapped to its paint.
/datum/custom_sprite_editor/proc/take_part_paint()
	. = list()
	for(var/datum/bodypart_overlay/mutant/part as anything in custom_sprite_body_parts(preview_body))
		if(part.custom_paint)
			.[part] = part.custom_paint
			part.custom_paint = null

/// Context hook: worn overlays to add to guides and previews. Character setup adds none.
/datum/custom_sprite_editor/proc/render_overlays()
	return context == "salon" ? custom_sprite_worn_overlays(session?.recipient()) : null

/// Shows the owner a passing message in the window's status line.
/datum/custom_sprite_editor/proc/notify(text)
	transfer_notice = text
	notice_revision++

/// Context hook: called after every change to the draft.
/datum/custom_sprite_editor/proc/draft_changed()
	clear_selection_preview()
	draft_revision++
	session?.draft_changed()

/// Marks the draft changed and schedules its debounced preview, as every window edit does.
/datum/custom_sprite_editor/proc/draft_edited()
	draft_changed()
	preview_timer = addtimer(CALLBACK(src, PROC_REF(request_refresh)), 0.6 SECONDS, TIMER_UNIQUE | TIMER_OVERRIDE | TIMER_STOPPABLE)

/// Hook: actions a subtype handles itself, after the shared checks. Returns null for actions it leaves to the base.
/datum/custom_sprite_editor/proc/editor_act(action, list/params, datum/tgui/ui)
	return null

/// Context hook: extra actions owned by the context.
/datum/custom_sprite_editor/proc/context_act(action, list/params, mob/user)
	if(context == "salon")
		return session?.context_act(action, params, user)
	switch(action)
		if("save")
			var/datum/preferences/owner = preferences
			finish(TRUE)
			// Character setup marks which markings have a drawing.
			SStgui.update_uis(owner)
			return TRUE
		if("saveDraft")
			if(save_unchanged())
				return TRUE
			if(save_drawing())
				saved_draft_revision = draft_revision
				preferences.character_preview_view?.update_body()
				SStgui.update_uis(preferences)
			return TRUE
		if("discard")
			finish(FALSE)
			return TRUE
		if("restorePrevious")
			var/list/previous = restorable_package()
			if(!previous)
				return FALSE
			show_candidate(previous, "restore")
			return TRUE
	return FALSE

/// The previous saved style, or null when the draft already is that style.
/datum/custom_sprite_editor/proc/restorable_package()
	var/list/previous = preferences.custom_style_previous_package(target)
	if(!previous || custom_style_matches(previous, current_package()))
		return null
	return previous

/// Context hook: extra window data owned by the context.
/datum/custom_sprite_editor/proc/context_ui_data()
	return context == "salon" ? session?.context_ui_data() : list("canRestorePrevious" = can_restore_previous)

/// Works out whether Restore previous saved style is offered. Runs with the debounced preview and after saves, not on every window update.
/datum/custom_sprite_editor/proc/update_restorable()
	can_restore_previous = !!restorable_package()

/**
 * Rebuilds the preview body, guides, sampled palette and drawing bounds.
 *
 * Runs on opening, after the hair look changes through import or history, and when a closed
 * salon draft resumes. Heavyweight preview resources can be released while a window is closed.
 *
 * Returns:
 * - TRUE: Resources are ready.
 * - FALSE: The context has no body to draw on right now. The draft is kept.
 */
/datum/custom_sprite_editor/proc/rebuild_resources(reuse_body = FALSE)
	base_copy_frame = null
	base_copy_frame_key = null
	if(!reuse_body)
		QDEL_NULL(preview_body)
		preview_body = create_preview_body()
	resources_hair = json_encode(workspace.hair_context)
	resources_markings = json_encode(workspace.markings_context)
	static_dirty = TRUE
	// Candidate previews show the rebuilt look, such as the recipient's clothing, so none drawn before it are kept.
	candidate_cache = list()
	if(!preview_body)
		release_resources()
		resources_ready = FALSE
		sampled_palette = list()
		workspace.draw_bounds = list()
		workspace.draw_mask = null
		refresh_custom_palette()
		return FALSE
	// Every view keeps its last guide and preview until it's drawn again.
	preview_hash = null
	preview_appearance = null
	for(var/direction in GLOB.custom_style_directions)
		stale_guides[direction] = TRUE
		stale_previews[direction] = TRUE
	apply_draft_base_markings()
	cover_looks = null
	cover_key = null
	cover_rows = list()
	// Taken off the body while the guides are drawn and put back afterwards: whole overlays, mapped to their limb, and the paint parts wear.
	var/list/hidden_overlays
	var/list/part_paint
	if(custom_style_hair_target(target) && workspace.hair_context)
		// Hiding the gradient leaves the saved look alone; only this preview body drops it.
		var/list/context = workspace.hair_context
		if(!show_gradient)
			context = context.Copy()
			context["gradient_style"] = SPRITE_ACCESSORY_NONE
		custom_style_apply_hair_context(preview_body, context, update = FALSE, target = target)
	var/obj/item/bodypart/head/head = preview_body.get_bodypart(BODY_ZONE_HEAD)
	var/list/head_drawing = head?.custom_head_drawing(target)
	var/list/palette
	if(custom_style_hair_target(target))
		var/datum/sprite_accessory/hair/hairstyle = custom_style_hair_accessories(target)[target == "facial_hair" ? preview_body.facial_hairstyle : preview_body.hairstyle]
		palette = custom_sprite_sample_hair_palette(hairstyle, head, target)
		workspace.draw_bounds = custom_sprite_canvas_bounds(workspace.width, workspace.height)
		workspace.draw_mask = null
		head?.set_custom_head_drawing(target, null)
		preview_body.update_hair()
	else
		part_paint = take_part_paint()
		capture_covers()
		update_draw_area()
		palette = sample_marking_palette()
		hidden_overlays = hide_obstructing_parts()
		for(var/obj/item/bodypart/limb as anything in preview_body.bodyparts)
			// Hide paint only while rendering guides, retaining every donor layer's exact snapshot.
			for(var/datum/bodypart_overlay/custom_marking/marking in LAZYCOPY(limb.bodypart_overlays))
				LAZYSET(hidden_overlays, marking, limb)
				limb.remove_bodypart_overlay(marking, FALSE)
		// The limbs the body already drew still carry all that until they're composed again.
		if(hidden_overlays || length(part_paint))
			preview_body.update_body_parts()
	unlocked_bounds = deep_copy_list(workspace.draw_bounds)
	// Temporary view locks restrict edits, never the pixels retained by the draft.
	sync_locked_views(push = FALSE)
	sampled_palette = palette
	refresh_custom_palette()
	capture_guide()
	head?.set_custom_head_drawing(target, head_drawing)
	for(var/datum/bodypart_overlay/overlay as anything in hidden_overlays)
		var/obj/item/bodypart/limb = hidden_overlays[overlay]
		limb.add_bodypart_overlay(overlay, FALSE)
	for(var/datum/bodypart_overlay/mutant/part, paint in part_paint)
		part.custom_paint = paint
	if(hidden_overlays || length(part_paint))
		preview_body.update_body_parts()
	resources_ready = TRUE
	return TRUE

/// Context hook: puts the draft's native base markings on the preview body and redraws it. Only the markings editor has any.
/datum/custom_sprite_editor/proc/apply_draft_base_markings()
	return

/// Context hook: finds what can hide a markings draft's paint, for cover_looks and cover_key.
/datum/custom_sprite_editor/proc/capture_covers()
	return

/// Context hook: sets a markings draft's drawing bounds and mask from the preview body.
/datum/custom_sprite_editor/proc/update_draw_area()
	return

/// Drops the guides and previews built from the preview body. The draft can outlive its window, but temporary paint doesn't.
/datum/custom_sprite_editor/proc/release_resources()
	clear_selection_preview()
	base_copy_request = null
	base_copy_ui = null
	base_copy_frame = null
	base_copy_frame_key = null
	base_copy_colors = null
	base_copy_token = null
	guide_icons = list()
	guide_recipes = null
	guides_drawn_for = null
	guide_urls = list()
	preview_urls = list()
	preview_hash = null
	guide_appearance = null
	preview_appearance = null
	preview_recipes = null
	preview_recipes_for = null
	glow_urls = list()
	glow_recipes = null
	glow_recipes_for = null
	cover_looks = null
	cover_key = null
	cover_rows = list()
	stale_guides = list()
	stale_previews = list()
	candidate_cache = list()
	custom_sprite_forget_pictures(picture_name)

/// Captures the guide's look from the prepared preview body and draws its pictures.
/datum/custom_sprite_editor/proc/capture_guide()
	guide_appearance = new(render_appearance(preview_body))
	var/list/worn = render_overlays()
	if(length(worn))
		guide_appearance.overlays += worn
	// Custom hair paint is drawn where its hairstyle is, so the hair guide shows the body from there. Facial hair isn't lifted.
	guide_lift = target == "hair" ? custom_sprite_hair_lift(preview_body) : null
	render_guide(visible_direction)

/**
 * Readies one view of the guide the last rebuild captured: every view's picture, drawn together from one walk if
 * they predate the capture, and this view's cover rows. The other views' cover rows follow in the next fire.
 * Guides are static data, so the window needs a full update afterwards.
 */
/datum/custom_sprite_editor/proc/render_guide(direction)
	if(!guide_appearance)
		return FALSE
	if(guides_drawn_for != guide_appearance)
		var/list/lift = guide_lift || list(0, 0)
		// Drawn in its own window, so a hairstyle reaching above the tile shows whole.
		guide_recipes = custom_sprite_view_recipes(guide_appearance, workspace.width, workspace.height, lift[1], lift[2])
		guide_urls = custom_sprite_draw_recipes(guide_recipes, CALLBACK(src, PROC_REF(publish_picture)), "[picture_name]_guide")
		guide_icons = list()
		guides_drawn_for = guide_appearance
	if(cover_looks)
		cover_rows[direction] = cover_rows_for(direction)
		stale_guides -= direction
		if(direction == visible_direction && length(stale_guides))
			request_other_views()
	else
		stale_guides = list()
	static_dirty = TRUE
	return TRUE

/// One view's guide as a native icon, for the eyedropper, read from its picture the first time it's wanted.
/datum/custom_sprite_editor/proc/guide_icon(direction)
	if(stale_guides[direction])
		render_guide(direction)
	if(guide_icons[direction])
		return guide_icons[direction]
	var/path = custom_sprite_picture_path("[picture_name]_guide", direction, "[workspace.width]x[workspace.height]")
	if(fexists(path))
		guide_icons[direction] = custom_sprite_picture_icon(path)
	else if(guide_recipes?[direction])
		guide_icons[direction] = custom_sprite_draw_recipes(list("[direction]" = guide_recipes[direction]), CALLBACK(GLOBAL_PROC, GLOBAL_PROC_REF(custom_sprite_picture_icon)))[direction]
	return guide_icons[direction]

/// Context hook: one view's cover rows, read inside the view's own box before any lock so an unlocked view is right at once.
/datum/custom_sprite_editor/proc/cover_rows_for(direction)
	return

/**
 * Draws one view of the preview captured for preview_hash, walking the look once for every view. The others it
 * leaves stale are drawn from the same walk in the next fire, so the action pays for one picture.
 */
/datum/custom_sprite_editor/proc/render_preview(direction)
	if(!preview_appearance)
		return FALSE
	if(preview_recipes_for != preview_appearance)
		preview_recipes = custom_sprite_view_recipes(preview_appearance, preview_width, preview_height)
		preview_recipes_for = preview_appearance
	draw_previews(list(direction))
	if(length(stale_previews))
		request_other_views()
	return TRUE

/// One view of the preview as an iconforge recipe, from render_preview()'s walk.
/datum/custom_sprite_editor/proc/preview_recipe(view)
	return preview_recipes[view]

/// Draws these views of the preview, and their glows with the lights off.
/datum/custom_sprite_editor/proc/draw_previews(list/views)
	var/list/recipes = list()
	for(var/view in views)
		recipes[view] = preview_recipe(view)
	for(var/view, url in custom_sprite_draw_recipes(recipes, CALLBACK(src, PROC_REF(publish_picture)), "[picture_name]_preview"))
		preview_urls[view] = url
		stale_previews -= view
		glow_urls -= view
	if(lights_off)
		draw_glows(views)

/**
 * Draws the glow of each of these views' preview pictures that has none yet, for the window's lights-off view. A view
 * whose picture is about to be drawn again waits for it, so a picture and its glow always show the same look.
 */
/datum/custom_sprite_editor/proc/draw_glows(list/views)
	var/list/recipes = list()
	for(var/view in views)
		if(!isnull(glow_urls[view]) || !preview_urls[view] || stale_previews[view])
			continue
		var/recipe = glow_recipe(view)
		if(recipe)
			recipes[view] = recipe
		else
			glow_urls[view] = ""
	for(var/view, url in custom_sprite_draw_recipes(recipes, CALLBACK(src, PROC_REF(publish_picture)), "[picture_name]_glow"))
		glow_urls[view] = url

/// One view's glow as an iconforge recipe, or null when nothing in it glows: the emissive overlays of the look its preview was drawn from.
/datum/custom_sprite_editor/proc/glow_recipe(view)
	if(!preview_appearance)
		return null
	if(glow_recipes_for != preview_appearance)
		var/list/branches = emissive_branches(preview_appearance)
		glow_recipes = emissive_branches_lit(branches) ? custom_sprite_view_recipes(emissive_holder(branches, preview_appearance), preview_width, preview_height) : null
		glow_recipes_for = preview_appearance
	return glow_recipes?[view]

/// Deferred work: every view the window may turn to next that isn't ready, its guide's cover rows, its preview and, with the lights off, its glow, so turning draws nothing.
/datum/custom_sprite_editor/proc/draw_waiting_views()
	for(var/view in GLOB.custom_sprite_view_facings)
		if(stale_guides[view])
			render_guide(view)
	if(length(stale_previews) && preview_appearance && preview_recipes_for == preview_appearance)
		var/list/views = list()
		for(var/view in GLOB.custom_sprite_view_facings)
			if(stale_previews[view])
				views += view
		draw_previews(views)
	if(lights_off)
		draw_glows(GLOB.custom_sprite_view_facings)

/// The markings palette: the body's mutant colors, then its native marking shades tinted by each, up to 15 colors.
/datum/custom_sprite_editor/proc/sample_marking_palette()
	var/list/colors = list()
	for(var/feature in list(FEATURE_MUTANT_COLOR, FEATURE_MUTANT_COLOR_TWO, FEATURE_MUTANT_COLOR_THREE))
		var/color = custom_sprite_color(preview_body.dna.features[feature])
		if(color)
			colors |= color
	var/list/shades = sample_marking_shades()
	if(!length(colors))
		return shades
	var/list/palette = colors.Copy()
	var/list/color_rgbs = list()
	for(var/color in colors)
		color_rgbs += list(rgb2num(color))
	for(var/shade in shades)
		for(var/list/color_rgb as anything in color_rgbs)
			palette |= custom_sprite_shade(shade, color_rgb)
			if(length(palette) >= 15)
				return palette
	return palette

/// Shades sampled from the first native marking the preview body draws.
/datum/custom_sprite_editor/proc/sample_marking_shades()
	for(var/obj/item/bodypart/limb as anything in preview_body.bodyparts)
		for(var/datum/body_marking_entry/marking_entry as anything in limb.markings)
			var/datum/body_marking/marking = marking_entry.marking
			if(!marking)
				continue
			var/marking_state = marking.zone_icon_state(limb.body_zone, limb.bodyshape & BODYSHAPE_DIGITIGRADE, limb.is_dimorphic ? limb.limb_gender : "m")
			// A marking with no art here draws nothing, so it has no shades to give.
			if(!marking_state || !icon_exists(marking.icon, marking_state))
				continue
			return custom_sprite_sample_palette(marking.icon, marking_state)
	return custom_sprite_sample_palette(null, null)

/// A drawn picture's PNG as the data URL the window shows.
/datum/custom_sprite_editor/proc/publish_picture(path)
	// Small, private previews live with this editor, without global asset/CDN registrations.
	return custom_sprite_picture_url(path)

/// Whether this user may act on this editor right now: its owner, on the slot it opened for, with editing enabled.
/datum/custom_sprite_editor/proc/can_edit(mob/user)
	if(closing || CONFIG_GET(flag/disallow_custom_sprite_editing))
		return FALSE
	if(context == "salon")
		return !QDELETED(session) && user?.ckey == session.artist_ckey
	return preferences && user?.client == preferences.parent && slot == preferences.default_slot

/datum/custom_sprite_editor/ui_state(mob/user)
	return GLOB.always_state

/datum/custom_sprite_editor/ui_status(mob/user, datum/ui_state/state)
	return can_edit(user) ? UI_INTERACTIVE : UI_CLOSE

/// Brings the open window in front of the player's other windows.
/datum/custom_sprite_editor/proc/bring_to_front(mob/user, datum/tgui/ui)
	if(ui.window)
		winset(user, ui.window.id, "focus=true")

/// Sends static data a partial update found changed. Runs a tick later, so the payload being built isn't re-entered.
/datum/custom_sprite_editor/proc/push_static_data()
	if(static_dirty)
		push()

/datum/custom_sprite_editor/ui_interact(mob/user, datum/tgui/ui)
	if(!can_edit(user))
		return
	// While strokes wait, an existing window's refresh waits for the drain; only a first open goes ahead.
	if(length(stroke_queue) && SStgui.get_open_ui(user, src))
		return
	// tgui's own refreshes pass their window; only an explicit open brings it forward.
	var/opening = isnull(ui)
	if(!resources_ready && rebuild_for_opening())
		refresh_preview(push = FALSE)
	if(static_dirty)
		ui ||= SStgui.get_open_ui(user, src)
		if(ui)
			// Guides, masks and the region map are static data, which an ordinary refresh leaves out.
			static_dirty = FALSE
			ui.process_status()
			if(ui.status <= UI_CLOSE)
				ui.close()
				return
			updates_window = TRUE
			ui.send_full_update(always_instant = TRUE)
			updates_window = FALSE
			if(opening)
				bring_to_front(user, ui)
			return
	ui = SStgui.try_update_ui(user, src, ui)
	if(ui)
		if(opening)
			bring_to_front(user, ui)
		return
	var/static/list/interfaces = list("hair" = "CustomHairEditor", "facial_hair" = "CustomFacialHairEditor")
	sent_views = null
	sent_pictures = list()
	ui = new(user, src, interfaces[target] || "CustomMarkingsEditor", window_title())
	ui.set_autoupdate(FALSE)
	static_dirty = FALSE
	ui.open()

/datum/custom_sprite_editor/ui_assets(mob/user)
	return can_change_hair() ? list(get_asset_datum(/datum/asset/spritesheet_batched/editor_hair)) : list()

/**
 * Whether a part of the static data has to go out: the window opens or loads again, or the part changed. The window keeps
 * what an update leaves out, and most of its static data is the same after every rebuild. A part that goes out is noted as
 * sent, so ask once for each.
 *
 * Arguments:
 * - part: The part's name.
 * - key: What it depends on, as text, or the part itself if it's a list that is replaced and never written to.
 */
/datum/custom_sprite_editor/proc/needs_static(part, key)
	if(updates_window && static_sent[part] == key)
		return FALSE
	static_sent[part] = key
	return TRUE

/datum/custom_sprite_editor/ui_static_data(mob/user)
	// Static data is only built for a send, which carries every pending change.
	static_dirty = FALSE
	. = list()
	if(needs_static("constants", target))
		if(can_change_hair())
			.["hairStyles"] = available_hairstyles()
			.["hairStyleIcons"] = hairstyle_icons()
		.["context"] = context
		.["maxCustomColors"] = CUSTOM_SPRITE_MAX_CUSTOM_COLORS
		if(target == "hair")
			.["maxAppendages"] = CUSTOM_SPRITE_MAX_APPENDAGES
			.["maxAppendageName"] = CUSTOM_SPRITE_MAX_APPENDAGE_NAME
		.["backgrounds"] = custom_sprite_background_tiles()
		.["defaultBackground"] = preferences?.read_preference(/datum/preference/choiced/background_state)
	var/list/copy_look = target == "hair" && resources_ready && resources_hair ? json_decode(resources_hair) : null
	.["baseCopyInfo"] = resources_ready && (copy_look || istype(src, /datum/custom_sprite_editor/markings)) ? list("source" = REF(src), "style" = copy_look?["style"], "origin" = base_copy_origin(), "height" = workspace.height) : null
	// Drawn together in a list of their own. The cover rows of the views the window isn't showing follow in an update of theirs.
	if(needs_static("guides", guide_urls))
		.["guides"] = guide_urls
	.["drawMask"] = workspace.draw_mask
	.["coverMask"] = cover_rows
	.["coverParts"] = cover_looks ? custom_sprite_cover_labels(cover_looks) : list()
	.["coverWorn"] = cover_looks ? custom_sprite_cover_worn(cover_looks) : list()
	if(target == "hair" && resources_ready)
		var/datum/sprite_accessory/hair/hairstyle = custom_style_hair_accessories(target)[workspace.hair_context?["style"]]
		var/y_offset = hairstyle?.y_offset || 0
		if(needs_static("hats", "[workspace.height]|[guide_lift?.Join("|")]|[y_offset]"))
			.["tryOnHats"] = custom_hair_try_on_ui_data(workspace.height, guide_lift, y_offset)

/// Omit unchanged codes. Only the base views belong to the workspace cache, so copy them first.
/datum/custom_sprite_editor/proc/send_changed_views(list/canvas)
	var/list/sent = list()
	var/list/serials = list()
	var/base_id = workspace.layers[1]["id"]
	canvas["viewsLayer"] = base_id
	var/list/base_views = canvas["views"]
	canvas["views"] = base_views.Copy()
	for(var/list/layer as anything in workspace.layers)
		var/id = layer["id"]
		var/list/views = id == base_id ? canvas["views"] : canvas["appendages"][id]
		for(var/direction, codes in views)
			var/key = "[id]|[direction]"
			var/list/last = sent_views?[key]
			if(last && last[1] == codes)
				views[direction] = null
			else
				last = list(codes, ++view_serial)
			sent[key] = last
			serials[key] = last[2]
	canvas["viewSerials"] = serials
	sent_views = sent

/datum/custom_sprite_editor/ui_data(mob/user)
	sync_locked_views(push = FALSE)
	// A lock change found here moved the mask, which only a full update carries. One being built takes it along.
	if(static_dirty && LAZYLEN(open_uis))
		addtimer(CALLBACK(src, PROC_REF(push_static_data)), 0, TIMER_UNIQUE)
	// Appendage layers send only the view the window shows.
	workspace.visible_view = visible_direction
	var/list/editor_data = workspace.sprite_editor_ui_data()
	send_changed_views(editor_data["sprite"]["canvas"])
	var/list/custom_palette = preferences?.read_preference(/datum/preference/custom_sprite_palette) || list()
	// Paint/history admission must not add swatches; only style shades and explicit guide picks do.
	editor_data["serverPalette"] = (sampled_palette | guide_palette) & workspace.palette
	editor_data["serverSelectedColor"] = selected_color
	editor_data["sprite"]["selectionPreview"] = TRUE
	var/list/data = list("editorData" = editor_data, "customTint" = custom_tint, "displayTint" = custom_palette_tint(), "colorMode" = color_mode, "emissive" = workspace.emissive, "emissiveAllowed" = emissives_allowed(), "saveRevision" = save_revision, "saveError" = save_error, "customPalette" = custom_palette, "availableColors" = length(custom_palette) ? workspace.palette : list(), "edited" = workspace.edited_directions, "drawBounds" = workspace.draw_bounds, "resourcesReady" = resources_ready, "transferError" = transfer_error, "transferNotice" = transfer_notice, "noticeRevision" = notice_revision, "visibleView" = visible_direction, "strokeNotice" = stroke_notice)
	if(custom_style_hair_target(target))
		data["hairStyle"] = pending_hairstyle || workspace.hair_context?["style"]
		data["hairColor"] = workspace.hair_context?["color"]
		data["canChangeHair"] = can_change_hair()
		data["hasGradient"] = workspace.hair_context?["gradient_style"] && workspace.hair_context["gradient_style"] != SPRITE_ACCESSORY_NONE
		data["showGradient"] = show_gradient
	if(target == "hair")
		data["appendages"] = appendage_ui_data()
		data["tryOn"] = try_on
		// Sent once, so the window switches to a layer it was just given.
		data["focusLayer"] = focus_layer
		focus_layer = null
	data["lockedDirections"] = locked_directions()
	data["canHideParts"] = can_hide_parts()
	data["hideParts"] = hide_parts
	data["canHideUnderwear"] = can_hide_underwear()
	data["hideUnderwear"] = hide_underwear
	// TGUI merges updates, so an absent candidate must explicitly clear the previous preview.
	data["candidate"] = candidate ? list("source" = candidate["source"], "previews" = candidate["previews"], "summary" = candidate["summary"]) : null
	// The window keeps what it last got under each key, so a picture only goes out once it's drawn again. Glows light the preview with its lights off; turned on again, null clears them.
	for(var/view in GLOB.custom_style_directions)
		for(var/key, picture in list("preview[view]" = preview_urls[view], "glow[view]" = lights_off ? glow_urls[view] : null))
			if(!(key in sent_pictures) || sent_pictures[key] != picture)
				sent_pictures[key] = picture
				data[key] = picture
	data["bloom"] = user?.client?.prefs?.read_preference(/datum/preference/numeric/emissive_bloom)
	return data + context_ui_data()

/datum/custom_sprite_editor/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(. || !can_edit(ui.user))
		return
	if(action == "canvasResync")
		// A reload or dropped update left the window without a view. Queued strokes defer push() until the drain.
		sent_views = null
		sent_pictures = list()
		push()
		return FALSE
	// Strokes over the budget go in first, in order. Until they have, the window can only send more strokes, switch views and turn its preview's lights off or on: anything else is ignored, and the drain's update shows where things stand.
	if(length(stroke_queue) && action != "setView" && action != "previewLights" && !(action == "spriteEditorCommand" && params["command"] == "transaction"))
		return FALSE
	// A mirror can be picked up or dropped while this window is open.
	sync_locked_views(push = FALSE)
	// Everything else the window does comes after the hairstyle picked last.
	if(action != "setHairStyle")
		apply_pending_hairstyle()
	if(act_blocked(action))
		return TRUE
	// Another view or an edit ends the preview's picture of floating paint.
	if(action == "setView" || action == "spriteEditorCommand")
		clear_selection_preview(schedule = TRUE)
	var/handled = editor_act(action, params, ui)
	if(!isnull(handled))
		return handled
	switch(action)
		if("previewSelection")
			queue_selection_preview(params["transaction"])
			// The deferred preview sends the update; the drawing itself has not changed.
			return FALSE
		if("copyBaseLayer")
			return request_base_copy(params, ui)
		if("baseCopyProblem")
			transfer_error = params["problem"] == "bounds" ? (target == "hair" ? "The copied hair does not fit here. Choose Bald (Tall Canvas) for taller hair, then paste again." : "The copied pixels do not fit the editable regions here. Keep this view and uncover the destination, then paste again.") : "Wait for this editor to finish changing before pasting its base copy."
			return TRUE
		if("previewLights")
			var/off = params["off"]
			if(!isnum(off) || !(off in list(TRUE, FALSE)) || off == lights_off)
				return FALSE
			lights_off = off
			// On again, the window just stops lighting its preview, and nothing more is drawn for it.
			if(!lights_off)
				return TRUE
			// The view shown glows at once, the others in the next fire, as turning to them would show.
			draw_glows(list(visible_direction))
			request_other_views()
			return TRUE
		if("setView")
			var/direction = params["dir"]
			if(!(direction in GLOB.custom_style_directions) || direction == visible_direction)
				return FALSE
			visible_direction = direction
			// Heard while strokes wait, but the window hears back from the drain's update, which carries them.
			if(length(stroke_queue))
				request_view()
				return FALSE
			return request_view()
		if("selectColor")
			if(!workspace.is_valid_color(params["color"]))
				return FALSE
			selected_color = LOWER_TEXT(copytext(params["color"], 1, 8))
			selected_custom_color = null
			// The window picked this swatch itself; echoing it back would resend the whole canvas.
			return FALSE
		if("selectCustomColor")
			var/color = custom_sprite_color(params["color"])
			if(!(color in preferences.read_preference(/datum/preference/custom_sprite_palette)))
				return FALSE
			var/transformed = custom_sprite_tint_color(color, custom_palette_tint())
			if(!(transformed in workspace.palette))
				return FALSE
			selected_custom_color = color
			selected_color = transformed
			return TRUE
		if("toggleParts")
			if(!can_hide_parts())
				return FALSE
			hide_parts = !hide_parts
			request_rebuild(reuse_body = TRUE)
			return TRUE
		if("toggleUnderwear")
			if(!can_hide_underwear())
				return FALSE
			hide_underwear = !hide_underwear
			request_rebuild(reuse_body = TRUE)
			return TRUE
		if("toggleGradient")
			if(!custom_style_hair_target(target))
				return FALSE
			show_gradient = !show_gradient
			request_rebuild()
			return TRUE
		if("setHairStyle")
			if(!can_change_hair() || !workspace.hair_context || !istext(params["style"]))
				return FALSE
			return request_hairstyle(params["style"])
		if("pickHairColor")
			var/list/hair = workspace.hair_context?.Copy()
			if(!can_change_hair() || !hair)
				return FALSE
			var/color = tgui_color_picker(ui.user, "Choose this character's base hair color.", "Hair color", hair["color"] || "#000000")
			if(!can_edit(ui.user) || !custom_sprite_color(color))
				return FALSE
			// The draft may have moved on while the picker was open.
			hair = workspace.hair_context?.Copy()
			if(!hair || custom_style_normal_color(color) == hair["color"])
				return FALSE
			hair["color"] = custom_style_normal_color(color)
			apply_hair_context(hair, "Change hair color")
			return TRUE
		if("sampleGuide")
			return sample_guide(params["dir"], params["x"], params["y"])
		if("savePaletteColor")
			if(!workspace.is_valid_color(params["color"]))
				return FALSE
			var/list/colors = preferences.read_preference(/datum/preference/custom_sprite_palette)
			return set_custom_palette(colors | LOWER_TEXT(copytext(params["color"], 1, 8)))
		if("addPaletteColor")
			var/list/colors = preferences.read_preference(/datum/preference/custom_sprite_palette)
			if(length(colors) >= CUSTOM_SPRITE_MAX_CUSTOM_COLORS)
				return FALSE
			var/color = tgui_color_picker(ui.user, "Choose a color to save for all your characters.", "Custom palette", selected_color || "#ffffff")
			if(!can_edit(ui.user) || !custom_sprite_color(color))
				return FALSE
			colors = preferences.read_preference(/datum/preference/custom_sprite_palette)
			return set_custom_palette(colors | custom_sprite_color(color))
		if("removePaletteColor")
			var/list/colors = preferences.read_preference(/datum/preference/custom_sprite_palette)
			return set_custom_palette(colors - custom_sprite_color(params["color"]))
		if("editPaletteColor")
			var/old_color = custom_sprite_color(params["color"])
			if(!(old_color in preferences.read_preference(/datum/preference/custom_sprite_palette)))
				return FALSE
			var/color = tgui_color_picker(ui.user, "Adjust this saved color for all your characters.", "Custom palette", old_color)
			if(!can_edit(ui.user) || !custom_sprite_color(color))
				return FALSE
			return edit_custom_palette_color(old_color, custom_sprite_color(color))
		if("spriteEditorCommand")
			switch(params["command"])
				if("transaction")
					var/list/transaction = params["transaction"]
					if(islist(transaction) && !isnull(transaction["baseCopy"]) && !prepare_base_copy_paste(transaction))
						return TRUE
					return take_stroke(transaction)
				if("undo")
					var/history_length = length(workspace.undo_stack)
					workspace.undo(custom_sprite_history_jump(params["count"]))
					if(length(workspace.undo_stack) == history_length)
						return TRUE
				if("redo")
					var/history_length = length(workspace.redo_stack)
					workspace.redo(custom_sprite_history_jump(params["count"]))
					if(length(workspace.redo_stack) == history_length)
						return TRUE
				else
					return FALSE
			if(!isnull(workspace.markings_context) && resources_markings != json_encode(workspace.markings_context))
				request_rebuild()
			else if(workspace.hair_context && resources_hair != json_encode(workspace.hair_context))
				request_rebuild(reuse_body = TRUE)
		if("clear")
			var/layer = isnull(params["layer"]) ? 1 : workspace.layer_index(params["layer"])
			if(!layer || !workspace.clear_direction(params["dir"], layer))
				return FALSE
		if("setEmissive")
			var/direction = params["dir"]
			var/enabled = params["enabled"]
			if(!istext(direction) || !(direction in workspace.emissive) || !isnum(enabled) || !(enabled in list(TRUE, FALSE)) || (enabled && !emissives_allowed()))
				return FALSE
			var/layer = isnull(params["layer"]) ? 1 : workspace.layer_index(params["layer"])
			if(!layer)
				return FALSE
			if(layer > 1)
				if(!set_appendage_emissive(layer, direction, enabled))
					return TRUE
			else
				if(workspace.emissive[direction] == enabled)
					return TRUE
				workspace.emissive = workspace.emissive.Copy()
				workspace.emissive[direction] = enabled
		if("addAppendage", "removeAppendage", "renameAppendage", "setAppendageZone", "setAppendageKind", "copyToOverHat")
			if(!appendage_act(action, params))
				return FALSE
		if("setTryOn")
			set_try_on(params["hat"])
			return FALSE
		if("pickTint")
			var/color = tgui_color_picker(ui.user, "Choose a color to blend with Custom palette brushes.", "Custom palette blending", custom_tint)
			if(!can_edit(ui.user) || !custom_sprite_color(color))
				return FALSE
			custom_tint = custom_sprite_color(color)
			color_mode = "tint"
			refresh_custom_palette()
			return TRUE
		if("setColorMode")
			var/mode = params["mode"]
			if(!(mode in list("literal", "hair", "mutant", "tint")) || (mode == "hair" && !custom_style_hair_target(target)) || (mode == "mutant" && target != "markings"))
				return FALSE
			if(mode == color_mode)
				return TRUE
			color_mode = mode
			refresh_custom_palette()
			return TRUE
		if("exportStyle")
			transfer_notice = null
			transfer_error = custom_style_send(ui.user.client, current_package())
			if(!transfer_error)
				notify("Style exported.")
			return TRUE
		if("importStyle")
			begin_import(ui.user)
			return TRUE
		if("confirmCandidate")
			if(!apply_candidate())
				return TRUE
		if("cancelCandidate")
			candidate = null
			return TRUE
		if("dismissTransfer")
			transfer_error = null
			transfer_notice = null
			return TRUE
		else
			return context_act(action, params, ui.user)
	draft_edited()
	return TRUE

/// Prefer current paint over the retained native guide, including strokes newer than the browser's view.
/datum/custom_sprite_editor/proc/sample_guide(direction, x, y)
	if(!istext(direction) || !(direction in workspace.layers[1]["data"]) || !workspace.valid_point_pair(list(x, y)) || x < 0 || x >= workspace.width || y < 0 || y >= workspace.height)
		return FALSE
	// The top layer with paint here wins, as the canvas draws them: over-hat pieces, under-hat pieces, then the hair.
	var/list/order = list()
	for(var/outer in list(TRUE, FALSE))
		for(var/layer in length(workspace.layers) to 2 step -1)
			if(!workspace.layers[layer]["outer"] == !outer)
				order += layer
	order += 1
	var/list/channels
	for(var/layer in order)
		var/list/frame = workspace.layers[layer]["data"][direction]
		channels = split_color(frame[y + 1][x + 1])
		if(channels[4])
			break
	if(!channels[4])
		var/icon/guide = guide_icon(direction)
		var/pixel = guide?.GetPixel(x + 1, workspace.height - y)
		if(!pixel)
			return FALSE
		channels = split_color(pixel)
		if(!channels[4])
			return FALSE
	var/color = LOWER_TEXT(rgb(channels[1], channels[2], channels[3]))
	if(!(color in workspace.palette))
		workspace.update_palette(list(color) | sampled_palette | transformed_custom_palette())
		if(!(color in workspace.palette))
			return FALSE
	selected_color = color
	selected_custom_color = null
	guide_palette = (guide_palette | color) & workspace.palette
	return TRUE

/// Brush effects are editor state, never a mutation of existing drawing pixels.
/datum/custom_sprite_editor/proc/custom_palette_tint()
	if(color_mode == "tint")
		return custom_tint
	if(color_mode == "hair")
		if(!preview_body)
			return workspace.hair_context?["color"]
		var/obj/item/bodypart/head/head = preview_body.get_bodypart(BODY_ZONE_HEAD)
		return target == "facial_hair" ? head?.facial_hair_color : head?.get_rendered_hair_color()
	// Markings blend with the body's primary mutant color, as its limbs and parts are drawn in.
	if(color_mode == "mutant")
		return custom_sprite_color(preview_body?.dna.features[FEATURE_MUTANT_COLOR])
	return null

/// The account's Custom swatches after the current blending mode.
/datum/custom_sprite_editor/proc/transformed_custom_palette()
	var/list/colors = list()
	var/tint = custom_palette_tint()
	for(var/color in preferences?.read_preference(/datum/preference/custom_sprite_palette))
		colors |= custom_sprite_tint_color(color, tint)
	return colors

/// A new base marking's starting color, from the body being drawn on rather than the setup preview.
/datum/custom_sprite_editor/proc/default_marking_color(name)
	var/datum/body_marking/marking = GLOB.body_markings[name]
	return marking.seed_color(preview_body?.dna.features, preview_body?.dna.species)

/**
 * Rewrites a limb's native marking records. Markings are stored by name, so one limb can't wear
 * the same marking twice, and their order is kept.
 *
 * Arguments:
 * - entries: Ordered records.
 * - index: Which marking to act on, or null when adding.
 * - name: The marking to use, or null to remove the one at `index`.
 * - color: A new color, or null to keep the marking's current one.
 *
 * Returns the new ordered records, or null when there's no marking at `index`.
 */
/proc/custom_style_rewrite_markings(list/entries, index, name, color)
	var/list/markings = custom_style_marking_data(entries)
	var/list/rebuilt = list()
	var/position = 0
	var/handled = FALSE
	for(var/entry, marking in markings)
		position++
		if(position != index)
			rebuilt[entry] = marking
			continue
		handled = TRUE
		if(!name)
			continue
		rebuilt[name] = list(color || marking[1], marking[2])
	if(!handled)
		if(isnull(index) && name)
			rebuilt[name] = list(color, FALSE)
		else
			return null
	return custom_style_marking_entries(rebuilt)

/// Hairstyles this character may pick from the editor's own base-hair control.
/datum/custom_sprite_editor/proc/available_hairstyles()
	/// Accessory choices are fixed after initialization and shared by both editor contexts.
	var/static/list/choices_by_target
	var/list/choices = LAZYACCESS(choices_by_target, target)
	if(isnull(choices))
		var/datum/preference/choiced/entry = GLOB.preference_entries[GLOB.custom_style_hair_preferences[target]["style"]]
		choices = sort_list(entry.get_choices())
		LAZYSET(choices_by_target, target, choices)
	return choices

/// Every hairstyle and facial hairstyle on a head, for the editors' own pickers. Character setup draws its lists itself, see the style_lists module.
/datum/asset/spritesheet_batched/editor_hair
	name = "editor_hair"

/datum/asset/spritesheet_batched/editor_hair/create_spritesheets()
	for(var/_target, fields in GLOB.custom_style_hair_preferences)
		var/datum/preference/choiced/entry = GLOB.preference_entries[fields["style"]]
		for(var/style in entry.get_choices())
			var/datum/sprite_accessory/accessory = entry.get_style(style)
			var/datum/sprite_accessory/hair/hairstyle = astype(accessory, /datum/sprite_accessory/hair)
			insert_icon(entry.get_spritesheet_key(style), generate_icon_with_head_accessory(accessory, hairstyle?.y_offset))

/// The class of each style the editor offers, in the editor_hair sheet.
/datum/custom_sprite_editor/proc/hairstyle_icons()
	var/static/list/icons_by_target
	var/list/icons = LAZYACCESS(icons_by_target, target)
	if(isnull(icons))
		var/datum/preference/choiced/entry = GLOB.preference_entries[GLOB.custom_style_hair_preferences[target]["style"]]
		icons = list()
		for(var/style in available_hairstyles())
			icons[style] = entry.get_spritesheet_key(style)
		LAZYSET(icons_by_target, target, icons)
	return icons

/**
 * Swaps the base hair look under the drawing as one undoable action.
 *
 * A recolor of the same hairstyle carries painted hair shades to the matching new shade, so the
 * drawing keeps its relationship to the hair. Custom palette colors and unrelated paint stay put.
 *
 * Returns TRUE when the look changed; otherwise `transfer_error` says why.
 */
/datum/custom_sprite_editor/proc/apply_hair_context(list/hair, name)
	transfer_error = hair_context_problem(hair)
	if(transfer_error)
		return FALSE
	var/list/drawing = workspace.serialize_drawing()
	var/list/color_map = custom_style_hair_color_map(workspace.hair_context, hair, preferences?.read_preference(/datum/preference/custom_sprite_palette), target)
	var/list/recolored = color_map ? custom_style_recolor_drawing(drawing, color_map) : drawing
	if(isnull(recolored) && drawing)
		transfer_error = "This drawing couldn't be recolored. Save or reopen the editor, then try again."
		return FALSE
	// Paint the new look doesn't recolor keeps every pixel, so only the look itself is swapped.
	if(!resize_canvas(recolored, hair) && !(drawing && recolored == drawing ? workspace.replace_hair_context(hair, name) : workspace.replace_drawing(recolored, hair, name, keep_layers = TRUE)))
		transfer_error = "This change and your undo history need more than [CUSTOM_SPRITE_MAX_COLORS] colors. Save or reopen the editor, then try again."
		return FALSE
	draft_changed()
	// The palette keeps its sampled shades until the rebuild samples the new look.
	refresh_custom_palette()
	// The rebuild puts the whole hair look on the body it already has; a new body would only cost more.
	request_rebuild(reuse_body = TRUE)
	return TRUE

/**
 * Moves the draft onto the canvas height its paint and base look ask for, such as the tall hair
 * canvas, with the paint kept where it sits on the head.
 *
 * The draft's own paint resizes where it is, every layer keeping its id; a recolored drawing
 * replaces the draft. History can't span two canvas sizes, so it starts over; a pending import or
 * restoration still keeps the replaced saved style when the draft is saved.
 *
 * Returns TRUE when the canvas changed size, or FALSE when it already fits.
 */
/datum/custom_sprite_editor/proc/resize_canvas(list/drawing, list/hair)
	var/new_height = max(custom_sprite_height(drawing), custom_sprite_hair_canvas_height(target, hair))
	if(new_height == workspace.height)
		return FALSE
	if(drawing == workspace.serialize_drawing())
		workspace.resize_height(new_height)
		workspace.hair_context = hair?.Copy()
		if(!drawing)
			workspace.tint = "#ffffff"
	else
		var/list/rotations = workspace.unsaved_rotations()
		// A drawing only carries painted appendages; unpainted layers come across on their own.
		var/list/unpainted = workspace.unpainted_appendages()
		QDEL_NULL(workspace)
		workspace = create_workspace(custom_style_package(target, null, drawing, hair))
		workspace.owner_ref = WEAKREF(src)
		workspace.trimmed_rotations = rotations
		workspace.restore_unpainted_appendages(unpainted)
	notify(workspace.height > 32 ? "The canvas grew to fit this hairstyle. Undo history starts over." : "The canvas shrank back to the normal size. Undo history starts over.")
	return TRUE

/// Rebuilds the paintable palette from the draft, the sampled shades and the Custom swatches, keeping the brush valid.
/datum/custom_sprite_editor/proc/refresh_custom_palette()
	var/list/available = sampled_palette | transformed_custom_palette()
	// An unpainted guide brush is still active even though no drawing/history pixel uses it yet, so it goes first.
	if(!selected_custom_color && selected_color)
		available = list(selected_color) | available
	// The rest fill whatever room the drawing leaves, sampled shades before Custom colors.
	workspace.update_palette(available)
	if(selected_custom_color)
		var/transformed = custom_sprite_tint_color(selected_custom_color, custom_palette_tint())
		if((selected_custom_color in preferences?.read_preference(/datum/preference/custom_sprite_palette)) && (transformed in workspace.palette))
			selected_color = transformed
		else
			selected_custom_color = null
	if(!(selected_color in workspace.palette))
		selected_color = length(workspace.palette) ? workspace.palette[1] : null

/// Account colors save immediately; discarding a character drawing does not discard its palette.
/datum/custom_sprite_editor/proc/set_custom_palette(list/colors)
	var/datum/preference/preference = GLOB.preference_entries[/datum/preference/custom_sprite_palette]
	if(!preference.is_valid(colors, preferences) || json_encode(colors) == json_encode(preferences.read_preference(preference.type)))
		return FALSE
	preferences.update_preference(preference, colors)
	preferences.save_preferences()
	for(var/datum/custom_sprite_editor/editor as anything in preferences.custom_sprite_open_editors())
		// A full drawing keeps its admitted colors; other saved swatches remain visible but disabled.
		editor.refresh_custom_palette()
		editor.push()
	return TRUE

/**
 * Replaces one saved Custom swatch with another color, keeping its place in the palette.
 *
 * Like removal, this never recolors paint: pixels already drawn with the old swatch keep it.
 * Brushes in open editors that were using the old swatch follow it to the new color. Choosing a
 * color that's already saved folds the two swatches into one.
 *
 * The picker yields, so the palette is read again here rather than trusted from before it opened.
 *
 * Returns TRUE when the palette changed.
 */
/datum/custom_sprite_editor/proc/edit_custom_palette_color(old_color, new_color)
	var/list/colors = preferences.read_preference(/datum/preference/custom_sprite_palette)
	var/index = colors.Find(old_color)
	if(!index || new_color == old_color)
		return FALSE
	if(new_color in colors)
		colors = colors - old_color
	else
		colors = colors.Copy()
		colors[index] = new_color
	for(var/datum/custom_sprite_editor/editor as anything in preferences.custom_sprite_open_editors())
		if(editor.selected_custom_color == old_color)
			editor.selected_custom_color = new_color
	return set_custom_palette(colors)

/// Every editor using this account's Custom swatches, including a retained salon draft.
/datum/preferences/proc/custom_sprite_open_editors()
	. = list()
	for(var/_editor_target, editor in custom_sprite_editors)
		. += editor
	for(var/datum/custom_sprite_salon/session as anything in custom_sprite_salon_sessions_for(parent?.ckey))
		if(session.editor)
			. += session.editor

/// Timer callbacks push immediately; synchronous UI actions let TGUI send their single final update.
/datum/custom_sprite_editor/proc/refresh_preview(push = TRUE)
	preview_timer = null
	if(closing || !resources_ready)
		return
	apply_selection_preview()
	var/list/draft = selection_frames ? workspace.serialize_drawing_with(selection_layer, selection_frames) : workspace.serialize_drawing()
	update_restorable()
	var/new_hash = "[custom_sprite_hash(draft)]|[try_on]"
	if(preview_hash == new_hash)
		return
	adopt_preview(capture_preview(draft, workspace.hair_context), new_hash, push)

/// Takes a newly captured preview look: the visible view is drawn now, the others in the next fire.
/datum/custom_sprite_editor/proc/adopt_preview(mutable_appearance/look, hash, push)
	preview_appearance = look
	preview_width = max(workspace.width, custom_sprite_preview_width(preview_body))
	// Pictures reach up as far as the hair does, lifted hairstyles such as Afro (Huge) included.
	preview_height = max(workspace.height, custom_sprite_preview_height(preview_body))
	preview_hash = hash
	for(var/direction in GLOB.custom_style_directions)
		stale_previews[direction] = TRUE
	render_preview(visible_direction)
	if(push)
		push()

/**
 * Puts a drawing on the preview body and captures how it looks, to draw.
 *
 * The preview body keeps the given drawing afterwards. Other base looks are restored to the
 * draft before returning, so resources stay consistent with the guides.
 */
/datum/custom_sprite_editor/proc/capture_preview(list/drawing, list/hair)
	var/hair_swapped = hair && json_encode(hair) != json_encode(workspace.hair_context)
	custom_sprite_apply_round_style(preview_body, list("target" = target, "drawing" = drawing, "hair" = hair_swapped ? hair : null), emissives_allowed())
	// A Try on hat trims the preview's hair with its own mask, then comes off again before the guides see the body.
	var/list/worn_masks = preview_body.hair_masks
	var/image/hat = try_on && target == "hair" ? custom_hair_try_on_image(try_on, preview_body) : null
	if(hat)
		preview_body.hair_masks = list(SSaccessories.hair_masks_list[GLOB.custom_hair_try_on_hats[try_on]["mask"]])
	// Hair-only updates don't rebuild the underwear that was hidden for the guides.
	preview_body.update_body()
	var/list/overlays = render_overlays()
	if(hat)
		overlays = (overlays || list()) + hat
	var/mutable_appearance/look = custom_sprite_preview_appearance(preview_body, overlays)
	if(hat)
		preview_body.hair_masks = worn_masks
		preview_body.update_hair()
	if(hair_swapped)
		custom_style_apply_hair_context(preview_body, workspace.hair_context, update = FALSE, target = target)
	return look

/// All four views' data URLs of the preview body wearing a drawing, for import and restore previews.
/datum/custom_sprite_editor/proc/render_previews(list/drawing, list/hair)
	var/mutable_appearance/look = capture_preview(drawing, hair)
	// As tall as the candidate's own hair reaches, which may be a lifted hairstyle this draft doesn't wear.
	var/height = max(workspace.height, custom_sprite_preview_height(preview_body, target == "hair" ? hair?["style"] : null))
	return custom_sprite_render_views(look, custom_sprite_preview_width(preview_body), CALLBACK(src, PROC_REF(publish_picture)), height, "[picture_name]_candidate")

/// Closing keeps the unsaved draft and its history; only saving writes. Preview resources are rebuilt on reopening.
/datum/custom_sprite_editor/ui_close(mob/user)
	session?.stop_drawing_sounds()
	// The draft outlives the window, with the hairstyle picked last.
	apply_pending_hairstyle()
	if(preview_timer)
		deltimer(preview_timer)
		preview_timer = null
	keep_only_strokes()
	candidate = null
	QDEL_NULL(preview_body)
	drop_pending_body()
	release_resources()
	resources_ready = FALSE
	// The window opens on the Front view again, with its lights on, and only on notices given while it opens.
	visible_direction = "2"
	lights_off = FALSE
	transfer_notice = null

/// The draft as a style package.
/datum/custom_sprite_editor/proc/current_package()
	return custom_style_package(target, null, workspace.serialize_drawing(), workspace.hair_context)

/// Saves the draft to the character. Returns FALSE with `save_error` set when it couldn't.
/datum/custom_sprite_editor/proc/save_drawing()
	var/error = preferences.commit_custom_style(current_package(), slot, length(workspace.unsaved_rotations()) > 0)
	if(error)
		save_error = "[error] Your drawing is kept in this session. Press Ctrl+S to retry."
		push()
		return FALSE
	workspace.mark_saved()
	update_restorable()
	save_error = null
	save_revision++
	return TRUE

/// Closes the editor, saving first when asked; a failed save keeps it open.
/datum/custom_sprite_editor/proc/finish(save_changes = TRUE, drain_pending_strokes = FALSE)
	if(closing)
		return
	if(save_changes)
		apply_pending_hairstyle()
		if(length(stroke_queue))
			// Closing preferences cannot wait for the background: include every accepted stroke in this save.
			if(drain_pending_strokes || (preferences && QDELING(preferences)))
				while(length(stroke_queue))
					drain_strokes()
			else
				// Saving now would leave them out, so the editor stays open as it does when a save fails.
				save_error = "Your last strokes are still going in. Save again in a moment."
				push()
				return
	if(save_changes && preferences && preferences.default_slot == slot && !save_drawing())
		return
	closing = TRUE
	if(preferences)
		LAZYREMOVE(preferences.custom_sprite_editors, target)
	SStgui.close_uis(src)
	preferences?.refresh_custom_sprite_preview()
	qdel(src)

/**
 * Imports a style file into a confirmable preview. Sleeps while the file dialog is open.
 *
 * Nothing in the draft or preferences changes here. After the dialog returns, ownership, slot,
 * context and draft revision are all checked again before the file is even considered.
 */
/datum/custom_sprite_editor/proc/begin_import(mob/user)
	var/revision = draft_revision
	var/owner_slot = slot
	transfer_error = null
	transfer_notice = null
	candidate = null
	var/list/result = custom_style_receive(user)
	if(QDELETED(src))
		return
	if(!can_edit(user) || revision != draft_revision || owner_slot != slot)
		transfer_error = "The drawing changed while you were choosing a file. Nothing was imported."
	else if(result?["error"])
		transfer_error = result["error"]
	else if(result && !preview_received(result))
		log_game("[key_name(user)] had a custom style import rejected ([result["bytes"]] bytes): [transfer_error]")

/// Previews a received style file. Returns FALSE with transfer_error saying why it can't replace this draft.
/datum/custom_sprite_editor/proc/preview_received(list/result)
	var/list/package = result["package"]
	if(result["body"])
		transfer_error = "That style is for whole-body markings, not this drawing."
		return FALSE
	if(result["legacy"])
		package = custom_style_package(target, null, package["drawing"], workspace.hair_context)
	return show_candidate(package, "import")

/// Returns why a package can't replace this draft, or null when it can.
/datum/custom_sprite_editor/proc/candidate_problem(list/package)
	if(package["target"] != target)
		var/label = custom_style_hair_target(package["target"]) ? (package["target"] == "facial_hair" ? "facial hair" : "hair") : "[LOWER_TEXT(GLOB.custom_marking_zone_labels[package["zone"]])] markings"
		return "That style is for [label], not this drawing."
	if(!resources_ready)
		return "The preview isn't available right now."
	var/hair_problem = hair_context_problem(package["hair"])
	if(hair_problem)
		return hair_problem
	if(custom_style_has_emission(package["drawing"]) && !emissives_allowed())
		return "This style glows, but emissive appearance is disabled for this character."
	// Hair packages are never wide (the codec refuses them), and paint resized to this canvas can't lie outside it.
	if(custom_sprite_height(package["drawing"]) > workspace.height)
		return "This style needs the tall hair canvas. Choose [CUSTOM_SPRITE_TALL_HAIRSTYLE] as the base hair first."
	return null

/// Records an import or restoration for confirmation. Its previews are drawn in the background, or taken from the cache.
/datum/custom_sprite_editor/proc/show_candidate(list/package, source)
	var/problem = candidate_problem(package)
	if(problem)
		transfer_error = problem
		return FALSE
	// Preview the same centered pixels that replacement will put into the workspace.
	package = package.Copy()
	package["drawing"] = custom_sprite_resize_drawing(package["drawing"], workspace.width, workspace.height)
	var/list/hair = package["hair"]
	var/summary = hair ? "[hair["style"]], [hair["color"]]" : null
	candidate = list("package" = custom_style_copy_package(package), "source" = source, "revision" = draft_revision, "summary" = summary, "previews" = null)
	candidate["previews"] = candidate_cache[candidate_key()]
	if(isnull(candidate["previews"]))
		request_candidate()
	return TRUE

/// What a candidate's previews depend on: its drawing and base look, and the body they're drawn on.
/datum/custom_sprite_editor/proc/candidate_key()
	var/list/package = candidate["package"]
	return json_encode(list(custom_sprite_hash(package["drawing"]), package["hair"], REF(preview_body), resources_hair, hide_underwear, show_gradient))

/// Draws the waiting candidate's previews and caches them. The body then shows the draft again.
/datum/custom_sprite_editor/proc/render_candidate()
	var/key = candidate_key()
	candidate["previews"] = candidate_previews()
	if(length(candidate_cache) >= 8)
		candidate_cache.Cut(1, 2)
	candidate_cache[key] = candidate["previews"]
	// The body now shows the candidate; the next refresh restores the draft.
	preview_hash = null
	refresh_preview(push = FALSE)

/// Context hook: all four views of the preview body wearing the waiting candidate.
/datum/custom_sprite_editor/proc/candidate_previews()
	var/list/package = candidate["package"]
	return render_previews(package["drawing"], package["hair"])

/// Replaces the draft with the confirmed candidate as one undoable action. A canvas that has to change size for it starts its history over.
/datum/custom_sprite_editor/proc/apply_candidate()
	if(!candidate)
		return FALSE
	var/list/package = candidate["package"]
	var/source = candidate["source"]
	if(candidate["revision"] != draft_revision)
		candidate = null
		transfer_error = "The drawing changed after the preview. Import the style again."
		return FALSE
	candidate = null
	transfer_error = candidate_problem(package)
	if(transfer_error)
		return FALSE
	var/list/before = workspace.last_transaction()
	if(!workspace.replace_drawing(package["drawing"], package["hair"], source == "restore" ? "Restore saved style" : "Import style"))
		transfer_error = "This style and your undo history need more than [CUSTOM_SPRITE_MAX_COLORS] colors. Save or reopen the editor, then import again."
		return FALSE
	var/list/applied = workspace.last_transaction()
	// Saving keeps the replaced style as the previous one, unless the import is undone first.
	if(context == "preferences" && applied != before)
		applied["rotate"] = TRUE
	var/notice = source == "restore" ? "Previous saved style restored. Save to keep it." : "Style imported."
	// The canvas takes the height the new base look asks for at once, as picking that look does.
	if(resize_canvas(workspace.serialize_drawing(), workspace.hair_context))
		notice += " [transfer_notice]"
		request_rebuild()
	else if(resources_hair != json_encode(workspace.hair_context))
		request_rebuild()
	refresh_custom_palette()
	notify(notice)
	return TRUE
