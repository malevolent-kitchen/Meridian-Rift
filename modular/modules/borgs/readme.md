https://github.com/Skyrat-SS13/Skyrat-tg/pull/127

## Title: borgs

MODULE ID: BORGS

### Description:

Condenses modular borg skins, items, upgrades and buffs to one folder for sanity's sake

### TG Proc Changes:

- `modular/modules/borgs/` includes the former altborgs content.
- `code/modules/mob/living/silicon/robot/robot_model.dm` defines the upstream robot models.

### Modular overrides

- `/mob/living/silicon/robot/Destroy()` puts held modules away before the model is deleted.
- `modular/overrides/code/modules/research/techweb/nodes/cyborg_nodes.dm` adds designs to the
  `borg_utility`, `borg_engi` and `borg_medical` research nodes.

### Included files that are not contained in this module:

- `code/modules/unit_tests/_unit_tests.dm` includes `~nova/cyborg_shapeshifter.dm` to test
  chameleon projectors when a cyborg is deleted, changes model or has two of them.

### Credits:

Gandalf2k15 - Porting & refactoring
Azarak - porting
DuffCreeper - Code, Spriting
Zergspower - Refactoring
