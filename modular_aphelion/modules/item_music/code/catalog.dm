/// Operator-owned catalog. A missing or invalid manifest disables item music.
/proc/item_music_catalog()
	/// One catalog per round. An empty list also records an absent or invalid file.
	var/static/list/catalog
	if(isnull(catalog))
		var/path = "[global.config.directory]/item_music/streams.json"
		catalog = list()
		if(fexists(path))
			catalog = parse_item_music_catalog(file2text(path))
			if(!length(catalog))
				log_config("Invalid item music catalog in [path]. Item music disabled.")
	return catalog

/// Only the operator supplies a base URL. The file name comes from the digest.
/proc/parse_item_music_catalog(raw)
	var/list/catalog = safe_json_decode(raw)
	if(!islist(catalog))
		return list()
	var/base_url = catalog["base_url"]
	var/list/tracks = catalog["tracks"]
	/// The base URL contains a host and optional simple directory names.
	var/static/regex/origin = regex(@"^https://[A-Za-z0-9]+(?:(?:-+|\.)[A-Za-z0-9]+)*/(?:[A-Za-z0-9_-]+/)*$")
	if(!istext(base_url) || !origin.Find(base_url) || !islist(tracks) || !length(tracks) || length(tracks) > 256)
		return list()

	/// Catalog titles exclude control characters and markup delimiters.
	var/static/regex/valid_title = regex(@"^[^<>\x00-\x1f]{1,80}$")
	/// The TGUI list removes characters outside U+0020 to U+8000.
	var/static/regex/menu_label = regex(@"[!-\u8000]")
	/// The digest becomes the file name on the media server.
	var/static/regex/valid_digest = regex(@"^[a-f0-9]{64}$")
	var/list/songs = list()
	for(var/list/track as anything in tracks)
		if(!islist(track))
			return list()
		var/title = track["title"]
		var/digest = track["sha256"]
		var/duration = track["duration_ds"]
		if(!istext(title) || !valid_title.Find(title) || !menu_label.Find(title) || songs[title])
			return list()
		if(!istext(digest) || !valid_digest.Find(digest))
			return list()
		if(!IS_FINITE(duration) || duration < 1 || duration > 1 HOURS || duration != round(duration))
			return list()
		songs[title] = list("title" = title, "url" = "[base_url][digest].ogg", "duration_ds" = duration)
	return songs

/// A menu response is valid only while the user still holds the original item.
/proc/select_item_music(obj/item/player, mob/user)
	var/list/songs = item_music_catalog()
	if(!length(songs))
		player.balloon_alert(user, "no music available!")
		return
	var/title = tgui_input_list(user, "Select a library track.", player.name, songs)
	if(!istext(title) || QDELETED(player) || QDELETED(user) || !user.is_holding(player) || user.incapacitated)
		return
	return songs[title]
