# Server music cassettes and area music

Module ID `ITEM_MUSIC`

The Nanomusic boombox plays server tracks and ordered playlists from a removable cassette. The operator selects the available music. Players cannot supply a URL or upload audio.

Server music is off by default. It needs a local catalog and an HTTPS file server. This module adds no cassettes to maps or vendors. Ordinary music tapes still use the native sound loop and need no server configuration.

## Player controls

1. Hold a recordable music cassette (`/obj/item/music_tape/server`).
2. Use it in hand to select a track or playlist. Examine the cassette to read its label.
3. Insert the cassette into a Nanomusic boombox (`/obj/item/boombox`).
4. Open the boombox menu and select **Play**.
5. Select **Stop** to leave the cassette in place. Select **Eject** to remove it and stop playback.
6. To change the selection, use the cassette in hand again.

The boombox keeps playing on the floor or in a bag. A playlist plays in order once. Stop and Eject cancel the rest of the playlist. Each device can start a selection every 10 seconds. A portable playlist uses one of four device slots and advances automatically, even if a song lasts less than 10 seconds.

A player hears one portable source within 12 tiles on the same Z level. Walls do not block the music. A second source must be at least two tiles closer to replace a source that is still audible. A new listener joins at the current position in the track.

| Control | Effect on server music |
| --- | --- |
| Jukebox volume | At full slider, ambient loops play at 30% volume and encounter scores at 50%. Portable music fades with distance from a maximum of 50%. |
| Jukebox volume at zero | The panel stops the music. The server sends no new tracks to this listener. |
| OOC → Stop Sounds | Mute active selections for this listener, including their remaining songs. New selections can play. |
| Admin → Stop All Playing Sounds | All devices, ambient loops and encounter scores stop playback. |

Deaf characters and players in the lobby hear no server music. The server limits each listener to one new track request per second. This limit prevents repeated starts at the edge of the range. A listener can miss a very short clip during the cooldown.

For tests, `/obj/item/streaming_radio` plays a selection without a cassette. Use it in hand to choose a track or playlist. Use it again to stop. The test device shares the same limits as the boombox.

## Server files

Git ignores the complete `config/item_music/` directory. The preparation tool uses this directory by default. No source file contains a track, a production URL or a production catalog.

| Path under `config/item_music/` | Purpose | HTTPS access |
| --- | --- | --- |
| `originals/` | Optional source files that the operator supplies | None |
| `streams.json` | The catalog for DreamDaemon | None |
| `audio/<sha256>.ogg` | One Opus file per distinct audio file | Playback only |
| `Caddyfile` | Optional local server configuration | None |

Only the `audio/` directory needs an HTTPS route. The example permits requests for file names with a 64-character digest. It provides no directory index.

A listener receives the track URL and the audio bytes. **Anyone with the URL can download the file.** The digest identifies the file. It does not control access. The server sees each listener's network address. Use only tracks that you can distribute.

## Prepare the catalog

1. Install Python 3.11 or later on the server.
2. Add FFmpeg with libopus and ffprobe to `PATH`.
3. Open PowerShell in the game directory.
4. Put the original files in `config/item_music/originals/` or a different private directory.
5. Replace the example host and the input paths in the command.
6. Run the [preparation tool](../../../tools/item_music/prepare.py).

```powershell
python tools/item_music/prepare.py --base-url https://music.example.org/ config/item_music/originals/First.flac "config/item_music/originals/Second song.opus"
```

Use an HTTPS base URL with a final slash. The URL must point to the audio directory. If the URL has a path, use letters, numbers, underscores or hyphens in each directory name.

The catalog accepts 1–256 tracks. Each file name without its extension becomes a unique title of up to 80 characters. Use at least one character that the TGUI list can display. Each track can last up to four hours. Long files may take more bandwidth if a browser preloads them. Verify seeking near the end before deployment.

Older game builds reject the entire catalog if any track exceeds one hour. Upgrade the game first when possible. For a mixed deployment, move the longer entries from the generated `tracks` array into an optional top-level `long_tracks` array in the installed copy. Keep the original short tracks and only playlists that use those short tracks during the transition. Old builds ignore the extra array. Updated builds validate both arrays together and apply the same 256-track limit. The preparation tool always writes the complete `tracks` array.

- For new encodes, the tool uses **128 kb/s stereo Opus VBR**, 48 kHz and 20 ms frames. It removes source metadata.
- A compatible mono or stereo Ogg Opus file with one stream keeps its exact bytes, bitrate and metadata. Examine the tags before use.
- To decrease the bitrate of new encodes, add `--bitrate 96` or `--bitrate 64`. Use the original master for each encode. The tool copies compatible Opus files even with this option.
- If the game uses a different config directory, set `--output` to its `item_music` subdirectory. Change the file server root to the corresponding `audio` subdirectory.

## Stable IDs and playlists

The optional `--library` input maps script IDs to exact source file stems and defines named playlists. Keep it private and pass it each time you build the catalog. Without this input the tool builds a title-only catalog. Existing catalogs still work.

```json
{
  "tracks": {
    "opening": "First",
    "finale": "Second song"
  },
  "playlists": [
    {"id": "concert", "title": "Short concert", "tracks": ["opening", "finale"]}
  ]
}
```

```powershell
python tools/item_music/prepare.py --library config/item_music/library.json --base-url https://music.example.org/ config/item_music/originals/First.flac "config/item_music/originals/Second song.opus"
```

- IDs start with a lowercase ASCII letter and contain up to 64 lowercase letters, digits or underscores. Use unique IDs and unique menu titles across tracks and playlists.
- A track may have one ID or none. Each playlist needs an ID, a title and 1–256 track IDs. Repeats are allowed. Unknown IDs, nested playlists and more than 256 playlists are invalid.
- To replace a track, keep its ID and change its source title in the mapping. The tool writes the IDs and playlists into `streams.json`. DreamDaemon needs only that catalog. The menu displays titles and the panel receives one song at a time.
- Call `radio.play_by_id("opening")` for one track or `radio.play_by_id("concert")` for the whole playlist on an `/obj/item/streaming_radio`. Both return false if the ID is unavailable or playback cannot start. A failed request leaves current playback alone.
- For another item, keep one `/datum/item_music_source` per device. Call `stream.start_by_id(src, music_id)` to play and `stream.stop_track()` to stop or clean up on destruction. The device needs a turf. The same range, volume and cooldown limits apply.
- Set `initial_music_id` on a server cassette subtype or map instance to preload a selection. An unavailable ID leaves it blank. A player can record over the preset.

## Area music

A fixed object can play a looping track or an ordered playlist across an area type and its subtypes. Listeners must be on the same Z level and in the same map reservation. Leaving the area stops playback.

For a single track, set `"ambient_mode": "personal"` or `"ambient_mode": "shared"` on its entry in `streams.json` after generating the catalog. This setting only applies to area ambience. The game reads the catalog once per round.

- **Shared** follows the server clock. Everyone hears the same part of the song. Ordered playlists always use this mode.
- **Personal** starts at the beginning on each visit. The panel loops the track locally. A boss score or nearby device interrupts playback, and the panel resumes at the saved position when the interruption ends. A new visit or a full panel reload starts from the beginning. Switching sources can take a moment to load.

If the field is absent, the map's ambient source chooses the default. Most sources use shared timing. Pass `personal_by_default = TRUE` as the second constructor argument to opt in.

A listener hears one selection at a time. An active area score takes priority over nearby devices. A nearby device takes priority over background music. Area sources leave all four portable slots available. Stop Sounds covers the whole loop, including repeats.

Create one channel when the map loads, after the anchor has a turf. Call `stop_track()` when its owner is destroyed. Keep the area type fixed during playback.

```dm
// On a fixed object in the target area, with a matching operator catalog entry.
var/datum/item_music_source/ambient/ambience = new /datum/item_music_source/ambient(get_area(src).type)
ambience.start_by_id(src, "example_ambient")
```

For an encounter, set `area_type` on a separate `/datum/item_music_source` subtype to the arena's area path. Start and stop that source with the encounter. An absent catalog entry leaves the other sources alone.

### Christmas Planet

The village looks up `christmas_ambient` once when the map loads. A single track starts at the beginning for each visitor by default. To synchronize the village instead, set `"ambient_mode": "shared"` on the track. An ordered playlist always uses shared timing. Omit the entry until the tracks are ready. Keep the existing boss entries in the same library. The North Clearing, including the landing drifts, switches to the boss score until the final notes finish or the encounter stops. At full jukebox volume, village ambience plays at 7.5% and the boss score at 12.5%.

For multiple songs, merge these placeholder entries into the private library. Replace the example titles with exact source file stems and rebuild the complete catalog.

```json
{
  "tracks": {
    "christmas_ambient_1": "Winter One",
    "christmas_ambient_2": "Winter Two"
  },
  "playlists": [
    {"id": "christmas_ambient", "title": "Winter ambience", "tracks": ["christmas_ambient_1", "christmas_ambient_2"]}
  ]
}
```

## Serve the audio on the same machine

The [Caddy example](../../../tools/item_music/Caddyfile.example) uses a separate host name on the game server. An existing HTTPS server can supply the same route. DreamDaemon sends only playback commands. No runtime encoder or external music service is necessary.

1. Point the music host name at the game server.
2. If the server already uses HTTPS, add the route to that server.
3. For a separate Caddy service, copy the example to `config/item_music/Caddyfile`.
4. Replace `music.example.org` with the host name in the catalog.
5. Start Caddy from the game directory.

```powershell
caddy run --config config/item_music/Caddyfile --adapter caddyfile
```

Keep the web root at `config/item_music/audio`. Keep symbolic links out of that directory. Do not serve the game directory or the config directory. See the [Caddy file server reference](https://caddyserver.com/docs/caddyfile/directives/file_server).

## Examine the server response

1. Request the first 64 KiB of a track.

```powershell
$catalog = Get-Content -Raw -LiteralPath config/item_music/streams.json | ConvertFrom-Json
$url = $catalog.base_url + $catalog.tracks[0].sha256 + '.ogg'
curl.exe --range 0-65535 --dump-header - --output NUL $url
```

2. Make sure that the response has status `206`, type `audio/ogg` and a `Content-Range` header.
3. Make sure that the root URL and `/streams.json` return `404`.
4. Restart the game server.
5. On a test server, spawn `/obj/item/music_tape/server` and `/obj/item/boombox` as an administrator.
6. Select a track, insert the cassette and start playback.
7. Check the sound at 12 tiles. Move to 13 tiles and check that playback stops.

## Update or disable the catalog

DreamDaemon reads the catalog once, on first use. If the catalog is absent or invalid, playback stays off. The preparation tool replaces the catalog only after it prepares all tracks.

To change the selection, run the tool with the complete list of tracks and any library file. Restart the game server. Keep old audio files until the previous sessions end. Remove obsolete files from the audio directory when they are no longer necessary.

To disable new playback, move `streams.json` out of the config directory. Restart the game server. To stop file access, also disable the HTTPS route. A browser can keep a copy of a track in its cache.

See [implementation and test results](verification.md) for capacity, test commands and deployment criteria.
