# External RSC disabled: native comparison — 2026-09-14

**Disabling external RSC improved the observed map-loading behavior, but did not fix the first-open TGUI failure.** With external RSC off and the browser CDN still active, the controlled Observe test rendered the station by 15 seconds without reconnecting. Character Setup still timed out on its first click; the server log confirms closure after 4.779 seconds.

## Conditions and validity

The user commented out EXTERNAL_RSC_URLS and rebooted the server. Tests connected to byond://mr.a13.info:1337 in round 165, map Void Raptor, using DreamSeeker 516.1687 and the same installed WebView2 as the earlier tests. The browser bundles still came from assets.a13.info.

Before each run, closed the test client and pager, stopped their WebView processes, removed the active resource caches and temporary HTML, and started a fresh WebView profile. Start records verify zero resource-cache files before launch. The same pre-existing locked temporary file 7E308F4F remained; the earlier native Clear Cache command also left it. This is a reset of the functional caches, not a completely pristine OS/process environment.

Three connections were recorded. **no-rsc1 is preliminary and excluded from the controlled comparison:** the user confirmed concurrent interaction with that window. It also showed map recovery without reconnect, but subsequent tests were repeated with sole scripted control. **no-rsc2** tested Character Setup first; **no-rsc3** tested Observe first. Each had its own cache reset. Neither controlled test used a reconnect.

Across all three runs, sampling found no new external-download temporary file or imported http_cache.rsc. Native network snapshots showed the game connection on port 1337, with no external HTTP connection. This supports the reported configuration change. Successful browser CDN requests confirm that browser asset delivery remained enabled.

## Controlled results

| Check | External RSC enabled, earlier baseline | External RSC disabled |
|---|---|---|
| Observe map | Still black about 101 s after confirmation; visible area recovered after one reconnect | Black at 5 s, rendered by 15 s, no reconnect |
| First Character Setup click | Failed in 3/3 earlier cold-cache tests | Failed in this controlled cold-cache test |
| Server TGUI closure | 4.559–4.717 s after initialization | 4.779 s after initialization |
| Delayed Setup HTML, clearest comparison | About 32.3 s after click | About 5.2 s after click |
| Later Setup retry | Worked on same connection | Worked on same connection, including native character preview |

### Observe, no-rsc3

Launch: 06:15:46.485 EDT. Observe clicked at +21.5 s; native Yes confirmed at **06:16:17.526**. The [5-second screenshot is black](no-rsc3-observe-plus5.png); the [15-second screenshot shows the station](no-rsc3-observe-plus15.png), which remained rendered at 31 seconds. No reconnect occurred. The panel JavaScript returned from the browser CDN in **161 ms**.

These are sampled bounds, not a measurement of the exact first rendered frame. The visible station area is verified; this does not establish that every world asset or every UI function loaded.

### Character Setup, no-rsc2

Launch: 06:13:08.909 EDT. Setup clicked at +46.9 s. The [initial window failed to appear](no-rsc2-setup-first-failed.png). The local tgui-window-1.html file arrived at **06:14:01.023**, about 5.2 seconds after the click ([metadata](no-rsc2-html-metadata.json)). The browser trace shows no initial main TGUI bundle request.

The approved [account-only server log extract](no-rsc-test-account-tgui.log) confirms:

~~~text
10:13:55.831  tgui-window-1/initialize
10:14:00.610  Error: Zombie window detected, closing.
10:14:00.610  tgui-window-1/close
~~~

Those log timestamps use the server log's clock; the 4.779-second interval does not depend on aligning it with the local clock.

A retry at **06:15:13.961 EDT** succeeded on the same connection. The [rendered interface and character preview](no-rsc2-setup-retry.png) were captured approximately four seconds later. Main JavaScript took **222 ms**, CSS **213 ms**, both HTTP 200. The asset URLs match the earlier baseline.

## Interpretation

The long external-preload path is implicated in the severe map-startup delay: removing it eliminated the reconnect requirement in the controlled Observe comparison. This is evidence of improvement, not proof that the CDN origin, Cloudflare, or the ZIP contents are defective. The earlier completed ZIPs passed integrity checks. Native preload scheduling, transfer reliability, and fallback resource delivery remain possible contributors.

The TGUI startup defect is independently reproducible without the external ZIP. Even the shorter native HTML delay exceeds the [four-second startup deadline](https://github.com/Aphelion-Moon/Meridian-Rift/blob/8f78285ebea189c66d9d59f522f0052f888e9fcb/code/__DEFINES/tgui.dm#L17-L18). The next code-level repair target is initial browser readiness and timeout recovery, followed by native cold-cache verification of the first click. Merely improving CDN hit rates does not address the confirmed closure.

This is a small comparison across a server reboot and different rounds, with the same map for the Observe baseline and repeat. It does not measure a population-wide failure rate. The remaining 5–15-second black interval also means the first-connect experience is not yet proven satisfactory.

## Evidence and cleanup

See [comparison summary](no-rsc-comparison-summary.json), per-trial start/timeline files, filtered browser request summaries, screenshots, and resource-cache metadata. The account-filtered log contains only this test account's TGUI entries. Raw shared-log content, full browser network logs, and temporary cache backups were removed after extraction.

Returned the test observer to the lobby, closed the test clients, restored the cache preserved before these tests, and restarted the normal pager ([cleanup](no-rsc-cleanup.json)). No game source edits or server configuration changes were made by the assistant. The user's external-RSC-disabled server configuration remains in place.
