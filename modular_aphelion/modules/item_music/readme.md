# Server music cassettes

Module ID `ITEM_MUSIC`

The Nanomusic boombox plays server tracks from a removable cassette. The operator selects the available music. Players cannot supply a URL or upload audio.

Server music is off by default. It needs a local catalog and an HTTPS file server. This module adds no cassettes to maps or vendors. Ordinary music tapes still use the native sound loop and need no server configuration.

## Player controls

1. Hold a recordable music cassette (`/obj/item/music_tape/server`).
2. Use it in hand to select a library track. Examine the cassette to read its label.
3. Insert the cassette into a Nanomusic boombox (`/obj/item/boombox`).
4. Open the boombox menu and select **Play**.
5. Select **Stop** to leave the cassette in place. Select **Eject** to remove it and stop playback.
6. To change the track, use the cassette in hand again.

The boombox keeps playing on the floor or in a bag. Playback ends when the track finishes. Each device can start one server track every 10 seconds. Up to four devices can play server tracks at once.

A player hears one source within 12 tiles on the same Z level. Walls do not block the music. A second source must be at least two tiles closer to replace a source that is still audible. A new listener joins at the current position in the track.

| Control | Effect on server music |
| --- | --- |
| Jukebox volume | The maximum volume is half the jukebox volume. Volume decreases with distance. |
| Jukebox volume at zero | The panel stops the music. The server sends no new tracks to this listener. |
| OOC → Stop Sounds | Mute all current sessions for this listener. New sessions can play. |
| Admin → Stop All Playing Sounds | All devices stop playback. |

Deaf characters and players in the lobby hear no server music. The server limits each listener to one new track request per second. This limit prevents repeated starts at the edge of the range.

For tests, `/obj/item/streaming_radio` plays a track without a cassette. Use it in hand to select a track. Use it again to stop. The test device shares the same limits as the boombox.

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

The catalog accepts 1–256 tracks. Each file name without its extension becomes a unique title of up to 80 characters. Use at least one character that the TGUI list can display. Each track can last up to one hour.

- For new encodes, the tool uses **128 kb/s stereo Opus VBR**, 48 kHz and 20 ms frames. It removes source metadata.
- A compatible mono or stereo Ogg Opus file with one stream keeps its exact bytes, bitrate and metadata. Examine the tags before use.
- To decrease the bitrate of new encodes, add `--bitrate 96` or `--bitrate 64`. Use the original master for each encode. The tool copies compatible Opus files even with this option.
- If the game uses a different config directory, set `--output` to its `item_music` subdirectory. Change the file server root to the corresponding `audio` subdirectory.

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

To change the selection, run the tool with the complete list of tracks. Restart the game server. Keep old audio files until the previous sessions end. Remove obsolete files from the audio directory when they are no longer necessary.

To disable new playback, move `streams.json` out of the config directory. Restart the game server. To stop file access, also disable the HTTPS route. A browser can keep a copy of a track in its cache.

See [implementation and test results](verification.md) for capacity, test commands and deployment criteria.
