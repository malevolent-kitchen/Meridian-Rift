# Encumbrance

Humans slow down when they carry more than their strength allows. This is a companion to the
[grid inventory pilot](../grid_inventory/README.md). Honest grid shells stop nesting from adding
space; encumbrance limits the total, which also covers pockets, belts and bags carried in hand.

**Off by default.** Enable the `ENCUMBRANCE` config flag. The unit tests turn it on themselves.

## Weight

`/obj/item/proc/get_carry_weight()` returns the item's own weight plus everything stored inside it, recursively.
Containers therefore cannot hide weight.
- **Default table** by weight class: Tiny 0.5, Small 1, Normal 2, Bulky 4, Huge 6, Gigantic 10
  (`GLOB.carry_weight_by_class`).
- **Overrides** use the `carry_weight` var:
  - 0.05 (`CARRY_WEIGHT_NEGLIGIBLE`): pills and patches, cigarettes, rolling papers, matches, paper, photos,
    trading cards, stickers, crayons, dice, cash, coins, holochips and balloons.
  - 0.1 (`CARRY_WEIGHT_TRACE`): ammo casings, light bulbs and tubes, and seeds.
  - 1: ore and sheet stacks. Stacks otherwise grow a weight class as they fill.

## What counts

`/mob/living/proc/get_carried_weight()` sums held items, pockets, suit storage, belt and back, each with its
contents. Worn clothing and accessories count only for what they store, since armour already pays through its
own slowdown.

## Capacity and tiers

- **Capacity:** `get_carry_capacity()` is `get_strength() × CARRY_CAPACITY_PER_STRENGTH`, which is 60 at the
  default strength of 10. `get_strength()` is a **stub** returning `STRENGTH_DEFAULT` until a strength stat exists.
- **Tiers:** above 100%, 125%, 150% and 200% of capacity, the slowdown is 0.25, 0.5, 1 and 2. Pickups are never
  refused.
- **Exceptions:**
  - The slowdown is suspended while pulling a mob, which has its own drag slowdown.
  - `TRAIT_STURDY_FRAME` scales the slowdown by 0.2, as it does for equipment slowdown.
  - Zero gravity ignores it, because the modifier is blacklisted while `FLOATING`.
- **Feedback:** over capacity, the `weaken` alert shows load and tier. The Status tab always shows
  "Load: X / Y" while the flag is on.

`/datum/component/encumbrance` is attached to every human. It recalculates once per tick after equip, unequip,
weight-class changes, pulls, sturdy-frame changes, and any change inside nested storage the mob carries
(`COMSIG_LIVING_CARRIED_LOAD_CHANGED`).

## Tuning and status

- The heaviest roundstart job, the roboticist, carries 32 of 60 (focused run, 2026-09-25).
- All tunables are defines in `code/__DEFINES/~aphelion_defines/encumbrance.dm`.
- Not playtested. Check the ramp, alert and Status line in game before enabling the flag on a live server.
