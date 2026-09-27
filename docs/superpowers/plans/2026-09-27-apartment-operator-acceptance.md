# Apartment operator acceptance checklist

The isolated `apartments` branch passed its bounded automated gate on 2026-09-27: 48/48 focused TESTING cases, 3/3 normal UNIT_TESTS cases including a five-sample benchmark, and a production-profile compile with zero errors and warnings. This checklist covers what those runs cannot prove. **It has not been executed on a deployment.** Keep the server's real saves and permissions unchanged until the responsible operator has a backup and a cutover decision.

Record the deployment revision, BYOND version, game data root, game-service identity, every player/upload/editor/web/export identity, test accounts and character slots, test-server port, and an evidence directory outside the served/exported tree. Preserve redacted outputs and timestamps for every check. Do not put credentials, raw player saves, authority bytes or receipts in the report.

## 1. Private-file boundary — operator on the actual host

- [ ] Back up `config/` and `data/` before testing; establish which directory is the **actual** game data root under the game-service account. Never run destructive probes against a real owner shard.
- [ ] Inspect the root, parent inheritance, a representative shard and its `.savebac` under `data/apartment_authority/`, plus `data/apartment_districts/` and the content tree `data/player_saves/`. On Windows, the following are read-only inspections after replacing placeholders:

  ```powershell
  icacls "<DATA_ROOT>\apartment_authority"
  icacls "<DATA_ROOT>\apartment_districts"
  accesschk -v "<GAME_SERVICE_IDENTITY>" "<DATA_ROOT>\apartment_authority"
  accesschk -v "<PLAYER_OR_EXPORT_IDENTITY>" "<DATA_ROOT>\apartment_authority"
  ```

  Repeat for every identity and relevant parent/backup path. `icacls` displays the DACL; [Microsoft's AccessChk](https://learn.microsoft.com/en-us/sysinternals/downloads/accesschk) reports effective permissions for a named account. Neither substitutes for a probe using the identity/token that really runs the service. Do not use `icacls /grant`, `/reset` or `/inheritancelevel` as a diagnostic.
- [ ] As the real service identity, use two uniquely named **non-JSON canaries**, not owner files. Prove create, read, replace and delete with one; keep the other in place for the untrusted-identity probes below. Record each result and remove only the retained exact canary after those probes finish.
- [ ] Under each real player/upload/editor/web/export identity, attempt to create a different non-JSON canary and to modify, rename and delete the retained service-created canary. All of those operations must be denied in private authority and district-ledger directories, including their inherited backup/staging paths. A successful untrusted mutation is an immediate **NO-GO**; do not repair the ACL in place without an operator-reviewed change and retest.
- [ ] Exercise the actual download, backup, web/editor and deployment-export workflows with a test account. Inspect the produced artifacts: no `apartment_authority/`, `apartment_districts/`, private backup, journal or receipt bytes may be exposed. A source `.gitignore` rule is not evidence about these operational exports.

Use the actual deployment identity and inherited permissions, not a local worktree ACL. The code's owner-bound SHA-256 check does not protect against an actor who can rewrite both content and private authority. Microsoft's [`icacls` reference](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/icacls) documents the read-only display and inheritance/rights vocabulary used above.

## 2. Existing-owner cutover — explicit decision before enabling apartments

- [ ] Choose and record one path: **fresh tenancy only**, with a verified absence of legacy owners needing continuity; or **legacy continuity required**. Do not silently erase, accept or recreate an old entitlement from `condo_apartments.json`.
- [ ] If continuity is required, mark deployment **NO-GO for existing owners** until the operator supplies an independently trusted entitlement inventory and a frozen, bounded source/backup snapshot, and a migration implementation with receipt-bound activation has been built and tested. Those migration facilities are not delivered by the bounded completion gate. Filesystem ACLs alone cannot reconstruct pre-cutover authenticity.
- [ ] Preserve old legacy files unchanged for a separately approved migration/recovery decision. A content file is never authority for owner, slot, template, district assignment or purchase.

## 3. Native-client trial — isolated TESTING server, never live player data

- [ ] Start a dedicated TESTING server from this branch with a separate data directory and port, following [the repository server guide](../../../.github/guides/RUNNING_A_SERVER.md). Join with a real DreamSeeker client and test owner and guest accounts; retain screenshots/video and redacted server logs. A native headless test is not proof that the TGUI button renders or that an interaction feels correct.
- [ ] In **both** a legacy reservation and a fixed district unit, try maximal explosion, representative deconstruction tools/RCD, direct door ability/emag, and forced movement/conversion against mapped walls, structural bottoms, doors, windows and atmosphere barriers. Record that no perimeter object or base floor changes; ordinary same-type, player-created controls should still behave normally.
- [ ] Replace approved finishes with carpet, wood and glass, then change them again. Verify the permanent structural bottom remains, the finish survives save/reload, and rejected finish placement does not consume a tile.
- [ ] Place an ordinary allowed item with an observable changed state through a legal game interaction, plus nested storage. Record its type and exact before/after name, icon/state and relevant item fields. Rearrange items; after a burst, verify one save after the 10-second quiet period, continuous edits checkpoint by 60 seconds, and 100 mob-only movements produce no content write. Inspect the actual content/authority generation and file timestamps, not just the UI.
- [ ] Have the owner leave while a guest remains. Verify the checkpoint occurs before occupancy-based unloading; then have the guest leave. A legacy reservation should save and unload immediately when its last minded occupant leaves; re-enter with Go Home and compare shell, finishes, objects and item states. Legacy templates have no apartment panel, so the TESTING-only debug button is not available there. For a district unit, re-enter as the owner to obtain an active context, use the TESTING-only confirmed debug deload, re-enter again, and compare. Restart the test server and repeat for both container kinds. In a normal build the debug button must be absent and a forged action must remain denied.
- [ ] With the test server **stopped**, make one hostile change at a time to a copied test owner's content file: an allowed-field byte edit, key-order-only rewrite, swapped slot file, malformed/oversized record, unknown type/field, and corrupt main with a valid authorized backup. Restart between cases. Expect rejection or authorized backup recovery, no shell alteration or unapproved construction. Record actual log/admin diagnostics and any redaction or throttling gaps separately; not every rejection path currently uses the same reporter. Restore the disposable staging snapshot between cases; never edit real player data.

The existing benchmark's 12.565-second median unload and 2.917-second median reload are elapsed wall times under UNIT_TESTS, not measured tick stalls or production-binary timings. Observe actual server tick performance and decide explicitly whether the user-facing delay is acceptable on the target host.

During the isolated TESTING client trial on 2026-09-27, the tester reported noticeable hitches coinciding with saves. This is an observation, not yet a measured tick-stall or production-performance finding. Capture tick-time and save-phase timings in a follow-up performance run before sign-off.

## 4. Sign-off

Record **PASS**, **FAIL** or **NOT RUN** for private-file rights/export, existing-owner cutover, legacy client trial, district client trial, hostile-file trial and observed performance, each with an evidence path and operator identity. Any FAIL/NOT RUN on a required gate means **not deployment-approved**. Preserve the last authenticated authority/content generations and all quarantine evidence on failure; do not use an unsaved force-deload as a workaround.

Known exclusions are the separately quarantined Dragon Lair shared-condo startup preview, unsupported construction families that fail closed, durable cross-process bank payment replay, and power-loss `fsync` guarantees. Passing this checklist does not widen the threat model to compromised server code, service account or private ledger.

## Isolated client trial record — 2026-09-27

This is local evidence, not deployment sign-off. The operator chose fresh tenancy only and no staging server; the client joined an isolated TESTING server with a separate data root. The legacy `Condo - Apartment` was purchased and furnished. The tester reported possible save-time hitches, fridge/cabinet items apparently remaining visible outside when closed, and severe lag on exit. The storage observation needs a controlled contained-vs-turf location check; elapsed benchmark figures do not establish the tick-stall cause.

The legacy owner used **Return to Station** at 15:59:58 UTC. Its exit checkpoint saved 138 objects and 103 turfs (content generation 6). The physical unload then quarantined with unresolved escrow at 16:00:09, and an ordinary autosave wrote an empty-looking 0-object/100-turf generation 7 at 16:00:20. The generation-6 content and authority backups remained on the isolated disk. Re-entry was denied by the unresolved-escrow gate. The exact owned test server was stopped, and the failed files were left untouched. This is a **FAIL** for legacy client unload/reload and a demonstrated post-quarantine checkpoint overwrite; district client, stopped-server hostile-file, and deployment ACL/export gates remain **NOT RUN**. The subsequently verified checkpoint guard does not explain or fix the initiating physical-clear failure. Do not reuse the failed data root as a passing fixture.

The post-quarantine checkpoint guard subsequently compiled with zero errors and passed 5/5 focused native TESTING cases, including a real-content regression that compared current and backup content/authority bytes after every blocked save route. Evidence: `data/apartment-completion/20260927T163538440Z-Compile-apartment-completion-quarantine-checkpoint-v2/` and `data/apartment-completion/20260927T163745827Z-Run-apartment-completion-quarantine-checkpoint-v2/`. This is a focused safeguard result, not a pass for the failed legacy client unload. A failure-only, type-path/coordinate diagnostic was included for the next isolated reproduction; it records no owner identity or saved values. See the [current Claude handoff](2026-09-27-apartment-claude-handoff.md) for the remaining work.
