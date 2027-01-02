// THIS IS AN APHELION UI FILE
import { useEffect, useRef, useState } from 'react';
import { useBackend } from 'tgui/backend';
import { removeAllSkiplines } from 'tgui/interfaces/TextInputModal';
import { Icon } from 'tgui-core/components';
import { useConfirm } from '../useConfirm';
import { type LoadoutData, loadoutId } from './catalogue';

/** What the server takes: loadouts per character, and letters in a name. */
const MAX_PRESETS = 12;
const MAX_NAME = 24;
/** Every character has this one, and it keeps its name. */
const DEFAULT = 'Default';

/** The character's loadouts: one to wear, and keys to name, add and delete them. */
export function Presets() {
  const { act, data } = useBackend<LoadoutData>();
  const { loadout_index: current, loadout_lists } =
    data.character_preferences.misc;
  const presets = loadout_lists.loadouts;
  const [naming, setNaming] = useState<'add' | 'rename' | null>(null);
  const [asking, remove] = useConfirm(loadoutId(data), () =>
    act('remove_loadout_preset'),
  );
  const full = presets.length >= MAX_PRESETS;
  const fixed = current === DEFAULT;

  return (
    <div className="LoadoutRoom__presets">
      {naming ? (
        <PresetName
          name={naming === 'rename' ? current : ''}
          taken={presets}
          onName={(name) => act(`${naming}_loadout_preset`, { name })}
          close={() => setNaming(null)}
        />
      ) : (
        <PresetList presets={presets} current={current} />
      )}
      <button
        type="button"
        className="LoadoutRoom__key"
        aria-label="Rename this loadout"
        title={
          fixed ? 'The default loadout keeps its name' : 'Rename this loadout'
        }
        disabled={fixed}
        onClick={() => setNaming('rename')}
      >
        <Icon name="pen" />
      </button>
      <button
        type="button"
        className="LoadoutRoom__key"
        aria-label="Add a loadout"
        title={
          full
            ? `You have all ${MAX_PRESETS} loadouts`
            : `Add an empty loadout (${presets.length} of ${MAX_PRESETS})`
        }
        disabled={full}
        onClick={() => setNaming('add')}
      >
        <Icon name="plus" />
      </button>
      <button
        type="button"
        className="LoadoutRoom__key LoadoutRoom__key--delete"
        data-asking={asking || undefined}
        aria-label={asking ? 'Click again to delete' : 'Delete this loadout'}
        title={
          fixed
            ? "The default loadout can't be deleted"
            : 'Delete this loadout. Click twice to confirm'
        }
        disabled={fixed}
        onClick={remove}
      >
        <Icon name={asking ? 'check' : 'trash'} />
      </button>
    </div>
  );
}

type ListProps = {
  presets: string[];
  current: string;
};

function PresetList({ presets, current }: ListProps) {
  const { act } = useBackend();
  const [open, setOpen] = useState(false);
  const box = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (!open) {
      return;
    }
    function onKey(event: KeyboardEvent) {
      if (event.key === 'Escape') {
        setOpen(false);
      }
    }
    function onPress(event: PointerEvent) {
      if (!box.current!.contains(event.target as Node)) {
        setOpen(false);
      }
    }
    window.addEventListener('keydown', onKey);
    document.addEventListener('pointerdown', onPress, true);
    return () => {
      window.removeEventListener('keydown', onKey);
      document.removeEventListener('pointerdown', onPress, true);
    };
  }, [open]);

  return (
    <div className="LoadoutRoom__preset" ref={box}>
      <button
        type="button"
        className="LoadoutRoom__presetKey"
        aria-haspopup="listbox"
        aria-expanded={open}
        onClick={() => setOpen(!open)}
      >
        <small>Loadout</small>
        <span>{current}</span>
        <Icon name="chevron-down" />
      </button>
      {open && (
        <div className="LoadoutRoom__presetList" role="listbox">
          {presets.map((name) => (
            <button
              type="button"
              key={name}
              role="option"
              aria-selected={name === current}
              title={name}
              onClick={() => {
                setOpen(false);
                if (name !== current) {
                  act('set_loadout_preset', { name });
                }
              }}
            >
              {name}
            </button>
          ))}
        </div>
      )}
    </div>
  );
}

type NameProps = {
  /** What it's called now, or nothing for a new one. */
  name: string;
  taken: string[];
  onName: (name: string) => void;
  close: () => void;
};

/** The name, typed where the list was. Enter or a click elsewhere keeps it, and Escape doesn't. */
function PresetName({ name, taken, onName, close }: NameProps) {
  const [text, setText] = useState(name);
  const typed = removeAllSkiplines(text).trim();
  // The server counts bytes, so accented letters take more room.
  const tooLong = new TextEncoder().encode(typed).length > MAX_NAME;
  const refused = typed !== name && (taken.includes(typed) || tooLong);

  function finish() {
    if (typed && typed !== name && !refused) {
      onName(typed);
    }
    close();
  }

  return (
    <label className="LoadoutRoom__preset LoadoutRoom__presetName">
      <input
        autoFocus
        value={text}
        maxLength={MAX_NAME}
        placeholder="Name Loadout"
        aria-label="Name of the loadout"
        aria-invalid={refused}
        onFocus={(event) => event.target.select()}
        onChange={(event) => setText(event.target.value)}
        onBlur={finish}
        onKeyDown={(event) => {
          if (event.key === 'Enter' && !refused) {
            finish();
          } else if (event.key === 'Escape') {
            close();
          }
        }}
      />
      {refused && <span>{tooLong ? 'Too long' : 'Name taken'}</span>}
    </label>
  );
}
