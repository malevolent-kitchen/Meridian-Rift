# Server music

Use a Nanomusic boombox to play tracks and playlists from the server library. Ordinary tapes work without any setup.

## Play a cassette

1. Use a recordable music cassette in hand and choose a track or playlist. Examine the cassette to see your selection.
2. Insert it into a Nanomusic boombox, open the boombox menu and select **Play**. A playlist plays in order once.
3. Select **Stop** to keep the cassette in the boombox or **Eject** to remove it. To change the music, use the ejected cassette in hand again.

You can carry the boombox in a bag or leave it on the floor. You hear one device at a time within 12 tiles on the same Z level. Wait 10 seconds between starts on the same device. Up to four portable devices can play at once.

Use **Jukebox volume** to adjust the music or set it to zero to mute it. **OOC → Stop Sounds** silences the current selections for you, including the rest of a playlist. Admins can use **Stop All Playing Sounds** to stop playback for everyone.

## Set up the server

### 1. Prepare the tracks

Install Python 3.11 or later and put FFmpeg with libopus and ffprobe on your `PATH`. Open PowerShell in the game directory and create a private folder for the originals.

```powershell
New-Item -ItemType Directory -Force -Path config/item_music/originals
```

Put 1–256 tracks in that folder. The file name without its extension becomes the menu title. Give each track a unique title of up to 80 characters and limit each recording to four hours.

Run the [catalog tool](../../../tools/item_music/prepare.py) with your own host and file names. Use an HTTPS URL ending in `/`. If you include a path, use only letters, digits, underscores and hyphens in each directory name.

```powershell
python tools/item_music/prepare.py --base-url https://music.example.org/ "config/item_music/originals/Winter One.flac" "config/item_music/originals/Winter Two.opus"
```

The tool writes `config/item_music/streams.json` for DreamDaemon and the playable files under `config/item_music/audio/`. For a custom game config directory, pass `--output path/to/config/item_music` and adjust the web root below.

New encodes default to 128 kb/s. Add `--bitrate 96` or `--bitrate 64` for smaller files. Check the tags on compatible mono or stereo Ogg Opus files before publishing. The tool copies these files with their original bitrate and metadata.

### 2. Serve the audio over HTTPS

Point the music hostname at your web server. Serve **only** `config/item_music/audio/` at the base URL you used above. Keep the originals, library and catalog private. Anyone with a track URL can download the file, so use music you can distribute.

If you already have an HTTPS server, enable byte range requests and serve `.ogg` files as `audio/ogg`. To use Caddy on the game server instead, install Caddy and copy the [example configuration](../../../tools/item_music/Caddyfile.example) on first setup.

```powershell
Copy-Item -LiteralPath tools/item_music/Caddyfile.example -Destination config/item_music/Caddyfile
```

Replace `music.example.org` in the copy with your hostname. The example serves audio at the root of that host. Start Caddy from the game directory and leave it running.

```powershell
caddy run --config config/item_music/Caddyfile --adapter caddyfile
```

### 3. Make the music available in game

Restart the game server. Spawn or map a recordable cassette (`/obj/item/music_tape/server`) and a Nanomusic boombox (`/obj/item/boombox`). The module supplies no server cassettes through vendors or maps by default.

For playback without a cassette, use `/obj/item/streaming_radio` in hand to choose a selection. Use it again to stop.

If you see **no music available!**, check that DreamDaemon can read `config/item_music/streams.json`. Rebuild the catalog and restart the game server after correcting any errors.

## Add playlists and presets

Save a private `config/item_music/library.json`. Match each track ID to the exact file name without its extension. This example combines the two files above into a playlist.

```json
{
  "tracks": {
    "winter_one": "Winter One",
    "winter_two": "Winter Two"
  },
  "playlists": [
    {
      "id": "christmas_ambient",
      "title": "Winter ambience",
      "tracks": ["winter_one", "winter_two"]
    }
  ]
}
```

Use unique IDs and menu titles across tracks and playlists. Start each ID with a lowercase letter and use up to 64 lowercase ASCII letters, digits or underscores. You can add up to 256 playlists. List 1–256 track IDs in playback order for each playlist. You can repeat tracks. Playlists cannot contain other playlists.

Rebuild the catalog with `--library` and restart the game server.

```powershell
python tools/item_music/prepare.py --base-url https://music.example.org/ --library config/item_music/library.json "config/item_music/originals/Winter One.flac" "config/item_music/originals/Winter Two.opus"
```

To preload a cassette, set its `initial_music_id` to a track or playlist ID. Players can change the selection. To start a portable radio from a script, call `radio.play_by_id("christmas_ambient")`.

## Configure area music

For **Christmas Planet**, use these IDs in the same library.

- **Village** — Assign `christmas_ambient` to a single track or use the playlist above. A single track starts at the beginning for each visitor by default. Playlists keep everyone in sync.
- **North Clearing encounter** — Create a playlist with ID `boss_battle` and exactly `"tracks": ["boss_phase_1", "boss_phase_2"]` in that order. Map both IDs to source files. To add the optional third phase, map a separate track to `boss_phase_3` and keep the playlist at two entries. The encounter adds the third track automatically.

For **another area**, start a loop from a fixed object once it has a turf. Keep a reference to the source and call `ambience.stop_track()` when the object is destroyed.

```dm
var/datum/item_music_source/ambient/ambience = new /datum/item_music_source/ambient(get_area(src).type)
ambience.start_by_id(src, "christmas_ambient")
```

To override the timing of a single ambient track, add `"ambient_mode": "personal"` or `"ambient_mode": "shared"` to its entry in `streams.json` after each rebuild. **Personal** starts over on each visit and resumes after interruptions. **Shared** keeps listeners in sync. Encounter music takes priority over portable devices, which take priority over ambience.

## Update or disable music

- **Update** — Run the tool again with the complete list of files and the same `--library` option if you use one. Reapply any ambient settings and restart the game server. Once previous sessions end, you can remove old `.ogg` files whose hashes no longer appear in `streams.json`.
- **Disable** — Move `streams.json` out of `config/item_music/` and restart the game server. Disable the HTTPS route as well to stop serving the files.
