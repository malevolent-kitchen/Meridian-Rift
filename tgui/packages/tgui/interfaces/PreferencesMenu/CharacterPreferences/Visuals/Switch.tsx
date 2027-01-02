// THIS IS AN APHELION UI FILE
import type { ReactNode } from 'react';

type Props = {
  on: boolean;
  onToggle: () => void;
  disabled?: boolean;
  /** What it does, said in full, where its name leaves that out. */
  label?: string;
  children: ReactNode;
};

/** An on and off key, with its name beside it. */
export function Switch({ on, onToggle, disabled, label, children }: Props) {
  return (
    <button
      type="button"
      className="Visuals__switch"
      aria-label={label}
      aria-pressed={on}
      disabled={disabled}
      onClick={onToggle}
    >
      <i />
      {children}
    </button>
  );
}
