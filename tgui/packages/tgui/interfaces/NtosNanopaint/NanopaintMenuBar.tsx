import { type Dispatch, type SetStateAction, useState } from 'react';
import { sendAct as act } from 'tgui/events/act';
import { MenuBar } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { useSpriteEditorHistory } from '../common/SpriteEditor/useSpriteEditorHotkeys'; // @mod ADDITION

type NanopaintMenuBarProps = {
  undoHistory: string[];
  redoHistory: string[];
  workspaceOpen: BooleanLike;
  galleryBusy: BooleanLike; // @mod ADDITION - Art Galaxy.
  zoom: number;
  maxZoom: number;
  minZoom: number;
  setZoom: Dispatch<SetStateAction<number>>;
};

export const NanopaintMenuBar = (props: NanopaintMenuBarProps) => {
  const history = useSpriteEditorHistory(); // @mod ADDITION
  const {
    undoHistory,
    redoHistory,
    workspaceOpen,
    galleryBusy, // @mod ADDITION - Art Galaxy.
    zoom,
    minZoom,
    maxZoom,
    setZoom,
  } = props;
  const [openOnHover, setOpenOnHover] = useState(false);
  const [openMenuBar, setOpenMenuBar] = useState<string | null>(null);
  // Adds the key using the value
  const getMenuItemProps = (
    value: string,
    displayText: string,
    action: () => void,
  ) => {
    return {
      // key: value, // @mod REMOVAL
      value,
      displayText,
      onClick: (_value) => {
        setOpenOnHover(false);
        setOpenMenuBar(null);
        action();
      },
    };
  };
  const dropdownProps = {
    openOnHover,
    setOpenOnHover,
    openMenuBar,
    setOpenMenuBar,
  };
  return (
    <MenuBar>
      <MenuBar.Dropdown
        entry="file"
        openWidth="22rem"
        display="File"
        {...dropdownProps}
      >
        <MenuBar.Dropdown.MenuItem
          {...getMenuItemProps('new', 'New', () => act('newDialog'))}
        />
        <MenuBar.Dropdown.MenuItem
          {...getMenuItemProps('open', 'Open', () => act('openDialog'))}
        />
        {/* @mod ADDITION START - Canvas Size. */}
        <MenuBar.Dropdown.MenuItem
          {...getMenuItemProps('resize', 'Canvas Size', () =>
            act('resizeDialog'),
          )}
          disabled={!workspaceOpen}
        />
        {/* @mod ADDITION END */}
        <MenuBar.Dropdown.MenuItem
          {...getMenuItemProps('save', 'Save', () => act('save'))}
          disabled={!workspaceOpen}
        />
        <MenuBar.Dropdown.MenuItem
          {...getMenuItemProps('saveAs', 'Save As', () => act('saveAsDialog'))}
          disabled={!workspaceOpen}
        />
        {/* @mod ADDITION START - Art Galaxy. */}
        <MenuBar.Dropdown.MenuItem
          {...getMenuItemProps('galleryOpen', 'Open from Art Galaxy', () =>
            act('galleryOpenDialog'),
          )}
        />
        <MenuBar.Dropdown.MenuItem
          {...getMenuItemProps('gallery', 'Save to Art Galaxy', () =>
            act('galleryDialog'),
          )}
          disabled={!workspaceOpen || !!galleryBusy}
        />
        {/* @mod ADDITION END */}
      </MenuBar.Dropdown>
      <MenuBar.Dropdown
        entry="edit"
        openWidth="22rem"
        display="Edit"
        disabled={!workspaceOpen}
        {...dropdownProps}
      >
        <MenuBar.Dropdown.MenuItem
          {...getMenuItemProps(
            'undo',
            `Undo${undoHistory.length > 0 ? ` ${undoHistory[0]}` : ''}`,
            () => history('undo'), // @mod WAS: () => act('spriteEditorCommand', { command: 'undo' }),
          )}
          disabled={undoHistory.length === 0}
        />
        <MenuBar.Dropdown.MenuItem
          {...getMenuItemProps(
            'redo',
            `Redo${undoHistory.length > 0 ? ` ${redoHistory[0]}` : ''}`,
            () => history('redo'), // @mod WAS: () => act('spriteEditorCommand', { command: 'redo' }),
          )}
          disabled={redoHistory.length === 0}
        />
      </MenuBar.Dropdown>
      <MenuBar.Dropdown
        entry="view"
        openWidth="22rem"
        display="View"
        {...dropdownProps}
      >
        <MenuBar.Dropdown.MenuItem
          disabled={!workspaceOpen || zoom === maxZoom}
          {...getMenuItemProps('zoomIn', 'Zoom In', () => setZoom(zoom + 1))}
        />
        <MenuBar.Dropdown.MenuItem
          disabled={!workspaceOpen || zoom === minZoom}
          {...getMenuItemProps('zoomOut', 'Zoom Out', () => setZoom(zoom - 1))}
        />
      </MenuBar.Dropdown>
    </MenuBar>
  );
};
