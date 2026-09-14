# TGUI startup repair and RSC follow-up

Tested 2026-09-14 on `fix/cache-download-recovery`, based on `8f78285ebea189c66d9d59f522f0052f888e9fcb`. The two production files were committed as `1a25c858248ff7cf18d46b6de9d7959577ef7ae4` at the user's request; tests and diagnostic artifacts were excluded. The fix has not been deployed to mr.a13.info.

## Repair

The shared UI watchdog was applying the four-second pooled-window ping deadline while a new browser was still waiting for native HTML delivery. Earlier production tests recorded a close at 4.779 seconds even with external RSC disabled, followed by HTML arriving around 5.2 seconds after the click. With external RSC enabled, one measured HTML delivery took about 32 seconds. The initial failures never requested the main TGUI JavaScript or CSS.

The patch gives a loading window a separate 60-second startup budget. An already-ready pooled window retains its four-second ping deadline. The existing ready callback, queued initial data, window locking, and timeout cleanup remain the owners of startup. A failed cold startup now has a distinct log message. The branch's existing icon-map retry implementation is preserved.

This repairs the demonstrated premature closure. Sixty seconds is a bounded allowance for the observed delivery delays, not a guarantee that every slow connection will finish, or a repair for multi-minute native resource stalls.

## Verification

The new backend regression tests run through the real `SStgui.fire()` processing path. The headless window fixture omits the native client constructor; it retains the real UI and window lock/message handling. Native browser delivery is covered separately below.

Before the production change, the two delayed-start tests failed with the expected premature-close assertions. The two timeout-cleanup cases and three existing message tests passed. After the change, all seven passed. See [red results](red-results.json) and [green results](green-results.json).

Native BYOND 516.1687 compiled the focused test build with zero errors and two existing test-build warnings. The local game build compiled with zero errors and zero warnings. The surrounding generated test worlds raised unrelated errors: nine atmospherics/signal errors in the baseline and 24 decorative-object burning-component errors in the patched run. Consequently the overall test worlds did not produce a clean-run result, despite all focused TGUI tests passing. See [runtime summary](unrelated-runtime-summary.json).

The existing frontend recovery tests also passed: `bun test packages/tgui/iconMap.test.ts` — six tests, 15 assertions. No frontend implementation was changed.

### DreamSeeker

Both trials used the compiled local game, a local HTTP asset server, and a real Character Setup button click. The temporary harness postponed the native `browse()` call; the production UI opening, subsystem watchdog, asset queue, browser bootstrap, and ready callback executed normally. These tests isolate the startup lifecycle; they do not reproduce Cloudflare or prove deployment behavior on the public server.

BYOND resource caches, temporary game HTML, and the WebView profile were reset before each trial. The previously documented locked orphan `7E308F4F` remained; it was not a functional `.rsc` cache used by these tests.

| Trial | Deliberate HTML delay | Last loading sample | First initialized sample | Clicks / reconnects |
|---|---:|---:|---:|---:|
| cold8 | 8 s | 8.4 s | 10.5 s | 1 / 0 |
| cold32 | 32 s | 32.9 s | 34.9 s | 1 / 0 |

These are sampled bounds relative to the click, not exact first-frame times. Both retained 14 queued messages until readiness and drained the queue afterward. See [native results](native-results.json), [delivery events](native-events.log), and [TGUI log](native-tgui.log).

The [eight-second trial](cold8-t16-2110152.png) rendered the character preview. The [Loadout tab](cold8-loadout.png) responded and displayed item icons. Closing and reopening reused the ready window without another HTML initialization; the server reported the new UI initialized on the same connection.

The [32-second trial](cold32-t37-3617468.png) also rendered from the first click. A subsequent [preview rotation](cold32-rotated.png) changed the native character view and produced the server action `rotate {"backwards":true}`. The asset server recorded 56 responses, all HTTP 200. No zombie-window, startup-timeout, or fatal TGUI message occurred in either local trial.

The original BYOND cache was restored and the task-owned clients, game server, and asset server were stopped. See [cleanup](cleanup.json). Temporary runtimes, cache backups, binaries, and harness files were removed. Existing diagnostic evidence and unrelated working-tree edits were preserved.

## Recommended next steps for the RSC CDN

First rebuild/reboot this branch on a test instance with external RSC still disabled, and repeat cold-cache Character Setup and Observe. The local lifecycle repair is verified; this public-server deployment check remains outstanding.

Then run a controlled native comparison with the **same ZIP bytes** served through the current CDN and directly from an origin/test hostname that bypasses the CDN proxy. Keep the TGUI asset transport, game build, BYOND version, and ZIP contents fixed. Clear the native and browser caches before every attempt and repeat each condition at least three times. Keep the existing external-RSC-disabled trial as the control.

During each attempt, correlate the client's first connection, Observe click, first rendered map, download temporary-file lifecycle, and imported resource cache with CDN/origin request logs. Record actual response bytes and completion, status, redirects, Range/Content-Range, Content-Length, encoding, transfer duration, and disconnect/reset information. A cache HIT or successful HEAD/range request does not establish that DreamSeeker received and imported the full approximately 216 MB archive.

Interpret the comparison as follows:

- Direct origin consistently succeeds but the CDN path stalls: inspect the proxy's transfer handling and request policy, including interrupted bodies, redirects, range behavior, and challenge/transform rules on the resource path.
- Both paths finish sending the complete archive but native import or rendering stalls: investigate BYOND's preload/import scheduling and fallback delivery. The completed ZIPs already captured in the earlier trials passed integrity checks. Corruption is not established.
- Both paths fail to finish sending the body: investigate connection reliability and throughput before attributing the failure to archive import.
- Downloads/imports finish but resources remain missing: compare the archive's compiled `.rsc` against the running build and trace on-demand fallback requests. Publish a manifest tying the world commit, BYOND build, `.rsc` checksum, ZIP checksum, and sizes together.

BYOND documents that external preloading can impose a substantial initial delay, that a package URL is cached, and that resources absent from the package are fetched from the game server. This makes complete delivery, archive import, and build parity separate things to verify. [BYOND reference](https://secure.byond.com/docs/ref/info.html#/client/var/preload_rsc).

The maintainer also described an unresolved `preload_rsc` issue and a need for better resource-load debugging in April 2026. That supports preparing a minimal native reproduction if both transfer paths behave badly; it does not establish that this server has that particular engine bug. [Maintainer discussion](https://www.byond.com/forum/post/2987034).

For now, leaving the external RSC disabled is supported by the earlier Observe comparison: the map appeared within the sampled 5–15-second interval without reconnecting, compared with a prolonged black screen and reconnect on the enabled path. The remaining initial delay and archive failures still need their own diagnosis. [Earlier production comparison](../cdn-diagnostics-20260914/RSC-OFF-COMPARISON.md).
