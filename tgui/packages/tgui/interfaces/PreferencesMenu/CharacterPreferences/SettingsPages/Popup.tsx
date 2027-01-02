// THIS IS AN APHELION UI FILE
import { type ReactNode, useEffect } from 'react';
import { classes } from 'tgui-core/react';

import type { FeatureChoicedServerData } from '../../preferences/features/base';
import { Drawer } from '../Visuals/Drawer';
import { Randomize } from '../Visuals/Field';
import { useDraft, usePicked } from './useDraft';

type PopupProps = {
  section: string;
  title: string;
  isWide?: boolean;
  close: () => void;
  children: ReactNode;
};

/** A box over the page. Escape, its × and a click beside it close it. */
function Popup({ section, title, isWide, close, children }: PopupProps) {
  useEffect(() => {
    function onKeyDown(event: KeyboardEvent) {
      if (event.key === 'Escape') {
        event.stopPropagation();
        close();
      }
    }
    // Before the window's own keys.
    window.addEventListener('keydown', onKeyDown, true);
    return () => window.removeEventListener('keydown', onKeyDown, true);
  }, [close]);

  return (
    <div
      className={classes(['SettingsPopup', isWide && 'SettingsPopup--wide'])}
      onMouseDown={(event) => {
        if (event.target === event.currentTarget) {
          close();
        }
      }}
    >
      <Drawer section={section} title={title} close={close}>
        {children}
      </Drawer>
    </div>
  );
}

type TextProps = {
  id: string;
  section: string;
  title: string;
  value: string;
  draft?: string;
  slot: number;
  max?: number;
  placeholder?: string;
  close: () => void;
};

/** Room for a whole text. */
export function TextPopup(props: TextProps) {
  const { section, title, max, placeholder, close } = props;
  const { text, type, commit } = useDraft(props);
  return (
    <Popup isWide section={section} title={title} close={close}>
      <textarea
        autoFocus
        className="SettingsText"
        aria-label={title}
        value={text}
        maxLength={max}
        placeholder={placeholder}
        onChange={(event) => type(event.target.value)}
        onBlur={commit}
      />
      <div className="SettingsPopup__count">
        {text.length} / {max}
      </div>
    </Popup>
  );
}

type PictureProps = {
  id: string;
  title: string;
  value: string;
  slot: number;
  choices?: FeatureChoicedServerData;
  close: () => void;
};

/** Every choice of a setting that's a picture. */
export function PicturePopup(props: PictureProps) {
  const { id, title, value, slot, choices, close } = props;
  const [picked, pick] = usePicked(id, value, slot);
  return (
    <Popup section="AI" title={title} close={close}>
      <div className="SettingsPictures">
        {choices?.choices.map((choice) => (
          <button
            type="button"
            key={choice}
            className="SettingsPictures__choice"
            aria-pressed={choice === picked}
            onClick={() => pick(choice)}
          >
            <Picture choice={choice} choices={choices} />
            <span className="SettingsPictures__name">{choice}</span>
          </button>
        ))}
      </div>
      <div className="Visuals__tools">
        <Randomize id={id} />
      </div>
    </Popup>
  );
}

type OneProps = { choice: string; choices?: FeatureChoicedServerData };

export function Picture({ choice, choices }: OneProps) {
  return (
    <span className="SettingsPicture" aria-hidden="true">
      <i className={classes(['preferences32x32', choices?.icons?.[choice]])} />
    </span>
  );
}
