/// One bounded, redacted reporting service for apartment security decisions. Raw records never enter this API.
/datum/apartment_security_reporter
	var/list/windows = list()
	var/list/notification_cooldowns = list()
	var/list/overflow_counts = list()
	var/datum/callback/summary_sink
	var/max_windows = 128
	var/max_cooldowns = 1024
	var/notification_interval = 5 MINUTES
	var/next_overflow_notification = 0

/datum/apartment_security_reporter/New(datum/callback/summary_sink)
	src.summary_sink = summary_sink

/datum/apartment_security_reporter/Destroy()
	windows = null
	notification_cooldowns = null
	overflow_counts = null
	summary_sink = null
	return ..()

/datum/apartment_security_reporter/proc/record_event(ckey_value, slot_index, generation, action, reason, list/details, now = world.time)
	var/normalized_ckey = ckey("[ckey_value]")
	if(!normalized_ckey || !isnum(slot_index) || slot_index < 0 || slot_index != round(slot_index))
		return null
	var/static/list/actions = list("snapshot", "restore", "placement", "tile", "commit", "migration", "purchase", "sale", "reassignment", "unload")
	var/static/list/reasons = list("byte_cap", "malformed", "unknown_type", "unsafe", "unknown_field", "field_bounds", "children_denied", "top_level_cap", "child_cap", "depth_cap", "total_cap", "duplicate", "unloading", "digest_mismatch", "authority_mismatch", "constructor_failure", "cleanup_failure", "io_failure")
	if(!(action in actions))
		action = "snapshot"
	if(!(reason in reasons))
		reason = "malformed"
	if(!isnum(generation) || generation < 0 || generation != round(generation))
		generation = 0
	var/owner_key = "[normalized_ckey]::[slot_index]"
	var/window_key = "[length(owner_key)]:[owner_key]:[generation]:[action]"
	var/list/window = windows[window_key]
	if(!window)
		if(length(windows) >= max_windows)
			flush_window(windows[1], now)
		window = list("owner_key" = owner_key, "generation" = generation, "action" = action, "counts" = list(), "details" = list())
		windows[window_key] = window
	var/list/counts = window["counts"]
	counts[reason] = min((counts[reason] || 0) + 1, 1e9)
	var/list/redacted = window["details"]
	// Only numeric budget/coordinate fields and a resolved server type path may reach either log sink.
	for(var/key in list("byte_count", "root_count", "total_count", "depth", "offset_x", "offset_y"))
		var/value = details?[key]
		if(isnum(value) && ISINRANGE(value, 0, 1e9))
			redacted[key] = value
	var/type_path = details?["type"]
	if(istext(type_path))
		type_path = text2path(type_path)
	if(ispath(type_path, /obj) || ispath(type_path, /turf))
		redacted["type"] = "[type_path]"
	return window_key

/datum/apartment_security_reporter/proc/flush_window(window_key, now = world.time)
	var/list/summary = windows[window_key]
	if(!islist(summary))
		return FALSE
	windows -= window_key
	var/list/counts = summary["counts"]
	summary["window_counts"] = counts.Copy()
	var/notify_admins = FALSE
	// Expired quiet buckets are disposable. Suppressed counts survive until their next notification.
	for(var/key in notification_cooldowns.Copy())
		var/list/bucket = notification_cooldowns[key]
		if(now >= bucket["next_notification"] && !bucket["suppressed"])
			notification_cooldowns -= key
	for(var/reason in counts)
		var/key = "[length(summary["owner_key"])]:[summary["owner_key"]]:[reason]"
		var/list/bucket = notification_cooldowns[key]
		if(!bucket)
			if(length(notification_cooldowns) >= max_cooldowns)
				// Saturation never evicts a live cooldown and thereby re-enables its notifications. Keep bounded
				// reason-only overflow totals; log every window, then report the aggregate at a global cooldown.
				overflow_counts[reason] = min((overflow_counts[reason] || 0) + counts[reason], 1e9)
				continue
			bucket = list("next_notification" = now, "suppressed" = 0)
			notification_cooldowns[key] = bucket
		if(now < bucket["next_notification"])
			bucket["suppressed"] = min(bucket["suppressed"] + counts[reason], 1e9)
			continue
		counts[reason] = min(counts[reason] + bucket["suppressed"], 1e9)
		bucket["suppressed"] = 0
		bucket["next_notification"] = now + notification_interval
		notify_admins = TRUE
	if(length(overflow_counts) && now >= next_overflow_notification)
		summary["overflow_counts"] = overflow_counts.Copy()
		overflow_counts.Cut()
		next_overflow_notification = now + notification_interval
		notify_admins = TRUE
	emit_summary(summary, notify_admins)
	return TRUE

/datum/apartment_security_reporter/proc/emit_summary(list/summary, notify_admins)
	if(summary_sink)
		summary_sink.Invoke(summary, notify_admins)
		return
	var/encoded = json_encode(summary)
	log_admin("APARTMENT_SECURITY [encoded]")
	log_runtime("APARTMENT_SECURITY [encoded]")
	if(notify_admins)
		message_admins("Apartment security rejected an action: [html_encode(encoded)]")

/datum/controller/subsystem/apartments
	var/datum/apartment_security_reporter/security_reporter

/// One snapshot/restore/admission operation stops at its first failed invariant, so its action window ends here.
/datum/controller/subsystem/apartments/proc/report_security_rejection(ckey_value, slot_index, generation, action, reason, list/details)
	security_reporter ||= new
	var/window = security_reporter.record_event(ckey_value, slot_index, generation, action, reason, details)
	if(window)
		security_reporter.flush_window(window)
