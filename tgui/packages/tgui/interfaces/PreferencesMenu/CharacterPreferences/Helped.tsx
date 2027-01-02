// THIS IS AN APHELION UI FILE
import { atom, useAtomValue, useSetAtom } from 'jotai';
import { type ReactNode, useEffect } from 'react';

import { type TileTarget, TileTooltip } from '../../common/TileTooltip';

/** The name under the pointer, and its help. */
const helpAtom = atom<TileTarget | null>(null);

type Props = { help?: string; children: ReactNode };

/** A setting's name, underlined when there's help to point at it for. */
export function Helped({ help, children }: Props) {
  const show = useSetAtom(helpAtom);
  // A name that's taken away from under the pointer never hears it leave.
  useEffect(
    () => () => show((last) => (last?.tile.isConnected ? last : null)),
    [help, show],
  );
  return help ? (
    <span
      className="Helped"
      onMouseEnter={({ currentTarget }) =>
        show({ tile: currentTarget, name: help })
      }
      onMouseLeave={() => show(null)}
    >
      {children}
    </span>
  ) : (
    children
  );
}

/** The one tooltip for all of them. */
export function HelpTip() {
  const target = useAtomValue(helpAtom);
  return (
    <TileTooltip target={target} placement="bottom-start" className="HelpTip" />
  );
}
