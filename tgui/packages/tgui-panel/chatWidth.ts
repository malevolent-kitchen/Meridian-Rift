// THIS IS AN APHELION UI FILE
import { debounce } from 'tgui-core/timer';

/**
 * Tells the server when the chat pane has changed size, so it can remember
 * where the divider is. The server ignores it unless the player asked for that.
 */
export function setupChatWidthNotice(): void {
  window.addEventListener(
    'resize',
    debounce(() => Byond.sendMessage('chatWidth/resized'), 500),
  );
}
