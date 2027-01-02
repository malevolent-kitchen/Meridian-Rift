// THIS IS AN APHELION UI FILE
import type { ReactNode } from 'react';
import { Icon } from 'tgui-core/components';

/** Why what's pointed at can't be picked, or put back. */
export function Reason(props: { children: ReactNode }) {
  return (
    <p className="TraitReadout__reason">
      <Icon name="lock" />
      {props.children}
    </p>
  );
}
