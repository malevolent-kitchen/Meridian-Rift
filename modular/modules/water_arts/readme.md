## Water arts

Module ID `WATER_ARTS`

### Playback

Call `play_water_art(caster, target, art)` from the action that resolves a hit. For example, a cast against a character or a crate can use the same call.

```dm
play_water_art(user, hit_atom, "whip")
play_water_art(user, user, "guard")
play_water_art(user, hit_turf, "spire")
```

The caller handles targeting, collision, range and gameplay. These visuals do not change health, blood volume, liquids, or movement. They sample turf centers once. Missing endpoints, different z levels and unknown art names produce no effect. Pass the actual dense object or wall for a whip rebound. Passing an open turf under a crate produces an ordinary splash.

| School | Key | Motion |
| --- | --- | --- |
| Water | `whip` | A coiled lash snaps into a crown of spray. On a dense non-mob it hits the near face and throws spray back toward the caster. |
| Water | `breaker` | A curling wave crashes and spreads sideways. |
| Water | `undertow` | Four spiraling currents close around the target's feet. |
| Water | `guard` | A rotating shell of water drains away. |
| Water | `spring` | A green lotus lifts droplets out of a pool. |
| Ice | `lance` | A snow crystal forms a lance that splinters on contact. |
| Ice | `spire` | Cracks spread under a rising fan of crystals. |
| Ice | `prison` | Ice bars close and shatter around a seal. |
| Ice | `hail` | Ice needles fall in staggered groups. |
| Ice | `halo` | A six-pointed ward fractures into shards. |
| Blood | `siphon` | Beads travel from target to caster along paired streams. |
| Blood | `strings` | Hanging cords draw tight around the target and snap. |
| Blood | `rose` | Curved thorns rise from a red pool. |
| Blood | `scythe` | A hooked blade splits into crossing cuts. |
| Blood | `pulse` | Two heartbeats send out concentric waves. |

### Timing and alignment

Both sheets play once, with 19 frames at 60 ms each. The last frame is clear. The temporary visuals expire after 1.2 seconds. For whip, breaker, lance and scythe, the hit starts at 420 ms. Siphon flows in reverse.

- [Travel](icons/travel.dmi) uses a 160 × 96 frame. Its endpoints are (32, 48) and (128, 48) from the top left. The strip scales along the cast axis from its three-tile reference length. Short and long casts change the spacing of the pixels.
- [Contact](icons/contact.dmi) uses a 96 × 96 frame centered on (48, 48). Only the whip's internal `ricochet` state turns with the incoming strike. A same-tile cast plays only the contact.
- Both pieces start together. Keep the lead-in frames on delayed impacts so they line up with the traveling art.

### Integration and credits

`tgstation.dme` includes [the playback helper](code/water_arts.dm). There are no shared defines or overrides. The pixel effects are original to this module.
