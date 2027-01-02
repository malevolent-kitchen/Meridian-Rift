// THIS IS AN APHELION UI FILE
import { useSetAtom } from 'jotai';
import { useBackend } from 'tgui/backend';
import { Dropdown } from 'tgui-core/components';

import { CharacterPreview } from '../CharacterPreview';
import { PreviewLightsButton } from '../CharacterPreview/lights';
import { turnPreview } from '../CharacterPreview/turn';
import { Key } from '../Visuals/PreviewControls';
import type { LoadoutData } from './catalogue';

/** The character in what's chosen. */
export function Portrait() {
  const { act, data } = useBackend<LoadoutData>();
  const turn = useSetAtom(turnPreview);

  return (
    <div className="LoadoutRoom__portrait">
      <CharacterPreview width="100%" height="100%" />
      <span className="brk c-tl" />
      <span className="brk c-tr" />
      <div className="LoadoutRoom__shownIn" title="What to show them in">
        <Dropdown
          color="transparent"
          width="100%"
          menuWidth="160px"
          over
          selected={data.preview_selection}
          options={data.preview_options}
          onSelected={(name) =>
            act('update_preview', { updated_preview: name })
          }
        />
      </div>
      <div className="LoadoutRoom__keys">
        <Key
          icon="briefcase"
          title="Job clothes"
          selected={!!data.job_clothes}
          tooltipPosition="left"
          onClick={() => act('toggle_job_clothes')}
        />
        <Key
          icon="rotate-left"
          title="Turn left"
          tooltipPosition="left"
          onClick={() => turn(true)}
        />
        <Key
          icon="rotate-right"
          title="Turn right"
          tooltipPosition="left"
          onClick={() => turn(false)}
        />
        <PreviewLightsButton color="transparent" tooltipPosition="top" />
      </div>
    </div>
  );
}
