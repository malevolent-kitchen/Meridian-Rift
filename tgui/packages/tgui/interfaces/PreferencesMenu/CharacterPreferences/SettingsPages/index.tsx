// THIS IS AN APHELION UI FILE
import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { useBackend } from 'tgui/backend';

import type { FeatureChoicedServerData } from '../../preferences/features/base';
import { useRandomizing } from '../../randomization';
import type { PreferencesMenuData } from '../../types';
import { useServerPrefs } from '../../useServerPrefs';
import { Blocks } from './FormPage';
import { ErpIsOff, ErpSwitch } from './Heart';
import { helpFor } from './help';
import { PicturePopup, TextPopup } from './Popup';
import { limitsOf, type Opened, type RowProps } from './Row';
import {
  DIRECTORY_SWITCH,
  ERP_SWITCH,
  type PageName,
  type SettingRow,
} from './rows';
import { blocksOf, firstName, rowOf, settingsOf } from './settings';
import { Writing } from './Writing';

/** What the voice types are called here. The server's names stay what's saved. */
const VOICE_TYPES = {
  'Text-to-speech': 'Text to Speech (TTS)',
  'Vocal Barks': 'Bark',
  None: 'None',
};

type Props = {
  page: PageName;
  /** The setting the search or a link in chat went to, a new one each time. */
  found?: { id: string };
};

/** A page of settings that aren't on the body. */
export function SettingsPage({ page, found }: Props) {
  const { data } = useBackend<PreferencesMenuData>();
  const server = useServerPrefs();
  const randomizing = useRandomizing();
  const [opened, setOpened] = useState<Opened | null>(null);
  const sheet = useRef<HTMLDivElement>(null);

  const { character_preferences: prefs, active_slot: slot } = data;
  const settings = useMemo(
    () => settingsOf({ character_preferences: prefs }, server, randomizing),
    [prefs, server, randomizing],
  );
  const { values } = settings;
  const name = firstName(String(values.real_name));
  const species =
    server?.species[prefs.misc.species]?.name ?? prefs.misc.species;

  useEffect(() => {
    setOpened(null);
  }, [page, slot, found]);

  useEffect(() => {
    const row = sheet.current?.querySelector<HTMLElement>(
      `[data-setting="${found?.id}"]`,
    );
    if (sheet.current && row) {
      const at = row.getBoundingClientRect();
      const around = sheet.current.getBoundingClientRect();
      sheet.current.scrollTop += at.top - around.top - around.height / 3;
      // Found again, it lights up again. That takes a layout without the class.
      row.classList.remove('SettingRow--lit');
      void row.offsetWidth;
      row.classList.add('SettingRow--lit');
    }
  }, [found, page]);

  const voiceTypes = useVoiceTypes(
    limitsOf('voice_type', server) as FeatureChoicedServerData | undefined,
    'tts_blip_base' in values,
    values.voice_type,
  );

  const propsOf = useCallback(
    (row: SettingRow): RowProps => ({
      row,
      label: row.label.replace('{name}', name),
      help: helpFor(row, values),
      value: values[row.id],
      limits: row.id === 'voice_type' ? voiceTypes : limitsOf(row.id, server),
      // Left blank, a species is called what it is.
      placeholder: row.id === 'custom_species' ? species : row.placeholder,
      slot,
      onOpen: setOpened,
      lit: found?.id === row.id,
      isOff: !!row.under && !values[row.under],
      byWheel: page === 'voice',
    }),
    [page, name, values, voiceTypes, server, species, slot, found],
  );
  const blocks = useMemo(() => blocksOf(page, settings), [page, settings]);
  const openedRow = opened && propsOf(rowOf(opened.id));
  const heartIsOff = page === 'heart' && !settings.erp;

  return (
    <>
      {page === 'heart' && <ErpSwitch {...propsOf(ERP_SWITCH)} />}
      <div className={`SettingsPages SettingsPages--${page}`}>
        {page === 'writing' ? (
          <Writing
            sections={blocks[0].columns[0]}
            propsOf={propsOf}
            hasDirectory={DIRECTORY_SWITCH.id in values}
            found={found}
          />
        ) : (
          // Each page starts at its top.
          <div key={page} className="SettingsSheet">
            <div ref={sheet} className="SettingsSheet__scroll">
              {heartIsOff ? (
                <ErpIsOff />
              ) : (
                <Blocks blocks={blocks} propsOf={propsOf} />
              )}
            </div>
          </div>
        )}
      </div>
      {openedRow &&
        (openedRow.row.look === 'picture' ? (
          <PicturePopup
            id={opened.id}
            title={openedRow.label}
            value={String(openedRow.value)}
            slot={slot}
            choices={openedRow.limits as FeatureChoicedServerData | undefined}
            close={() => setOpened(null)}
          />
        ) : (
          <TextPopup
            id={opened.id}
            section="Text"
            title={openedRow.row.fullName ?? openedRow.label}
            value={String(openedRow.value)}
            draft={opened.text}
            slot={slot}
            max={openedRow.limits?.maximum_length}
            placeholder={openedRow.row.does}
            close={() => setOpened(null)}
          />
        ))}
    </>
  );
}

/** The voice types on offer. One that can't play is only there while it's the one picked. */
function useVoiceTypes(
  types: FeatureChoicedServerData | undefined,
  ttsIsUp: boolean,
  picked: unknown,
) {
  return useMemo(
    () =>
      types && {
        choices: types.choices.filter(
          (type) => ttsIsUp || type !== 'Text-to-speech' || type === picked,
        ),
        display_names: VOICE_TYPES,
      },
    [types, ttsIsUp, picked],
  );
}
