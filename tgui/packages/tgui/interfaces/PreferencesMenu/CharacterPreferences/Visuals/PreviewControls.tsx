// THIS IS AN APHELION UI FILE
import { useSetAtom } from 'jotai';
import { memo } from 'react';
import { useBackend } from 'tgui/backend';
import { Button, Dropdown } from 'tgui-core/components';
import { shallowDiffers } from 'tgui-core/react';
import { isAnythingRandom } from '../../randomization';
import type { PreferencesMenuData } from '../../types';
import { usePreferencesData } from '../../usePreferencesData';
import { useRandomToggleState } from '../../useRandomToggleState';
import { useServerPrefs } from '../../useServerPrefs';
import { PreviewLightsButton } from '../CharacterPreview/lights';
import { turnPreview } from '../CharacterPreview/turn';
import { keepDrawer } from './Drawer';

/** The previews with a button of their own: its icon and what it's called. */
const SHORTCUTS = [
  ['Job', 'briefcase', 'Preview in job clothes'],
  ['Loadout', 'shirt', 'Preview in loadout'],
  ['Underwear', 'tg-zaphelion-underwear', 'Preview in underwear'],
  ['Naked', 'tg-zaphelion-underwear-slash', 'Preview without underwear'],
] as const;

/** Under the figure: what it's shown in, its turns, the dice, its backdrop and its lights. */
export function PreviewControls() {
  const { data } = useBackend<PreferencesMenuData>();
  return (
    <div
      className="PreviewControls"
      role="group"
      aria-label="Character preview"
      onClick={keepDrawer}
    >
      <PreviewModes
        options={data.preview_options}
        current={data.preview_selection}
      />
      <PreviewTools
        backdrop={data.character_preferences.misc.background_state}
      />
    </div>
  );
}

type KeyProps = {
  icon: string;
  title: string;
  selected?: boolean;
  disabled?: boolean;
  tooltipPosition?: 'top' | 'left';
  onClick: () => void;
};

/** A transparent button, so no theme draws its own over the stage's. */
export function Key(props: KeyProps) {
  const { icon, title, selected, disabled, onClick } = props;
  return (
    <Button
      color="transparent"
      icon={icon}
      selected={selected}
      aria-label={title}
      aria-pressed={selected}
      disabled={disabled}
      tooltip={title}
      tooltipPosition={props.tooltipPosition ?? 'top'}
      onClick={onClick}
    />
  );
}

type ModesProps = {
  options: string[];
  current: string;
};

// The options come as a new list with every update.
const PreviewModes = memo(
  function PreviewModes({ options, current }: ModesProps) {
    const { act } = useBackend();
    const shortcuts = SHORTCUTS.filter(([name]) => options.includes(name));
    const others = options.filter(
      (option) => !shortcuts.some(([name]) => name === option),
    );

    function preview(name: string) {
      if (name !== current) {
        act('update_preview', { updated_preview: name });
      }
    }

    return (
      <div className="PreviewControls__group">
        {shortcuts.map(([name, icon, title]) => (
          <Key
            key={name}
            icon={icon}
            title={title}
            selected={name === current}
            onClick={() => preview(name)}
          />
        ))}
        {others.length > 0 && (
          <div title="More previews">
            <Dropdown
              className={
                others.includes(current) ? 'Button--selected' : undefined
              }
              color="transparent"
              icon="chevron-up"
              iconOnly
              over
              width="20px"
              menuWidth="220px"
              selected={current}
              options={others}
              onSelected={preview}
            />
          </div>
        )}
      </div>
    );
  },
  (last, next) =>
    last.current === next.current &&
    !shallowDiffers(last.options, next.options),
);

/** Puts the dice on every setting, to pick what's random, and rolls them. */
function Dice() {
  const { act } = useBackend();
  const { character_preferences } = usePreferencesData();
  const [asked, setAsked] = useRandomToggleState();
  const title = 'Randomize everything set to random';
  if (!asked) {
    return (
      <div className="PreviewControls__group">
        <Key icon="dice" title={title} onClick={() => setAsked(true)} />
      </div>
    );
  }
  const some = isAnythingRandom(character_preferences);
  return (
    <div className="PreviewControls__group">
      <Key
        icon="check"
        title={
          some
            ? title
            : 'Nothing is set to random yet. Use the dice beside each setting.'
        }
        selected
        disabled={!some}
        onClick={() => act('randomize_character')}
      />
      <Key
        icon="xmark"
        title="Put the dice away"
        onClick={() => setAsked(false)}
      />
    </div>
  );
}

const PreviewTools = memo(function PreviewTools({
  backdrop,
}: {
  backdrop: string;
}) {
  const { act } = useBackend();
  const turn = useSetAtom(turnPreview);
  const backdrops = useServerPrefs()?.background_state?.choices ?? [];
  return (
    <>
      <div className="PreviewControls__group">
        <Key
          icon="rotate-left"
          title="Rotate counterclockwise"
          onClick={() => turn(true)}
        />
        <Key
          icon="rotate-right"
          title="Rotate clockwise"
          onClick={() => turn(false)}
        />
      </div>
      <Dice />
      <div className="PreviewControls__group">
        <div title={`Preview background · ${backdrop}`}>
          <Dropdown
            color="transparent"
            icon="image"
            iconOnly
            over
            width="34px"
            menuWidth="176px"
            selected={backdrop}
            options={backdrops}
            onSelected={(name) => {
              if (name !== backdrop) {
                act('update_background', { new_background: name });
              }
            }}
          />
        </div>
        <PreviewLightsButton color="transparent" tooltipPosition="top" />
      </div>
    </>
  );
});
