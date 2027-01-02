// THIS IS AN APHELION UI FILE
import { useEffect } from 'react';
import { useBackend } from 'tgui/backend';

import { LoadoutModifyDimmer } from '../loadout/ModifyPanel';
import type { ChosenItem } from './Selected';

type Props = {
  pick: ChosenItem;
  close: () => void;
};

/** What can be changed about a chosen item, in a box over the page. */
export function ItemOptions({ pick, close }: Props) {
  const { act } = useBackend();

  function dismiss() {
    close();
    act('close_greyscale_menu');
  }

  useEffect(() => {
    function onKey(event: KeyboardEvent) {
      if (event.key === 'Escape') {
        dismiss();
      }
    }
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  });

  return (
    <div
      className="LoadoutRoom__options"
      onClick={(event) => {
        if (!(event.target as Element).closest('.Dimmer__inner')) {
          dismiss();
        }
      }}
    >
      <LoadoutModifyDimmer
        modifyItemDimmer={{ ...pick.item, buttons: pick.buttons }}
        setModifyItemDimmer={close}
      />
    </div>
  );
}
