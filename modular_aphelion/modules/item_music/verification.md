# Item music design and verification

Read the [operator guide](readme.md) for the controls, file layout and server configuration.

## Design

Crimson Grid uses a browser to play music from a URL. Its PC player accepts a disc with a URL and duration. The local review used revision `476026f63d97` in `modular_darkpack/modules/pc_network/code/`.

- In `media_player/sources/object.dm`, the initial range filter can miss a listener who enters range in the same grid cell.
- In `media_player/player.dm`, a stop can arrive before the browser finishes a load. The old player can ignore that stop.
- In `programs/media_player.dm`, the UI reads the track status to detect expiry.

Meridian uses the existing TGUI panel and an operator catalog. The measurements compare versions of the Meridian code. They do not compare the two games.

### Server

[The catalog reader](code/catalog.dm) reads a local JSON file once. Each record has a title, a SHA-256 digest and a duration in deciseconds. DreamDaemon makes the URL from the HTTPS base and the digest. It sends the selected URL to eligible listeners.

[The cassette](code/boombox.dm) keeps a reference to one catalog entry. The boombox creates a playback channel only when it first needs one. Ejecting the cassette, removing it by force or deleting it stops playback. [The test radio](code/radio.dm) uses the same channel.

[The channel](code/source.dm) assigns a session ID to a selection. Shared playback uses the server clock and gets a new playback ID at each track change. A personal loop keeps one playback ID and has no server-side expiry. An item in a bag follows the position of the bag.

[The mixer](code/mixer.dm) runs at 5 Hz during playback. Each pass samples the position of each device once. A start, a stop or a change of position invalidates the list of nearby cells.

- The mixer uses the game's existing 17 × 17 tile client grid. Overlapping devices share cells. A player in a shared cell needs only one check per pass.
- Each pass reads the current occupants. A player can cross the 12-tile boundary without changing cells. With one device, the mixer skips new listeners outside that range before it reads their preferences.
- Area sources use the same grid. The mixer checks the area type, Z level and map reservation before giving an encounter priority. Ambient music keeps its original session across repeats.
- The mixer tests the exact distance and Z level of each portable source. Each listener keeps the last turf, mixer revision and volume preference. For unchanged inputs, the mixer skips the source search. A panel reload or a delayed start forces another check.
- The mixer remembers which panels heard music. If a listener leaves all nearby cells, the panel still gets a stop. The final pass releases the cells and panels before processing ends.

[ZeWaka's DM measurements](https://gist.github.com/ZeWaka/d0cd97abc9085e7a75b12212cae2c690) informed the loop and packet design. The mixer uses typed `as anything` loops over known lists. Listeners can share a start packet at the same time and volume. They can share a volume packet for the same session. Volume and shared start caches each hold 50 slots. A personal loop caches 50 starts and 50 resumes across ticks. The mixer retains one loop ID per listener during a visit. Only the panel knows the position.

### Panel

[The player](../../../tgui/packages/tgui-panel/audio/itemMusic.ts) normally uses one audio element. A snow encounter can use one more for a fade or silent preload. The admin player and native sounds remain independent.

| Message | Payload | Result |
| --- | --- | --- |
| `audio/itemMusic` | `id, url, offset, volume` | Start at the supplied offset in seconds plus the local load time. |
| `audio/itemMusic` | Start with optional `snowMusic` | Identify the village (0) or recording (1, 2 or 3) and the source session. Only a new playback ID authorizes a transition. |
| `audio/itemMusic` | Start fields with `personal = "start"` or `"resume"` | Loop locally from zero or the matching saved position. |
| `audio/itemMusic` | `id = 0, suspend = 1` | Release the audio while keeping the position during a throttled source change. |
| `audio/itemMusic` | `id, volume` | Change only the volume of the current session. |
| `audio/itemMusic` | `id = 0` | Stop playback and release the URL, even during a load. |
| `audio/itemMusicResync` | None | Request a fresh offset after a slow panel start. |

The panel discards old music commands from the initial queue. It requests one update only if it discards a command. Repeated starts for the same playback ID update volume without restarting playback or retrying a failed download.

Each boss recording loops locally from start to finish. A late listener joins at the elapsed time modulo the decoded duration. Attack retries never restart the score or change its speed. For a recording at least as long as the 5.3-second freeze, the panel checks the playhead 150 ms before the snap and crash during the first freeze only. If the decoder is more than 350 ms behind and has buffered the cue, it can skip ahead to 30 ms before the impact. The second check must leave the snap intact. After a crash correction, one final check at 5.1 seconds can shorten the crash tail if the playhead is still between 4.83 and 4.91 seconds. It lands just before the downbeat. All pending checks expire at 5.3 seconds when movement unlocks. No correction runs during later loops. Ordinary shared tracks still compensate for slow starts and stalls.

The first two recordings can each include a catalog URL and a time to prepare the next one. The spare stays silent until a matching start arrives. The switch to the second recording takes 750 ms. A shorter 200 ms fade keeps the intake of breath at the beginning of the third recording audible. Without a third track the second recording continues through the freeze. Village transitions take 500 ms into battle and 750 ms on return. Lowering the volume during a fade reduces both tracks. A stop releases both elements. Suspension keeps the personal bookmark.

## Capacity

For stereo music with 20 ms frames, [RFC 6716](https://www.rfc-editor.org/rfc/rfc6716#section-2.1.1) gives a range of 64–128 kb/s. [Xiph](https://wiki.xiph.org/Opus_Recommended_Settings) suggests 64–96 kb/s for streams and 96–128 kb/s for stored music. Neither guide specifies a listener count for a bitrate change.

| Target bitrate | 10 listeners | 100 listeners | 150 listeners | Four minutes per listener |
| --- | ---: | ---: | ---: | ---: |
| 128 kb/s | 1.28 Mb/s | 12.8 Mb/s | 19.2 Mb/s | 3.84 MB |
| 96 kb/s | 0.96 Mb/s | 9.6 Mb/s | 14.4 Mb/s | 2.88 MB |
| 64 kb/s | 0.64 Mb/s | 6.4 Mb/s | 9.6 Mb/s | 1.92 MB |

These averages exclude protocol overhead. A browser can fetch the complete file at once. A simultaneous start by 100 listeners can transfer 384 MB for a four-minute song. With a shared uplink, this burst can delay game traffic. Measure the burst before a public rollout.

## Local results

The local tests used Meridian-Rift2 base `17eaa09d3d3`, BYOND 516.1689 and a 232.806-second stereo fixture. The 128 kb/s Opus file used 3,730,904 bytes. A second preparation pass preserved the exact bytes. The browser and delivery tests used the same panel player before the cassette integration.

### DreamDaemon

An earlier packet benchmark used 300 passes per case and three paired runs. With 150 listeners and one radio, shared packets decreased p95 start cost from 2.66 to 1.16 ms. Stop cost decreased from 0.93 to 0.52 ms. Packet counts, byte totals and sampled packet hashes matched.

The simulation used 150 game mobs in the client grid, a shared preference datum and simulated client panels. A boombox played a server cassette. The four-device case added three test radios with overlapping ranges. The test replaced the clock and client references in copies of the mixer. It counted outgoing packets. The timings exclude character movement, network sends, browser work and other game systems.

Each of 25 cases ran three times for 60 passes per search. The test rotated the order of three searches each pass. For each trial, the test measured the 95th percentile (p95) of the pass times. The table gives the median p95 in milliseconds for selected cases. Lower values mean less server work.

- The **All clients** search scans the complete client list (`GLOB.clients`).
- The **Early filter** search also scans all clients. With one device, it rejects distant players before it reads their preferences.
- The **Grid** search uses the current mixer. It checks occupied cells around the devices and stops listeners who leave.

| Devices | In range | Movement or location | All clients | Early filter | Grid |
| ---: | ---: | --- | ---: | ---: | ---: |
| 1 | 0 | Stationary | 0.609 | 0.125 | 0.009 |
| 1 | 0 | All at 13 tiles | 0.708 | 0.151 | 0.205 |
| 1 | 1 | Stationary | 0.605 | 0.152 | 0.019 |
| 1 | 10 | Stationary | 0.812 | 0.229 | 0.069 |
| 1 | 10 | 20% in motion | 0.764 | 0.235 | 0.085 |
| 1 | 100 | Stationary | 0.902 | 0.681 | 0.526 |
| 1 | 100 | 20% in motion | 0.863 | 0.709 | 0.632 |
| 1 | 100 | All in motion | 1.427 | 1.289 | 1.221 |
| 1 | 150 | Stationary | 0.582 | 0.604 | 0.554 |
| 1 | 150 | 20% in motion | 0.834 | 1.086 | 0.829 |
| 1 | 150 | All in motion | 2.115 | 2.013 | 2.252 |
| 4 | 0 | Stationary | 0.580 | 0.598 | 0.016 |
| 4 | 10 | Stationary | 0.592 | 0.595 | 0.049 |
| 4 | 100 | Stationary | 0.610 | 0.616 | 0.361 |
| 4 | 100 | 20% in motion | 0.891 | 0.878 | 0.584 |
| 4 | 100 | All in motion | 1.667 | 1.639 | 1.508 |
| 4 | 150 | Stationary | 0.594 | 0.611 | 0.527 |
| 4 | 150 | 20% in motion | 1.374 | 1.410 | 1.295 |
| 4 | 150 | All in motion | 2.760 | 2.804 | 2.933 |

With 10 stationary listeners and one boombox, the grid reduced p95 by 92%. With an empty room, the remaining work includes device position and expiry checks.

A dense moving crowd still needs distance and volume updates. The grid can cost more than a full scan when everyone is nearby. In an earlier grid run, 100 stationary listeners took 0.341 ms per pass. The final run took 0.526 ms. Small differences across cases can reflect timing variation. When all 150 listeners moved, the mixer exceeded the 1 ms target.

All 75 trials matched the per-player message counts, byte totals and final packets across the three searches. Each stationary listener received one start and no further packet for the remaining 59 passes. With everyone at 13 tiles in the same cell as the range boundary, the grid created no listener records.

The simulation also checked distance changes inside a cell, departure during panel load, same-turf return, deafness, mute, reload, device movement and stops. The [game tests](../../../code/modules/unit_tests/~nova/item_music.dm) cover the real TGUI stop queue, tape transfer, both playback paths, cooldowns, expiry and deletion.

### Audio delivery

The [Caddy example](../../../tools/item_music/Caddyfile.example) ran on loopback with HTTP. All 1,040 requests to Caddy passed. Groups of 10, 100 and 150 clients requested initial ranges, distant ranges, cache rechecks and complete files. The catalog, index and missing tracks returned 404. The [response matcher](https://caddyserver.com/docs/caddyfile/directives/header#examples) restricted long-term cache headers to successful responses. Missing files received no long-term cache header.

A separate HTTP fixture passed 1,250 requests, including early cancellation. The production panel bundle ran in muted 32-bit WebView2 with a simulated BYOND bridge. Five starts at different offsets took 107–190 ms. The measured position error was 48–154 ms. A delayed panel load discarded an obsolete start and requested one fresh update.

### Browser load

One muted Edge 159 process ran separate copies of the player with real Opus decoders. Each instance requested a separate cold URL on loopback. The table gives the median p95 for three runs. The measurements use the browser media clock. They exclude speaker output.

| Decoders | Initial offset | First playback event | Position error |
| ---: | ---: | ---: | ---: |
| 10 | 0 s | 406 ms | 230 ms |
| 100 | 0 s | 1,566 ms | 199 ms |
| 150 | 0 s | 2,294 ms | 298 ms |
| 100 | 130 s | 1,582 ms | 317 ms |

All 1,080 instances played, changed volume and released the audio. No media error occurred. The 150-decoder runs exceeded the two-second start target. The worst run had a p95 position error of 531 ms.

A separate run used Caddy, the server config directory and one Edge process. The harness sampled playback for 30 seconds after the initial load. All 100 and all 150 decoders advanced, accepted volume changes and stopped. No decoder reported an error or a new stall.

| Decoders | First playback event, p95 | Position error after 30 seconds, p95 |
| ---: | ---: | ---: |
| 100 | 1,845 ms | 324 ms |
| 150 | 3,621 ms | 279 ms |

All decoders shared one computer and one browser. The test forced autoplay and used a new URL for each request to avoid cache reuse. The real server sends the same URL for the same file. These results do not establish Dream Seeker performance, audible synchronization or internet capacity.

## Repeat the checks

From the repository root, run the catalog tests with FFmpeg and ffprobe on the path.

```powershell
python -B -m unittest discover -s tools/item_music -v
```

From `tgui`, run the panel tests and compile the bundle.

```powershell
bun test packages/tgui-panel/audio/itemMusic.test.ts
bun run tgui:tsc
bun run tgui:build
```

Use the [DM test instructions](../../../code/modules/unit_tests/README.md) for `item_music_catalog`, `item_music_track_ids`, `item_music_playlist`, `item_music_routing`, `item_music_lifetime`, `item_music_tape`, `item_music_ambient` and `item_music_priority`. The lab simulation used a separate test copy. It adds no benchmark code to the game.

## Before public use

1. Use Dream Seeker with the intended HTTPS host.
2. Examine autoplay, personal mute, body changes, reconnects and panel reloads.
3. Cross the range boundary several times with two boomboxes nearby.
4. Eject a cassette before the download finishes. Verify that an ordinary tape still plays. Try a playlist with a repeated song, mute it during the first track and check that later tracks stay silent.
5. Repeat with delayed downloads, a missing track and a round restart.
6. Compare matched rounds with the feature off and on at 100 and 150 listeners.
7. Measure whole-game p95 and p99 tick times, uplink traffic, startup delay, position error and stalls.

Target less than 1 ms of extra p95 tick time and no new tick overruns. Target p95 playback within two seconds and p95 position error under 350 ms after the player settles. A sustained stall or a failed stop needs investigation before rollout.
