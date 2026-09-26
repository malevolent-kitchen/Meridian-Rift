# Native grid inventory pilot

Spawn `/obj/item/storage/backpack/grid_pilot` for an empty 7x4 backpack, or
`/obj/item/storage/backpack/grid_pilot/sample` for the four artwork samples.
Its 28 cells are one row more than an ordinary backpack's 21 weight. The extra row offsets
the survival box, which now costs the 9 cells it holds instead of 3 weight, so a
fresh spawn has 19 cells free against 18 weight today. Larger items must fit their footprints. Only these pilot subtypes
start a grid session; no loadouts, vendors, or maps select them.
The implementation plan is [workplan.md](workplan.md); the capacity model is below.

The compact native panel uses 24px cells, a dark flat background, subtle grid
lines, a thin border, and a colored titlebar with an **X**. It starts at the
existing backpack HUD position; drag the titlebar to move it. All nine HUD
styles are supported, including live style changes.
Items draw directly over the grid without individual borders. Panel titles use
plain text without a black outline. Wrapped titles grow the header while keeping
equal vertical padding and a centered close button. Text measurement runs
asynchronously only when the title or available width changes.
Each panel reaches the client as one invisible screen object, its holder, at a
fixed anchor. BYOND places screen objects only by `screen_loc` and ignores their
pixel offsets, so the visible frame is drawn through the holder's `vis_contents`
and placed by its own pixel offsets. The title bar, cells, item art and previews
are drawn through the frame's `vis_contents` at fixed offsets. Dragging a panel
therefore changes one appearance per update, the frame's, instead of every
element's position. The client glides the frame across each server tick (50 ms
at the configured 20 ticks per second) rather than stepping, which trails the
pointer by up to one tick. Repeated clamped positions are skipped. Movement
still travels through the server; there is no client prediction.

Click an empty cell with your active held item to place it. Drag stored items to
rearrange the grid or transfer between open containers. Items dragged from either
hand or an equipped inventory slot use the same preview and rotation controls.
Drop onto a nested container, a panel header, or an open bag's inventory icon to
place the item automatically, rotating it if needed. Drop onto an empty cell to
choose the position and orientation yourself. While dragging, **Q**
rotates left, **E** rotates right, and the mouse wheel also rotates. Invalid
placements and drops outside these targets leave the item in its original inventory.
Hover fills the item's occupied cells with translucent white. Dragging fills
the proposed placement green when it fits, or red when it does not; grid lines
remain visible through the fill, underneath the item artwork.

Double-click a nested container to open its own movable, closable panel. It
opens beside its parent, or in the nearest spot 8 pixels clear of the open
panels' edges that covers no other panel, and starts above them. Double-click
or right-click a container whose panel is open to close it; right-clicking a
closed container opens it through its storage as before.
Nested storage keeps its original owner and insertion restrictions, and its grid
follows the capacity model below: a medkit is a 3x3 shell outside and a 3x3 grid
inside. Incoming items try both orientations in that existing space; insertion
fails if neither fits. Panels never grow usable rows or pages.

Item footprints and 24px cells stay consistent across containers. Positions
and rotations belong to the storage owner and survive closing its panel.
An active-hand item previews placement when hovering over the grid. Q/E and
the mouse wheel rotate that preview; clicking places it at the shown position.
Eligible containers in every open panel have blue backgrounds while holding or
dragging an item, including the container a dragged item is already in.
Hovering one turns its whole footprint green if the item can fit, or red if it
cannot. Dropping an item onto its current container leaves it in place. The
payload stays visible without its own placement fill over a container; no
rejection X is shown. A panel header uses the same automatic insertion check
and colors its grid. Dragging a stored item takes precedence over the
held-item preview until the drag ends.
A plain single click takes the item immediately through the normal pickup path.
A native double-click reverses that pickup, restores the original anchor and
rotation, and opens the container. The following click-release is consumed;
a new mouse press starts a fresh action. No pickup timer or server-side
double-click threshold is used. The item can briefly appear in hand between
the two clicks. Rollback respects access, ownership and insertion checks;
it never reclaims an item that the player has dropped or moved elsewhere.
This uses Microsoft's documented
[click rollback pattern](https://learn.microsoft.com/en-us/dotnet/desktop/winforms/input-mouse/how-to-distinguish-between-clicks-and-double-clicks)
for incompatible single/double-click actions. Removing the artificial wait also
follows [NN/g's response-time guidance](https://www.nngroup.com/articles/response-times-3-important-limits/)
for direct manipulation. Network latency and normal gameplay restrictions still
apply; there is no client prediction or bypass of pickup checks.
Closing a child panel leaves its parent open; closing a parent also closes its
descendant panels. Compact hover tooltips show the item name, category, a short
description preview, and relevant controls.
Tooltips use the game's existing HUD tooltip browser, independently of TGUI,
so their text stays sharp at different map zooms. They use the panel's palette,
14px body text, and equal 6px vertical padding, with a 300px maximum width.

Orange overflow cells are take-only. Remove those items to enable insertion
again. The **>** button cycles overflow pages so forced contents cannot become
inaccessible because the panel runs out of screen space. Overflow does not
repack by itself when space opens up, unless auto-sort is on.

## Capacity model

Nesting a container never adds space.
- **Honest shells:** a container occupies at least as many cells outside as it offers inside
  (`get_storage_footprint()`).
- **Grid sizes:** `get_grid_dimensions()` sizes every grid.
  - Explicit `grid_width`/`grid_height` on the datum, or `grid_profile` on the item, wins.
  - Otherwise the grid gets as many cells as the most weight the container held before grids.
  - A container that fits in a backpack is capped at its weight class's shell: Tiny 1x2, Small 2x2, Normal 3x3.
  - Layouts are full rectangles, at most 7 wide and no taller than twice their width.
- **Admitted shapes:** a derived grid always holds at least one of each admitted shape, so a one-item sheath that
  admits Bulky items is 3x2 and still takes a 1x3 knife.
- **Vacuum-sealed kits:** a container measured while holding more than its natural grid is vacuum-sealed
  (`seal_grid_to_contents()`).
  - Its grid inside expands to hold everything, while its shell outside stays natural, so a box of seven
    flashbangs is still a 3x3 box.
  - A sealed kit accepts nothing new. Each removal shrinks its grid toward natural, repacking what remains, and
    once everything fits the natural grid the seal is gone for good (`shrink_sealed_grid()`).
  - The extra room can never be refilled, so sealing adds no storage meta.
  - It applies to any grid container, including a roundstart backpack spawned fuller than 7x4. About 200 kits
    spawn sealed; the catalog test logs them.
- **Organizers:** narrow single-type storage keeps today's slot count, one item per cell, with its existing
  allowlist and compact outer size (`grid_organizer`, set in [code/profiles.dm](code/profiles.dm)).
  - Members: pill bottles, cigarette packs, rolling papers, matchboxes, crayon, dice, sticker, bandage, light
    and balloon boxes, the card binder, test tube rack, photo album and quivers.
- **Opaque storage:** storage that stacks numerically, such as the ore bag, keeps its own rules behind a fixed
  class shell. It never grid-enables and opens with its ordinary interface.
- **Capacity limits:** where a grid is enabled, the grid is the whole capacity; slot and weight totals no longer
  apply (`has_capacity()`).
- **Survival box:** it is always a 3x3 shell. On premium-internals and radioactive-nebula rounds, its extras spawn
  vacuum-sealed inside.

## Auto-sort

The header's **Sort** button toggles auto-sort for that container; panels narrower than three columns hide it. When
on, the button is lit: an accent square with bright bars. When off, only faint bars show. Its hover name states on or off.
- **Turning it on** packs the contents at once: largest first, identical types together, filled from the top-left,
  lying flat before upright. It then keeps the container sorted after every insertion, removal and resize.
- **Admission:** an item that only fits after a re-sort is admitted.
- **Commits:** a sort commits only when it places everything, overflow included, so it never pushes items
  into overflow.
- **Manual moves:** moving a stored item by hand switches the toggle off.
- **Algorithm:** a greedy bottom-left fill first. When that leaves something out, a depth-first search on the first
  empty cell runs; the bottom-left placement theorem guarantees it finds a packing whenever one exists. The search
  is capped at 2,000 steps.
- **Previews:** hover previews run only the greedy pass, cached per revision and footprint.
- **Mass operations:** mass insertions and removals sort once, on the next tick.

## Implementation contracts

- `get_storage_footprint()` returns two positive integer cell dimensions. The
  optional `storage_footprint` override is independent of artwork and world
  direction. Dynamic overrides call `storage_footprint_changed()` after changes;
  normal `update_weight_class()` changes already notify the container.
- Placements and occupancy belong to the storage owner. Grid packing activates
  for the pilot and its nested containers, including closed containers. Insertion
  tries each cell in row order in both orientations, starting with the drag's
  rotation when supplied. Resizes retain the anchor
  and orientation when possible, otherwise become overflow. Existing neighbors
  never move. Deletion and direct movement release occupied cells immediately.
- The owner retains normal size limits, exceptions, allow/deny lists, locks,
  nesting and item transfer checks. Only the capacity predicate changes.
  All HUD mutations check reach, open-session membership, mobility, ownership and fit.
  Drag revision checks reject actions captured before another content change.
- `/datum/grid_inventory_session` coordinates the viewer's open panels and drag
  input. Each `/datum/storage_interface/grid` owns its cells and item displays.
  Refreshes reuse them; closing deletes the relevant displays and signals.
  They are drawn through the frame's `vis_contents` at frame-relative pixel
  offsets. Only an invisible holder is in `client.screen`; the frame is in the
  holder's `vis_contents`, and its pixel offset from the holder's fixed `1,1`
  anchor is the panel position. Screen objects themselves ignore pixel offsets.
  Appearance changes invalidate affected display caches. World items never
  enter the grid HUD's `client.screen` list.
- `get_storage_inventory_appearance()` returns a mutable copy for proportional
  pixel scaling and rotation. Ordinary appearances retain colors and overlays;
  the four sample subtypes demonstrate dedicated art. Changed icon states or
  visible overlays fall back to their live appearance until dedicated variants
  exist. World emissive masks are excluded. The sample lighter replaces its
  stock engraving with the dedicated case art, and uses live artwork when lit.
  See [art prompts and files](icons/README.md).

## Validation and acceptance

Focused tests are in `code/modules/unit_tests/grid_inventory.dm`, alongside the
existing storage regression test. They cover packing, bounds, overlap, rotation,
first-fit fragments, preloading, direct moves, deletion, size/stack changes,
overflow recovery, restrictions, access loss, held-item insertion, stale viewer
actions, display reuse, cleanup and separation from world appearance.

`GRID_INVENTORY_BENCHMARK` additionally enables the opt-in benchmark tests. They
report 1,000 insert/remove pairs, 100 layout updates for 20 synthetic interfaces,
HUD object counts/cleanup, and, for title-bar drags, the appearances resent per
drag step and the server time. This measures server work without connected
clients. It does not measure bytes sent, client rendering or perceived responsiveness.

**Historical benchmark: the earlier 32px, single-panel implementation.** These
local BYOND 516.1687 measurements (2026-09-21) used one item per container and do
not establish performance for the current 24px implementation with multiple panels.

| Operation | Ordinary backpack | Grid pilot |
| --- | ---: | ---: |
| 1,000 insert/remove pairs | 62.5 ms | 100 ms |
| 100 layout updates across 20 interfaces | 18.75 ms | 143.75 ms |
| HUD objects across those interfaces | 180 | 800 |
| Undestroyed HUD objects after interface deletion | 0 | 0 |

These are single-run server measurements with coarse wall-clock timing. The
layout comparison excludes ordinary storage's close/reopen refresh path and
both variants' client screen traffic. The object comparison excludes ordinary
storage's world items. It is not a client performance or memory-retention claim.
That earlier run passed all eight focused behavior tests plus the opt-in
benchmark, produced `clean_run.lk`, and had no runtimes. Earlier runs hit
unrelated atmosphere/decorative-burning runtimes during world setup; their
focused assertions also passed. The earlier compile reported two existing
warnings (reference tracking and disabled loop checks).

**Panel drag, before and after moving only the frame (2026-09-22, BYOND 516.1687,
1,000 title-bar drag steps).** Before, every element's `screen_loc` changed on
every step. After, the only change is the frame's offset inside its holder.

| Panel | Objects drawn | Appearances resent per step | Server time per step |
| --- | ---: | ---: | ---: |
| Sample backpack (4 items) | 30 → 31 | 29 → 1 | 0.25 → 0.08 ms |
| Full backpack (21 items) | 47 → 48 | 46 → 1 | 0.41 → 0.08 ms |

These are single-run server measurements. The client-side glide was not measured;
its smoothness and its trail of up to one tick need an in-game check.

The current implementation compiles under BYOND 516.1687 with zero errors and
the same two warnings. All 16 focused behavior tests passed, including both
Click/DblClick event orders, immediate single-click pickup, stale rollback rejection,
transfer rollback, storage-first teardown, and highlight cleanup after rotation,
leaving the grid, refreshing the panel, or closing a drop destination, plus
restoring ordinary hover after a drop. Inventory-drag coverage includes hand-slot
backgrounds, worn-item cleanup, no-drop restrictions, precise rotated placement,
open bag icons, closed nested containers, automatic rotation, locks, and full grids.
The nested-storage regressions check fixed capacity while closed, automatic
rotation, full-container rejection, partial final rows, equal artwork scale,
full-footprint mouse targets, persistent positioning, collisions, and access to
take-only forced contents. Held-item tests cover green/red previews, rotation,
click insertion, blue eligibility limited to storage items, full-footprint green/red
container hover with a visible payload, stored-item drag priority, hand swaps,
and rotation after a container pickup. Eligibility refreshes after outside
clicks, locks, and closed-container content changes. A connected-client fixture also
passed nested-panel ownership, original starting position, HUD refresh/theme
preservation, tooltip show/hide, rotation-key release, and screen cleanup checks. That run produced
`clean_run.lk` with no runtimes. On 2026-09-22, after the cross-panel
eligibility, frame-only drag, panel placement and close-toggle changes, the 17
focused behavior tests (now including `grid_inventory_cross_panel_highlights`
and `grid_inventory_container_toggle`) passed with `clean_run.lk` and no
runtimes. Both opt-in benchmarks passed on the frame-only drag change, which
the later placement and toggle changes do not touch. The connected-client
fixture was not rerun, and the full unit suite was not run.

**Capacity model, auto-sort and encumbrance (2026-09-25, BYOND 516.1687).** The build compiled with zero errors
and the same two warnings. The final focused run of 30 tests passed with `clean_run.lk` and no runtimes. It covered the 17
earlier pilot tests, updated for the 7x4 backpack and 3x3 medkit, plus these new tests:
- `grid_inventory_layout`: the layout rule.
- `grid_inventory_catalog`: every storage type of Normal size or smaller. Checks honest natural shells that fit the
  backpack, and that each kit spawns with nothing overflowing its own grid, sealed or not.
- `grid_inventory_vacuum_seal`: a sealed box stays 3x3 outside, refuses new items, and shrinks back to natural.
- `grid_inventory_organizers`, `grid_inventory_opaque_bags` and `grid_inventory_survival_box`.
- `grid_inventory_roundstart_fit`: every job outfit, the coroner's included, in a 7x4 grid.
- `grid_inventory_autosort`: the one-at-a-time insertion path makes room, layouts don't depend on arrival order,
  removals re-sort, manual moves switch the toggle off, preview verdicts are cached, impossible sets are left
  unchanged, and mass insertion is deferred.
- The three encumbrance tests.
- The existing `storage` and `common_item_inserting` tests.

Six uplink and admin kits need more than 60 cells and are exempt from the fit check. The heaviest roundstart load is
the roboticist at 32 of 60. The full unit suite and DreamSeeker checks were not run.

DreamSeeker captures verified the original starting position, centered sample
art, separate parent/child panels, Midnight and Plasmafire styling, borderless
items, plain panel titles, and translucent hover/valid/invalid placement fills.
A side-by-side native capture also verified equal crowbar size in the backpack
and an ordinary nested medkit.
Current DreamSeeker captures verify the fixed medkit row, red/green active-hand
previews, blue behind eligible container items only, green/red container hover
with the payload still visible, and stored-item drag priority. A wrapped wallet
title measured 32px high inside a 43px header, with 5px of padding on both sides.
These are controlled rendering checks, rather than full mouse-gesture playtests.
Title-drag regressions check grab offsets, that a drag changes only the frame's
appearance, and unchanged HUD object counts. The reduction in drag work has not
been measured as client latency or smoothness.
An isolated DreamSeeker WebView2 capture verified the tooltip renderer's sharp
14px text, 15px heading, and equal 6px vertical padding. Browser checks covered
placement at all four viewport corners and cancellation of a pending show.
Earlier native DreamSeeker mouse events verified immediate pickup, double-click
opening with placement restoration, and a subsequent single click. The local
fixture observed pickup on the next 50 ms server tick after release; that is
not a measurement of network latency. External inventory dragging and automatic
container drops pass the focused regressions. Their full native drag trial
remains unverified because Windows denied foreground access to the test client.

Before rollout, use DreamSeeker with two actual viewers to verify dragging,
rotation and key release, immediate pickup and double-click opening, tooltips,
hover previews, panel dragging, nested transfers, close/reopen, and live HUD
style changes. Include small and large views and realistic latency. Measure traffic
and client rendering there. Visual, usability, capacity/balance and performance
acceptance remain required before converting any other storage.
