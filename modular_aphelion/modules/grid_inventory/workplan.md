# Native grid inventory

## Feasibility and direction

The current implementation provides compact native panels while preserving storage ownership and item appearance. The 56 focused grid and storage tests pass; the [README](README.md) records what was validated and what was not. Its earlier 32px, single-panel benchmark does not establish current performance with multiple panels.

Azure Peak provides a useful reference: it implements item dimensions, rotation, occupied cells, and automatic placement. Its native HUD largely displays existing sprites within larger rectangular backgrounds. Meridian uses a different storage architecture, so adapt the ideas rather than directly porting the implementation. [Azure Peak source](https://github.com/Azure-Peak/Azure-Peak/blob/9141f49dc73c491ab6d04291506cf4d87c9f8ac8/code/game/objects/items/storage/new_storage/tetris.dm#L16-L67), [HUD rendering](https://github.com/Azure-Peak/Azure-Peak/blob/9141f49dc73c491ab6d04291506cf4d87c9f8ac8/code/game/objects/items/storage/new_storage/tetris.dm#L104-L161).

The implementation started with **one opt-in backpack using the native game HUD**, rectangular items with rotation, and a mixture of existing and dedicated inventory artwork. It now covers every storage except numerically stacking bags and a cyborg's module storage; grids start at first use. Nested and unrelated containers open in separate movable panels within the same session.

## Packing and capacity

- Use a **7×4 grid of 24px cells**: 28 cells, one row over an ordinary backpack's 21 weight. The extra row pays for the survival box's honest 9-cell shell. Larger items must fit their footprints.
- Give items an optional footprint override and a `get_storage_footprint()` hook. Untuned items use these defaults:

  | Weight class | Footprint |
  |---|---|
  | Tiny | 1×1 |
  | Small | 1×2 |
  | Normal | 1×3 |
  | Bulky | 2×2 |
  | Huge | 2×3 |
  | Gigantic | 3×3 |

- Store position and orientation **on the container’s placement records**. Rotating an inventory item must not change its world direction or underlying dimensions.
- Wherever a grid is enabled, geometric fit replaces total-size and item-count capacity. Retain maximum individual size, allowed-item lists, exceptions, nesting restrictions, locks, and access checks.
- Nested containers keep their original storage owner and insertion restrictions. The [README's capacity model](README.md#capacity-model) sizes their grids: honest shells, organizers, opaque stacking bags, and vacuum-sealed kits that shrink back to natural as they empty. Incoming items try both orientations within the existing cells; a failed fit rejects insertion. Opening, refreshing or closing a panel never creates usable rows or pages.
- Ordinary click-to-store uses deterministic first-fit placement, trying both orientations. Manual placement uses the chosen cells. Existing items stay where the player put them unless the container's auto-sort toggle is on.
- Overfull kits, the coroner's roundstart kit included, spawn vacuum-sealed: a natural shell outside, an expanded grid inside that refuses new items and shrinks as they are removed.

## Native HUD and artwork

Current interaction refinement: measure wrapped titles with the native client
font, grow the header with equal vertical padding, and center its controls.
Keep measurement off the drag path. Translate panels without repeating chrome,
layer, highlight, or tooltip updates. For held and dragged items, mark eligible
visible containers blue; the hovered destination becomes green/red while the
payload remains visible without its own fill. Remove the rejection X. Retain
the existing fixed capacity, automatic rotation, and insertion restrictions.

- Extend Meridian’s [storage interface](/code/datums/storage/storage_interface.dm:1) with a grid presentation using **separate HUD objects for item displays**. Scaling, rotation, and highlights affect those displays only.
- Use a dark flat background, subtle 1px grid lines, a thin outer border, and a flat colored header with an **X**. Match all nine HUD styles and update open panels when the HUD style changes.
- Drag a panel by its titlebar. Root panels dock in a wrapping row from the usual storage spot: landing markers show where a drop docks, a drop on another panel trades places with it, Ctrl places freely, and the **Reset Inventory Layout** verb re-docks them (see the [README's panel dock](README.md#panel-dock)). Double-click a nested container to open a separate movable, closable panel. Single-click pickup is immediate; a native double-click reverses that pickup and opens the container. Preserve normal modified clicks and examination. Closing a parent also closes its descendant panels.
- Drag stored or equipped inventory items with the same placement preview. Empty cells select an exact placement; container artwork, panel headers and an open bag's inventory icon automatically place the item, rotating to fit when needed. During a drag, **Q** rotates left, **E** rotates right, and the mouse wheel rotates. Invalid moves leave the original placement intact; drops outside these targets cancel rearrangement.
- Hover with an active-hand item to preview and rotate it before clicking to place it. An automatic container target turns its footprint green when the item fits and red when it does not; no rejection X shows. A stored-item drag takes priority over the held-item preview until release.
- Show native hover tooltips with the item's name, category, description, and controls, plus valid/invalid placement previews while dragging.
- Add an inventory-appearance hook. Fit existing appearances proportionally with pixel scaling, preserving supported colors and overlays. **Do not stretch artwork or derive physical size from sprite dimensions.**
- Demonstrate dedicated inventory art with a lighter (1×1), bottle (1×2), crowbar (1×3), and first-aid kit (2×2). These establish the visual standard without requiring a complete item resprite.

Different-sized inventory sprites are workable. Matching the screenshot consistently will require some purpose-made art: enlarging a small diagonal sprite cannot supply missing detail or a better silhouette.

## Storage integration and performance

- Keep the implementation in a modular grid-storage feature, with narrow hooks in the existing [storage owner](/code/datums/storage/storage.dm:406). Numerically stacking bags and a cyborg's module storage keep their existing presentation.
- Use a small occupancy array and item-to-placement records. Validate placement on the server, including current ownership, access, bounds, and overlap.
- Maintain records through insertion, initialization, removal, deletion, and size changes—not just HUD actions. Unplaceable preloaded or forced-in contents remain accessible in a take-only overflow strip; new insertions are blocked until it is cleared.
- Preserve grid placement across closing and reopening. A per-viewer session coordinates open panels and drag input; clean up displays and signals as panels close and synchronize concurrent viewers.
- Reuse HUD displays and cached appearances. Refresh previews only when the target cell, orientation, item, or contents change. Avoid continuous inventory scans, repeated icon flattening, and exhaustive packing algorithms.

A direct placement checks only the item’s occupied cells. Automatic placement checks a bounded number of candidate positions. **Native drag events still involve server/network latency**, so smoothness needs client testing even if collision checks are cheap.

## Validation and rollout

1. **Packing tests:** bounds, overlap, rotation, fragmented space, automatic placement, invalid moves, and two viewers acting on the same item.
2. **Lifecycle tests:** preloaded contents, direct movement, deletion, stack/size changes, nesting, access loss, overflow recovery, and repeated open/close cleanup.
3. **DreamSeeker trials:** panel and item dragging, Q/E and wheel rotation with key release, immediate pickup and double-click opening, nested transfers, tooltips, artwork, live HUD style changes, different view sizes, and realistic latency.
4. **Performance measurements:** measure grid backpacks for insertion time, refresh cost, drag traffic, and retained HUD objects, including multiple panels and concurrent viewers. Keep the earlier 32px benchmark labeled historical.
5. Keep `/obj/item/storage/backpack/grid_samples` spawnable for testing the artwork samples. Visual, usability, balance, and performance acceptance remain required before release.

Current boundaries: one grid session per viewer with any number of nested or unrelated panels, inventory-only sprite changes, rectangular footprints, and existing stack semantics. Irregular shapes remain out of scope, and numerically stacking bags and a cyborg's module storage keep their own interfaces.
