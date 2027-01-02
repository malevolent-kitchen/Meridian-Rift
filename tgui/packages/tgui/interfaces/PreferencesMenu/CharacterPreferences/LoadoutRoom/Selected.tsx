// THIS IS AN APHELION UI FILE
import { memo } from 'react';
import { useBackend } from 'tgui/backend';
import { Icon } from 'tgui-core/components';
import { decodeHtmlEntities } from 'tgui-core/string';

import type { typePath } from '../loadout/base';
import type { LoadoutButton } from '../loadout/ModifyPanel';
import { useConfirm } from '../useConfirm';
import {
  type Category,
  type Chosen,
  type LoadoutData,
  maximumOf,
  type ShelfItem,
} from './catalogue';
import { ItemPicture } from './ItemPicture';

export type ChosenItem = {
  item: ShelfItem;
  category: Category;
  details: Chosen[typePath];
  buttons: LoadoutButton[];
};

type Props = {
  /** Which loadout they're in. */
  loadout: string;
  picks: ChosenItem[];
  /** Goes to an item on its category's shelf. */
  onOpen: (category: string, path: typePath) => void;
  onChange: (path: typePath) => void;
  onClear: () => void;
};

/** Everything chosen, in the categories' order. */
export function Selected(props: Props) {
  const { loadout, picks, onOpen, onChange, onClear } = props;
  const { act, data } = useBackend<LoadoutData>();
  const { loadout_can_undo, loadout_copied: copied } = data;
  const [asking, clear] = useConfirm(loadout, onClear);

  return (
    <section className="LoadoutRoom__selected" aria-label="Selected items">
      <div className="LoadoutRoom__edits">
        <button
          type="button"
          className="LoadoutRoom__edit"
          disabled={!loadout_can_undo}
          onClick={() => act('undo_loadout_change')}
        >
          <Icon name="undo" />
          Undo
        </button>
        <button
          type="button"
          className="LoadoutRoom__edit"
          title={copied && `Paste ${decodeHtmlEntities(copied.name)}`}
          disabled={!copied}
          onClick={() => act('paste_loadout_item')}
        >
          <Icon name="paste" />
          Paste
        </button>
        <button
          type="button"
          className="LoadoutRoom__edit LoadoutRoom__clear"
          data-asking={asking || undefined}
          disabled={!picks.length}
          onClick={clear}
        >
          <Icon name="xmark" />
          {asking ? 'Are you sure?' : 'Clear all'}
        </button>
      </div>
      <div className="LoadoutRoom__picks">
        {picks.map(({ item, category, details, buttons }) => {
          const maximum = maximumOf(category);
          const taken =
            maximum > 1 &&
            picks.filter((pick) => pick.category === category).length;
          return (
            <SelectedItem
              key={item.path}
              item={item}
              category={category.name}
              name={'name' in details ? details.name : item.name}
              count={taken ? `${taken}/${maximum}` : ''}
              changeable={!!buttons.length || !!item.reskins}
              copied={item.path === copied?.path}
              onOpen={onOpen}
              onChange={onChange}
            />
          );
        })}
        {!picks.length && (
          <p className="LoadoutRoom__none">Nothing picked yet.</p>
        )}
      </div>
    </section>
  );
}

type ItemProps = {
  item: ShelfItem;
  category: string;
  name: string;
  /** The number of chosen items in the category and the maximum number, such as "2/3". Empty if the maximum number is 1. */
  count: string;
  changeable: boolean;
  copied: boolean;
  onOpen: Props['onOpen'];
  onChange: Props['onChange'];
};

const SelectedItem = memo(function SelectedItem(props: ItemProps) {
  const { item, category, name, count, changeable, copied, onOpen, onChange } =
    props;
  const { act } = useBackend();
  const { path } = item;

  return (
    <div className="LoadoutRoom__pick">
      <button
        type="button"
        className="LoadoutRoom__pickName"
        title={`Show ${item.name}`}
        onClick={() => onOpen(category, path)}
      >
        <span className="LoadoutRoom__pickPicture">
          <ItemPicture item={item} />
        </span>
        <small>{category}</small>
        <span>{decodeHtmlEntities(name)}</span>
      </button>
      {count && <span className="LoadoutRoom__pickCount">{count}</span>}
      <button
        type="button"
        className="LoadoutRoom__pickKey"
        aria-label={`Copy ${item.name}`}
        aria-pressed={copied}
        title="Copy"
        onClick={() => act('copy_loadout_item', { path })}
      >
        <Icon name="copy" />
      </button>
      {changeable && (
        <button
          type="button"
          className="LoadoutRoom__pickKey"
          aria-label={`Change ${item.name}`}
          title="Change"
          onClick={() => onChange(path)}
        >
          <Icon name="gear" />
        </button>
      )}
      <button
        type="button"
        className="LoadoutRoom__pickKey"
        aria-label={`Remove ${item.name}`}
        title="Remove"
        onClick={() => act('select_item', { path, deselect: true })}
      >
        <Icon name="xmark" />
      </button>
    </div>
  );
});
