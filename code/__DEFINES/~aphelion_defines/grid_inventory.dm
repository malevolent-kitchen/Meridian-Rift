/// Largest grid a storage derives from its capacity. Explicit profiles may be larger.
#define GRID_INVENTORY_MAX_CELLS 60
/// Largest grid that admin and debug storage grows to; see grid_expands_to_fit.
#define GRID_INVENTORY_EXPANDING_MAX_CELLS 144
/// Widest grid that admin and debug storage grows to; see grid_expands_to_fit.
#define GRID_INVENTORY_EXPANDING_MAX_WIDTH 12
/// Rows in a backpack's 7x4 grid. Every natural shell that fits in a backpack must fit this.
#define GRID_INVENTORY_BACKPACK_HEIGHT 4
/// Search steps auto-sort may spend on its exact fallback before giving up.
#define GRID_INVENTORY_SORT_BUDGET 2000
/// Narrowest panel, in grid columns. A narrower grid sits centred in a panel this wide.
#define GRID_INVENTORY_MIN_PANEL_COLUMNS 4
/// How far a dock landing marker's hit zone reaches past its gap where its row has no docked panel on that side, and
/// above the top row's tallest panel, in pixels. See /datum/grid_inventory_session/proc/show_dock_markers().
#define GRID_INVENTORY_DOCK_SNAP_DISTANCE 48
/// Most runtime-generated icons whose visible bounds stay cached; see grid_inventory_visible_bounds(). Real files have
/// no limit, since the game's files bound them.
#define GRID_INVENTORY_RUNTIME_ICON_CACHE_SIZE 256
/// Most title measurements GLOB.grid_inventory_titles keeps; see /datum/storage_interface/grid/proc/measure_title().
#define GRID_INVENTORY_TITLE_CACHE_SIZE 512
/// Most drag ghosts each ghost cache keeps, GLOB.grid_inventory_item_ghosts and GLOB.grid_inventory_panel_ghosts alike.
/// Every new map zoom makes new ghosts, so a client that keeps resizing its map would otherwise grow them all round. A
/// trimmed ghost is made again, in about 0.2 ms, the next time a panel needs it.
#define GRID_INVENTORY_GHOST_CACHE_SIZE 8192
/// How many times more a covered title bar counts than a covered body when a panel is placed; see
/// /datum/grid_inventory_session/proc/placement_cost().
#define GRID_INVENTORY_TITLE_OVERLAP_WEIGHT 8
/// Largest drag ghost, in screen pixels on either side. A ghost drawn at the client's zoom that would pass it shrinks to
/// fit; see grid_inventory_panel_drag_geometry() and grid_inventory_item_ghost_icon().
#define GRID_INVENTORY_GHOST_MAX_SIZE 1024
/// Shortest time between two measurements of a client's map zoom; see
/// /datum/grid_inventory_session/proc/measure_map_zoom().
#define GRID_INVENTORY_ZOOM_INTERVAL (2 SECONDS)
/// How far panels keep from what the HUD's buttons draw, in pixels: every reserved rect grows this much on each side;
/// see /datum/grid_inventory_session/proc/reserved_rects().
#define GRID_INVENTORY_RESERVED_GAP 4
/// How far the docks keep from everything but the HUD's buttons, in pixels: the view's edges, pinned panels and the
/// panels of the docks planned before them; see /datum/grid_inventory_session/proc/plan_dock(), plan_left_dock() and
/// plan_right_dock().
#define GRID_INVENTORY_DOCK_GAP 8
/// Narrowest right-click menu, in pixels; see /datum/grid_inventory_session/proc/open_menu().
#define GRID_INVENTORY_MENU_MIN_WIDTH 96
/// Pixels a right-click menu allows each character of a label: a fixed estimate of the maptext font's advance.
#define GRID_INVENTORY_MENU_CHAR_WIDTH 6
/// Height of a right-click menu's rows, in pixels.
#define GRID_INVENTORY_MENU_ROW_HEIGHT 18
/// How long organizing a grid takes before counting its items; see grid_inventory_organize_time().
#define GRID_INVENTORY_ORGANIZE_BASE (1 SECONDS)
/// How much longer organizing a grid takes for each item in it.
#define GRID_INVENTORY_ORGANIZE_PER_ITEM (0.2 SECONDS)
/// The longest organizing a grid takes, however many items it holds.
#define GRID_INVENTORY_ORGANIZE_MAX (6 SECONDS)
