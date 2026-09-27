/// Represents a JSON file being used as a database in the data/ folder.
/// Changes made here save back to the associated file, with recovery.
/// Writes are coalesced when multiple mutations happen in the same tick.
/// Do not add an extra cache on top of this. This IS your cache.
#define JSON_DB_LOAD_NEW 1
#define JSON_DB_LOAD_MAIN 2
#define JSON_DB_LOAD_BACKUP 3
#define JSON_DB_LOAD_INVALID 4

#define JSON_DB_WRITE_SUCCESS 0
#define JSON_DB_WRITE_BACKUP 1
#define JSON_DB_WRITE_MAIN 2
#define JSON_DB_WRITE_READBACK 3
#define JSON_DB_WRITE_INVALID_JSON 4
#define JSON_DB_WRITE_CONTENT_MISMATCH 5

/datum/json_database_write_result
	var/success = FALSE
	var/reason = JSON_DB_WRITE_SUCCESS
	var/backup_recovery_available = FALSE

/datum/json_database_write_result/New(success, reason, backup_recovery_available)
	src.success = success
	src.reason = reason
	src.backup_recovery_available = backup_recovery_available

/datum/json_database
	VAR_PRIVATE
		filepath
		backup_filepath

		cached_data
		save_queued = FALSE
		save_timer_id
		load_status

		/// Exact main-file bytes last accepted after decode or verified write.
		verified_contents
		/// Exact backup bytes last verified and still present on disk.
		verified_backup_contents

		static/existing_json_database = list()

/datum/json_database/New(filepath)
	if(IsAdminAdvancedProcCall())
		to_chat(usr, span_adminprefix("json_database creation, linking to [html_encode(filepath)], was blocked."), confidential = TRUE)
		return

	ASSERT(isnull(existing_json_database[filepath]), "[filepath] already has an associated json_database. You must expose it somehow and use that instead of making a new one.")

	existing_json_database[filepath] = TRUE

	src.filepath = filepath
	backup_filepath = "[filepath].savebac"

	if(fexists(filepath))
		var/main_contents = read_input(filepath)
		cached_data = decode_input(main_contents)
		if(isnull(cached_data))
			var/scenario = "[filepath] existed, but did not have valid JSON"
			if(fexists(backup_filepath))
				load_backup(scenario)
			else
				log_runtime("[scenario]. No backup could be found.")
				cached_data = list()
				load_status = JSON_DB_LOAD_INVALID
		else
			verified_contents = main_contents
			load_status = JSON_DB_LOAD_MAIN
			remember_existing_backup()
	else if(fexists(backup_filepath))
		load_backup("[filepath] didn't exist")
	else
		cached_data = list()
		load_status = JSON_DB_LOAD_NEW

/datum/json_database/Destroy()
	if(save_queued)
		cancel_queued_save()
		var/datum/json_database_write_result/result = save()
		if(!result.success)
			report_save_failure(result, "destroy")

	existing_json_database -= filepath

	return ..()

/// Returns the cached data.
/// Be careful on holding onto this data for too long, as it can mutate when other stuff changes it.
/// Do not mutate it yourself.
/datum/json_database/proc/get()
	return cached_data

/// Returns the data with the given key.
/// For arrays, this is a number.
/// Be careful on holding onto this data for too long, as it can mutate when other stuff changes it.
/// Do not mutate it yourself.
/datum/json_database/proc/get_key(key)
	return cached_data[key]

/// Returns how construction resolved the on-disk main/backup pair.
/datum/json_database/proc/get_load_status()
	return load_status

/// Picks the data of a random key and then removes that key from the database.
/// Since the list is no longer inside the database, you can mutate and use it as you like.
/datum/json_database/proc/pick_and_take_key()
	if(!length(cached_data))
		return null
	var/key = pick(cached_data)
	. = cached_data[key]
	cached_data -= key
	queue_save()

/// Sets the data at the key to the value, and queues a save.
/datum/json_database/proc/set_key(key, value)
	cached_data[key] = value
	queue_save()

/// Removes the data at the given item, and queues a save.
/// For dictionaries, this can be the key.
/// For arrays, this can be the value.
/datum/json_database/proc/remove(item)
	UNTYPED_LIST_REMOVE(cached_data, item)
	queue_save()

/// Inserts the data at the end of what is assumed to be an array, and queues a save.
/datum/json_database/proc/insert(value)
	UNTYPED_LIST_ADD(cached_data, value)
	queue_save()

/// Replaces the cache with the new data completely, and queues a save.
/// Do not touch the new data after passing it in.
/datum/json_database/proc/replace(list/new_data)
	cached_data = new_data
	queue_save()

/// Replaces cached data and synchronously saves it, restoring the cache on failure.
/datum/json_database/proc/replace_and_save(list/new_data)
	var/list/old_data = cached_data
	cached_data = new_data
	cancel_queued_save()
	var/datum/json_database_write_result/result = save()
	if(!result.success)
		cached_data = old_data
	return result

/datum/json_database/proc/queue_save()
	PRIVATE_PROC(TRUE)

	if(save_queued)
		return

	save_queued = TRUE
	save_timer_id = addtimer(CALLBACK(src, PROC_REF(queued_save)), 0, TIMER_STOPPABLE)

/datum/json_database/proc/queued_save()
	PRIVATE_PROC(TRUE)

	save_timer_id = null
	var/datum/json_database_write_result/result = save()
	if(!result.success)
		report_save_failure(result, "queued")

/datum/json_database/proc/cancel_queued_save()
	PRIVATE_PROC(TRUE)

	if(save_timer_id)
		deltimer(save_timer_id)
	save_timer_id = null
	save_queued = FALSE

/datum/json_database/proc/save()
	PRIVATE_PROC(TRUE)

	save_queued = FALSE
	save_timer_id = null

	var/previous_contents = backup_contents_for_save(verified_contents)
	if(!isnull(previous_contents))
		var/prior_backup_contents = verified_backup_contents
		var/backup_error = write_file(previous_contents, backup_filepath)
		var/backup_matches_new_generation = refresh_verified_backup(previous_contents, prior_backup_contents)
		if(backup_error || !backup_matches_new_generation || verified_backup_contents != previous_contents)
			return new /datum/json_database_write_result(FALSE, JSON_DB_WRITE_BACKUP, !isnull(verified_backup_contents))

	var/expected_contents = json_encode(cached_data, JSON_PRETTY_PRINT)
	var/main_error = write_file(expected_contents, filepath)
	if(main_error)
		restore_verified_generation()
		return new /datum/json_database_write_result(FALSE, JSON_DB_WRITE_MAIN, !isnull(verified_backup_contents))

	var/read_back_contents = read_input(filepath)
	if(isnull(read_back_contents))
		restore_verified_generation()
		return new /datum/json_database_write_result(FALSE, JSON_DB_WRITE_READBACK, !isnull(verified_backup_contents))
	if(isnull(decode_input(read_back_contents)))
		restore_verified_generation()
		return new /datum/json_database_write_result(FALSE, JSON_DB_WRITE_INVALID_JSON, !isnull(verified_backup_contents))
	if(read_back_contents != expected_contents)
		restore_verified_generation()
		return new /datum/json_database_write_result(FALSE, JSON_DB_WRITE_CONTENT_MISMATCH, !isnull(verified_backup_contents))

	verified_contents = expected_contents
	if(!should_retain_backup())
		if(fexists(backup_filepath) && !delete_file(backup_filepath))
			refresh_verified_backup(verified_backup_contents)
			log_runtime("JSON database [filepath] saved successfully, but its verified backup could not be removed.")
		else
			verified_backup_contents = null

	return new /datum/json_database_write_result(TRUE, JSON_DB_WRITE_SUCCESS, !isnull(verified_backup_contents))

/// Narrow overridable I/O seam for bounded apartment reads and persistence fault tests.
/datum/json_database/proc/backup_contents_for_save(previous_contents)
	PROTECTED_PROC(TRUE)
	return previous_contents

/datum/json_database/proc/input_size(path)
	PROTECTED_PROC(TRUE)
	return length(file(path))

/datum/json_database/proc/read_file(path)
	PROTECTED_PROC(TRUE)
	return file2text(path)

/datum/json_database/proc/write_file(contents, path)
	PROTECTED_PROC(TRUE)
	return rustg_file_write(contents, path)

/datum/json_database/proc/delete_file(path)
	PROTECTED_PROC(TRUE)
	return fdel(path)

/// Overridden by bounded database variants to reject an input before read_file() allocates it.
/datum/json_database/proc/read_input(path)
	PROTECTED_PROC(TRUE)
	return read_file(path)

/datum/json_database/proc/decode_input(contents)
	PROTECTED_PROC(TRUE)
	if(isnull(contents))
		return null
	return safe_json_decode(contents)

/// Overridden by database variants that must preserve the prior verified generation.
/datum/json_database/proc/should_retain_backup()
	PROTECTED_PROC(TRUE)
	return FALSE

/datum/json_database/proc/report_save_failure(datum/json_database_write_result/result, context)
	PROTECTED_PROC(TRUE)
	log_runtime("JSON database [filepath] [context] save failed with reason [result.reason]; backup available: [result.backup_recovery_available].")

/datum/json_database/proc/remember_existing_backup()
	PRIVATE_PROC(TRUE)
	if(!fexists(backup_filepath))
		return
	var/backup_contents = read_input(backup_filepath)
	if(!isnull(decode_input(backup_contents)))
		verified_backup_contents = backup_contents

/// Revalidates the backup after a write or deletion attempt.
/// The primary candidate is the bytes just written; fallback is the previously verified file generation.
/datum/json_database/proc/refresh_verified_backup(primary_contents, fallback_contents)
	PRIVATE_PROC(TRUE)
	var/actual_contents = read_input(backup_filepath)
	if(!isnull(primary_contents) && actual_contents == primary_contents && !isnull(decode_input(actual_contents)))
		verified_backup_contents = actual_contents
		return TRUE
	if(!isnull(fallback_contents) && actual_contents == fallback_contents && !isnull(decode_input(actual_contents)))
		verified_backup_contents = actual_contents
		return TRUE
	verified_backup_contents = null
	return FALSE

/datum/json_database/proc/restore_verified_generation()
	PRIVATE_PROC(TRUE)
	var/restored = FALSE
	if(isnull(verified_contents))
		restored = !fexists(filepath) || (delete_file(filepath) && !fexists(filepath))
	else
		var/restore_error = write_file(verified_contents, filepath)
		var/restored_contents = read_input(filepath)
		restored = !restore_error && restored_contents == verified_contents && !isnull(decode_input(restored_contents))

	if(!restored)
		log_runtime("JSON database [filepath] could not restore its last verified main generation; any verified backup was preserved.")
	return restored

/datum/json_database/proc/load_backup(scenario)
	PRIVATE_PROC(TRUE)

	var/cached_contents = read_input(backup_filepath)
	var/list/backed_up_data = decode_input(cached_contents)

	if(isnull(backed_up_data))
		log_runtime("[scenario]. Backup existed, but also did not have valid JSON.")
		cached_data = list()
		load_status = JSON_DB_LOAD_INVALID
	else
		log_runtime("[scenario]. A valid backup was loaded.")
		cached_data = backed_up_data
		load_status = JSON_DB_LOAD_BACKUP
		verified_contents = cached_contents
		verified_backup_contents = cached_contents

		var/recovery_error = write_file(cached_contents, filepath)
		var/recovered_contents = read_input(filepath)
		if(recovery_error || recovered_contents != cached_contents || isnull(decode_input(recovered_contents)))
			log_runtime("[scenario]. Backup recovery could not restore the main file; the verified backup was preserved.")

/datum/json_database/vv_edit_var(var_name, var_value)
	switch(var_name)
		if(nameof(filepath), nameof(backup_filepath))
			return FALSE
		else
			return ..()
