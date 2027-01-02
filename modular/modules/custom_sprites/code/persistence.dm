/// The account's drawing sidecar, custom_sprites.json beside preferences.json, with verified writes and a recovery backup.
/datum/json_savefile/custom_sprites
	/// Includes changes from other targets/slots after a failed disk save.
	var/dirty = FALSE
	/// Whether the last write failed and still needs a retry.
	var/last_save_failed = FALSE
	/// Whether the last write was refused for going over CUSTOM_SPRITE_MAX_SIDECAR_BYTES.
	var/too_large = FALSE
	/// The verified prior file, never replaced with a corrupt primary during recovery.
	var/last_good_json = "\[]"
	/// Deleted identities must also be removed from the recovery copy before acknowledging a save.
	var/list/pending_removed_entries

/datum/json_savefile/custom_sprites/New(path)
	. = ..()
	// The parent only calls load() when the primary exists.
	if(path && !fexists(path) && fexists("[path].bak"))
		load()

/datum/json_savefile/custom_sprites/set_entry(key, value)
	dirty = TRUE
	return ..()

/datum/json_savefile/custom_sprites/remove_entry(key)
	dirty = TRUE
	if(key)
		LAZYOR(pending_removed_entries, key)
	return ..()

/datum/json_savefile/custom_sprites/wipe()
	dirty = TRUE
	return ..()

/// The parent JSON store logs malformed JSON; an optional drawing sidecar must fail quietly.
/datum/json_savefile/custom_sprites/proc/read_snapshot(snapshot_path)
	if(!snapshot_path || !fexists(snapshot_path) || length(file(snapshot_path)) > CUSTOM_SPRITE_MAX_SIDECAR_BYTES)
		return null
	try
		var/contents = rustg_file_read(snapshot_path)
		var/list/decoded = json_decode(contents)
		if(islist(decoded))
			return list("text" = contents, "data" = decoded)
	catch
		return null
	return null

/// Loads each slot's entry from the primary, or from the backup when the primary is missing or unreadable. Loading
/// neither leaves last_good_json null, so save() refuses and the files on disk stay as they are.
/datum/json_savefile/custom_sprites/load()
	wipe()
	pending_removed_entries = null
	last_good_json = null
	last_save_failed = FALSE
	if(!path)
		return FALSE
	var/list/snapshot = read_snapshot(path)
	// A recovered copy is written back as the primary on the next save.
	var/recovered = isnull(snapshot)
	snapshot ||= read_snapshot("[path].bak")
	if(!snapshot)
		return FALSE
	load_entries(snapshot["data"])
	last_good_json = snapshot["text"]
	dirty = recovered
	return TRUE

/**
 * Copies the entries this file keeps from its decoded JSON into the tree, for load().
 *
 * The drawing sidecar keeps one entry per character slot. A subtype that keeps other entries overrides this.
 *
 * Arguments:
 * - decoded: The file's decoded JSON.
 */
/datum/json_savefile/custom_sprites/proc/load_entries(list/decoded)
	for(var/slot in 1 to MAX_SAVE_SLOTS_SUBSCRIBER)
		var/key = "character[slot]"
		if(islist(decoded[key]))
			set_entry(key, decoded[key])

/// rust-g returns error text, not a success boolean; a full readback also catches short writes.
/datum/json_savefile/custom_sprites/proc/write_verified(contents, destination)
	return !length(write_file(contents, destination)) && rustg_file_read(destination) == contents

/// Writes `contents` to `destination` and returns rust-g's error text, empty on success. Tests override it to fail.
/datum/json_savefile/custom_sprites/proc/write_file(contents, destination)
	return rustg_file_write(contents, destination)

/**
 * Writes the tree when it has changed or the last write failed, and returns whether the file on disk now holds it.
 *
 * The new JSON is staged and verified first. Then the backup is made to hold the last verified revision, and the primary
 * is written and verified. Deleted slots are scrubbed from the backup before success is reported.
 */
/datum/json_savefile/custom_sprites/save()
	if(!dirty && !last_save_failed)
		return TRUE
	last_save_failed = TRUE
	if(!path || isnull(last_good_json))
		return FALSE
	var/staging_path = "[path].new"
	var/backup_path = "[path].bak"
	var/previous_json = last_good_json
	try
		var/serialized = json_encode(get_entry())
		too_large = length(serialized) > CUSTOM_SPRITE_MAX_SIDECAR_BYTES
		if(too_large || !write_verified(serialized, staging_path))
			return FALSE
		// After fallback the backup may be the only good copy: do not rewrite it.
		if(rustg_file_read(backup_path) != last_good_json && !write_verified(last_good_json, backup_path))
			return FALSE
		// rust-g flushes and syncs each file, but replacement is not atomic.
		// An interrupted primary can recover the previous revision from the verified backup.
		if(!write_verified(serialized, path))
			return FALSE
		last_good_json = serialized
		if(length(pending_removed_entries))
			var/list/backup = json_decode(previous_json)
			for(var/key in pending_removed_entries)
				backup -= key
			// Primary is verified before scrubbing. Failure leaves it intact and the deletion retryable.
			if(!write_verified(json_encode(backup), backup_path))
				return FALSE
			pending_removed_entries = null
	catch
		return FALSE
	dirty = FALSE
	last_save_failed = FALSE
	fdel(staging_path)
	return TRUE

/// Why the last save() failed, safe to show the player.
/datum/json_savefile/custom_sprites/proc/save_problem()
	return too_large ? "All your characters' custom drawings together are too big to save. Clear some, on this character or another, then save again." : "Couldn't save to disk."

/datum/preferences
	/// Lazily loaded drawing sidecar owned by these preferences.
	var/datum/json_savefile/custom_sprites/custom_sprite_savefile
	/// Character slot currently loaded from the drawing sidecar.
	var/custom_sprite_slot
	/// Saved hair drawing for the loaded character slot.
	var/list/custom_hair
	/// Saved facial hair drawing for the loaded character slot.
	var/list/custom_facial_hair
	/// Body zone -> saved drawing for the loaded character slot.
	var/list/custom_limb_markings
	/// Editor key -> the one previous saved package for that drawing target.
	var/list/custom_style_previous
	/// Editor key -> open preferences editor; allocated on first use.
	var/list/custom_sprite_editors

/// The drawing sidecar beside a preferences.json path, or null when the path has no directory.
/proc/custom_sprite_sidecar_path(preferences_path)
	if(!istext(preferences_path))
		return null
	var/separator = findlasttext(preferences_path, "/")
	return separator ? "[copytext(preferences_path, 1, separator + 1)]custom_sprites.json" : null

/// Loads the selected slot's drawings from the sidecar, creating the store on first use.
/datum/preferences/proc/load_custom_sprites()
	if(!custom_sprite_savefile)
		custom_sprite_savefile = new(load_and_save ? custom_sprite_sidecar_path(path) : null)
	if(custom_sprite_slot == default_slot)
		return
	custom_sprite_slot = default_slot
	var/list/slot_data = custom_sprite_savefile.get_entry("character[default_slot]")
	if(!islist(slot_data))
		slot_data = list()
	custom_hair = custom_sprite_validate(slot_data["hair"], allow_appendages = TRUE)
	if(custom_sprite_width(custom_hair) != 32)
		custom_hair = null
	custom_facial_hair = custom_sprite_validate(slot_data["facial_hair"])
	if(custom_sprite_width(custom_facial_hair) != 32 || custom_sprite_height(custom_facial_hair) != 32)
		custom_facial_hair = null
	custom_limb_markings = custom_limb_markings_validate(slot_data["limb_markings"])
	custom_style_previous = custom_style_previous_validate(slot_data["previous_styles"])

/// Forgets the loaded slot's drawings, so the next load_custom_sprites() reads them again.
/datum/preferences/proc/clear_custom_sprite_slot()
	custom_sprite_slot = null
	custom_hair = null
	custom_facial_hair = null
	custom_limb_markings = null
	custom_style_previous = null

/// Writes the loaded slot's drawings and previous styles into the in-memory sidecar tree.
/datum/preferences/proc/store_custom_sprite_slot(slot)
	var/list/slot_data = custom_sprite_slot_data()
	if(length(slot_data))
		custom_sprite_savefile.set_entry("character[slot]", slot_data)
	else
		custom_sprite_savefile.remove_entry("character[slot]")

/// The loaded slot's drawings and previous styles as the sidecar stores them.
/datum/preferences/proc/custom_sprite_slot_data()
	var/list/slot_data = list()
	if(custom_hair)
		slot_data["hair"] = deep_copy_list(custom_hair)
	if(custom_facial_hair)
		slot_data["facial_hair"] = deep_copy_list(custom_facial_hair)
	if(length(custom_limb_markings))
		slot_data["limb_markings"] = deep_copy_list(custom_limb_markings)
	if(length(custom_style_previous))
		slot_data["previous_styles"] = custom_style_copy_previous(custom_style_previous)
	return slot_data

/// Removes a slot's drawings from the sidecar and saves it. Returns whether the save succeeded.
/datum/preferences/proc/remove_custom_sprite_slot(slot)
	load_custom_sprites()
	var/key = "character[slot]"
	if(!isnull(custom_sprite_savefile.get_entry(key)))
		custom_sprite_savefile.remove_entry(key)
	if(custom_sprite_slot == slot)
		clear_custom_sprite_slot()
	return !load_and_save || !custom_sprite_savefile.dirty || custom_sprite_savefile.save()

/// Saves and closes every open editor. Returns FALSE when one couldn't be saved; it stays open with its error.
/// When the preferences window or owner is closing, drain accepted strokes before the save instead of waiting for a retry.
/datum/preferences/proc/close_custom_sprite_editors(save_changes = TRUE, drain_pending_strokes = FALSE)
	. = TRUE
	for(var/target in LAZYCOPY(custom_sprite_editors))
		var/datum/custom_sprite_editor/editor = custom_sprite_editors[target]
		editor.finish(save_changes, drain_pending_strokes)
		if(!QDELETED(editor))
			. = FALSE

/// Saves and closes open editors before a setup change. When one can't be saved, the change waits and the player is told why.
/datum/preferences/proc/finish_custom_sprite_editors_for_change(mob/user)
	if(close_custom_sprite_editors())
		return TRUE
	to_chat(user, span_warning("Your custom drawing couldn't be saved, so that change wasn't made. Save or discard the drawing first."))
	return FALSE

/// Imports replace the character identities, so an old slot's drawings cannot carry across.
/proc/custom_sprites_after_import(target_ckey)
	target_ckey = ckey(target_ckey)
	if(!length(target_ckey))
		return
	var/sidecar = "data/player_saves/[target_ckey[1]]/[target_ckey]/custom_sprites.json"
	for(var/drawing_file in list(sidecar, "[sidecar].bak", "[sidecar].new"))
		fdel(drawing_file)
	var/client/connected = GLOB.directory[target_ckey]
	for(var/datum/preferences/old_prefs as anything in list(GLOB.preferences_datums[target_ckey], connected?.prefs))
		if(!old_prefs)
			continue
		old_prefs.close_custom_sprite_editors(FALSE)
		if(old_prefs.custom_sprite_savefile)
			old_prefs.custom_sprite_savefile.path = null
			old_prefs.custom_sprite_savefile.wipe()
		old_prefs.clear_custom_sprite_slot()
