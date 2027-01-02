// THIS IS AN APHELION UI FILE
import { Icon } from 'tgui-core/components';

import { Helped } from '../Helped';
import { Switch } from '../Visuals/Switch';
import type { RowProps } from './Row';
import { save, usePicked } from './useDraft';

/** The switch the whole page hangs on, in the bar over it. */
export function ErpSwitch({ row, label, help, value, slot }: RowProps) {
  const [on, pick] = usePicked(row.id, !!value, slot);
  return (
    <div className="ErpSwitch">
      <Switch on={on} onToggle={() => pick(!on)}>
        <span>
          <Helped help={help}>{label}</Helped>
        </span>
        <b>{on ? 'On' : 'Off'}</b>
      </Switch>
    </div>
  );
}

/** The page while ERP is off: what that means, and how to turn it on. */
export function ErpIsOff() {
  return (
    <div className="ErpIsOff">
      <Icon name="heart" />
      <h3>ERP is off</h3>
      <p>
        You will not be able to interact with or see the majority of NSFW
        content on the server.
      </p>
      <button
        type="button"
        className="SettingsBlock__editor"
        onClick={() => save('master_erp_pref', true)}
      >
        Turn it on
      </button>
    </div>
  );
}
