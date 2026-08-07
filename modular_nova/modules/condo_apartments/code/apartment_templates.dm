/// Whether this condo template can be bought/sold as a persistent player apartment through the Real Estate PDA app.
/datum/map_template/condo/var/purchasable = FALSE

/// Credit cost of a fresh, undecorated copy of this template, and the floor for any resale listing of an owned instance of it.
/datum/map_template/condo/var/base_price = 0

/// Whether this template is sized and built for a district block's 15x15 slot - referenced by a district's own
/// interior_template_keys_by_room_type, never player-chosen the way purchasable templates are.
/datum/map_template/condo/var/district_interior = FALSE

/// Which way this template's own entrance faces as authored - only consulted for a square district_interior
/// template ("templates that are rotatable should be square"), ignored otherwise.
/datum/map_template/condo/var/default_entrance_dir = SOUTH

// Curated starter set: modest, housing-appropriate templates. keep_cached_map avoids re-parsing the .dmm from
// disk on every owner re-entry. The remaining 13 existing condo templates are intentionally left unpurchasable;
// add more over time.

/datum/map_template/condo/alleyway
	purchasable = TRUE
	base_price = 3000
	keep_cached_map = TRUE

/datum/map_template/condo/apartment
	purchasable = TRUE
	base_price = 100
	keep_cached_map = TRUE

/datum/map_template/condo/blueshift_dorms_four
	purchasable = TRUE
	base_price = 3500
	keep_cached_map = TRUE

/datum/map_template/condo/ouroboros_dorms_four
	purchasable = TRUE
	base_price = 3500
	keep_cached_map = TRUE

/datum/map_template/condo/snowglobe_dorms_four
	purchasable = TRUE
	base_price = 3500
	keep_cached_map = TRUE

/datum/map_template/condo/serenity_cabin_four
	purchasable = TRUE
	base_price = 4000
	keep_cached_map = TRUE

/datum/map_template/condo/snowy_cabin
	purchasable = TRUE
	base_price = 4000
	keep_cached_map = TRUE

/datum/map_template/condo/cabin_woods
	purchasable = TRUE
	base_price = 4500
	keep_cached_map = TRUE

/datum/map_template/condo/deepspace_pod
	purchasable = TRUE
	base_price = 4500
	keep_cached_map = TRUE

/datum/map_template/condo/gm_condo
	purchasable = TRUE
	base_price = 5500
	keep_cached_map = TRUE

/datum/map_template/condo/beach_condo
	purchasable = TRUE
	base_price = 6000
	keep_cached_map = TRUE

/datum/map_template/condo/ocean_view
	purchasable = TRUE
	base_price = 6000
	keep_cached_map = TRUE

/datum/map_template/condo/deepspace_ship
	purchasable = TRUE
	base_price = 7000
	keep_cached_map = TRUE

/datum/map_template/condo/lodge_pool
	purchasable = TRUE
	base_price = 6500
	keep_cached_map = TRUE

/datum/map_template/condo/manor_hall
	purchasable = TRUE
	base_price = 7500
	keep_cached_map = TRUE
