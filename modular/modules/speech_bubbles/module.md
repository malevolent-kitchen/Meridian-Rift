## Speech bubbles

Module ID: SPEECH_BUBBLES

### Description:

Players can pick their character's speech bubble on the Voice page of character setup. Everyone sees it while the
character types. Players who have runechat off also see it when the character speaks.

The pick is a `bubble_icon_override` component on the character. It replaces the bubble from the character's organs,
such as a slime's core. A bubble from something they wear goes over it, and so does the one for signing. "Species
default" adds no component.

#### Adding a bubble

`icons/speech_bubbles.dmi` has the bubbles that are not in tg's `icons/mob/effects/talk.dmi`.

1. Draw four 64x64 icon states. The bubble goes to the right of the head, with its tail at the lower left, like tg's.
2. Name each state after the bubble, with a number at the end: `0` for typing, `1` for a question, `2` for a shout and
   `3` for thinking.
3. Add the bubble's name to `init_possible_values()` in `code/speech_bubble.dm`.
4. If the page needs to show another name, add it in `compile_constant_data()`.

#### The Voice page

The page plays the four states in turn, from icons that the player's client already has. The server only sends each
bubble's icon file and frame times. If Windows is set to show less motion, the page only shows the first state.

### TG Proc/File Changes:

- `code/modules/tgui_input/say_modal/typing.dm`: `create_typing_indicator()` and `create_thinking_indicator()` look up
  the bubble's icon file
- `code/modules/mob/living/living_say.dm`: the bubble on speech does too
- `code/datums/components/sign_language.dm`: the character gets their own bubble back when they stop signing

### Modular Overrides:

- `/datum/preference_middleware/character_preview/add_preview_answer()`: adds `species_bubble`, the bubble that the
  preview's organs give it

### Defines:

- N/A

### Included files that are not contained in this module:

- `tgui/packages/tgui/interfaces/PreferencesMenu/CharacterPreferences/SettingsPages/Speech.tsx`, `turns.ts`
- `code/modules/unit_tests/~nova/speech_bubbles.dm`

### Credits:

`icons/speech_bubbles.dmi` is CC-BY-SA 3.0.

Dog is Meridian Rift's own. So are Diona and Spider, after the idea of the ones by YoungThugSS14 and PixelTheKermit. The
others come from [Wolfgate](https://github.com/VanguardControl/Wolfgate), with these changes:

- Cat, Fox, Vox, Lizard, Mouse and Shark are redrawn.
- The rest are moved to our side of the head. All of those except Moth and Pal are mirrored.
- Goblin and Feather have a new "?" and "!".
- Goblin and Gingerbread have light and shade.

The artists of the Wolfgate bubbles, by file:

- `Effects/speech.rsi`: Moth by PuroSlavKing, Lizard by AmalgoMyte, Gingerbread by YoungThugSS14, Glitch (xenoborg) by
  Samuka-c, Feather (resomi) by Huaqas, and Vox, all in the style of
  [tgstation](https://github.com/tgstation/tgstation/commit/c6e3401f2e7e1e55c57060cdf956a98ef1fefc24)'s
- `_DV/Effects/speech.rsi`: Cat (felinid) by Adrian16199, Mouse (rodentia) by portfiend, and Beetle (chitinid) and Shark
  (feroxi), for which it names no artist
- `_NF/Effects/speech.rsi`: Goblin by ErhardSteinhauer, Pal from tgstation, edited by Whatstone
- `_WG/Species/Effects/speech.rsi`: Fox (vulpkanin) by Cabin_keeper, from
  [space-station-14](https://github.com/space-wizards/space-station-14/commit/241764b23c)
