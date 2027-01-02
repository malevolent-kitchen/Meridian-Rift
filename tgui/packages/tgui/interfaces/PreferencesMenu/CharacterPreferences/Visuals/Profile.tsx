// THIS IS AN APHELION UI FILE
import { Fragment, useMemo, useState } from 'react';
import { useBackend } from 'tgui/backend';
import { Icon } from 'tgui-core/components';

import { features } from '../../preferences/features';
import { GENDERS } from '../../preferences/gender';
import { createSetPreference, type PreferencesMenuData } from '../../types';
import { useServerPrefs } from '../../useServerPrefs';
import { PreviewDirections } from '../CharacterPreview/AnatomyPreview';
import { Helped } from '../Helped';
import { GenderButton } from '../MainPage';
import { TextPopup } from '../SettingsPages/Popup';
import { rowOf } from '../SettingsPages/settings';
import type { Anatomy } from './anatomy';
import { keepDrawer } from './Drawer';
import { helpOf, Randomize } from './Field';
import { paletteOf, VisualsPalette } from './Palette';
import {
  PROFILE_FIELDS,
  ProfileEditor,
  type ProfileField,
} from './ProfileEditor';
import { Switch } from './Switch';

type ProfileProps = {
  model: Anatomy;
  onPalette: (id: string) => void;
};

/** The first sentence of a text, on one line. */
function firstSentence(text: unknown) {
  const line = String(text ?? '')
    .trim()
    .replace(/\s+/g, ' ');
  return line.match(/^.*?[.!?](?=\s|$)/)?.[0] || line;
}

/** Who the character is, under the chamber: their name and flavor text, all four sides of them, and their colours. */
export function VisualsProfile(props: ProfileProps) {
  const { model, onPalette } = props;
  const { act, data } = useBackend<PreferencesMenuData>();
  const server = useServerPrefs();
  const [editing, setEditing] = useState<ProfileField | null>(null);
  const prefs = data.character_preferences;
  const { misc, names, non_contextual: identity } = prefs;
  const flavor = server?.flavor_text as { maximum_length?: number } | undefined;
  const palette = useMemo(
    () => paletteOf(prefs, server, features, model),
    [prefs, server, model],
  );

  function field(key: ProfileField, text: unknown) {
    if (key !== 'name' && !(key in identity)) {
      return <span className="VisualsProfile__text">{String(text)}</span>;
    }
    return (
      <button
        type="button"
        className="VisualsProfile__link"
        title={`Edit ${PROFILE_FIELDS[key].toLowerCase()}`}
        onClick={() => setEditing(key)}
      >
        <span className="VisualsProfile__text">{String(text)}</span>
        <Icon name="pencil" />
      </button>
    );
  }

  return (
    <>
      <div className="console VisualsProfile">
        <div className="panel VisualsProfile__panel">
          <div className="VisualsProfile__brief">
            <div className="VisualsProfile__meta">
              {field(
                'custom_species',
                identity.custom_species ||
                  (server?.species[misc.species]?.name ?? misc.species),
              )}
              <GenderButton
                gender={misc.gender}
                handleSetGender={createSetPreference(act, 'gender')}
              >
                <button
                  type="button"
                  className="VisualsProfile__link"
                  title="Edit gender and pronouns"
                >
                  <span>{GENDERS[misc.gender].text}</span>
                  <Icon name="pencil" />
                </button>
              </GenderButton>
              {field('age', identity.age ?? '')}
            </div>
            <div className="VisualsProfile__name">
              {field('name', names[data.name_to_use])}
            </div>
            <div className="VisualsProfile__flavor">
              {field('flavor_text', PROFILE_FIELDS.flavor_text)}
            </div>
            <div className="VisualsProfile__excerpt">
              {firstSentence(identity.flavor_text) || 'No flavor text yet.'}
            </div>
          </div>
          <div className="VisualsProfile__directions" onClick={keepDrawer}>
            <PreviewDirections />
          </div>
          <div className="VisualsProfile__switches">
            {model.switches.map(([id, name]) => {
              const on = !!model.values[id];
              return (
                <Fragment key={id}>
                  <Switch
                    on={on}
                    label={`Allow ${name.toLowerCase()}`}
                    onToggle={() => createSetPreference(act, id)(!on)}
                  >
                    <Helped help={helpOf(id)}>{name}</Helped>
                  </Switch>
                  <Randomize id={id} />
                </Fragment>
              );
            })}
          </div>
        </div>
        <VisualsPalette palette={palette} onPalette={onPalette} />
      </div>
      {editing === 'flavor_text' ? (
        <div onClick={keepDrawer}>
          <TextPopup
            id={editing}
            section="Text"
            title={PROFILE_FIELDS[editing]}
            value={String(identity.flavor_text)}
            slot={data.active_slot}
            max={flavor?.maximum_length}
            placeholder={rowOf(editing).does}
            close={() => setEditing(null)}
          />
        </div>
      ) : (
        editing && (
          <ProfileEditor
            field={editing}
            initial={String(
              (editing === 'name'
                ? names[data.name_to_use]
                : identity[editing]) ?? '',
            )}
            onClose={() => setEditing(null)}
          />
        )
      )}
    </>
  );
}
