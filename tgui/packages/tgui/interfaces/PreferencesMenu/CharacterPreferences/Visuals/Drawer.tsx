// THIS IS AN APHELION UI FILE
import type { MouseEvent, ReactNode } from 'react';
import { Icon } from 'tgui-core/components';

import { Helped } from '../Helped';

/** For what is used while the drawer is open: a click on it isn't one outside. */
export const keepDrawer = (event: MouseEvent) => event.stopPropagation();

type DrawerProps = {
  /** What it's for, over its title. */
  section: string;
  title: string;
  help?: string;
  /** Goes back to the parts that can be added. */
  back?: () => void;
  close: () => void;
  children: ReactNode;
};

/** The panel over the right of the chamber, in the look of the Augments page's lists. */
export function Drawer(props: DrawerProps) {
  const { section, title, help, back, close, children } = props;
  return (
    <div
      className="fly Visuals__drawer"
      role="dialog"
      aria-label={`${section}: ${title}`}
      onClick={keepDrawer}
    >
      <div className="fly-in">
        {back && (
          <button type="button" className="Visuals__back" onClick={back}>
            <Icon name="arrow-left" /> All parts
          </button>
        )}
        <div className="fly-hd">
          <div className="fly-k">{section}</div>
          <div className="fly-t">
            <Helped help={help}>{title}</Helped>
          </div>
          <button
            type="button"
            className="x"
            aria-label="Close"
            onClick={close}
          >
            <Icon name="xmark" />
          </button>
        </div>
        {children}
      </div>
    </div>
  );
}

type SearchProps = {
  placeholder: string;
  onSearch: (query: string) => void;
};

export function DrawerSearch({ placeholder, onSearch }: SearchProps) {
  return (
    <label className="fly-s">
      <Icon name="search" />
      <input
        type="search"
        autoFocus
        placeholder={placeholder}
        aria-label={placeholder}
        onChange={(event) => onSearch(event.target.value.trim())}
      />
    </label>
  );
}
