// THIS IS AN APHELION UI FILE
import { DmIcon, Icon } from 'tgui-core/components';

import type { ShelfItem } from './catalogue';

/** An item's own picture, as large as its place. */
export function ItemPicture({ item }: { item: ShelfItem }) {
  if (!item.icon || !item.icon_state) {
    return <Icon className="LoadoutRoom__noPicture" name="question" />;
  }
  return (
    <DmIcon
      className="LoadoutRoom__picture"
      icon={item.icon}
      icon_state={item.icon_state}
      fallback={<Icon className="LoadoutRoom__noPicture" name="image" />}
    />
  );
}
