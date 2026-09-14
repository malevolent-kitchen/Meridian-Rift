# Native BYOND CDN diagnosis — 2026-09-14

**Update:** The user subsequently disabled external RSC and rebooted. [The controlled follow-up](RSC-OFF-COMPARISON.md) found improved Observe loading without reconnect, while the first-open TGUI timeout remained.

**Reproduced: Character Setup failed on the first attempt in all three counted cold-cache connections. The server log confirms that TGUI's four-second startup deadline closed each window before it became ready.** An additional cold-cache Observe test reproduced the black map and recovery after reconnect. The reason for unusually delayed or incomplete native resource delivery remains unresolved.

## Test conditions

Connected with the installed DreamSeeker **516.1687**, WebView2 **152.0.4191.62**, to **byond://mr.a13.info:1337**, round **163** for Character Setup and **164** for Observe, using the already signed-in account Spoonypineapple. No production code or configuration was changed. This was native client testing; HTTP probes were secondary checks.

Before every counted trial, closed the active test client and pager, stopped their WebView processes, moved out the resource caches and temporary HTML, and started a fresh WebView profile. Verified there were no resource-cache files before launching DreamSeeker. Trial 3 additionally followed BYOND's own Games → Clear Cache operation, which reported success ([screenshot](byond-clear-cache-success.png)).

One pre-existing, locked, unindexed temporary file, 7E308F4F (107,126,784 bytes), remained. BYOND's own clear operation also left it. An old exited DreamSeeker process remained visible to process enumeration. Thus these trials cleared the functional resource and browser caches, but do not prove a completely pristine OS/process environment. Browser storage outside the cache was preserved.

Initial setup attempts involving mismatched WebView logging arguments were excluded: pager and client share a profile and must use matching options. All counted trials used identical arguments. Test labels cold2–cold4 are historical filenames, not four counted trials.

## Results

Times below are local EDT. Startup age is measured from process launch; window timeout intervals use the server log's own clock.

| Counted trial | Launch | Setup clicked | Server closed window after | Client outcome |
|---|---|---:|---:|---|
| 1 / cold2 | 05:07:00 | +49.2 s | 4.717 s | Initial attempt failed. HTML arrived +81.5 s. Later retry on the same connection succeeded. |
| 2 / cold3 | 05:10:46 | +47.2 s | 4.559 s | No Setup HTML or main TGUI bundle request through about 280 s after launch. |
| 3 / cold4 | 05:16:05 | +46.5 s | 4.681 s | Initial attempt failed. Retry about five minutes after launch also timed out after 4.299 s. |

The approved, account-filtered [server log extract](test-account-tgui.log) contains these entries for trial 1:

~~~text
09:07:50.086  tgui-window-1/initialize
09:07:54.803  Error: Zombie window detected, closing.
09:07:54.803  tgui-window-1/close
~~~

The same error appears for both other trials and the late trial-3 retry. These are server actions, not inferred from screenshots.

Trial 1 provides the clearest sequence:

1. The lobby offered Character Setup, and the click reached the server.
2. The server initialized the window and closed it 4.717 seconds later.
3. DreamSeeker completed its 216,360,461-byte external ZIP at 05:08:18.351.
4. The local TGUI HTML appeared at 05:08:21.772 — **32.3 seconds after the click**. The captured browser trace contains no initial navigation to this window and no initial main TGUI bundle request.
5. Clicking Setup again at 05:10:03.685, without reconnecting, opened the working interface within approximately two seconds. The main JavaScript request completed in **219 ms** and CSS in **210 ms**, both HTTP 200.

Compare the [failed initial attempt](cold2-t65-13053746.png) with the [recovered Character Setup](cold2-recovered-601440.png). Native messages also include **winset: Element tgui-window-1 not found.** Trial 3 captured a [mostly blank, unstyled initial interface](cold4-t41-1510340.png). The separate Observe test below reproduced the black map; ordinary player gameplay was not tested.

## Observe: black map and recovery after reconnect

A fourth fresh-cache connection, observe1, started at **05:38:06.489** in round 164. Both resource caches and the WebView profile were cleared using the same procedure. Observe was clicked at +73 seconds and its native Yes confirmation accepted at **05:39:50.808**. No TGUI confirmation was needed on this path.

The [world viewport was black](observe1-map-initial.png), while the status panel continued updating and the chat JavaScript had already returned HTTP 200 in 164 ms. It [remained black before reconnect](observe1-before-reconnect.png), about **101 seconds after confirming Observe**.

Clicked the client's Reconnect button at **05:41:31.921**, retaining the new cache specifically to test recovery. The [station map was visible](observe1-after-reconnect1.png) by **05:42:08**, about 36 seconds later. An explicit sample at **05:42:59** still found no imported http_cache.rsc. Nearby tiles continued rendering after moving the observer. This run needed **one reconnect** to restore the visible area; it does not establish that all world assets loaded, or reproduce the reported requirement for several reconnects in every case.

The external ZIP eventually completed at **05:43:13.148** and its imported HTTP resource cache was written at **05:43:16.269**. Its temporary file was created at **05:38:49.596**, giving approximately **264 seconds** from creation to ZIP completion. Its SHA-256 matches the earlier CRC-validated ZIP exactly. After shutdown, byond.rsc was 16,142,822 bytes and http_cache.rsc was 232,515,521 bytes ([metadata](observe1-cache-metadata.json), [validation](observe1-payload-validation.json), [timeline](observe1-timeline.jsonl)).

The map recovered **before** the external pack was imported. This is consistent with fallback/cached resource delivery becoming usable on reconnect; it is not evidence that reconnect completed the CDN download. The black map is also independent of the four-second TGUI dialog timeout: Observe uses a native confirmation and transitions directly into an observer.

## What the code explains

The deployed test-merge commit defines [TGUI_PING_TIMEOUT as four seconds](https://github.com/Aphelion-Moon/Meridian-Rift/blob/8f78285ebea189c66d9d59f522f0052f888e9fcb/code/__DEFINES/tgui.dm#L17-L18). The UI [starts its clock when opening](https://github.com/Aphelion-Moon/Meridian-Rift/blob/8f78285ebea189c66d9d59f522f0052f888e9fcb/code/modules/tgui/tgui.dm#L86-L112), before client readiness, and [closes an uninitialized window when that deadline expires](https://github.com/Aphelion-Moon/Meridian-Rift/blob/8f78285ebea189c66d9d59f522f0052f888e9fcb/code/modules/tgui/tgui.dm#L328-L341). Closing sends a browser-window removal to the client.

The checkout's lobby [assetsReady flag](https://github.com/Aphelion-Moon/Meridian-Rift/blob/58ae1cd2d90f51f03531f182394d400614356cc5/code/modules/lobby_menu/lobby_menu.dm#L238-L248) reflects server subsystem initialization, not this connecting client's completed downloads. The lobby HTML also embeds about 1.5 MB of markup and inline bundles in the captured native transfer. A visible lobby therefore does not establish that subsequent browser-window delivery is ready.

**Confirmed failure mechanism:** TGUI treats these slow initial windows as dead and closes them. **Strong inference:** native resource/HTML delivery delay creates the startup race; the successful ZIP completion followed immediately by delayed HTML delivery is particularly suggestive. The trace does not identify which engine queue, network condition, or preload failure causes that delay.

The live test-merge list included [PR #180, CDN fixes](https://github.com/Aphelion-Moon/Meridian-Rift/pull/180), at 8f78285ebe. Its icon-map retry/error text is present in the fetched deployed bundle. That patch operates after the main TGUI application loads; it cannot recover a window whose HTML and main bundle never started loading.

## CDN and external-resource findings

Actual native browser requests for the chat JavaScript completed in 154–163 ms across the trials. The successful main TGUI JavaScript and CSS had valid response types, CORS headers, and content hashes matching their asset filenames. No failed main-bundle CDN request explains the initial failures: those requests never began.

The native ZIP captured in trial 1 contains one DEFLATE-compressed tgstation.rsc, expands to 232,515,381 bytes, and passes the ZIP CRC check. The imported http_cache.rsc exists after that trial. The later Character Setup trials did not produce that completed HTTP resource cache; trial 3 briefly created an empty download temporary file and then removed it. Live cache sizes can remain zero until flushed, so zero size alone was not treated as corruption. The absence of a completed import after shutdown is the stronger evidence.

Secondary probes of the supplied RSC URL returned HTTP 200 with the expected ZIP length, and a one-MiB range request returned HTTP 206. These prove selected endpoint behavior, not reliable completion in DreamSeeker. No build manifest was available to establish RSC-to-running-world parity. Chromium NetLog does not capture DreamSeeker's native RSC HTTP transport, so the reason for the incomplete downloads is unknown.

Cloudflare injected challenge-platform/analytics requests into an asset-host HTML response. This is a separate configuration observation; there is no evidence it caused the failed initial windows. Browser cache-only font misses were followed by successful network requests and were not counted as CDN failures.

BYOND documents URL-based caching and possible substantial initial delays for [external preload_rsc](https://secure.byond.com/docs/ref/info.html#/client/var/preload_rsc). Its [516.1687 release notes](https://www.byond.com/docs/notes/516.html) describe a preload HTTP race/crash fix; these tests already used that build. Updating to that version alone cannot explain or resolve the reproduced behavior.

A BYOND maintainer [discussed black tiles and map blocking while missing resources are fetched](https://www.byond.com/forum/post/2834235) in 2022. In April 2026, BYOND's developer [also described an unresolved preload_rsc problem and the need for better resource-load debugging](https://www.byond.com/forum/post/2987034). These are relevant leads, not proof that this server has the same engine defect.

## Repair direction and remaining isolation

The confirmed code-level repair target is **TGUI startup lifecycle and recovery**: distinguish a browser that is still starting from a dead initialized window, use client readiness acknowledgements, retain a bounded failure path, and make a timed-out initial open recover without requiring a reconnect. Increasing the deadline alone would not explain or repair the trials that stalled for minutes.

The proposed external-RSC-enabled/disabled comparison was subsequently performed after the user changed the configuration and rebooted; see [the follow-up results](RSC-OFF-COMPARISON.md). Further investigation of the original preload delay would need native HTTP completion/error status correlated with browser creation and readiness acknowledgements.

Acceptance should require a fresh-cache first connection to produce a usable lobby, chat, and Character Setup, including the native preview, without another click or reconnect. Repeat under a slow/interrupted resource download and check that pending windows recover or show a useful retry state.

## Evidence and cleanup

Preserved: trial timing summaries, filtered CDN request summaries, selected screenshots, [payload validation](payload-validation.json), [HTML timestamps](cold2-html-metadata.json), [resource timestamps](cold2-cache-metadata.json), and the account-filtered server log. Raw shared-log content, full browser network logs, downloaded bundles, and large temporary cache backups were removed after extracting the evidence.

The original cache was restored after the cold trials. A subsequent ordinary connection was used only for the approved log review, after the server moved to round 164; it is not included in the cold-trial results. That client and its temporary log view were closed/removed. The later Observe test also ended, and the preserved cache was restored again. The normal pager remains open. No game source/config changes, commits, deployments, or server toggles were made. No compiler/test-suite claim is made: verification here was native runtime observation, correlated server logs, browser request traces, and payload integrity checks.
