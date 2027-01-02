// THIS IS AN APHELION UI FILE
import type { ReactNode } from 'react';
import { useBackend } from 'tgui/backend';
import { Icon } from 'tgui-core/components';

import type { PreferencesMenuData, PreviewFrames } from '../../types';

type Props = {
  scale: number;
  /** Where the top of the character's tile goes, in pixels. */
  top: number;
  /** What goes over it. */
  children?: ReactNode;
};

/** The character's face, cut from the drawing every tab shows. */
export function Portrait({ scale, top, children }: Props) {
  const { data } = useBackend<PreferencesMenuData>();
  const drawing = data.character_preview;
  if (drawing?.slot !== data.active_slot) {
    return (
      <div className="SettingsPortrait" aria-hidden="true">
        <Icon name="user" />
      </div>
    );
  }
  return (
    <div className="SettingsPortrait" aria-hidden="true">
      <Facing drawing={drawing} dir="south" scale={scale} top={top} />
      {children}
    </div>
  );
}

type FacingProps = {
  drawing: PreviewFrames;
  dir: 'south' | 'north';
  scale: number;
  /** Where the top of the character's tile goes, in pixels. */
  top: number;
};

/** One facing of the character, in the middle of what it's in. */
export function Facing({ drawing, dir, scale, top }: FacingProps) {
  const left = drawing.frames[dir];
  const middle = left + drawing.x + 16;
  const above = drawing.height - drawing.y - 32;
  return (
    <img
      alt=""
      src={drawing.image}
      style={{
        left: `calc(50% - ${middle * scale}px)`,
        top: top - above * scale,
        scale,
        // Only this facing.
        clipPath: `inset(0 calc(100% - ${left + drawing.width}px) 0 ${left}px)`,
      }}
    />
  );
}
