# Native grid inventory

Every storage packs its contents into a grid, except the exemptions in the capacity model below: numerically
stacking bags, such as ore and plant bags, the RPED, the grenade belt and the bandolier, keep their classic
interface, and a cyborg's module storage keeps its own. Spawn `/obj/item/storage/backpack/grid_samples` for a
7x4 backpack holding the four artwork samples.
The implementation plan is [workplan.md](workplan.md); the capacity model is below.

**When grids start.** A grid starts at first use rather than creation: when its storage is opened, checked for
room, or nested in another grid. Storage nobody touches never plans a layout, and a container measured for the
first time measures everything inside it by then, so a kit that spawns fuller than its grid still vacuum-seals.
A contents weight-class change only applies the grid's rules: an item grown past the size limit drops out, and
the change never switches a grid on. A grid sized from its storage's limits re-measures when code changes them,
such as a second storage implant, at its next capacity check or opening. An insertion staged while it re-measures
keeps its spot if the new grid fits it there, and first-fits otherwise. Limits that allow nothing, like a
torn-open cigarette packet's, refuse every item.

The compact native panel uses 24px cells, a dark flat background, subtle grid
lines, a thin border, and a colored titlebar with an **X**. It starts at its
storage's usual HUD position; drag the titlebar to move it (see **Drag ghosts**).
All nine HUD styles are supported, including live style changes.
Items draw on a plate covering their footprint, scaled by whole numbers to fill
it, long ones lying along their art and diagonal ones straightened upright
(see **Item art**). Every panel is at least
four columns wide (`GRID_INVENTORY_MIN_PANEL_COLUMNS`); a narrower grid sits
centred in it, and its cells, art, previews and grid lines move with it.
Panel titles use plain text without a black outline, on one line of a
fixed-height header. A title too wide for it is cut at the end with "…"
(`grid_inventory_truncate_title()`), and hovering the title bar of a cut title
shows the full name in the delayed tooltip. Each title and width is measured
once on a client, asynchronously and never during a drag: the full title, then
its cut, shortened a character at a time while it is still too wide, for at
most three measurements. Every panel shares the result. The shared cache keeps
the newest 512 measurements (`GRID_INVENTORY_TITLE_CACHE_SIZE`), and an open
panel keeps showing its own after the cache drops it.
Each panel reaches the client as one invisible screen object, its holder, at a
fixed anchor. BYOND places screen objects only by `screen_loc` and ignores their
pixel offsets, so the visible frame is drawn through the holder's `vis_contents`
and placed by its own pixel offsets. The title bar, cells, item art and previews
are drawn through the frame's `vis_contents` at fixed offsets, so moving a panel
changes one appearance, the frame's, instead of every element's position.

Click an empty cell with your active held item to place it. Drag stored items to
rearrange the grid or transfer between open containers. Items dragged from either
hand or an equipped inventory slot use the same preview and rotation controls.
Drop onto a nested container, a panel header, or an open bag's inventory icon to
place the item automatically, rotating it if needed. Drop onto an empty cell to
choose the position and orientation yourself. While dragging, **Q**
rotates left, **E** rotates right, and the mouse wheel also rotates. Invalid
placements and drops outside these targets leave the item in its original inventory.
**Grab anchor:** a dragged item keeps the cell you grabbed it by under the
pointer, so a long item grabbed by one end lands with that end where you drop
it, and a turn pivots on that cell. An item from a hand or equipped slot, and
the active-hand preview, are held by their centre cell in their current
orientation (`drop_origin()`). Containers and panel headers still place items
themselves.
Hover fills the item's occupied cells with translucent white. Dragging fills
the proposed placement green when it fits, or red when it does not; grid lines
remain visible through the fill, underneath the item artwork. Cells are
repainted only where their fill changes (`paint_cells()`), so moving between
one item's cells repaints nothing, and a plain hover touches only the hovered
panel. Leaving a cell is decided a tick later, so whichever order the client
reports leaving one cell and entering the next, the hover never flickers.

Double-click a nested container to open its own movable, closable panel. It
opens beside its parent, or in the nearest spot 8 pixels clear of the open
panels' edges that covers no other panel, and starts above them. When every
spot covers something, it takes the one covering least, where covering a title
bar, another panel's or its own, counts eight times as much as covering a body
(`GRID_INVENTORY_TITLE_OVERLAP_WEIGHT`, `placement_cost()`): a title bar is a
panel's only handle and holds its close button. Dock overflow and settling
place panels the same way. Double-click
a container whose panel is open to close it. Right-clicking an item opens its
menu, whose **Open storage** opens a closed container through its storage as a
right-click used to, and whose **Close storage** closes an open one (see
**Menus**).
Nested storage keeps its original owner and insertion restrictions, and its grid
follows the capacity model below: a medkit is a 3x3 shell outside and a 3x3 grid
inside. Incoming items try both orientations in that existing space; insertion
fails if neither fits. Panels never grow usable rows or pages.

**Several containers.** Unrelated containers stay open side by side: opening a
belt while a backpack's panel is open adds a panel instead of replacing the
workspace. A new top-level panel joins the end of the dock (see **Panel dock**).
Each panel closes with its **X**,
when the viewer moves out of reach, or when its container moves away. Observers
only look: their panels ignore reach and close only on **X**, when the storage is
deleted, or at logout. Opening a numerically stacking bag keeps its classic
interface and closes the grid panels.

Item footprints and 24px cells stay consistent across containers. Positions
and rotations belong to the storage owner and survive closing its panel.
An active-hand item previews placement when hovering over the grid. Q/E and
the mouse wheel rotate that preview; clicking places it at the shown position.
A modified or right click on an empty cell places it just as a plain click
previews it. With no grid session, it lands unturned at the clicked cell.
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
description preview, and relevant controls. They follow the player's tooltip
settings as tg's item tooltips do: shown only when tooltips are on, and only
after the player's tooltip delay. Moving within one item keeps its tooltip;
leaving the item, starting a drag, changing hands or closing the panel
cancels it.
Tooltips use the game's existing HUD tooltip browser, independently of TGUI,
so their text stays sharp at different map zooms. They use the panel's palette,
14px body text, and equal 6px vertical padding, with a 300px maximum width.

Orange overflow cells are take-only. Remove those items to enable insertion
again. The **>** button cycles overflow pages so forced contents cannot become
inaccessible because the panel runs out of screen space. Overflow does not
repack by itself when space opens up, unless auto-sort is on, but Organize
repacks it once (see **Organize and auto-sort**).

## Capacity model

Nesting a container never adds space.
- **Honest shells:** a container occupies at least as many cells outside as it offers inside
  (`get_storage_footprint()`). Organizers and storage that grows to fit are the exceptions, below.
- **Grid sizes:** `get_grid_dimensions()` sizes every grid.
  - Explicit `grid_width`/`grid_height` on the datum, or `grid_profile` on the item, wins.
  - Otherwise the grid gets as many cells as the most weight the container held before grids.
  - A container that fits in a backpack is capped at its weight class's shell: Tiny 1x2, Small 2x2, Normal 3x3.
  - Layouts are full rectangles, at most 7 wide (12 for storage that grows to fit) and no taller than twice their
    width.
- **Worn sizes:** explicit profiles in [code/profiles.dm](code/profiles.dm) set these grids.

  | Storage | Grid |
  | --- | --- |
  | Backpack, satchel, messenger bag | 7x4 |
  | Duffel bag and snail shell | 8x4 |
  | Bag of holding (on the item) | 7x6 |
  | Bluespace MOD storage (set when installed; the loose module is locked and empty) | 10x6 |

  - A backpack's 28 cells are one row more than its 21 weight. The extra row pays for the survival box's honest
    3x3 shell, so a fresh spawn has 19 cells free against 18 weight before grids.
  - The santa bag and Nova's duffel-based medkits calculate their own grids.
  - Belts, toolboxes, fanny packs, holsters and other MOD storage calculate to their targets.
- **Admitted shapes:** a derived grid always holds at least one of each admitted shape, so a one-item sheath that
  admits Bulky items is 3x2 and still takes a 1x3 knife.
- **Vacuum-sealed kits:** a container measured while holding more than its natural grid is vacuum-sealed
  (`seal_grid_to_contents()`).
  - Its grid inside expands to hold everything, while its shell outside stays natural, so a box of seven
    flashbangs is still a 3x3 box.
  - A sealed kit accepts nothing new. Each removal shrinks its grid toward natural, repacking what remains, and
    once everything fits the natural grid the seal is gone for good (`shrink_sealed_grid()`).
  - The extra room can never be refilled, so sealing adds no storage meta.
  - It applies to any grid container when it is first measured. About 230 kits spawn sealed; the catalog test logs
    them, and the count varies a little between runs because some kits spawn random contents.
- **Spawn gear:** `equip_to_storage()` with `del_on_fail` (outfits, loadouts, uplinks, the bible, the spacer quirk)
  never deletes gear for lack of room. It admits the item, then seals the container around everything, up to 60 cells
  (`seal_overflow()`); anything past that stays in take-only overflow. Storage that grows to fit grows instead, up to
  144 cells. Size, type and lock restrictions still apply.
  - Kits whose contents need more than 60 cells even sealed open with take-only overflow. The captain's and CMO's
    garment bags do, because their four department bags exceed 60 cells.
- **Organizers:** narrow single-type storage keeps today's slot count, one item per cell, with its existing
  allowlist and compact outer size (`grid_organizer`, set in [code/profiles.dm](code/profiles.dm)).
  - Members: pill bottles, cigarette packs, rolling papers, matchboxes, crayon, dice, sticker, bandage, light
    and balloon boxes, the card binder, card decks, test tube rack, photo album and quivers.
- **Opaque and exempt storage:** storage that stacks numerically, such as ore and plant bags, the RPED, the grenade
  belt and the bandolier, keeps its own rules behind a fixed class shell. It never grid-enables and opens with its
  ordinary interface, which closes the grid panels. A cyborg's module storage is exempt too (`grid_exempt`) and keeps
  its own interface and rules.
- **Capacity limits:** where a grid is enabled, the grid is the whole capacity; slot and weight totals no longer
  apply (`has_capacity()`).
- **Survival box:** it is always a 3x3 shell. On premium-internals and radioactive-nebula rounds, its extras spawn
  vacuum-sealed inside.
- **Admin and debug storage grows to fit** (`grid_expands_to_fit`, set in [code/profiles.dm](code/profiles.dm)).
  - It never vacuum-seals or shrinks. When its contents, or an item put in, need more room, its grid grows, up to
    144 cells and 12 wide, and keeps that size. It starts with auto-sort on.
  - It grows without narrowing (`find_growth_fit()`): it keeps its width and adds rows while it stays at most twice as
    tall as it is wide and within 144 cells, and only then widens, a column at a time. An 11x8 grid that must hold 104
    cells becomes 11x10, not the less wasteful 8x13, so its panel and the dock keep their shape. From 143 cells at 11x13,
    the next item widens it to 12x12, at both caps.
  - It admits an item that fits now, or one that keeps the total footprint area within 144 cells and whose shorter
    side is at most 12. Rarely nothing packs even at the cap; the item then stays take-only in overflow.
  - Outside, it keeps the item's own footprint whatever its grid grows to: honest shells are an anti-meta rule, and
    admin and debug tools are exempt.
  - Members: `/datum/storage/admin` (the admin satchels, subspace box, pouches, cytotheca, magboot pockets and MOD
    storage module; the numerically stacking admin bags stay opaque, and keep their own footprint too),
    `/datum/storage/box/debug` (the debug tools box and the all-plushie boxes), and the debug MODsuit, whose bluespace
    storage starts at 10x6 and grows (`grid_storage_expands_to_fit`).

## Organize and auto-sort

The header's **Sort** button does one of two things, by the container's type (Part N). Grids narrower than three
columns hide it, leaving the header room to the title.

**Organize**, on players' containers. The button is named "Organize" and stays unlit.
- Pressing it starts `organize_grid()` without holding up the click. You stand still through a `do_after` of 1 second,
  plus 0.2 seconds for each item in the grid, overflow included, at most 6 seconds (`grid_inventory_organize_time()`,
  from `GRID_INVENTORY_ORGANIZE_BASE`, `GRID_INVENTORY_ORGANIZE_PER_ITEM` and `GRID_INVENTORY_ORGANIZE_MAX`).
- When the wait ends, the grid sorts once, as auto-sort sorts it (below). It packs whatever the grid holds by then,
  items that others put in meanwhile included. If no complete packing exists, nothing changes, and a balloon alert says
  it "can't pack any tighter".
- Moving, or anything else that breaks the `do_after`, cancels it and leaves the grid as it was. So does changing what
  you hold, since the `do_after` watches your hands, so an item put in from your own hand ends your organize.
- Pressing it again while organizing does nothing. The second press is refused at once, silently, before any message.
- **Messages:**
  - You read "You start organizing the box..." and, when it ends, "You finish organizing the box.", naming the exact
    container.
  - Others who can see read "Name starts organizing their backpack..." They are told the outermost container they can
    see, so a box in a worn backpack reads as the backpack (`grid_visible_container()`). A container not on the
    organizer reads as "the" container.
  - The blind hear "You hear someone rummaging through something..."

**Auto-sort**, on storage that sorts itself (`grid_autosort_default`): admin and debug storage, and a debug MOD's
storage, whose module turns it on at install (see [code/profiles.dm](code/profiles.dm)). The button toggles auto-sort,
and its hover name is "Auto-sort: on" or "Auto-sort: off". While it is on, the button is lit: an accent square with
bright bars. When it is off, only faint bars show.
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

## Item art

Panels scale an item's art by the largest whole number at which its visible pixels fit the footprint, 2px inside each
edge, so pixel art stays crisp. It is centred on its visible pixels rather than its canvas, in whole pixels; an odd
size's extra pixel falls right and top (`grid_inventory_visible_bounds()`, `grid_inventory_art_scale()`). Drag ghosts
use the same scale.
- **Margin rule:** art whose visible pixels fit the whole footprint at 1x, but not inside the 2px margin, is drawn at 1x
  over the margin, whichever way it is turned. Only art too big for the footprint at 1x shrinks, to fit inside the
  margin. Art 22px wide in a 1x3 footprint draws at 1x, and art 25px wide at 0.8x.
- A state the icon lacks is measured as the map draws it: the icon's default `""` state, or nothing.
- Dedicated art keeps its own fit inside the margin, and art with nothing visible falls back to that fit.
- Visible bounds are cached per real icon file. A runtime-generated icon is cached by its resource, which the same
  pixels always share, in a cache that keeps the newest 256 (`GRID_INVENTORY_RUNTIME_ICON_CACHE_SIZE`). An `/icon`
  object can still be drawn on, so it is measured every time.

**Plates.** Every stored item sits on a plate covering its footprint 1px inside its cells' outer edge, so each footprint
reads as one object, however small its art (`grid_inventory_plate_icon()`). A take-only item's plate covers its one
cell in the take-only row.
- The plate's fill is the theme's background lifted 70% of the way to its grid colour (#222227 in Midnight). Its 1px
  border is the accent at 45%, blended over the fill so the plate is opaque and the grid lines under it never show
  through as dots, and its corners are cut.
- Each plate is its own screen object in the frame's `vis_contents`, kept by the item's art display. It moves with the
  item, goes with it and restyles with the HUD. Plates are cached per footprint size and style.
- It draws half a layer above the panel's background and below the cells (`apply_layers()`). Cells are transparent
  outlines with translucent fills, so hover, landing, eligible-container and take-only fills tint the plate instead of
  hiding under it, and the art draws above them all.

**Orientation from shape.** A weight class's default footprint lies long side down (3x1, 2x1, 3x2) when the visible
pixels of its type's art are wider than tall, and stands (1x3, 1x2, 2x3) otherwise (`grid_inventory_lies_flat()`). A
disabler lies 3x1; an advanced fire extinguisher stands 1x3.
- It is decided once per type, from the type's own sprite facing south, so changing an instance's art never reshapes a
  stored item. Art drawn on a diagonal stands, as a panel straightens it upright (below), unless its type is never
  straightened. A type whose art cannot be measured stands, as every default footprint did before.
- Only the weight class's default changes. An explicit `storage_footprint`, and a container's honest shell, keep their
  shape, and the area never changes, so capacity is the same. First-fit and auto-sort still try both orientations.

**Straightening.** Art drawn on a diagonal is drawn upright, straightened by RotSprite (`get_storage_art_turn()`,
`grid_inventory_straightening()`). About 4% of Normal sprites are diagonal, such as batons, mops, crowbars and rods.
- **Detection:** the principal axis of a sprite's visible pixels lies within 20 degrees of 45 either way, and the sprite
  is at least 1.8 times as long as it is wide, measured as the square root of the ratio of the variances along and
  across that axis (`grid_inventory_straighten_turn()`). The verdict is cached per file and state.
- **Never straightened:** clothing, items drawn with dedicated art, items whose inventory appearance has overlays, which
  would not turn with them, runtime-generated icons, which have no file to key a cache by, and types with
  `storage_art_straighten` off.
- **RotSprite:** three passes of Scale2x scale the sprite up eight times, following its edges; one pass turns it by 45
  degrees and samples it back down, each output pixel taking the scaled-up pixel under its centre. Only the first
  Scale2x pass runs in full: four-times pixels are worked out when a sample first needs them, and eight-times pixels
  only at their samples (`grid_inventory_rotsprite()`). The result sits on an even canvas, 48x48 for a 32x32 sprite, and
  is cached per sprite with its visible bounds for the round.
- **Cost:** about 20 ms per unique sprite in DreamDaemon, once, against about 50 ms for the naive version. It runs in the
  background, queued for the next tick and yielding with `CHECK_TICK`, so it never stalls a tick. Until it finishes, a
  panel draws the sprite as it is; then every display that drew it draws the straightened art, under the same scale and
  margin rules, and its cells' drag ghosts use it too.

## Drag ghosts

The client draws every drag as a ghost pointer (`mouse_drag_pointer`), so the server redraws nothing while the mouse
moves.
- **Panels:** the title bar's pointer is a green silhouette of its panel at the client's map zoom
  (`grid_inventory_panel_ghost_icon()`): an outline and a fill of the panel's size times the zoom, rounded, so it is
  exact at any zoom, with the title bar's centre under the pointer. The panel stays put during the drag and is placed on
  release; **Panel dock** says where. Placed freely, it lands with its title bar's centre under the pointer: the drop
  works in game pixels, whatever the zoom.
  - Freely placed and swapped panels then settle (`settle_panel()`). Each axis snaps to within 12px of another panel's
    matching edge, an 8px gap beside it, or the view's edge. The panel is clamped to the view, and if it still covers
    another panel it moves to the nearest clear spot (`place_panel()`).
  - A press and release without moving, a release where the drag began, or a release off the map leaves the panel
    where it was.
- **Items:** each cell of a placed item carries its own ghost of the item at 60% alpha, sized like its panel art at the
  client's map zoom and turned like its placement (`grid_inventory_item_ghost_icon()`). Whole-number upscales stay crisp: BYOND's
  `/icon.Scale()` replicates pixels when it enlarges, and smooths only when it shrinks. Each ghost's canvas is laid
  out so the pointer's hotspot falls on that cell's centre (`grid_inventory_ghost_canvas()`), so the client draws the
  item where it sits, matching the landing preview, which keeps the grabbed cell under the pointer too. Empty and
  take-only cells keep the default pointer. The green or red landing preview at the target cells stays the landing
  indicator; rotating mid-drag updates only that preview.
- **Zoom:** the client draws a drag pointer in screen pixels, while the HUD is drawn at the map's zoom, so a ghost at 1x
  showed a panel at a third of its size on a client at 2.851x. The session measures the zoom (`map_zoom`,
  `measure_map_zoom()`): the pixel-size preference when it is fixed, or else the smaller of the map control's
  (`SKIN_MAPWINDOW_MAP`) width and height over the view's, in pixels, from a `winget` of its size.
  - It measures when it opens, when a panel opens, when the view changes and when the pointer enters a title bar, since
    the skin reports no resize and the client reads a drag pointer when the drag starts. A view change also recomputes
    the zoom at once from the last measured map size.
  - The round trip is asynchronous, with at most one in flight and at most one every 2 seconds
    (`GRID_INVENTORY_ZOOM_INTERVAL`), so measuring never blocks input and never runs on the drag path.
  - A change of more than 1% gives every open panel's title bar and cells ghosts at the new zoom
    (`refresh_drag_ghosts()`). Without a client the zoom is 1, and every ghost is what it was before.
  - **Cap:** a ghost whose canvas would pass 1024px on either side (`GRID_INVENTORY_GHOST_MAX_SIZE`) is drawn at the
    zoom that fits instead, with the pointer still on the title bar's or the held cell's centre. At 2.851x a 7x4
    backpack's ghost is a 502x365 outline on a 560x656 canvas, and an 11x8 admin grid's shrinks from a 1202px-tall
    canvas to a 659x543 outline on a 708x1022 one.
  - **Checked only at 96 DPI,** because the takeover refuses any other DPI. Display scaling other than 100% is
    unverified: under Windows scaling, `winget` sizes and cursor pixels might not match.
- Ghosts are cached resource files: per size and zoom for panels, and per sprite, straightening, footprint, rotation,
  cell and zoom for items drawn from real icon files, the zoom rounded to 0.01. A straightened sprite's ghosts are made
  again once its art is ready, and its cells take them. A runtime-generated icon's ghosts are kept on its display, per
  cell, and remade when its art or the zoom changes. GAGS icons, built by rust-g iconforge, are files under
  `tmp/gags/icons`, so they are cached like real files, while photos and other `/icon` art are runtime icons. At 1x the
  largest item ghost is about 116px square, a 3x3 item's corner cell.
- **Checked live on 2026-09-27** (Part I): one-line titles sit centred within 1px in the header at the client's
  measured line height, with the ink 1 to 1.5px low (cosmetic); a cut title ends in "…". A free title drop lands
  exactly at the release point minus the anchor.
- **Checked with a real mouse on 2026-09-27** (the Part I takeover): during a title drag the cursor is the server's
  ghost pixel for pixel, 196x230 for a backpack and 292x662 for an 11x13 admin grid, with its hotspot at the canvas
  centre, as `grid_inventory_pointer_hotspot()` assumes. At that client's 2.851x zoom the 1x ghost was a third of the
  panel's size on screen, which Part K's zoom fixes.
- **Checked with a real mouse on 2026-09-27** (the Part K takeover and probe, at 2.851x):
  - **Backpack:** the title ghost is the cursor pixel for pixel, 560x656, and its outline lands within 2 screen pixels of
    the dropped panel on every edge (ghost/panel 1.00).
  - **Zoom:** the session measured 2.85119. A calibration from clicks gave 2.851.
  - **Grown admin belt:** the capped ghost, 310x1022, draws as the cursor. Its outline is 0.445 of the panel, scaled
    about the title bar's centre.
  - **The size probe:** DreamSeeker drew synthetic drag pointers of every size tried as themselves: 694x792
    (549,648px), 1024x300, 300x1024, 724x724, 726x726, 512x1024 and 514x1024. The cap therefore stays at 1024px a side,
    with no area limit.
  - **When the drag pointer shows:** DreamSeeker shows it only once the pointer leaves the pressed object.
  - **Found in Part O:** once, the default 9x5 admin belt's 694x792 ghost did not draw. DreamSeeker showed its own
    32x32 drag-and-drop cursor instead, while the drag itself worked and landed exactly.
    - The cause: the release lay over the player's mob. A carbon mob is a drop zone, where DreamSeeker shows the drop
      pointer instead, and the title bar's was BYOND's default. Size and timing are ruled out.
    - The title bar's drop pointer is now its ghost too; see **Part O** below.
- **Still needs a real mouse on screen:**
  - whether the display draws a large drag cursor whole: a cursor readback shows the bitmap the client set, and no
    capture shows a cursor as drawn;
  - that each cell's ghost appears where the item sits, and that the item stays under the pointer through mid-drag
    rotation;
  - very small sprites, which the whole-number rule scales up a lot (a 2x2 dot in a 3x3 footprint draws 34 times
    larger).

## Panel dock

Root panels, whose containers are not inside another open panel, dock along the bottom or left edge of the view, or
at its top-right or bottom-right corner (Part L2; the one Right dock became Top right and Bottom right in Part Q2), or
float. The bottom dock is a row that starts at the usual storage spot: 144,80, from `/datum/storage`'s screen anchor
(`dock_origin()`). The row rises just clear of the HUD's buttons under it; see **Reserved HUD areas** below. Each dock
keeps its own list in dock order (`dock_order` for the bottom, `left_dock`, `top_right_dock`, `bottom_right_dock`),
reached through `dock_list()`; `dock_side_of()` tells which one holds a panel.
- **Layout** (`plan_dock()`, `layout_dock()`):
  - Bottom panels flow right in dock order, 8px apart and bottom-aligned per row. A panel that would pass its row's end
    starts a new row 8px above the tallest panel of the row below. A row ends at the view's right edge, or 8px before
    the HUD's right-hand column if that comes first. One exactly as wide as the room left stays on its row. A slot
    within 8px of a pinned panel moves right past it (Part M; see **Pins**).
  - An opened root panel joins the end of its dock: its container's recorded side, or else the default from the
    **Inventory dock** preference; see **Dock memory** and **The preference** below. Nested panels open beside their
    parent, undocked.
  - Closing a docked panel, a docked panel changing size (`check_dock_size()`), a view change and a change in the
    HUD's shown buttons lay the dock out again. Moved frames glide there over a decisecond, or jump on a view or HUD
    change, and only frames that move are sent. A floating panel the dock then covers settles clear.
  - A docked panel that cannot use its slot is not clamped onto the row below (`dock_slot_blocked()`): one whose slot
    would pass the view's top edge, or reach the 8px margin of a button anchored to the top edge above it, such as an
    action button, and a row's first panel wider than its row. Once every panel that fits is in its slot, it takes
    `place_panel()`'s best spot, as near its slot as it can. It stays docked, its landing marker stays at its slot, and
    it returns to the slot once the dock fits.
- **Side docks** (Part L2): panels flow in columns, 8px apart. A slot is the corner a panel hangs from or stands on
  (`grid_inventory_side_spot()`): its top-left on the left, its top-right at the top right, its bottom-right at the
  bottom right.
  - **Left** (`plan_left_dock()`): the first column stands 8px in from the view's left edge, at x 40, and its panels
    are left-aligned. A column's top is 4px below the lowest button over it anchored to the top edge or the left edge,
    such as the action buttons at the top-left, or 8px below the view's top (`side_column_top()`); a button counts
    where it overlaps the column itself, not its margin. A panel whose bottom would pass its floor starts a new column
    8px right of the widest panel of the one before. The floor is 4px above the buttons anchored to the bottom edge
    under the panel, such as the pop-up inventory and the hotbar, 8px above the panels of the docks planned before it,
    or 8px above the view's bottom (`side_floors()`, `side_column_floor()`).
  - **The right docks** (`plan_right_dock()`, Part Q2, replacing the one Right dock): each panel takes its own line,
    the right edge it is right-aligned to (`right_line()`): 8px in from the view's right edge, or 4px left of the
    leftmost right-anchored rect beside its own height, whichever is further left. So a panel hugs the screen edge
    where the edge is free, and steps left of the status icons, the alert slots and the bottom-right cluster where it
    would overlap them, and no further. Until Part Q2 the whole right dock kept to one line, 8px left of the leftmost
    right-anchored rect, the bottom-right cluster's, so its panels stopped about 140px short of the edge even at the
    top, where the edge is free.
    - **Top right** hangs from the top-right corner and stacks down. Its column top is 8px below the view's top, or
      4px below the top-anchored rects over the panel; right-anchored rects push its panels left, never down. A panel
      whose bottom would pass its floor starts a new column: the floor is 4px above the bottom- or right-anchored rects
      under the panel and below its slot, the cluster among them, 8px above the panels of the docks planned before it,
      or 8px above the view's bottom.
    - **Bottom right** stands on the bottom-right cluster, the right-anchored rects whose screen_loc names SOUTH (the
      intents, movement, resist, throw, pull and zone-select buttons), and stacks up. Its first panel's base is the
      lowest height where the whole panel is clear of what lies over its x-span, tried from 8px above the view's
      bottom, then 4px above the cluster and the bottom-anchored rects under it and 8px above the bottom and left
      docks' panels, in ascending order (`right_column_base()`, Part Q2 fix 1); so a wide panel under a left-dock panel
      hanging high above it stands on the cluster, not above the neighbour. Until fix 1 the base was the highest of
      those, whatever its height, which pushed such a panel out of the view. The status icons and alerts push it left
      through its line, never up. The line and the base depend on each other, so `right_column_start()` works them out
      in turn, at most three times. A panel whose top would pass its ceiling starts a new column: 8px below the view's
      top, 4px below the top-anchored rects over it, or 8px below the panels of earlier docks that end above the
      panel's bottom (`side_ceilings()`, `side_column_ceiling()`); a panel wholly below it never caps it (fix 1; until
      then a bottom-dock panel under a Bottom right panel did, so the Bottom right panel overflowed to `place_panel()`
      and a second one wrapped).
    - A new column's edge is 8px left of the leftmost panel of the column before, and its panels right-align to the
      lesser of their own line and that edge. A column's first panel stays however tall it is.
  - **The docks never overlap, and keep 8px apart** (Part M): they are planned bottom, left, bottom right, then top
    right (`plan_side_docks()`). Each earlier dock's planned panels, slot and size, are floors, and for Bottom right
    ceilings, for a later dock's columns, grown 8px on each side (`planned_rects()`), so a column beside one keeps the
    gap as well as one above it. A HUD button still counts only under the column itself.
  - A slot within 8px of a pinned panel moves past it along the flow (Part M; see **Pins**).
  - A side panel that would leave the view, pass its floor (on the left and Top right), overlap what lies over its
    x-span (on Bottom right, `right_obstacle_blocks()`, fix 1), or cover a reserved rect's margin overflows to
    `place_panel()` and stays docked, as a bottom panel does (`side_slot_blocked()`).
- **Reserved HUD areas** (`reserved_rects()`, Part L1): the rects of what the HUD buttons the viewer is shown draw, kept
  free as a taskbar's area is. Every panel keeps 4px clear of them (`GRID_INVENTORY_RESERVED_GAP`, 4 since Part Q1),
  except where the dock sits beside one; see its struts below. Every other gap is 8px (`GRID_INVENTORY_DOCK_GAP`):
  between panels, between docks, around pinned panels and from the view's edges.
  - **Visible pixels** (Part Q1): a button reserves only its art, not its whole tile. Its rect is the union of its icon
    state's visible pixels and each overlay's and underlay's, moved by their pixel offsets, at its screen position
    (`grid_inventory_button_bounds()`, on the cached `grid_inventory_visible_bounds()`). Transforms and filters are
    ignored. The drop and swap buttons draw only the bottom 10 rows of their tiles, so the dock stands 4px above that
    art, where it stood 8px above the whole tile. The icon's whole size still decides the half-the-view exclusion. A
    button that draws nothing reserves its whole tile (Part Q2, reversing Q1's rule): a blank state, such as the
    spacesuit indicator's out of a suit, can turn visible without refreshing the rects.
  - **Status HUDs** (Part Q2; Pol: "Always keep slots clear"): while the HUD is standard, the five screen-alert slots
    are reserved whether or not an alert shows, each a tile at `get_ui_alert_placement()`'s spot anchored to the right
    edge, so no panel covers an alert thrown later. tg's alerts sit on the client's screen outside every HUD group, so
    nothing reserved them before. The info displays count even when mouse-transparent, as the hunger bar is.
  - **CENTER** (Part Q2): tg's `screen_loc_to_offset()` counts tiles from 32 (WEST is 32, EAST the view's width) yet
    puts CENTER at half the view's width, half a tile below where BYOND draws it, the centre tile's start, 256 of 480.
    `grid_inventory_screen_offset()` adds half an icon to a CENTER part, for buttons and the alert slots alike; tg's
    helper stays as it is, since `offset_to_screen_loc()` and other callers round-trip with it. The status icons and
    the alerts are CENTER-anchored, so every rect built from them sat 16px low until Part Q2.
  - **Sources:** the HUD's static buttons, the pop-up inventory while it is shown, the hotkey buttons unless hidden, the
    info displays, and the action buttons, listed, palette and floating (`reserved_sources()`). With a client, only
    those on its screen count, so F12's reduced and hidden HUDs reserve less. Screen overlays, storage, grid panels,
    ranged screen_locs and anything covering half the view never count, nor do mouse-transparent objects other than
    the info displays.
  - **Edges:** each rect carries the screen edge its screen_loc anchors it to (`grid_inventory_screen_edge()`): EAST is
    "right", then SOUTH "bottom", NORTH "top" and WEST "left". tg's hotbar and slots are SOUTH, its right-hand column
    EAST, and its action buttons NORTH and WEST. A sixth entry, `corner`, is "bottom_right" for a rect anchored to both
    EAST and SOUTH, the bottom-right cluster that Bottom right stands on (`grid_inventory_screen_corner()`, Part Q2),
    else null, as the alert slots' is.
  - **The dock's struts:** its first row sits 4px above every "bottom" rect under its strip, from the origin to the
    view's right edge, the hotbar's swap-hands button among them (`dock_baseline()`). One beside the strip does not
    lift it, even within its 4px margin: the pop-up inventory's gloves and ears end just left of the origin, and the
    dock's first panel sits beside them. Each row ends 4px before the nearest "right" rect beside it
    (`dock_row_end()`). A docked panel reaching a "top" rect's margin above it overflows. With nothing reserved the
    slots are what they were before Part L1.
  - **Placement** (`place_panel()`): candidates include spots 4px clear of each side of each reserved rect, moved along
    one axis only, so a panel leaves a button the shortest way. The spot covering the least reserved area wins, so one
    that covers none always beats one that covers some. Then come the least covered panel area, as before, and the
    nearest spot. A panel too big to avoid them all still lands in view, covering the least.
  - **Settling** (`settle_panel()`): a dropped panel, free or not, that covers a reserved area moves to
    `place_panel()`'s best spot, preferring where it is, as one covering another panel does. Docked slots are never
    settled.
  - **Cache:** the rects are kept per session until their signature changes: the HUD's version and toggles, the view,
    how many objects each group holds, and every action button's screen_loc (`reserved_signature()`). A view change
    and a HUD change drop them. A drag event never reads them, and a cached call costs the signature and a list read.
    A button whose art changes size without either keeps its old rect until the next (Part Q1); the states that swap
    in place, such as toggles and hands, are the same size.
  - **HUD changes** (`hud_buttons_changed()`): the dock is laid out again, unanimated, as soon as the buttons shown
    change, so no docked panel sits on them even for a moment. Every HUD refresh (`COMSIG_MOB_HUD_REFRESHED`) calls it,
    F12's among them. The pop-up inventory toggle and the hotkey buttons verb send none, so the module overrides them to
    call it after they run (`/atom/movable/screen/human/toggle/Click()`, `__gvb_toggle_hotkey_verbs()`). The rects are
    worked out afresh. Floating panels stay where they are, even over a button just shown, unless the moved dock covers
    one. Other changes, such as an action button granted without a refresh, still wait for the dock's next layout.
- **Landing markers:** during a title drag, a 4px bar in the theme's accent at 40% opacity marks each place the panel
  could dock: the gap before each docked panel, and the gap after the last, in every dock. On the bottom, a marker
  stands upright, as tall as the panel beside it. When the gap after the last panel would pass the view's edge, that
  marker starts a new row instead, as does the only marker of an empty dock; both are as tall as the dragged panel. A
  side marker lies level in the 8px gap above its slot, across the panel below it, or the dragged panel where it starts
  a new column or the dock is empty (`show_side_markers()`); at the bottom right, whose panels stack up, the gap is
  below the slot and the marker past the last panel lies above the top one (Part Q2). Each marker keeps its dock in
  `side` and its column in `column`.
  - The first rule that applies picks the marker a title drag lights (`light_dock_marker()`), and a release decides by
    the same rules:
    1. A marker lights while the pointer, which is the ghost's title centre, is inside its hit zone
       (`show_dock_markers()`).
    2. Over another panel, nothing lights, so a release there swaps.
    3. **Sticky docking** (Part L1, `landing_marker()`): otherwise the landing rect decides, the panel's frame where a
       release would put it. It engages the bottom dock when its bottom edge is within 48px above the top row, or
       lower, its top edge is above the bottom row's baseline less 16, and it overlaps the dock's span, from the first
       slot less 48px to the widest row's right edge plus 48px. The row whose zone band holds its bottom edge, or the
       bottom row below them, then lights the marker whose slot is nearest its left edge, the left one on a tie. In
       effect, a big panel's bottom-left corner snaps to the nearest slot, however far the pointer is from the dock.
       - **Side docks** (Part L2): the rect engages the left dock when its left edge is within 48px of the outer column's
         right edge, or overlaps the dock, and the right dock likewise by its right edge. Along the flow, a side dock
         reaches from 48px above its columns' tops down to its first column's floor (**catch strips**, Part Q1):
         whatever stands under the column, the bottom dock's panels or the buttons on the bottom edge, or 8px above
         the view's bottom, over the column's width, or the dragged panel's when the dock is empty
         (`side_column_floor()`). So a panel dropped anywhere down a side dock's free strip docks there; until Part Q1
         the reach ended 48px below the dock's lowest panel or its extra slot, so an empty left dock caught only a
         64x96 box at the top-left. The column whose zone band holds the rect's edge facing the dock's line, or the
         first column, then lights the marker whose slot is nearest the rect's top edge, the upper one on a tie.
       - **The right docks** (Part Q2) engage by the rect's right edge likewise, and share the right strip, split midway
         between Top right's extra slot top and Bottom right's extra slot bottom: Top right reaches from the split up to
         48px above its column tops, Bottom right from 16px below its base up to the split, and across, each reaches
         from 16px outside its lines to 48px past its outermost column, or past its line when empty. In the column whose
         band holds the rect's right edge, Top right lights the slot nearest the rect's top edge and Bottom right the
         one nearest its bottom edge, the earlier marker on a tie. Both empty, in the test view, the split lies at 302,
         so a panel dropped at the upper right docks Top right and one dropped low docks Bottom right; a stack of three
         Top right panels moves it to 140.
       - **Reach grows from real panels only** (Part L2's R1, all three docks): across, a dock reaches 48px past its
         docked panels' far edge, the bottom dock's top row's top or a side dock's outer column, or 48px past an empty
         dock's base line, the bottom dock's baseline or a side dock's line. A new row or column for the dragged panel
         or the extra slot never grows it. Along the flow, the bottom dock's extra slot still counts, so a rect whose
         bottom edge is within 48px of the top row's top falls in the new row's band and docks there. So an empty dock
         no longer takes a tall panel dropped high above it: its reach no longer grows by the panel's height.
       - **Two docks at once:** the rect's overlap with each engaged dock's reach box decides, the largest winning, in
         the order bottom, left, top right, bottom right on a tie (`dock_reach`).
  - Lit, a marker fills its 8px gap at full opacity. Only a change of lit marker repaints anything.
  - Sideways, a zone reaches a third of the way into a docked panel beside its gap in the same row, so the middle third
    of every docked panel still swaps. Where its row has no panel on that side (a row's start, the marker after the
    last panel, an empty dock), it reaches 48px past the gap (`GRID_INVENTORY_DOCK_SNAP_DISTANCE`).
  - Up and down, rows split the space between them: a row's zones run from 4px below it to 4px below the row above.
    The top row's zones reach 48px above its tallest panel, and the bottom row's reach 16px below it. A marker that
    starts a new row gives that row the dragged panel's height.
  - A side dock's zones are the bottom dock's turned a quarter, and Bottom right's turned upward besides. Along the
    flow, a zone reaches a third of the way into the docked panels on either side of its gap, or 48px past the gap where
    its column has none there. The extra slot's zone reaches down to its column's floor on the left (Part Q1), and to
    the right strip's split on the right docks (Part Q2), so the pointer lights it anywhere a landing rect would. On the
    right docks a column's edge toward the view is its rightmost line. Across, columns split
    the space: a column's zones run from 4px before it to 4px before the next, the first column's reach 16px toward the
    view's edge, and the outermost column's reach 48px past its widest docked panel, or past its line when it has none,
    as in an empty dock or a new column for the extra slot. The dragged panel never widens them: the pointer is at its
    title bar's centre, halfway across it, so a zone as wide as the panel would take drops far from the dock.
  - If several zones hold the pointer, the marker whose bar is nearest wins.
  - Markers follow the computed layout, are rebuilt unlit if a dock changes mid-drag, and are hidden at the drop or
    cancel. The bottom dock's draw through one holder per viewer, and the side docks' through a second, above every
    panel.
  - Hidden markers go back to the session's pools, one for the bottom dock and one for the side docks, and are reused,
    unlit, at the next title drag, so a drag creates new ones only when a dock outgrows its pool. Hiding them keeps
    only as many as the next drag shows, one per docked panel and one more per dock, and deletes the rest. The session
    deletes the pools when it closes.
  - While the **Inventory dock** preference is Off, or while a pinned or **Don't dock** panel is dragged (Part Q1; see
    **Menus**), no markers show and nothing lights: `show_dock_markers()` and `light_dock_marker()` return before any
    zone or landing rect is read.
- **Drops** (`drop_panel()`) take the first rule that applies:
  1. A release where the drag began, or off the map, moves nothing.
  2. With **Ctrl** or **Shift** held at the release, the panel is placed freely: it leaves the dock, lands with its
     title bar's centre under the pointer and settles. It never swaps or docks. Either pressed and let go mid-drag does
     not count.
  3. On a lit marker, the panel moves to that place in the marker's dock, leaving any other, or joins it if it was
     floating. The release lights the marker under it first: DreamSeeker sends a drag event only when the object or
     tile under the pointer changes, so the marker the last one lit can be stale, lit in a zone the pointer has since
     left, or unlit in one it entered.
  4. Over another panel, the two trade places, dock slots included, across docks too. A docked panel's place is its
     slot and a floating panel's is its position, the dragged panel's being where it was before the drag. Two floating
     panels swap positions and settle, the dragged one first.
  5. Anywhere else, the panel is placed freely, as with Ctrl.
  - Every drop but a free one records the side the dragged panel ended on for its container, or "none" if it floats,
    swaps included; see **Dock memory**. A free drop is a one-off move, not a choice of side, so it records nothing,
    and neither does a drop while docking is Off, which can only float or swap. The other panel of a swap keeps its
    record.
  - A pinned panel skips these rules: it always lands with its title bar's centre under the pointer, kept in view but
    not settled, whatever keys are held, and its pin moves there. It never docks or swaps, and records no side. Nor
    does a drop swap with a pinned panel: over one, it floats and settles clear (Part M; see **Pins**).
  - A **Don't dock** panel, recorded "never" (`refuses_dock()`, Part Q1), skips rules 3 and 4 too: it floats where
    released as a free drop does, whatever keys are held, and records nothing, so "never" stays. Nor does a drop swap
    with one: over it, the panel floats and settles clear, as over a pinned panel.
- **Reset:** the **Reset Inventory Layout** verb, in the IC tab, is a true reset (`reset_dock()`): it forgets the
  recorded side of every open root panel's container, "never" included, then re-docks each at the default side in the
  order it was opened. While docking is Off, it places each afresh from the usual storage spot instead, as it would
  open. A nested panel docked by a drop or a swap stays where it is. Pinned panels, their pins and their records are
  left alone.
- **Dock memory** (`memory.dm`, Part L2): each player's containers keep their dock side for the round, "bottom",
  "left", "top_right", "bottom_right" (Part Q2), "none" for floating or "never" for Don't dock (Part Q1), in a
  `/datum/grid_inventory_memory` per ckey (`GLOB.grid_inventory_memories`, `grid_inventory_memory()`), keyed by a weak
  reference to the container. Dead
  references are pruned whenever a side is recorded. A container opened again, in any session, docks at its recorded
  side, or floats for "none" and "never"; without a record, it takes the default. A viewer without a ckey gets a
  memory that lasts only as long as the session.
- **The preference** (`preferences.dm`, Part L2): **Inventory dock**, a saved game preference in the UI category
  (`/datum/preference/choiced/grid_inventory_dock`), takes Bottom, the default, Left, Top right, Bottom right or Off.
  It sets the side a panel whose container has no record docks to (`default_dock_side()`, read when the session
  opens). A "Right" saved before Part Q2 split the right dock loads as Top right, which took its place
  (`deserialize()`).
  - Changing it mid-round re-docks the open root panels at once (`set_default_dock_side()`, from
    `apply_to_client_updated()`), and never changes a record:
    - Off is absolute: it floats every docked panel where it is, recorded or not. While it is on, nothing docks as it
      opens, no markers show, and a drop only floats or swaps.
    - A side after Off re-docks every open root panel at its recorded side, or else the new default, in the order they
      opened. A "never" panel stays floating.
    - Between sides, only docked panels with no record move to the new side. Recorded and floating panels stay.
  - Its tgui entry is a dropdown (`game_preferences/aphelion/grid_inventory_dock.tsx`).
- **Benchmark** (`grid_inventory_dock_benchmark`, a regular test): server time with eight docked panels, timed with
  `TICK_USAGE_REAL`. On 2026-09-27 a title drag event took 14.2us, a marker drop with its reflow 0.363ms, and showing
  and hiding the markers 0.093ms.
  - Until Part N, the drop and marker budgets were the plan's caps, 2ms and 1ms, over five times those averages.
  - Until Part N, the drag event's budget was five times an earlier 14.7us, 0.0735ms, deliberately over the plan's
    0.05ms cap. A drag event skips the access check, since the press made it and closing the panel ends the drag. What
    remains is parsing the pointer from the params string every drag event carries (7us), checking the markers (4us)
    and the handler (3us).
  - Part L1's sticky docking adds a panel test and the landing rect to events outside every zone: 19.5us per event on
    2026-09-28, against 14.7us before, within the same budget.
  - Part L2 runs it beside a left dock of eight 104x56 panels, so every drag event checks both docks' zones and
    reaches, every drop lays out both docks, and every showing builds every dock's markers. On 2026-09-28 a drag event
    took 27.0us, a marker drop 0.656ms and a marker show and hide 0.457ms, all within the same budgets.
  - Part M keeps the docks 8px apart, so the left dock's panels stand above the bottom dock, two to a column in four
    columns, and every plan checks for pinned panels. The marker show and hide varies from run to run: 0.561ms in
    `partm_red`, before these changes, and 0.574ms to 0.621ms after them, still within its 1ms budget.
  - **Budgets since Part N:** 0.15ms per drag event, 4.5ms per marker drop and 3ms per marker show and hide, at least
    five times the means of Part M's four runs on 2026-09-28: 28.6us, 0.868ms and 0.590ms. They exceed Part G's caps
    (0.05ms, 2ms and 1ms) because the benchmark now docks 16 panels, eight on the bottom and eight on the left, twice
    Part G's eight. Every drag event checks both docks' zones and reaches, at about 29us an event, and every drop and
    every showing lays out or marks both docks.
  - Part Q1's catch strips add two floor lookups per side dock to each marker showing: 32.4us per drag event, 0.906ms
    per marker drop and 0.597ms per marker show and hide on 2026-09-28, within the same budgets.
- **Reserved benchmark** (`grid_inventory_reserved_benchmark`, a regular test): a full human HUD without a client, 32
  rects in the 15x15 test view. On 2026-09-28 working the rects out took 1.098ms, a cached call 4.6us, and
  `place_panel()` over them, for a box preferring a spot over the hands, 1.372ms. The budgets are 6ms, 0.025ms and
  7ms, over five times those. There, the dock's first slot rose from 144,80 to 144,109, 8px above the swap-hands
  button's tile. Since Part Q1 the same HUD reserves 28 rects of visible art, four of its buttons drawing nothing,
  worked out in 1.285ms with their overlays measured, and the first slot is 144,83, 4px above the swap-hands button's
  art.
- **Checked live on 2026-09-27** (Part I, a real DreamSeeker 516.1687, evidence from the client's own renders):
  - the markers: thin accent bars in the gaps, drawn above the panels, a lit one filling its whole gap, and 100 of 100
    probe points lighting the marker the zone rules predict, zone edges included;
  - the reflow glide: linear, a storage refresh mid-glide doesn't interrupt it, a second reflow turns it around from
    where the frame is drawn, and a docked and a floating panel glide past each other on a swap;
  - a newly opened root panel appearing in place;
  - a view change re-wrapping the dock in one tick;
  - a real F12 HUD toggle mid-drag leaving nothing behind;
  - a pooled marker never showing lit when the next drag starts.
- DreamSeeker ignores posted mouse moves, so those drags were driven from the server between real clicks. The client's
  own drag and hover delivery still needs a real mouse.
- An overflowing panel lands on screen. In a small view it may still cover part of a docked panel, but it covers a body
  before a title bar (Part J).

## Menus

Right-click menus (`menu.dm`, Part M) open at the pointer in the panel's HUD style (`open_menu()`).
- **Panel menu** (`open_panel_menu()`): right-click a panel's title bar, its frame or a header button (**X**, sort or
  **>**). The right-click no longer acts on the object, so the **X** does not close the panel.
  - **Pin**, or **Unpin** when pinned; see **Pins**.
  - **Dock** ▸ opens a submenu: **Bottom**, **Left**, **Top right**, **Bottom right** (Part Q2) and **Don't dock**,
    with the panel's docked side checked, or **Don't dock** only when its container is recorded "never"; a merely
    floating panel checks nothing (Part Q1). A side moves the panel to the end of that dock, or keeps its place if it
    is already there. Either way the side is recorded for its container, as a drop's is (`choose_dock_side()`). A
    pinned panel is unpinned first. While docking is Off, nothing moves, but the side is still recorded for when
    docking is on again.
  - **Don't dock** (Part Q1) records its own side, "never" (`refuses_dock()`), and floats the panel where it is. Such
    a panel opens floating, its title drags show no markers, light nothing and land where released, as a pinned
    panel's do, and no panel swaps with it either way. The record survives pinning and unpinning, and the preference
    going Off and on again. Picking a side replaces it, and the layout reset clears it with the rest. Until Part Q1,
    Don't dock recorded the same "none" as a drop that floats, so the panel still docked when dragged near a dock.
  - **Close** closes the panel, as its **X** does.
- **Item menu** (`open_item_menu()`): right-click an item's cell, except on the take-only row. This replaces the old
  right-click, which opened or closed a container.
  - **Put in hand** (`take_to_hand()`) is a plain click's pickup. With the active hand empty, it is that pickup,
    `attempt_pickup()`, heavy gravity's delay and the pickup animation included (Part N). With only the other hand
    free, the item goes there the same way: after the same delay, which you stand still through, with the same
    animation, `pickup()` and fingerprints. With both hands full, a "your hands are full" balloon alert shows and
    nothing moves.
  - **Open storage** opens a container through its storage, as a right-click used to (`open_storage()`). While its
    panel is open, the entry reads **Close storage** and closes it. It shows only for items with storage.
  - **Examine** calls `run_examinate()`, and **Point** calls `_pointed()`, at once instead of through the verb queue.
  - tg's `point_at()` shows its thought bubble only for the pointer's direct contents. An item nested anywhere on the
    viewer gets the point verb's message and the bubble here (`grid_inventory_point()`), so others see what is pointed
    at.
  - Entries hold the item by weak reference and check it again when picked. Nothing happens once the item has left the
    storage, once the viewer cannot reach it, or, for **Put in hand**, for an item a click never picks up.
- **Look:**
  - Rows are 18px tall (`GRID_INVENTORY_MENU_ROW_HEIGHT`), each a 16px glyph and a label, 2px inside a 1px border.
  - A menu is 6px per character of its longest label (`GRID_INVENTORY_MENU_CHAR_WIDTH`, an estimate of the maptext
    font) plus 38px wide, and at least 96px (`GRID_INVENTORY_MENU_MIN_WIDTH`).
  - Colours come from the style's palette only: the border, the background, the text for labels and glyphs, and for a
    hovered row the accent at a panel hover fill's alpha, 0x30.
  - Glyphs (`grid_inventory_menu_glyph_icon()`): pin, gear, the panel's own **X**, hand, open folder, eye and pointing
    hand, a check mark for a checked row without a glyph, and ▸ at a submenu row's right.
  - Frames and rows are cached resource files per style, size and state (`grid_inventory_menu_icon()`,
    `grid_inventory_menu_row_icon()`).
- **Place:** a menu opens with its top-left corner at the pointer. It flips left or up where it would pass the view's
  right or bottom edge, and is then kept in view. A submenu opens 1px right of its menu with its first row level with
  its row, or flips to end 1px left of the menu. Menus draw above every panel and marker, through one holder per viewer.
- **Use:**
  - Hovering a row fills it. Hovering a submenu row opens its submenu, and hovering another row closes it, so one
    submenu shows at most.
  - Clicking an action row closes the menu, then runs the action without holding up the click, since Put in hand can
    wait out heavy gravity's delay (Part N). Clicking a submenu row opens its submenu.
  - A session shows one menu: a new one replaces the old.
  - A press anywhere but on the menu closes it (`mouse_down()`), as do its panel closing, a HUD refresh, a view change,
    a HUD style change and the session ending.
- **Benchmark** (`grid_inventory_menu_benchmark`, a regular test): on 2026-09-28 opening a panel's menu and closing it
  took 0.348ms, and a hover repaint, which repaints two rows, 17.5us. The budgets are 2ms and 0.1ms, over five times
  those.

## Pins

**Pin** in a panel's menu keeps the panel where its player put it for the round (Part M).
- The pin is the panel's position, kept per container in the player's dock memory (`memory.pin()`, `set_pin()`,
  `clear_pin()`): per ckey for the round, or for the session without one. The panel's `pinned` marks it.
- Pinning takes the panel out of any dock (`pin_panel()`). The docks flow around it: a slot within 8px of it moves
  right past it on the bottom and down past it on a side (`pinned_rects()`, `grid_inventory_pin_near()`). A docked
  panel whose slot still comes that close overflows, docked, as a blocked one does. The others keep their slots.
- Closing a pinned panel lets the docks close up. Opening its container again puts it at its pin, kept in view and
  nudged off the HUD's buttons without changing the pin (`place_pinned()`), and the docks flow around it again.
- Nothing else moves it: no dock layout, placement, settling, swap, reset or preference change. A view change keeps it
  in view, and never changes the pin.
- Its own title drag shows no markers and floats it at the release, whatever keys are held. The pin moves there, and no
  side is recorded; see **Drops**.
- **Unpin** forgets the pin (`unpin_panel()`). The panel stays where it is, floating, and its side is recorded as
  "none", unless it is recorded "never" (Don't dock), which stays (Part Q1).

## Implementation contracts

- `get_storage_footprint()` returns two positive integer cell dimensions. The
  optional `storage_footprint` override is independent of artwork and world
  direction. Dynamic overrides call `storage_footprint_changed()` after changes;
  normal `update_weight_class()` changes already notify the container.
- Placements and occupancy belong to the storage owner. Grid packing activates
  at first use (see **When grids start**), including for closed nested containers.
  Insertion tries each cell in row order in both orientations, starting with the
  drag's rotation when supplied. Resizes retain the anchor and orientation when
  possible. An item that no longer fits geometrically stays as take-only overflow;
  one grown past the size limit drops out, as it does without grids. Existing
  neighbors never move. Deletion and direct movement release occupied cells immediately.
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

## Performance pass

A profiling pass on 2026-09-28 and 29 (BYOND 516.1687) timed every hot path in a workspace harness, with the profiler
off, and kept a change only where it measured a win. Each change was checked against a copy of the code it replaced. The
changes:
- **Access checks:** a pointer event asks `can_perform_action()` about each target once. Item drags and held-item
  previews asked up to 8.5 times per event, and each call walks everything the viewer carries. The verdicts are
  remembered in a memo that exists only while its event runs (`grid_inventory_can_reach()`). It is made where the event
  starts and handed down as an argument. Drops, clicks, insertions and `validate()` still check afresh. If access fails
  mid-event, its warning now prints once per target instead of up to six times.
- **Placement:** `place_panel()` reads each open panel's rect once per call, and stops weighing a spot once it can no
  longer win.
- **Fits:** `first_fit()` (through `first_fit_spot()`) and auto-sort's `grid_sort_first_spot()` try only spots whose
  footprint stays inside the grid, and read the cells directly. A capacity check makes no placement.
- **Refresh:**
  - a cell's drag pointers are written only when they change;
  - cell icons are cached resource files, looked up once per refresh;
  - `raise_panel()` layers again only the panels whose place changed.
- **Placements:** a placement that never becomes a storage's placement or pending placement, such as a preview's or a
  fit check's, is dropped rather than `qdel()`'d.
- **Encumbrance:** nothing is queued while its config flag is off and no tier applies.

Measured in μs per event, profiler off: the median of three runs before and of two runs after.

| Scenario | Before | After |
| --- | ---: | ---: |
| Item drag over three open panels | 510 | 301 (−41%) |
| The same, by a viewer in a full roboticist outfit (before the access memo) | 676 | 377 (−44%) |
| Held-item hover, per crossing, three panels | 562 | 407 (−28%) |
| Marker drop with its reflow, 16 docked panels under a full human HUD | 42,202 | 23,709 (−44%) |
| `place_panel()`, the reserved benchmark's rig | 1,770 | 1,159 (−35%) |
| `update_position()`, packed backpack | 342 | 259 (−24%) |
| A refresh while a held item previews, with the next `refresh_hover()` | 926 | 651 (−30%) |
| `can_insert()` into a packed backpack | 151 to 183 | 61 to 80 (−56 to −60%) |
| Insert and remove, worn backpack | 301 | 207 (−31%) |
| Remove, auto-sort and insert, admin belt | 3,270 | 2,272 (−31%) |
| First measurement of a medkit | 585 | 491 (−16%) |

Title drag events (about 28 μs), plain hover, working out the reserved rects (about 1.7 ms) and the menus are unchanged.
After each of the four groups of changes, the focused suite passed all 129 tests with "Success!" and 0 runtimes; one group
needed its one rerun for the upstream `monkey_business` flake. DreamChecker found 0 diagnostics, and every benchmark
stayed within its budget.

**Follow-up, 2026-09-29.**
- **Pointer parse.** The server runs Windows, where a case-insensitive `findtext()` costs about 27 ns per character. So
  `grid_inventory_pointer()` searches with `findtextEx()`: 11.9 μs to 3.2 μs per parse, measured against the old copy in
  the same run. That takes a title drag event from about 28 μs to 21 μs.
- **Ghost caches.** Each drag ghost cache, `GLOB.grid_inventory_item_ghosts` and `GLOB.grid_inventory_panel_ghosts`, keeps
  at most `GRID_INVENTORY_GHOST_CACHE_SIZE` (8,192) ghosts. Every new map zoom makes new ghosts, so a client that kept
  resizing its map would otherwise grow them all round. A trimmed ghost is made again, in about 0.2 ms, when a panel next
  needs it. Refresh costs are unchanged.
- **Tests.** The focused suite passed with the new `grid_inventory_ghost_cache_limit` test, which failed first without the
  limit.

## Validation and acceptance

Focused tests are in `code/modules/unit_tests/grid_inventory.dm`, alongside the
existing storage regression test. They cover packing, bounds, overlap, rotation,
first-fit fragments, preloading, direct moves, deletion, size/stack changes,
overflow recovery, restrictions, access loss, held-item insertion, stale viewer
actions, display reuse, cleanup and separation from world appearance. Newer tests
cover when grids start, re-measuring, limits that allow nothing, several open
containers, observers, spawn sealing and the worn sizes.

`GRID_INVENTORY_BENCHMARK` additionally enables the opt-in benchmark tests. They
report 1,000 insert/remove pairs, 100 layout updates for 20 synthetic interfaces,
HUD object counts/cleanup, and, for title-bar drags, that drag steps change no
appearance, their server time, and the drop's. This measures server work without connected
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

These are single-run server measurements. Part E replaced the server-side glide
they measured: the client now draws a title drag as a ghost pointer, and the panel
moves once, on release (see **Drag ghosts**).

The pilot implementation compiled under BYOND 516.1687 with zero errors and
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

**Every storage on grids (2026-09-26, BYOND 516.1687).** The build compiled with zero errors and the same two
warnings, and DreamChecker reported no diagnostics. The focused run `grid_fix3` passed all 56 tests with
`clean_run.lk` reading "Success!" and no runtimes. It covered every `grid_inventory_*` test except the two opt-in
benchmarks, the three encumbrance tests, and these upstream tests: `storage`, `common_item_inserting`,
`outfit_sanity`, `servingtray`, `clothing_drops_items`, `species_change_clothing`, `species_change_held_items`,
`lootpanel`, `holder_loving`, `hydroponics_extractor_storage`, `bake_a_cake`, `monkey_business`, the three
`mutant_hands` tests, `style_hotswapping`, `id_access`, `hunger_curse`, `attack_chain`,
`machinery_tool_interaction` and `structure_table_bash`.
- `grid_inventory_catalog` checks every storage, clothing and MOD type: honest shells that fit a backpack, and kits
  that spawn with nothing overflowing, sealed or not. 233 kits spawned vacuum-sealed in this run. Six uplink and
  admin kits and the captain's and CMO's garment bags need more than 60 cells and are exempt from the fit check. The
  catalog takes 15 s and runs as `TEST_LONGER`.
- `grid_inventory_roundstart_fit` equips every job outfit in all four backpack styles. The Coroner's backpack,
  satchel, duffel and messenger bag spawn sealed at 6x6.
- The heaviest roundstart load is the roboticist at 32 of 60.

**Part E: growing admin storage, native-size art and drag ghosts (2026-09-27, BYOND 516.1687).** The build compiled
with zero errors and the same two warnings, and DreamChecker reported no diagnostics. The focused run `parte_green2`
passed all 63 tests with `clean_run.lk` reading "Success!" and no runtimes. That is the 56 above plus seven new tests:
`grid_inventory_expands_to_fit`, `grid_inventory_art_scale`, `grid_inventory_title_drop`, `grid_inventory_title_swap`,
`grid_inventory_title_overlap`, `grid_inventory_title_click` and `grid_inventory_item_ghosts`.
- The first run of the same build, `parte_green`, failed `grid_inventory_spawn_seal` once. The backpack was still 6x5
  when the test checked, apparently because the shrink that a removal schedules on a zero-wait timer had not yet run
  within the test's `sleep(1)`. The identical build passed it on the rerun. The grid tests now poll for up to 10
  ticks until what they assert holds (`GRID_TEST_WAIT`), and the five tests that wait passed that way in `parte_fix`.
- The catalog logged 229 and then 227 vacuum-sealed kits. The admin satchels, the debug tools box, the all-staff
  plushie box and the cytotheca pouch now grow instead of sealing; the rest of the difference is kits with random
  contents.
- The first measurement of an item sprite's visible pixels costs about 1.4 ms (9,749 item sprites in 13.7 s on a
  fresh cache); a cached lookup costs about 0.005 ms.

**Part F: quiet hover, one-line titles, the grab anchor and whole-number art (2026-09-27, BYOND 516.1687).** The build
compiled with zero errors and the same two warnings, and DreamChecker reported no diagnostics. The focused run
`partf_green` passed all 70 tests with `clean_run.lk` reading "Success!" and no runtimes.
- **New tests (7):** `grid_inventory_hover_quiet`, `grid_inventory_tooltip_timer`, `grid_inventory_title_truncate`,
  `grid_inventory_title_tooltip`, `grid_inventory_min_panel_width`, `grid_inventory_grab_anchor` and
  `grid_inventory_cell_ghosts`.
  - The hover test stamps every cell and checks that moving within an item repaints none of them, and that its pending
    tooltip survives both orders of exit and entry events.
  - The grab test drags a 3x1 bar by its right end, turns it both ways about that end, and drops a held 3x3 item by its
    centre.
- **Updated for the new rules:** `grid_inventory_art_scale`, `grid_inventory_held_preview`,
  `grid_inventory_item_ghosts`, `grid_inventory_drag_rotation`, `grid_inventory_highlights` and
  `grid_inventory_title_swap`.
- The catalog logged 227 vacuum-sealed kits, and 4 backpacks spawned sealed.
- **Follow-up fix:** DreamSeeker showed a scaled survival box with a crisp body but a blurry illustration.
  - Cause: `PIXEL_SCALE` reaches only the art's own icon, so its overlays were smoothed.
  - Fix: `KEEP_TOGETHER` now scales them with it as one crisp image.
  - Test: the new `grid_inventory_art_keeps_overlays_crisp` failed first. It then passed in `partf_fix_green`, alongside
    `grid_inventory_art_scale`, `grid_inventory_appearance` and `grid_inventory_interface`, with no runtimes.

**Part G: the panel dock (2026-09-27, BYOND 516.1687).** The build compiled with zero errors and the same two
warnings, and DreamChecker reported no diagnostics. The focused run `partg_green4` passed all 74 tests with
`clean_run.lk` reading "Success!" and no runtimes.
- **New tests (3):** `grid_inventory_dock_layout`, `grid_inventory_dock_drops` and `grid_inventory_dock_benchmark`.
  - The layout test covers the flow, bottom alignment, the wrap above a row's tallest panel, the exact-fit edge (with
    a panel of set width), closing and resizing a docked panel, nested panels, and the reset's open order.
  - The drops test covers marker drops, swaps between docked and floating panels, Ctrl over a marker and over a
    docked panel, a plain release after Ctrl was let go, free placement, closing panels mid-drag, the repaint count,
    and a lone panel on its own markers.
- **Updated:** `grid_inventory_interface` drags away from the dock, since opening now docks its panel.
  `grid_inventory_title_swap` and `grid_inventory_title_overlap` float their panels first, so they keep covering free
  placement and floating swaps.
- **Benchmark:**
  - The first run, `partg_green`, measured 57.3us per drag event, mostly the per-event access check. Skipping it for
    title drags and passing the view size down gave 14.6us.
  - Creating and deleting the nine markers was then about 80% of showing and hiding them (0.51ms), and 40% of a drop
    (0.59ms). Pooling them gave the figures in **Panel dock**.
- The catalog logged 228 vacuum-sealed kits.

**Part H: the deferred minors (2026-09-27, BYOND 516.1687).** The build compiled with zero errors and the same two
warnings, and DreamChecker reported no diagnostics. The focused run `parth_green` passed all 83 tests with
`clean_run.lk` reading "Success!" and no runtimes: the 74 above and nine new tests. Before any fix, `parth_red` ran the
new tests against stubs. Seven failed at the assertion predicted for each, and the two that pin false findings passed.
- **Fixes:**
  - G2, G4: `docked_width`, `docked_height` and each landing-marker edge have their own doc lines.
  - G3: a docked panel whose slot passes the view's top takes the least covered spot and returns to its slot once the
    dock fits (`grid_inventory_dock_overflow`).
  - G5: hiding the landing markers trims their pool to one per docked panel plus one (`grid_inventory_marker_pool`).
  - E3, E4: a runtime icon's visible bounds are cached by its resource, for the newest 256 icons
    (`grid_inventory_runtime_bounds`, with `grid_inventory_cache_trim` for the shared trim helper).
  - F1: the shared title cache keeps its newest 512 measurements (`grid_inventory_title_cache`).
  - F2: a modified or right click on an empty cell places a held item as a plain click previews it, and still inserts
    with auto-sort on (`grid_inventory_modified_click`).
  - D3: an insertion staged during a re-measure keeps its spot when the new grid fits it, and first-fits otherwise
    (`grid_inventory_remeasure_insert`).
  - D5, D6: the icon README calls the PNGs sample assets, and the workplan no longer promises a rejection X.
- **False findings:**
  - E1: a drop already swaps with the topmost panel, since raising a panel reorders the session's panels
    (`grid_inventory_swap_topmost`).
  - F3: upscaled ghosts are already crisp. A standalone probe showed that BYOND's `/icon.Scale()` replicates pixels
    whenever it enlarges and smooths only when it shrinks (`grid_inventory_crisp_ghosts`).
  - G1: an interrupted glide continues from where it is drawn, per BYOND's reference (`ANIMATION_END_NOW`). Only the
    DreamSeeker note changed; no test can show it.
- **No change:**
  - D1: the catalog test (15.2 s here) stays `TEST_LONGER`, since narrowing it would drop coverage.
  - D2: `grid_inventory_drag_rotation` already covers a stationary rotation committed on release.
  - D4: an observer's panels close only on **X**, deletion or logout, by design.
  - E2: whether BYOND caps a large ghost pointer's size stays a DreamSeeker check.
  - F4: whole-number scaling stays uncapped, as approved.
- The dock benchmark measured 15.9us per drag event, 0.303ms per marker drop and 0.094ms per marker show and hide. The
  catalog logged 228 vacuum-sealed kits, and 4 backpacks spawned sealed.

**Part I: generous dock zones and live checks (2026-09-27, BYOND 516.1687).** The build compiled with zero errors and
the same two warnings, and DreamChecker reported no diagnostics. The new `grid_inventory_dock_zones` failed first
(`parti_red`), then the focused run `parti_green` passed all 84 tests with `clean_run.lk` reading "Success!" and no
runtimes. The dock benchmark measured 14.33us per drag event, 0.382ms per marker drop and 0.143ms per marker show and
hide.
- **Live checks:** a throwaway harness ran a real DreamDaemon and DreamSeeker without touching the desktop.
  - Input was window messages posted to the map control: real clicks, releases and keys.
  - Evidence was `client.RenderIcon()` of the real HUD atoms, and the client's own event parameters.
  - Ten checks passed: the markers and their zones, the glide, dock overflow, view changes, a HUD toggle mid-drag,
    pooled markers, hover cost (0.12ms per enter, 0.10ms per exit, nothing repainted within an item), rotation
    mid-drag with real Q and E, title centring, and label crispness.
  - Label crispness: the scaled box's label keeps 24 of 24 uniform 4x4 blocks, against 0 of 53 without
    `KEEP_TOGETHER`.
  - The drag cursor's look needs the screen (see **Drag ghosts**).
- **Two limits:**
  - DreamSeeker ignores posted mouse moves, so drag and hover motion came from the server between real clicks.
  - `RenderIcon` drops title text and each grid's top-row art. Real clicks hit the titles where the server put them,
    so this is a render artifact, not a layout bug.
- **Real-mouse takeover (2026-09-27, approved by Pol):** a 53-second run with the real pointer over DreamSeeker in
  front, which then put the pointer and foreground back.
  - The drag cursor is the server's ghost pixel for pixel: 196x230, 292x662 and 112x112, not capped, with the hotspot
    at its centre.
  - 70 of 70 real drag events lit the right marker. A marker drop docked, and a middle-third drop swapped.
  - MouseExited always came before MouseEntered.
  - Q and E rotated during a real drag.
  - Titles and top-row art draw in place.
  - **Found, and still open (Part K is planned to fix both):**
    - the ghost is drawn at native size while the HUD is zoomed (2.851x here), so it is 0.35 of the panel on screen;
    - DreamSeeker sends MouseDrag only when the object or tile under the pointer changes, so a lit marker can be
      stale at release.

**Part J: placement fixes and art option I (2026-09-27, BYOND 516.1687).** Six new tests failed first (`partj_red`).
- **Results:**
  - The first GREEN run, `partj_green`, passed 89 of 90. The failure was the upstream `monkey_business` test, with a
    monkey AI blackboard runtime in `code/datums/ai/_ai_controller.dm`, which earlier runs had flaked on with a
    different error.
  - A rerun of the same build, `partj_green2`, passed all 90 with `clean_run.lk` reading "Success!" and no runtimes.
  - DreamChecker reported no diagnostics.
  - The dock benchmark measured 13.89us per drag event, 0.339ms per marker drop and 0.146ms per marker show and hide.
- **Covered:**
  - title bars weighted 8x in placement (`grid_inventory_place_titles`);
  - expanding grids that never narrow (`grid_inventory_expanding_width`);
  - the 1x margin rule (`grid_inventory_margin_rule`);
  - footprint plates below the cells' fills (`grid_inventory_plates`);
  - orientation from shape, once per type (`grid_inventory_orientation`);
  - RotSprite straightening as a background job, which leaves clothing, overlays, dedicated art, runtime icons and
    opted-out types alone (`grid_inventory_straighten`).
- **Plates follow each HUD style:** the style's background lifted 70% toward its grid colour, with its accent blended
  45% over that fill as the border. That is #222227 with #3e4f5d in Midnight, and #003479 with #177843 in Retro.
- **Timing:** RotSprite measured 19.3–19.9ms per sprite in a standalone DreamDaemon, once per sprite per round, off
  the render path.

**Part K: ghosts at the client's zoom, and a fresh marker at release (2026-09-27, BYOND 516.1687).** Two new tests
failed first (`partk_red`), each at its predicted assertion.
- **Results:**
  - The first GREEN run, `partk_green`, passed 91 of 92. The failure was the upstream `monkey_business` flake again,
    with five monkey AI blackboard runtimes, all inside that test.
  - A rerun of the same build, `partk_green2`, passed all 92 with `clean_run.lk` reading "Success!" and no runtimes.
  - The build compiled with zero errors and the same two warnings, and DreamChecker reported no diagnostics.
  - The dock benchmark measured 13.75us per drag event, 0.308ms per marker drop and 0.144ms per marker show and hide.
  - Fix round 1 added `grid_inventory_ghost_benchmark`, which times a full backpack's ghost rebuild on a zoom change.
    Its measuring run, `partk_fix1_measure2`, logged "Ghost benchmark, full backpack: 7.15 ms per cold refresh at 2.85x
    (27 ghosts, largest 318x318, 22.4 KB), 5.73 ms per cold refresh at 1x, 0.68 ms per warm refresh at 2.85x". Drawing
    at the zoom costs about a quarter more than at 1x, because each ghost's fixed overhead dominates.
  - The fix round's GREEN run, `partk_fix1`, passed all 93 with `clean_run.lk` reading "Success!" and no runtimes. The
    build compiled with zero errors and the same two warnings, and DreamChecker reported no diagnostics. The ghost
    benchmark logged 6.16 ms per cold refresh at 2.85x (the same 27 ghosts, 318x318 and 22.4 KB), 5.35 ms at 1x and
    0.61 ms warm; the dock benchmark 14.66us per drag event, 0.328ms per marker drop and 0.148ms per marker show and
    hide.
- **Covered:**
  - a release decides the drop: after a drag event lit a marker, a release outside every zone floats, and after one lit
    nothing, a release in a zone docks there (`grid_inventory_release_relights`);
  - ghosts at the zoom (`grid_inventory_ghost_zoom`):
    - without a client the zoom is 1 and ghosts are what they were;
    - at 2.851x a backpack's title ghost outlines 502x365 with the pointer on its title bar's centre, and a drop still
      lands at the release point minus the unscaled anchor;
    - an 11x8 admin panel's ghost shrinks to fit 1024px;
    - a stubbed 1440x960 map gives zoom 2 after one query, and a second request within 2 seconds sends none;
    - the open panel's title and cells then carry ghosts at 2x, an item's in exact 2x2 blocks of its 1x ghost.
- **Confirmation takeover** (22:26, a real mouse at 2.851x, 42 s, restored cleanly):
  - **K1, backpack title drag: PASS.** The cursor is the 560x656 ghost, with its hotspot at the centre. The outline lands
    within 2 screen pixels of the dropped panel.
  - **K2, default 9x5 admin belt: FAIL, once.** DreamSeeker drew its own drag-and-drop cursor instead of the 694x792
    ghost, though the drag landed exactly. The release lay over the player's mob, a drop zone: Part O found the cause
    and fixed it (see **Part O** below).
  - **K3, grown admin belt: PASS.** The capped 310x1022 ghost drew, within 1.3 screen pixels of its designed 0.445 scale.
  - **K4, stale marker: PASS both ways,** with the stale state really exercised:
    - After a drag event lit marker 1, a release outside every zone floated the belt.
    - After the only drag event lit nothing, a release in marker 1's zone docked the belt first.
  - **K5, hover with empty hands: PASS.** The pointer entered every cell, at 0.11ms per enter, with no repaints within an
    item.
- **Size probe** (23:18, 21 s): synthetic drag pointers of 694x792, 1024x300, 300x1024, 724x724, 726x726, 512x1024
  and 514x1024 all drew as themselves. There is no area limit, so ghosts get no area cap.
  - A first probe run, at 23:13, measured nothing. It stayed on the title bar, where DreamSeeker shows no drag pointer.
- **K2 rerun** (23:33, in a relaunched session): not a test, since none of its real presses reached the game.
  - K2's fallback stayed open until Part O. Pol chose to close Part K with it recorded.

**Part L1: drag feel (2026-09-28, BYOND 516.1687).** Four new tests failed first (`partl1_red`), each at its first
assertion: nothing was reserved, the dock sat at 80, no landing rect lit a marker, and Shift docked.
- **Results:**
  - Two measuring runs, `partl1_measure` and, after passing reserved rects to every candidate's check,
    `partl1_measure2`, passed all 98 with "Success!" and no runtimes. The second measured the benchmark's budgets.
  - The GREEN run, `partl1_green`, passed all 98 with `clean_run.lk` reading "Success!" and no runtimes. The build
    compiled with zero errors and the same two warnings, and DreamChecker reported no diagnostics. The reserved
    benchmark logged 1.166ms per rects worked out, 4.6us per cached call and 1.366ms per placement; the dock benchmark
    19.35us per drag event, 0.365ms per marker drop and 0.185ms per marker show and hide.
  - **Fix round 1:** review asked for two changes. The dock's baseline now counts only "bottom" rects under its strip,
    without their margin, so the pop-up inventory no longer lifts it. The dock also follows HUD changes at once. The
    run `partl1_fix1` passed all 99 with "Success!" and no runtimes. The build compiled with zero errors and the same
    two warnings, and DreamChecker reported no diagnostics. The dock's first slot under a full human HUD is still
    144,109.
- **Covered:**
  - reserved rects and their edges, the toggleable inventory, transparent buttons and overlays, the kept list, the 8px
    margin, action buttons moving, the HUD hidden, and a client's widened view (`grid_inventory_reserved_areas`);
  - the dock above a hotbar, a button beside the dock not lifting it, a row ending before a right-hand column that does
    not lift it, a row reaching a top-edge button overflowing, placement and a Ctrl drop nudged the shortest way
    clear, a panel too big to clear every button landing in view on the least covered spot, and the HUD hidden
    (`grid_inventory_reserved_placement`);
  - sticky docking by the landing rect, too far, the left edge between slots, a swap over a docked panel, and a second
    row (`grid_inventory_sticky_dock`);
  - Shift drops free, on a lit marker and over a docked panel (`grid_inventory_shift_free_drop`);
  - the dock laid out again at once by a HUD refresh and by the toggles' call, with a floating panel left over a button
    just moved under it (`grid_inventory_dock_hud_refresh`). The toggle overrides call the parent, which needs a real
    client, so they are compiled and linted but run only in a live check.
- **Older tests moved clear of the sticky reach:** `grid_inventory_interface`, `grid_inventory_title_drop` and
  `grid_inventory_title_overlap` dropped panels within 48px of the dock, or of an empty dock's origin, to check where a
  free landing settles. Their drops now land out of its reach, with the same rules checked.
- **Live check:** see **Combined live check** below.

**Part L2: docks and settings (2026-09-28, BYOND 516.1687).** Five new tests failed first (`partl2_red`), each at its
first assertion: no left dock laid out, no dock kept clear of another, no left marker lit, nothing remembered, and Off
still docked.
- **Rulings on the way:**
  - no list aliasing, so each dock's list is reached through `dock_list()`;
  - every non-free drop records the resulting side, swaps included, but none while Off;
  - Off is absolute;
  - the docks never overlap;
  - reach grows from real panels only, in all three docks (R1);
  - Off shows and lights nothing (R2);
  - side zones across count real panels only, R1 applied to the zones;
  - the reset verb is a true reset.
- **Results:**
  - Two iteration runs. The first, `partl2_iter1`, failed `grid_inventory_ghost_zoom` and L1's sticky "too far" case:
    empty side docks' zones were as wide as the dragged panel and took drops near the top of the view.
    `partl2_iter2`, with zones counting real panels only, passed all 109 with "Success!".
  - The GREEN run, `partl2_green`, passed 108: the upstream `monkey_business` failed on a monkey AI blackboard runtime.
    Its one rerun, `partl2_green_rerun`, passed all 109 with `clean_run.lk` reading "Success!" and no runtimes.
    DreamDaemon exited with a segfault after writing the results, as local test runs often do. The build compiled
    with zero errors and the same two warnings, DreamChecker reported no diagnostics, and `bun run tgui:tsc` passed
    with the new preference entry.
- **Covered:**
  - left and right layout below top-edge buttons, the right dock on one line beside the right-hand column, wrapping
    columns, a panel no column holds overflowing but docked, a landing rect near the left dock docking there, and
    panels put back on the bottom taking Part L1's slots (`grid_inventory_side_docks`);
  - a left column ending above the bottom dock's first panel, its last panel wrapping clear (`grid_inventory_docks_apart`);
  - a landing rect engaging the bottom and left docks at once, the one it covers most lighting
    (`grid_inventory_docks_contested`);
  - R1: an empty bottom dock not taking a tall panel 100px above its baseline, an empty right dock not taking a rect
    100px short of its line, and both taking closer ones (`grid_inventory_dock_reach`);
  - dock sides remembered across sessions by ckey, floating remembered, a free drop leaving a record, two containers
    kept apart, a reset forgetting sides and re-docking at the default, and no memory without a ckey
    (`grid_inventory_dock_memory`);
  - Off, Off to Left, between sides, Left to Off, opening under Off, and Off to Left again
    (`grid_inventory_dock_preference`);
  - the upstream preference tests, with the new preference: `preferences_implement_everything`,
    `preferences_valid_savefile_key`, `preferences_valid_main_feature_name` and
    `preferences_should_generate_icons_sanity`.
- **Live check:** see **Combined live check** below.

**Part M: menus and pins (2026-09-28, BYOND 516.1687).** Six new tests failed first (`partm_red`), each at its first
assertion: the docks touched, the right dock stood over the left, no menu opened, neither right-click opened one, and
nothing pinned.
- **Rulings on the way:**
  - the docks keep 8px apart, planned bottom, then left, then right, each later dock standing clear of the earlier
    docks' panels (Task 0, from Part L2's review);
  - the dock flows around a pinned panel, and closes up when it closes;
  - a pinned panel's title drag shows no markers and always floats at the release, moving the pin and recording no
    side;
  - pins live in the dock memory, per ckey, and the reset leaves them alone;
  - menus take their colours from the palette only, and also close on a HUD refresh and a view change;
  - Examine and Point call synchronous procs, not the queued verbs.
- **Results:**
  - The iteration run `partm_iter1` passed all 116 with "Success!". Its menu benchmark set that benchmark's budgets.
  - The GREEN run `partm_green` passed all 116 with `clean_run.lk` reading "Success!" and no runtimes. A label
    placement change followed: labels now sit on one 12px line, the line height Part I's live check measured,
    centred on their glyphs, in a box that runs to the row's end. So the final tree was built and run again.
  - That run, `partm_green2`, passed 115: the upstream `monkey_business` failed on six monkey AI blackboard runtimes,
    all inside that test. Its one rerun, `partm_green2_rerun`, passed all 116 with `clean_run.lk` reading "Success!"
    and no runtimes.
  - The builds compiled with zero errors and the same two warnings, and DreamChecker reported no diagnostics.
  - The rerun's benchmarks: the menu 0.301ms per open and close and 12.95us per hover repaint; the dock 28.43us per
    drag event, 0.885ms per marker drop and 0.574ms per marker show and hide; the reserved rects 1.093ms worked out,
    4.59us cached and 1.359ms per placement; the ghosts 5.49ms per cold refresh at 2.85x. All are within budget.
- **Covered:**
  - a left column beside the bottom dock's first panel ending 8px above it (`grid_inventory_dock_gap`);
  - in a 9-tile view, the right dock keeping clear of the left dock, its fifth panel overflowing but staying docked
    (`grid_inventory_side_docks_apart`);
  - the menu itself: rows, width, the palette in Midnight and Operative, the hover fill, the submenu beside its row and
    closing when another row is hovered, the flips at the view's corner, a pick running once, a second menu replacing
    the first, and every trigger that closes it (`grid_inventory_menu`);
  - the panel menu from the title bar, the frame and the header buttons, **Dock** ▸ **Left** docking and recording,
    **Pin** turning into **Unpin**, and **Close** (`grid_inventory_panel_menu`);
  - pins: pinning out of the dock with the others keeping their slots, closing and reopening at the pin, a reflow and
    another panel's placement leaving it, its own title drag, unpinning, and a pin beyond the view clamped when it
    opens and on a view change, the pin unchanged (`grid_inventory_pins`);
  - the item menu: the rows of a container and of a crowbar, **Put in hand**, full hands, **Open storage** and
    **Close storage**, **Examine** and **Point** through their signals, an item taken out while its menu is open, and
    the point bubble for an item nested in a held bag (`grid_inventory_item_menu`);
  - the menu benchmark (`grid_inventory_menu_benchmark`).
- **Updated:** `grid_inventory_container_toggle` now closes an open container with its item menu's **Close storage**,
  since a right-click opens the menu. The dock benchmark's comments say where its left dock now stands.
- **Live check:** see **Combined live check** below.

**Part N: Organize (2026-09-28, BYOND 516.1687).** Three new tests failed first (`partn_red`), each at its first
assertion: Put in hand did not run `attempt_pickup()`, organizing took no time, and no container was seen.
- **Rulings on the way:**
  - with the active hand empty, Put in hand is `attempt_pickup()`, and with only the other hand free it keeps its own
    path, after heavy gravity's delay and with the pickup animation (from Part M's review);
  - the dock benchmark's budgets are re-derived for its 16 panels (see **Panel dock**);
  - a repeat Organize is refused before any message;
  - the Sort button starts Organize with `INVOKE_ASYNC` and never sleeps in Click;
  - a new test takes `TEST_LONGER` only if it measures long.
- **Results:**
  - `partn_red` also failed the upstream `monkey_business` flake. Its rerun, `partn_red_rerun`, failed only the three
    new tests.
  - The first iteration run, `partn_iter1`, failed all three new tests because nothing waited. Under unit tests, the
    plain test dummy's action speed is -1, so its `do_after`s end at once. The tests now use tg's slow dummy, whose
    `do_after`s take a tenth of their time, and scale their timing checks by its action speed.
  - `partn_iter2` passed all 119 with `clean_run.lk` reading "Success!" and no runtimes. The build compiled with zero
    errors and the same two warnings, and DreamChecker reported no diagnostics.
  - `partn_iter2` stands as the GREEN run. Pol's live server was up when `partn_green` was due, so it was not launched
    beside it. Nothing but this README changed after `partn_iter2`.
  - The new tests took 0.18 s, 0.60 s and 0.54 s, so none is `TEST_LONGER`, as the ghost benchmark's 0.4 s was judged.
- **Covered:**
  - Put in hand: `attempt_pickup()` with the active hand empty, the other hand when only it is free, nothing moving
    with both full, and heavy gravity's delay for the other hand, under a forced 1.5 (`grid_inventory_put_in_hand`);
  - Organize: its time, sorting only once the wait ends, moving cancelling it with the grid unchanged, a repeat refused
    at once, a kit forced in mid-wait packed by the final sort, no change when nothing packs, and a refusal out of reach
    (`grid_inventory_organize`);
  - the button: a box in a worn backpack seen as the backpack and one on the floor as itself, Sort organizing a
    player's backpack without switching auto-sort on, and toggling auto-sort on an admin belt and a debug MOD's
    storage (`grid_inventory_organize_button`).
- **Also changed:** a menu's action rows run their actions without holding up the click (`InvokeAsync()`), since Put
  in hand can wait out heavy gravity.
- **Live check:** see **Combined live check** below.

**Combined live check (2026-09-28, Parts L1 to N).** A real-mouse takeover of a real DreamSeeker 516.1687 at 2.851x ran
nine checks in 39.6 s. All nine passed, and the desktop was restored cleanly. Each verdict comes from the server's own
reports; the menus were also printed from the client's window and cropped.
- **Sticky docking:** the admin satchel's title drag was released with its landing rect's bottom edge 30px above the
  dock, and the pointer outside every marker zone and over no panel. It docked at the slot its landing rect picks,
  144,109. On the way, the server lit that marker as soon as the rect's bottom edge came within the dock's reach.
- **Reserved areas:** after a fresh open under the full human HUD, 31 rects were reserved, the dock's first slot stood at
  144,109, 8px above the highest bottom-edge button under it, and no panel covered a button's rect grown by 8px.
- **Shift:** the belt was dragged across the backpack into marker 1's zone, which lit, and released with Shift held. It
  floated.
- **Panel menu:** a right-click on the title opened **Pin**, **Dock** and **Close** with their glyphs. The border, the
  background and the hovered row matched the panel's palette on the client's print.
- **Pins:** the pinned satchel stayed at 328,109 when pinned, when reopened, and after another panel's reflow.
- **Dock ▸ Left:** the submenu showed **Bottom** (checked), **Left**, **Right** and **Don't dock**. **Left** docked the
  belt on the left.
- **Item menu:** the box's menu had **Put in hand**, **Open storage**, **Examine** and **Point**, and the crowbar's the same
  without **Open storage**. **Put in hand** put the crowbar in a hand.
- **Organize:** a backpack of five items, jumbled server side, was organized with the button, the pointer and the body
  still. After its 2s and one more second, the grid was in the planner's layout, with auto-sort still off.
- **HUD refresh:** `show_hud()`, F12's path, called server side, moved the dock at once each time: its first slot went to
  144,80 in the reduced HUD and back to 144,109 in the standard one.
- **Not checked live:** the F12 key itself, the pop-up inventory toggle and the hotkey buttons verb; the preference's
  values mid-round and a reopen in a later session; the menus in other HUD styles and their flips at the view's edges;
  and Organize's messages, cancelling it by moving, and Put in hand under heavy gravity. Unit tests cover each of these.
- **Seen on the prints:** the menus' labels fit their rows and sit centred on their glyphs. The space in **Put in hand**
  renders narrow at this font size.

**Part O: K2 (2026-09-28, BYOND 516.1687).** K2's fallback cursor was the title bar's drop pointer, which DreamSeeker
shows over a mob.
- **Cause:** carbon mobs and cyborgs are drop zones (`mouse_drop_zone = TRUE`). While a drag is over one, DreamSeeker
  shows the dragged object's `mouse_drop_pointer` instead of its `mouse_drag_pointer`. The title bar never set one, so
  it kept BYOND's default, which draws as the 32x32 monochrome drag-copy cursor with its hotspot at 12,4: K2's
  fallback exactly.
  - One title drag of the 9x5 admin belt showed the 694x792 ghost over empty map, the drag-copy cursor over the
    player's own mob at the view's centre, then the ghost again. The panel did not move, and its pointer was the same
    resource throughout.
  - K2's release point lay over the player's mob in both failing runs, Part K's at 22:26 and the one that found the
    cause. Size and timing are ruled out.
  - In play, any title drag lost its ghost while it crossed a carbon mob, the player's own body mid-screen included.
- **Fix:** wherever the title bar's ghost is assigned, in `reposition()` and `refresh_drag_ghosts()`, it becomes the
  title bar's drop pointer as well.
- **Tests:** `grid_inventory_title_drop` checks the drop pointer after a layout, the `reposition()` path.
  `grid_inventory_ghost_zoom` checks it once a zoom change reaches the open backpack, the `refresh_drag_ghosts()`
  path. Its zoom fixture measures when the session opens, before the panel does, so the panel's first layout already
  draws the 2x ghost. The check therefore lays the panel out again at a stale 1x and lets `update_map_zoom()` bring it
  to 2x.
- **Results:**
  - The first RED run, `partO_red`, failed only the two new assertions, and the other 117 tests passed with no
    runtimes. Its zoom check still sat on the panel's first layout, though, and a mutation run without the refresh
    path's line, `partO_mutation`, passed it. With the stale layout, the same mutation failed it (`partO_mutation2`).
  - `partO_red2`, the final tests without the fix, again failed only the two new assertions, with no runtimes.
  - The GREEN run, `partO_green2`, passed all 119 with `clean_run.lk` reading "Success!" and no runtimes. The build
    compiled with zero errors and the same two warnings, and DreamChecker reported no diagnostics. An earlier run,
    `partO_green`, passed all 119 under the first zoom check.
  - The ghost benchmark, which times `refresh_drag_ghosts()`, logged 0.61 ms per warm refresh at 2.85x, against
    0.64 ms in `partO_red`.
  - **Checked live** on a fresh build with the fix, at 2.851x. In one title drag of the 9x5 admin belt, the 694x792
    ghost drew over empty map, over the player's own mob and over empty map again; before the fix, the mob showed the
    drag-copy cursor. Part K's K2 check then passed its cursor check at a release over the mob. Its landing check
    failed only because the belt's landing rect lay within the bottom dock's reach, so Part L1's sticky docking
    re-docked it where it stood. That check's release picker predates the reach.
- **Open for Pol:** item cells keep BYOND's drop cursor over a mob, since an item dragged over one may reasonably show
  it. Giving them their ghosts there too would be a two-line follow-up. Pol chose the ghosts; see **Part P** below.

**Part P: item ghosts over mobs, and Organize's bar and messages (2026-09-28, BYOND 516.1687).** Three small fixes Pol
asked for.
- **Item ghosts over mobs:** an item dragged out of a grid keeps its ghost over a drop zone such as a mob. The drag's
  source is the grid cell, which only receives drops, so dropping on a mob does nothing there, and BYOND's drop cursor
  promised an action that doesn't exist. `assign_drag_ghosts()` makes each cell's ghost its drop pointer too, and a
  cell with no draggable item has neither.
- **Organize's progress bar:** tg draws a `do_after`'s bar over its first target, so a bar over the container was off
  the map for a worn bag or a box inside one, and the organizer never saw it. `organize_grid()` now passes
  `list(user, parent)`: the bar draws over the organizer, and the container stays a target, so moving or deleting it
  still cancels. Others still see the cog over the organizer's head.
- **Messages:** the three start messages end in "..." (see **Organize and auto-sort**). The finish message keeps its
  period.
- **Results:**
  - `partP_red` failed only `grid_inventory_item_ghosts`, at its first new assertion (a cell holding an item shows its
    ghost over a drop zone), and the other 118 tests passed with no runtimes.
  - The new Organize check, that moving the backpack mid-wait cancels with the grid unchanged, is a guard. It passed
    in `partP_red`, before the change, as it must after.
  - The GREEN run, `partP_green`, passed all 119 with `clean_run.lk` reading "Success!" and no runtimes. The build
    compiled with zero errors and the same two warnings, and DreamChecker reported no diagnostics.
- **Live check:** see **Combined live check, Parts P to Q2** below.

**Part Q1: visible-pixel HUD rects, 4px margins, side catch strips and Don't dock (2026-09-28, BYOND 516.1687).**
Pol's request: boxes closer to the buttons, big panels dockable down the left side, and Don't dock respected. Three new
tests failed first (`partq1_red`, rerun once as `partq1_red_rerun` for the upstream `monkey_business` flake: 119 of
122 passed, each new test failing at its first assertion, 0 runtimes), then passed with the implementation.
- **Visible-pixel rects and the two gaps** (`grid_inventory_visible_rects`): `reserved_rects()` measures what each
  shown button draws, its icon state's and its overlays' visible pixels (`grid_inventory_button_bounds()`), and panels
  keep 4px from that (`GRID_INVENTORY_RESERVED_GAP`, 8 before). Every other gap that used the define is now
  `GRID_INVENTORY_DOCK_GAP`, 8: pinned panels, other docks' panels and the view's edges. `side_dock_edge()` splits its
  one subtraction into 4px short of a right-anchored rect and 8px in from the view's edge. Measured in
  `icons/hud/screen_midnight.dmi` (GetPixel coordinates, 1,1 at the bottom-left): "template" 1,1 to 32,32, "back" 3,3
  to 30,30, "act_drop" and "act_swap" 1,1 to 32,10, "act_resist" 1,1 to 32,15; `icons/blanks/32x32.dmi`'s "nothing"
  draws nothing. The test checks a sliver button ("act_drop") reserving rows 1 to 10 of its tile alone, an overlay of
  its own state 16px up widening that to row 26 after a HUD refresh, a "nothing" button reserving nothing, a box 3px
  above the sliver's art covering its margin while one 4px above covers none, and the dock's only panel standing at
  110, 4px above the art, where it stood at 136, 8px above the tile.
  - The test fixture switched from "back" to "template", drawn over its whole tile, so the existing tests' rects are
    unchanged and only the gap moved their numbers, each re-derived from the rules: `grid_inventory_reserved_areas` (a
    24x24 box 2px right of a button covers 48 square pixels of its 4px margin, for 4px and 96),
    `grid_inventory_reserved_placement` (the dock above a hotbar at 144,92 for 144,96, placement 4px left of a button
    at 148,200 for 144,200, and a free drop nudged clear to 258,260 for 258,264), `grid_inventory_dock_hud_refresh`
    (100 and 132 for 104 and 136, the frame with them), `grid_inventory_side_docks` (column tops at 444 for 440:
    40,316 40,204 40,116 and 224,244 on the left; the right line at 444 for 440: 268,316 340,204 340,116 and 156,244;
    the sticky wallet at 40,228 for 40,224), `grid_inventory_docks_apart` (40,340 40,252 152,316),
    `grid_inventory_docks_contested` (40,228, the left reach's overlap now 3328 from its floor at 192),
    `grid_inventory_dock_gap` (40,340 40,252 152,388), and the comments of `grid_inventory_dock_reach` and
    `grid_inventory_dock_memory`. `grid_inventory_side_docks_apart` is unchanged, its right line coming from the view's
    edge. `grid_inventory_reserved_areas`' bare action button, which has no icon state and so draws nothing, takes the
    fixture's whole-tile art to keep reserving its tile.
  - With the full human HUD, 28 rects are reserved where 32 tiles were, four buttons drawing nothing, and the dock's
    first slot is 144,83, 4px above the swap-hands button's art, where it was 144,109, 8px above its tile.
- **Catch strips** (`grid_inventory_side_strip`): a side dock's reach along the flow runs from its first column's floor
  to 48px above its column tops, and its extra slot's zone reaches that floor too; see **Panel dock**. With a backpack
  docked at 144,80, the left column's floor is 216, and a 104x200 panel whose landing rect stands low on the empty left
  strip, its left edge at 60 and its bottom at 226, docks Left, hanging from 40,504, while one 12px beyond the strip's
  reach across floats, one whose top edge is below the floor leaves the left dock alone, and a pointer at 50,230 lights
  the empty dock's only marker. The planned "picking below a column" rule was dropped after RED: `plan_side_dock()`
  keeps the extra slot in its column while the gap under the last panel is above the floor, so a rect dropped below a
  full column already picks the extra slot, and the layout wraps the panel; the test's last case stays as a guard.
  - The wider reach moved two Part E drops in existing tests, re-derived: `grid_inventory_title_drop`'s edge snap now
    uses the view's top edge, since a plain drop 8px from the left edge lands on the left dock's line and docks Left,
    and `grid_inventory_title_overlap`'s second drop lines the backpack up with the box's right edge, at 238,172, since
    a rect lined up with the box's left edge ends 12px short of the right dock's line and docks Right. So a plain drop
    whose rect comes within 48px of a side dock's line docks there wherever it is down the strip; the edge snap
    remains for free (Ctrl or Shift) drops and while docking is Off.
- **Don't dock** (`grid_inventory_dont_dock`): its own recorded side, "never"; see **Menus**, **Drops** and **Pins**.
  The test covers the record and the checked row, a merely floating panel checking nothing, a never panel's drag
  showing no markers and lighting nothing, its releases on a marker's bar and over a docked panel floating it with no
  swap, a docked panel's release over it floating and settling clear, opening floating, the record surviving a pin and
  unpin and the preference going Off and back to Bottom, Bottom in its menu replacing the record, and the layout reset
  clearing it.
- **Benchmarks** (`partq1_iter1`, all within their budgets): reserved, the full human HUD's 28 rects, 1.285ms per
  `reserved_rects()` worked out cold (1.103ms in `partq1_red_rerun` for 32 tiles; the overlays are measured now),
  4.66us per cached call and 1.315ms per `place_panel()` over them; dock, 32.44us per title drag event, 0.906ms per
  marker drop with its reflow and 0.597ms per marker show and hide; menu, 0.307ms per open and close and 13.09us per
  hover repaint; ghost, 5.27ms per cold refresh at 2.85x, 4.78ms at 1x and 0.67ms warm.
- **Results:**
  - The implementation run, `partq1_iter1`, passed 120 of 122 with 0 runtimes: the three new tests passed, and the two
    Part E drops above failed at the strips, before their re-derivation.
  - The GREEN run, `partq1_green`, passed all 122 with `clean_run.lk` reading "Success!" and no runtimes. The build
    compiled with zero errors and the same two warnings, and DreamChecker reported no diagnostics. Its benchmarks:
    reserved 1.341ms cold, 4.58us cached and 1.358ms per placement; dock 32.76us, 0.86ms and 0.611ms; menu 0.297ms and
    13.05us; ghost 5.7ms, 4.94ms and 0.65ms, all within their budgets.
- **Live check:** see **Combined live check, Parts P to Q2** below.

**Part Q2: status HUDs kept clear, Top right and Bottom right (2026-09-28, BYOND 516.1687).** Pol's answers: "Bottom
right on the buttons" and, for the screen alerts, "Always keep slots clear". Five new tests failed first (`partq2_red`,
rerun as `partq2_red2` after the empty-list dock stub was replaced by two persistent lists: 127 focused tests, 119
passed, the five new tests and the three edited ones failing at their predicted assertions, `grid_inventory_dont_dock`'s
a runtime at its row-5 click on the four-row submenu, 2 runtimes in all, `monkey_business` passing), then passed with
the implementation.
- **The four sides** (`grid_inventory_dock_sides`): the two right lists, the Dock submenu's five rows, the preference's
  five values, and a saved "Right" loading as Top right through `deserialize()`, safe with a null preferences datum.
- **Status HUDs** (`grid_inventory_status_huds`): the five alert slots reserved with no alert thrown on a standard bare
  HUD, x 476 to 508 and y 443 to 475 down to 307 to 339, none on a reduced one; a mouse-transparent info display
  reserving its tile while a transparent static button does not; an underlay widening a sliver's rect as an overlay
  does; and, from the review's finding below, a button at `EAST,CENTER` reserving the view's centre tile, 256 to 288.
  `grid_inventory_visible_rects`' blank button reserves its whole tile.
  - **Found and fixed:** tg's `screen_loc_to_offset()` puts CENTER half a tile below where BYOND draws it. The RED batch
    measured it with a scratch probe: alert 1 (`EAST-1:28,CENTER+5:27`) at 427 and `EAST,CENTER-2` at 176 by the
    helper, against 443 and 192 on screen. `grid_inventory_screen_offset()` corrects it in the module; see **Panel
    dock**. Every CENTER-anchored rect, the status icons' among them, sat 16px low from Part L1 to Q1.
- **Top right** (`grid_inventory_top_right_dock`, with a fixture HUD of a bottom-right cluster at x 384 to 512, y 32
  to 96, a status column at x 480 to 512, y 192 to 320, and the alert slots): a 104x24 panel hugs the corner at 400,480;
  104x100 panels step left of the alerts to 368,372 and 368,264; a 104x200 fourth steps past the cluster to 276,56; a
  104x300 fourth instead wraps to a second column at 256,204, 8px left of the leftmost panel before it.
- **Bottom right** (`grid_inventory_bottom_right_dock`): six 104x60 panels at `400,100 372,168 372,236 368,304 368,372
  368,440`, the first at the edge under the status column and the rest stepping left of the column and the alerts; a
  seventh wraps to 256,40; a lone 240x60 stands on the cluster at 264,100, then 8px above a backpack docked on the
  bottom, beside the status column, at 236,216; planned before Top right, a 104x60 panel at 400,100 is the floor of a
  104x120 Top right third at 372,168, and a 104x130 third wraps to 256,374 instead.
- **The split strip** (`grid_inventory_right_dock_landing`): both right docks empty, the split at 302, a rect at the
  upper right docks Top right at 368,404 and one low docks Bottom right at 372,100; a rect left of both reaches floats;
  pointers at 450,480 and 440,150 light the empty docks' only markers; with three Top right panels the split moves to
  140 and a rect just above it lights Top right's extra slot.
- **Existing tests re-derived**, each with its derivation in a comment or message: `grid_inventory_reserved_areas` and
  `grid_inventory_visible_rects` (their reserved texts gain the five slots, 540 to 572 in the 17x15 case),
  `grid_inventory_dock_reach` (the empty Top right dock's line beside the alerts is 472, so its reach starts at 424:
  drags at 274,504 and 344,504 for 306 and 376, and "top_right"), `grid_inventory_reserved_placement` (the alert slots
  end rows beside them at 472, so the fourth backpack, not the fifth, is the one under the top button; and the too-big
  panel weighs the slots' margin too, preferring 32,48 and landing at 32,32, the least over the buttons and slots),
  `grid_inventory_side_docks` and `grid_inventory_side_docks_apart` ("right" to "top_right", positions unchanged), and
  `grid_inventory_dock_benchmark` (11 side markers for three side docks).
- **Results:**
  - `partq2_iter1` passed 125 of 127 with 0 runtimes; its two failures were mine: Top right's "below the slot" floor
    filter keyed on an obstacle's top rather than where it starts, so a wrapped panel sat on the left dock's box, and
    the too-big placement case had not yet counted the alert slots. Both fixed.
  - The GREEN run, `partq2_green`, passed all 127 with `clean_run.lk` reading "Success!" and no runtimes. The build
    compiled with zero errors and the same two warnings, DreamChecker reported no diagnostics, and `bun run tgui:tsc`
    passed. Its benchmarks: reserved, with the full human HUD's 38 rects (Q1's 28 plus the alert slots, the transparent
    info displays and the blank tiles), 2.025ms cold, 5.21us cached and 2.041ms per placement, the first slot still
    144,83; dock 33.05us per drag event, 0.973ms per marker drop and 0.657ms per marker show and hide; menu 0.301ms
    and 13.06us; ghost 5.37ms, 4.9ms and 0.64ms, all within their budgets.
- **Fix 1: Bottom right's base and ceiling, by height** (Pol: "please fix the one known edge case"). Two flaws in
  `dock.dm`: `right_column_start()` stood Bottom right's first panel on the highest floor over its x-span at any
  height, so a wide panel under a left-dock panel hanging high above it was pushed out of the view and overflowed; and
  `side_column_ceiling()` took the lowest ceiling over the x-span at any height, so a bottom-dock panel *under* a Bottom
  right panel capped it: the 240x60 panel over the backpack was marked overflowing and landed at its slot only through
  `place_panel()`, and a second one stacked over it wrapped to a new column (in RED, the first panel itself ended at
  144,284 once the second was docked). The rule now: a Bottom right panel stands at the lowest height where its whole
  span is clear of the obstacles over its x-span (`right_column_base()`, `right_obstacle_blocks()`), and only what ends
  above a panel's bottom can be its ceiling (`side_column_ceiling()`'s `above`, passed by `right_slot_past()`, the extra
  slot's check and `side_slot_blocked()`, whose Bottom right test is the same interval test); ceilings carry their end.
  Two cases added to `grid_inventory_bottom_right_dock`: a second 240x60 panel stacks over the first, at 232,284 (its
  span 284 to 344 is beside the lowest alert slot as well as the status column, so its line is 472), with the first
  still at 236,216, now as docked; and under a backpack docked Left at 40,376, a 300x60 panel stands on the cluster at
  204,100 (of the bases to try, 40 and 68 are on the cluster's tiles and 512 is past the view). `partq2_fix1_red` failed
  only that test, at the stacking case's first assertion; `partq2_fix1_green` passed all 127 with "Success!", 0
  runtimes, 0 errors and the same two warnings, DreamChecker 0. Dock benchmark 32.29us per drag event, 1.04ms per
  marker drop, 0.728ms per marker show and hide, within budget.
- **Live check:** see **Combined live check, Parts P to Q2** below.

**Combined live check, Parts P to Q2 (2026-09-28).** A real-mouse takeover of a real DreamSeeker 516.1687, in a 21x15
view at 2.851x, ran nine checks in 51.1s. All nine passed, and the desktop was restored cleanly. Each verdict comes from
the server's own reports, and the prints were cropped and looked at.
- **Organize's bar (P):** mid-wait, the one progress bar's location was the body, drawn over it, and the backpack ended
  in the planner's layout.
- **Item ghost over a mob (P):** a crowbar dragged out of the backpack showed its 154x34 ghost as the cursor over empty
  map, over the player's own mob, and over empty map again.
- **Margins (Q1):** under the full HUD, 37 rects were reserved. The dock's first slot stood at 144,85, 4px above the art
  under it (81), and no panel came within 4px of a rect. The print shows the backpack just clear of the drop and swap
  buttons.
- **Big panel on the left (Q1):** the admin satchel, released with its landing rect 22px above the left column's floor
  and 20px past the line, docked Left.
- **Don't dock (Q1):** chosen in the real submenu, the belt floated with its record "never". Dragged onto the bottom
  dock's would-be marker bar, it showed no markers, lit nothing and stayed floating.
- **Top right and Bottom right (Q2):**
  - Through the real submenu, whose five rows fit, the belt docked Top right at 488,400, 4px left of the alert column
    at 668.
  - The medkit docked Bottom right at 560,124, standing on the cluster.
  - No panel came within 4px of a reserved rect, and the print shows both clear of the status icons.
- **The split strip (Q2):** it sat at 314, and drags above and below it docked Top right and Bottom right.
- **Alerts (Q2):** an alert thrown and cleared at `EAST-1:28,CENTER+5:27` (668 to 700, 443 to 475) was never covered.
  The Top right belt kept 4px from it and never moved. The test alert's art draws "ERROR" in this HUD style, which has
  no state for it.
- **HUD refresh (Q2):** in the reduced HUD, no alert slots were reserved and the right docks followed. Back in the
  standard HUD, all five were reserved again.

Not run: the full unit suite, and the checks that need a real mouse on screen (see **Drag ghosts**).

DreamSeeker captures of the pilot verified the original starting position, centered sample
art, separate parent/child panels, Midnight and Plasmafire styling, borderless
items, plain panel titles, and translucent hover/valid/invalid placement fills.
A side-by-side native capture also verified equal crowbar size in the backpack
and an ordinary nested medkit.
Later captures verified the fixed medkit row, red/green active-hand
previews, blue behind eligible container items only, green/red container hover
with the payload still visible, and stored-item drag priority. A wrapped wallet
title measured 32px high inside a 43px header, with 5px of padding on both sides.
These are controlled rendering checks, rather than full mouse-gesture playtests.
Title-drag regressions check that a drag changes nothing until release, where the
panel lands, swaps, snaps and settles, that a click never moves it, and unchanged
HUD object counts. Client-side drag feel has not been measured.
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
hover previews, panel dragging, nested transfers, several open containers,
observers, spawn-sealed kits, close/reopen, and live HUD style changes. Include
small and large views and realistic latency. Measure traffic and client rendering
there. Visual, usability, capacity/balance and performance acceptance remain
required before release.
