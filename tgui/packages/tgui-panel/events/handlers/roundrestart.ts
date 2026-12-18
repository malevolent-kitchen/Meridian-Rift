import { stopItemMusic } from '../../audio/itemMusic'; // APHELION EDIT ADDITION - ITEM_MUSIC
import { saveChatToStorage } from '../../chat/helpers';
import { roundRestartedAtAtom } from '../../game/atoms';
import { store } from '../store';

export function roundrestart() {
  stopItemMusic(); // APHELION EDIT ADDITION - ITEM_MUSIC
  store.set(roundRestartedAtAtom, Date.now());
  saveChatToStorage();
}
