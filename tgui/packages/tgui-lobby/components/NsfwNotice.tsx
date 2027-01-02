// THIS IS AN APHELION UI FILE
import { useState } from 'react';
import { CHARACTER_VIEW_ROWS } from 'tgui/interfaces/PreferencesMenu/CharacterPreferences/SettingsPages/characterViewRows';
import type { BooleanLike } from 'tgui-core/react';
import { sendAction } from '../actions';
import { MenuButton } from './MenuButton';

export type NsfwNoticeData = {
  /** The lobby click that opened the notice. I ACKNOWLEDGE sends it again. */
  click: { action: 'ready_toggle' | 'join' | 'observe'; ctrlClick?: boolean };
  /** The checkboxes, as savefile key and whether it starts checked. */
  options: Record<string, BooleanLike>;
};

/** Warns about NSFW content before a player's first join, and asks what they want to turn on. */
export function NsfwNotice({
  notice,
  onLeave,
}: {
  notice: NsfwNoticeData;
  onLeave: () => void;
}) {
  const { action, ...click } = notice.click;
  const [choices, setChoices] = useState(() =>
    Object.fromEntries(
      Object.entries(notice.options).map(([key, on]) => [key, !!on]),
    ),
  );

  /** A checkbox. Greyed out, it looks unticked but keeps the player's choice. */
  function tick(key: string, label: string, title?: string, isOff = false) {
    return (
      <MenuButton
        key={key}
        checked={choices[key] && !isOff}
        disabled={isOff}
        title={title}
        onClick={() => setChoices({ ...choices, [key]: !choices[key] })}
      >
        {label}
      </MenuButton>
    );
  }

  return (
    <div className="container_nav nsfw-notice">
      <div className="lobby-terminal-heading">
        <span>NSFW CONTENT</span>
      </div>
      <p>
        This server has NSFW content. Before you enter, please untick anything
        from here that you don't want to see, and it will be hidden from you.
        You can change this preference at any time.
      </p>
      {tick('master_erp_pref', 'ENABLE ERP')}
      <div
        aria-labelledby="nsfw-notice-shown"
        className="nsfw-notice__shown"
        role="group"
      >
        <h3 id="nsfw-notice-shown">SPRITES ON CHARACTERS</h3>
        {CHARACTER_VIEW_ROWS.filter(({ id }) => id in choices).map(
          ({ id, label, does, under }) =>
            tick(
              id,
              label,
              does,
              !choices.master_erp_pref || (!!under && !choices[under]),
            ),
        )}
      </div>
      <div className="nsfw-notice__actions">
        <MenuButton
          className="nsfw-notice__acknowledge"
          onClick={() => sendAction(action, { ...click, nsfwChoices: choices })}
        >
          I ACKNOWLEDGE
        </MenuButton>
        <MenuButton onClick={onLeave}>LEAVE</MenuButton>
      </div>
    </div>
  );
}
