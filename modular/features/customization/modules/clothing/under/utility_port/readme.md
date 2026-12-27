## Title: Utility Port

MODULE ID: utility_port

### Description:

Ports several outfits from citbase, with the highlight being Utility Uniforms: dark-grey jumpsuits with departmental markings, with the same stats as the department's default jumpsuit.
It also ports:
Other "utility" uniforms such as a gas/chemical hazard uniform;
Japanese and Victorian costumes;
Two short dresses;
Several departmental/head-of-staff berets;
All items are avaliable through either the Loadout, Vendors, or Both.

PART 2!
Ports the rest of what I was given with the utility uniforms, namely the Suits that go with all the previously added outfits. Also tweaks some of the previously added items (i.e., making the gas/chemical haz-uniform actually acidproof)

### TG Proc/File Changes:

To show items in vendors:

- code/modules/vending/autodrobe.dm
- code/modules/vending/clothesmate.dm
- code/modules/vending/wardrobes.dm

### Defines:

- N/A

### Shared sprites

To add digitigrade variants:

- modular/overrides/icons/mob/human/species/misc/digitigrade.dmi
- The category-specific `*_digi.dmi` sheets under `modular/resources/icons/mob/clothing/under/`

### Included files that are not contained in this module:

Modifications to:

- modular/features/loadouts/loadout_items/loadout_datum_heads.dm
- modular/features/loadouts/loadout_items/under/
- modular/resources/icons/mob/clothing/uniform.dmi
- modular/resources/icons/obj/clothing/uniforms.dmi

### Credits:

Orion_the_Fox, with help from SarmentiCampbell
Sprites taken from https://github.com/Citadel-Station-13/Citadel-Station-13/pull/13475
