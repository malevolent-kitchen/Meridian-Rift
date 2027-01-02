// THIS IS AN APHELION UI FILE
import type { MouseEvent, ReactNode } from 'react';

/** A single plain-text nav link, styled via the .menu_button family of classes in styles/main.scss. */
export function MenuButton({
  onClick,
  newPoll,
  disabled,
  readout,
  iconState,
  assetMap,
  className,
  checked,
  title,
  children,
}: {
  onClick?: (event: MouseEvent<HTMLButtonElement>) => void;
  /** Flashes the button and adds arrow glyphs either side, used for "new poll available". */
  newPoll?: boolean;
  /** Inert - no hover/click behavior. Used for the latejoin queue counter and asset-gated buttons. */
  disabled?: boolean;
  /** A status readout rather than a temporarily unavailable action. */
  readout?: boolean;
  /** Optional PNG icon (e.g. "ready", "join_game") shown before the label, looked up in assetMap. */
  iconState?: string;
  assetMap?: Record<string, string>;
  className?: string;
  /** Makes the button a checkbox, with the box in front of the label. */
  checked?: boolean;
  /** Shows while the pointer is on it. */
  title?: string;
  children: ReactNode;
}) {
  const isTick = checked !== undefined;

  const classes = ['menu_button'];
  if (newPoll) classes.push('menu_newpoll');
  if (disabled && !isTick) classes.push('info_display');
  if (className) classes.push(className);
  if (readout) classes.push('menu_readout');

  const iconUrl = iconState ? assetMap?.[`${iconState}.png`] : undefined;

  return (
    <button
      role={isTick ? 'checkbox' : undefined}
      aria-checked={checked}
      className={classes.join(' ')}
      disabled={disabled}
      onClick={onClick}
      title={title}
      type="button"
    >
      {!!iconUrl && <img className="menu_button__icon" src={iconUrl} alt="" />}
      {isTick && (
        <span aria-hidden="true" className={checked ? 'checked' : 'unchecked'}>
          {checked ? '☑' : '☐'}
        </span>
      )}
      {children}
    </button>
  );
}
