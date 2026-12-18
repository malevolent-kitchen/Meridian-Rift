/// Operator-owned catalog. A missing or invalid manifest disables item music.
/proc/item_music_catalog(by_id = FALSE)
	/// One catalog per round. An empty list also records an absent or invalid file.
	var/static/list/catalog
	var/static/list/id_index
	if(isnull(catalog))
		var/path = "[global.config.directory]/item_music/streams.json"
		catalog = list()
		id_index = list()
		if(fexists(path))
			catalog = parse_item_music_catalog(file2text(path), id_index)
			if(!length(catalog))
				log_config("Invalid item music catalog in [path]. Item music disabled.")
	return by_id ? id_index : catalog

/// Resolve only an explicit track or playlist ID. Numeric list positions are never valid.
/proc/item_music_by_id(music_id)
	if(!istext(music_id))
		return
	var/list/id_index = item_music_catalog(by_id = TRUE)
	return id_index[music_id]

/// Only the operator supplies a base URL. The file name comes from the digest.
/// Fill the optional ID index only after validating the complete manifest.
/proc/parse_item_music_catalog(raw, list/id_index)
	id_index?.Cut()
	var/list/catalog = safe_json_decode(raw)
	if(!islist(catalog))
		return list()
	var/base_url = catalog["base_url"]
	var/list/tracks = catalog["tracks"]
	// During a rolling upgrade older builds can still load their original tracks and playlists.
	if("long_tracks" in catalog)
		var/list/long_tracks = catalog["long_tracks"]
		if(!islist(tracks) || !islist(long_tracks) || length(tracks) + length(long_tracks) > 256)
			return list()
		tracks += long_tracks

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
	var/static/regex/valid_id = regex(@"^[a-z][a-z0-9_]{0,63}$")
	var/list/songs = list()
	var/list/ids = list()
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
		if(!IS_FINITE(duration) || duration < 1 || duration > 4 HOURS || duration != round(duration))
			return list()
		songs[title] = list("title" = title, "url" = "[base_url][digest].ogg", "duration_ds" = duration)
		if("ambient_mode" in track)
			var/mode = track["ambient_mode"]
			if(mode != "personal" && mode != "shared")
				return list()
			songs[title]["ambient_mode"] = mode
		if("id" in track)
			var/music_id = track["id"]
			if(!istext(music_id) || !valid_id.Find(music_id) || valid_id.match != music_id || ids[music_id])
				return list()
			ids[music_id] = songs[title]

	// Resolve every playlist once. It may repeat a track, but cannot include another playlist.
	if("playlists" in catalog)
		var/list/playlists = catalog["playlists"]
		if(!islist(playlists) || length(playlists) > 256)
			return list()
		for(var/list/playlist as anything in playlists)
			if(!islist(playlist))
				return list()
			var/title = playlist["title"]
			var/music_id = playlist["id"]
			var/list/order = playlist["tracks"]
			if(!istext(title) || !valid_title.Find(title) || !menu_label.Find(title) || songs[title])
				return list()
			if(!istext(music_id) || !valid_id.Find(music_id) || valid_id.match != music_id || ids[music_id])
				return list()
			if(!islist(order) || !length(order) || length(order) > 256)
				return list()
			var/list/entries = new /list(length(order))
			var/position = 0
			for(var/track_id as anything in order)
				if(!istext(track_id))
					return list()
				var/list/song = ids[track_id]
				if(!song || !song["url"])
					return list()
				entries[++position] = song
			songs[title] = list("title" = title, "tracks" = entries)
			ids[music_id] = songs[title]

	if(!isnull(id_index))
		id_index += ids
	return songs

/// A menu response is valid only while the user still holds the original item.
/proc/select_item_music(obj/item/player, mob/user)
	var/list/songs = item_music_catalog()
	if(!length(songs))
		player.balloon_alert(user, "no music available!")
		return
	var/title = tgui_input_list(user, "Select a track or playlist.", player.name, assoc_to_keys(songs))
	if(!istext(title) || QDELETED(player) || QDELETED(user) || !user.is_holding(player) || user.incapacitated)
		return
	return songs[title]
