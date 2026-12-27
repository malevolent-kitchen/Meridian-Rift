import { stopItemMusic } from '../../audio/itemMusic'; // @mod ADD - ITEM_MUSIC
import { saveChatToStorage } from '../../chat/helpers';
import { roundRestartedAtAtom } from '../../game/atoms';
import { store } from '../store';

export function roundrestart() {
  stopItemMusic(); // @mod ADD - ITEM_MUSIC
  store.set(roundRestartedAtAtom, Date.now());
  saveChatToStorage();
}
