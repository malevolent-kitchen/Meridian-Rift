// THIS IS AN APHELION UI FILE
import { useState } from 'react';
import { DmIcon } from 'tgui-core/components';

import { useServerPrefs } from '../../useServerPrefs';
import { RowKey } from './Row';

/** The ways to face, in BYOND's numbers. Each is a quarter turn clockwise from the last. */
const FACINGS = [2, 8, 1, 4];

/** One of a list, by a number that may have gone past either end. */
const at = <T,>(list: T[], index: number) =>
  list[((index % list.length) + list.length) % list.length];

/** The stock cyborgs, one at a time on a turntable. The player's own looks are made in the editor. */
export function Chassis() {
  const models = Object.entries(
    useServerPrefs()?.cyborg_character?.chassis ?? {},
  );
  const [model, setModel] = useState(0);
  const [turn, setTurn] = useState(0);
  if (!models.length) {
    return null;
  }

  const [name, { icon, icon_state }] = at(models, model);
  return (
    <div className="SettingsChassis">
      <DmIcon
        icon={icon}
        icon_state={icon_state}
        direction={at(FACINGS, turn)}
        width="128px"
        height="128px"
      />
      <RowKey
        icon="chevron-left"
        label="Previous model"
        onClick={() => setModel(model - 1)}
      />
      <b>{name}</b>
      <RowKey
        icon="chevron-right"
        label="Next model"
        onClick={() => setModel(model + 1)}
      />
      <RowKey
        icon="rotate-left"
        label="Turn it counterclockwise"
        onClick={() => setTurn(turn - 1)}
      />
      <RowKey
        icon="rotate-right"
        label="Turn it clockwise"
        onClick={() => setTurn(turn + 1)}
      />
    </div>
  );
}
