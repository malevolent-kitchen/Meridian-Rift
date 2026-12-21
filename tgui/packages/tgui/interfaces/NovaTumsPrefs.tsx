// THIS IS A NOVA SECTOR UI FILE
import { type ComponentProps, memo, useCallback } from 'react';
import {
  Button,
  ColorBox,
  Dropdown,
  LabeledList,
  NoticeBox,
  Section,
  Slider,
  Stack,
  Tooltip,
} from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { useBackend } from '../backend';
import { Window } from '../layouts';

type NovaTumsPrefsData = {
  tab: 'local' | 'character' | 'global';
  slot: number;
  name: string;
  color: string;
  use_skintone: BooleanLike;
  hide_with_uniform: BooleanLike;
  color_with_uniform: BooleanLike;
  layer_mode: string;
  sizemod: number;
  sizemod_nutrition: number;
  sizemod_audio: number;
  allow_sound_groans: BooleanLike;
  allow_sound_gurgles: BooleanLike;
  allow_sound_move_creaks: BooleanLike;
  allow_sound_move_sloshes: BooleanLike;
  radius: number;
  sprite_size: number;
  sprite_limit: number;
  nutrition?: number;
  modifier: { minimum: number; maximum: number; step: number };
  maxsize: number;
  base_size_max: number;
  base_size_cosmetic: number;
  base_size_full: number;
  base_size_stuffed: number;
  pred_options: string[];
  pred_mode: string;
  guest_radius: number;
  endo_size: number;
  has_belly: BooleanLike;
  prey_options: string[];
  prey_mode: string;
  helper: string | null;
  layer_options: string[];
  global_belly_visibility: BooleanLike;
  global_maxsize: number;
  global_sound_groans: BooleanLike;
  global_sound_gurgles: BooleanLike;
  global_sound_move_creaks: BooleanLike;
  global_sound_move_sloshes: BooleanLike;
};

type SettingsProps = {
  data: NovaTumsPrefsData;
  change: (key: string, value?: number | string) => void;
};

// Pair each sound the wearer can make with the independent viewer preference.
const SOUNDS = [
  {
    label: 'Full Groans',
    wearer: 'allow_sound_groans',
    wearerKey: 'erp_bellyquirk_sound_groans',
    viewer: 'global_sound_groans',
    viewerKey: 'erp_belly_sound_groans',
    tooltip:
      'Groans play at intervals when full. Fullness includes full and stuffed size, guests and excess nutrition.',
  },
  {
    label: 'Stuffed Gurgles',
    wearer: 'allow_sound_gurgles',
    wearerKey: 'erp_bellyquirk_sound_gurgles',
    viewer: 'global_sound_gurgles',
    viewerKey: 'erp_belly_sound_gurgles',
    tooltip:
      'Gurgles play at intervals when stuffed. Stuffed size includes the base setting and excess nutrition.',
  },
  {
    label: 'Movement Creaks',
    wearer: 'allow_sound_move_creaks',
    wearerKey: 'erp_bellyquirk_sound_move_creaks',
    viewer: 'global_sound_move_creaks',
    viewerKey: 'erp_belly_sound_move_creaks',
    tooltip:
      'Creaks play when moving while full. Fullness includes full and stuffed size, guests and excess nutrition.',
  },
  {
    label: 'Movement Sloshes',
    wearer: 'allow_sound_move_sloshes',
    wearerKey: 'erp_bellyquirk_sound_move_sloshes',
    viewer: 'global_sound_move_sloshes',
    viewerKey: 'erp_belly_sound_move_sloshes',
    tooltip:
      'Sloshes play when moving while stuffed. Stuffed size includes the base setting and excess nutrition.',
  },
] as const;

const SoundSettings = ({ data, change }: SettingsProps) => {
  const viewer = data.tab === 'global';
  return (
    <LabeledList>
      {SOUNDS.map((sound) => (
        <LabeledList.Item key={sound.label} label={`Allow ${sound.label}`}>
          <Button.Checkbox
            checked={data[viewer ? sound.viewer : sound.wearer]}
            fluid
            onClick={() => change(viewer ? sound.viewerKey : sound.wearerKey)}
            tooltip={sound.tooltip}
          >
            {`Allow ${viewer ? 'hearing' : 'emitting'} ${sound.label.toLowerCase()}?`}
          </Button.Checkbox>
        </LabeledList.Item>
      ))}
    </LabeledList>
  );
};

type SizeSliderProps = Pick<
  ComponentProps<typeof Slider>,
  'maxValue' | 'step' | 'unit' | 'value'
> & {
  label: string;
  tooltip: string;
  setting: string;
  change: SettingsProps['change'];
};

const SizeSlider = memo(
  ({
    label,
    setting,
    change,
    tooltip,
    step = 1,
    ...slider
  }: SizeSliderProps) => (
    <LabeledList.Item label={label}>
      <Tooltip content={tooltip}>
        <Slider
          my={1}
          minValue={0}
          step={step}
          onChange={(_, value) => change(setting, value)}
          {...slider}
        />
      </Tooltip>
    </LabeledList.Item>
  ),
);

export const NovaTumsPrefs = () => {
  const { act, data } = useBackend<NovaTumsPrefsData>();
  const { tab, slot, helper } = data;
  const change = useCallback<SettingsProps['change']>(
    (key, value) => act('change', { tab, slot, helper, key, value }),
    [act, tab, slot, helper],
  );
  const title =
    tab === 'global'
      ? 'Global belly prefs'
      : `${tab === 'local' ? 'Local' : 'Character'} belly prefs: ${data.name}`;
  const selectTab = (tab: NovaTumsPrefsData['tab']) => act('setTab', { tab });

  return (
    <Window title={title} width={920} height={780}>
      <Window.Content>
        <Stack vertical fill>
          <Stack.Item>
            <Stack>
              <Stack.Item grow>
                <Button
                  fluid
                  textAlign="center"
                  onClick={() => selectTab('local')}
                  disabled={!data.helper}
                  selected={data.tab === 'local'}
                >
                  Local Prefs
                </Button>
              </Stack.Item>
              <Stack.Item grow>
                <Button
                  fluid
                  textAlign="center"
                  onClick={() => selectTab('character')}
                  selected={data.tab === 'character'}
                >
                  Character Prefs
                </Button>
              </Stack.Item>
              <Stack.Item grow>
                <Button
                  fluid
                  textAlign="center"
                  onClick={() => selectTab('global')}
                  selected={data.tab === 'global'}
                >
                  Global Prefs
                </Button>
              </Stack.Item>
            </Stack>
          </Stack.Item>
          <Stack.Item grow>
            {data.tab === 'global' ? (
              <NovaTumsPrefsGlobal data={data} change={change} />
            ) : (
              <NovaTumsPrefsCharacter
                data={data}
                change={change}
                editCharacter={() => selectTab('character')}
              />
            )}
          </Stack.Item>
        </Stack>
      </Window.Content>
    </Window>
  );
};

const NovaTumsPrefsCharacter = ({
  data,
  change,
  editCharacter,
}: SettingsProps & { editCharacter: () => void }) => {
  return (
    <Section fill scrollable>
      {data.tab === 'local' && (
        <NoticeBox danger>
          Local changes apply only to your current body for this round.
        </NoticeBox>
      )}
      {!!data.has_belly && <NovaTumsPrefsBelly data={data} change={change} />}
      {!data.has_belly && (
        <NoticeBox>
          Endosoma settings - ignore if you're not into nomming/being nommed!
        </NoticeBox>
      )}
      <LabeledList>
        <LabeledList.Item label="Prey Mode">
          {data.tab === 'local' ? (
            <Button fluid onClick={editCharacter}>
              {data.prey_mode} (edit in Character Prefs)
            </Button>
          ) : (
            <Tooltip
              content="This choice is saved for this character. Never also
              releases you immediately. Query asks first. Always consents
              automatically."
            >
              <Dropdown
                options={data.prey_options}
                selected={data.prey_mode}
                onSelected={(choice) => change('erp_belly_vore_prey', choice)}
                width="100%"
              />
            </Tooltip>
          )}
        </LabeledList.Item>
      </LabeledList>
    </Section>
  );
};

const NovaTumsPrefsBelly = ({ data, change }: SettingsProps) => {
  return (
    <>
      <NoticeBox>Belly sprite color & variant selection</NoticeBox>
      <LabeledList>
        <LabeledList.Item label="Main Sprite Color">
          <Button
            onClick={() => change('erp_bellyquirk_color')}
            tooltip="Brings up a color picker to change the main sprite color."
          >
            <Stack align="center" fill>
              <Stack.Item>
                <ColorBox color={data.color} />
              </Stack.Item>
              <Stack.Item>Change</Stack.Item>
            </Stack>
          </Button>
        </LabeledList.Item>
        <LabeledList.Item label="Use Skintone">
          <Button.Checkbox
            checked={data.use_skintone}
            fluid
            onClick={() => change('erp_bellyquirk_skintone')}
            tooltip="The skintone sprite palette matches up with skintone
              parts; humans, felinids, et al.  You can use a distinct color
              from your selected skintone while the palette is active!"
          >
            Use the skintone sprite palette?
          </Button.Checkbox>
        </LabeledList.Item>
        <LabeledList.Item label="Hide with Uniform">
          <Button.Checkbox
            checked={data.hide_with_uniform}
            fluid
            onClick={() => change('erp_bellyquirk_hide_with_uniform')}
            tooltip="Hides your belly if you're wearing a uniform or suit that
            would hide your torso.  Not always reliable due to inconsistent
            bitflag application across undersuits!"
          >
            Hide belly with uniform?
          </Button.Checkbox>
        </LabeledList.Item>
        <LabeledList.Item label="Color with Uniform">
          <Button.Checkbox
            checked={data.color_with_uniform}
            fluid
            onClick={() => change('erp_bellyquirk_color_with_uniform')}
            tooltip="Tries to color your belly to match your equipped
            undersuit.  This won't always be reliable- not all uniforms provide
            colors for fallback generation!"
          >
            Color belly with uniform?
          </Button.Checkbox>
        </LabeledList.Item>
        <LabeledList.Item label="Layer Mode">
          <Tooltip content="Adjusts belly layering order.">
            <Dropdown
              options={data.layer_options}
              selected={data.layer_mode}
              onSelected={(choice) =>
                change('erp_bellyquirk_layer_mode', choice)
              }
              width="100%"
            />
          </Tooltip>
        </LabeledList.Item>
      </LabeledList>
      <NoticeBox>
        Base cosmetic sizes: sprite size of {data.radius}/{data.sprite_limit} (
        {data.sprite_size}/{data.maxsize} clamped) or {data.nutrition ?? 'N/A'}{' '}
        nutrition.
      </NoticeBox>
      <LabeledList>
        <SizeSlider
          label="Max Sprite Size"
          tooltip="Caps the size of your own belly. Each viewer can set a lower limit for what they see."
          value={data.maxsize}
          maxValue={data.sprite_limit}
          unit="u"
          setting="erp_bellyquirk_maxsize"
          change={change}
        />
        <SizeSlider
          label="Base Size"
          tooltip="Adds visual size without affecting sounds. Base, full and stuffed sizes add together. Larger sprites take more volume to grow."
          value={data.base_size_cosmetic}
          maxValue={data.base_size_max}
          unit="u^3"
          setting="erp_bellyquirk_size_base"
          change={change}
        />
        <SizeSlider
          label="Full Size"
          tooltip="Adds size and fullness. Fullness can produce groans and movement creaks when enabled."
          value={data.base_size_full}
          maxValue={data.base_size_max}
          unit="u^3"
          setting="erp_bellyquirk_size_full"
          change={change}
        />
        <SizeSlider
          label="Stuffed Size"
          tooltip="Adds size and fullness. Stuffed size can also produce gurgles and movement sloshes when enabled."
          value={data.base_size_stuffed}
          maxValue={data.base_size_max}
          unit="u^3"
          setting="erp_bellyquirk_size_stuffed"
          change={change}
        />
      </LabeledList>
      <NoticeBox>Size Modifiers</NoticeBox>
      <LabeledList>
        <SizeSlider
          label="Visual Size Modifier"
          tooltip="Scales all contributions to sprite size, including nutrition. Set this to zero to hide the sprite."
          step={data.modifier.step}
          value={data.sizemod}
          maxValue={data.modifier.maximum}
          unit="x"
          setting="erp_bellyquirk_sizemod"
          change={change}
        />
        <SizeSlider
          label="Sound Size Modifier"
          tooltip="Scales the intensity of belly sounds independently of sprite size. Set this to zero to silence them."
          step={data.modifier.step}
          value={data.sizemod_audio}
          maxValue={data.modifier.maximum}
          unit="x"
          setting="erp_bellyquirk_sizemod_audio"
          change={change}
        />
        <SizeSlider
          label="Nutrition Size Modifier"
          tooltip="Scales the contribution from nutrition and stomach contents. Set this to zero to control size manually."
          step={data.modifier.step}
          value={data.sizemod_nutrition}
          maxValue={data.modifier.maximum}
          unit="x"
          setting="erp_bellyquirk_sizemod_nutrition"
          change={change}
        />
      </LabeledList>
      <NoticeBox>
        Belly sound toggles - these affect what sounds your belly can make,
        distinct from what sounds you're opted into hearing (see Global Prefs)
      </NoticeBox>
      <SoundSettings data={data} change={change} />
      <NoticeBox>
        Endosoma settings - ignore if you're not into nomming/being nommed!
      </NoticeBox>
      <LabeledList>
        <LabeledList.Item label="Pred Mode">
          <Tooltip
            content="Setting your active mode to Never releases all guests.
            Query asks first. Always skips your own prompt. The other player
            still controls their consent."
          >
            <Dropdown
              options={data.pred_options}
              selected={data.pred_mode}
              onSelected={(choice) => change('erp_bellyquirk_pred', choice)}
              width="100%"
            />
          </Tooltip>
        </LabeledList.Item>
        <SizeSlider
          label={`Default new guest size (sprite size ${data.guest_radius})`}
          tooltip="Sets the initial size of each new guest. You can adjust individual guests in the in-game belly settings."
          value={data.endo_size}
          maxValue={data.base_size_max}
          unit="u^3"
          setting="erp_bellyquirk_size_endo"
          change={change}
        />
      </LabeledList>
    </>
  );
};

const NovaTumsPrefsGlobal = ({ data, change }: SettingsProps) => {
  return (
    <Section fill scrollable>
      <NoticeBox>
        Belly sprite visibility - these affect what you can see.
      </NoticeBox>
      <LabeledList>
        <LabeledList.Item label="Global Belly Visibility">
          <Button.Checkbox
            checked={data.global_belly_visibility}
            fluid
            onClick={() => change('erp_belly_base')}
            tooltip="Shows or hides belly sprites on your screen. Other
            players choose their own visibility and sound settings."
          >
            Allow seeing bellies at all?
          </Button.Checkbox>
        </LabeledList.Item>
        <SizeSlider
          label="Max Sprite Size"
          tooltip="Limits the size of sprites on your screen, including your own. A zero limit hides all belly sprites."
          value={data.global_maxsize}
          maxValue={data.sprite_limit}
          unit="u"
          setting="erp_belly_maxsize"
          change={change}
        />
      </LabeledList>
      <NoticeBox>
        Belly sound toggles - these affect what your client actually can hear.
      </NoticeBox>
      <SoundSettings data={data} change={change} />
    </Section>
  );
};
