# Garment styles

A garment style changes the sprites, colors, name, and description of an item. The item keeps its type, storage, and protection. The wearer can keep a jacket open or a hood raised during a style change.

## Add a style family

1. Add an abstract subtype of `/datum/atom_skin/garment` for the family.
2. Set `greyscale_item_path` to the default garment type.
3. Add a subtype for each preset. Give each preset a unique `preview_name` within the family.
4. For a color preset, set `greyscale_item_path` to the item type that supplies the sprites and palette. For a fixed preset, set this variable to null and specify the sprites.
5. If a design uses the current colors, set `preserve_palette` to `TRUE`.
6. Add the reskin component in `setup_reskins()` on the parent garment.
7. Set the `reskin_datum` of the loadout entry to the family type.

## Controls and hoods

If Alt-click already operates the item, use `/datum/component/reskinable_item/secondary`. Use its `adjustable_uniform` subtype for uniforms with removable accessories.

For a coat with a hood, use `/obj/item/clothing/suit/hooded/styled`. A garment with a different hood mechanism can override `get_hood_type()` on its style family.

## Sources

The [Shiptest wardrobe](../shiptest_clothing/readme.md) and [Urban clothing](../urban_clothing/readme.md) use these procedures. The two module readmes credit the source projects and artists. This module extends the reskin and loadout code from /tg/station, Nova Sector, and Meridian Rift.
