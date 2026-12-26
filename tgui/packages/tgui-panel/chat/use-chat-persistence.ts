import { storage } from 'common/storage';
import DOMPurify from 'dompurify';
import { useAtom, useAtomValue } from 'jotai';
import { useEffect } from 'react';
import { store } from '../events/store';
import { settingsLoadedAtom } from '../settings/atoms';
import { chatLoadedAtom, currentPageAtom, versionAtom } from './atom';
import { MESSAGE_SAVE_INTERVAL, MESSAGE_TYPE_STORAGE } from './constants'; // APHELION EDIT CHANGE - CHAT_SETTINGS - ORIGINAL: import { MESSAGE_SAVE_INTERVAL } from './constants';
import { saveChatToStorage } from './helpers';
import { startChatStateMigration } from './migration';
import { createMessage } from './model';
import { chatRenderer } from './renderer';

// List of blacklisted tags
const FORBID_TAGS = ['a', 'iframe', 'link', 'video'];

function showStorageProblem(message: string): void {
  const title = document.createElement('span');
  title.className = 'alertwarning';
  title.textContent = 'Chat storage problem';

  const box = document.createElement('div');
  box.className = 'boxed_message red_box';
  box.append(title, document.createElement('br'), message);

  chatRenderer.processBatch(
    [
      createMessage({
        type: MESSAGE_TYPE_STORAGE, // APHELION EDIT CHANGE - CHAT_SETTINGS - ORIGINAL: type: 'internal/storage',
        html: box.outerHTML,
      }),
    ],
    { suppressHighlightSound: true },
  );
}

storage.subscribe((diagnostic) => {
  if (diagnostic.level !== 'info') {
    showStorageProblem(diagnostic.message);
  }
});

/**
 * Custom hook that initializes chat from local storage and periodically saves
 * it back
 */
export function useChatPersistence() {
  const version = useAtomValue(versionAtom);

  const [loaded, setLoaded] = useAtom(chatLoadedAtom);
  const settingsLoaded = useAtomValue(settingsLoadedAtom);

  /** Loads chat + chat settings */
  useEffect(() => {
    if (!loaded && settingsLoaded) {
      async function fetchChat(): Promise<void> {
        console.log('Initializing chat');
        try {
          await loadChatFromStorage();
        } catch (error) {
          storage.preventSaving('chat-state'); // APHELION EDIT ADDITION - CHAT_SETTINGS
          console.error('Failed to load chat from storage:', error);
          showStorageProblem(
            "Couldn't load your saved tabs. Using Main without saving over them.", // APHELION EDIT CHANGE - CHAT_SETTINGS - ORIGINAL: "Your saved chat couldn't be loaded, so chat is starting fresh.",
          );
        }

        // nothing got restored, do this so like, the chat doesn't get stuck blank
        if (!chatRenderer.page) {
          chatRenderer.changePage(store.get(currentPageAtom));
        }

        setLoaded(true);
        chatRenderer.onStateLoaded();
      }

      fetchChat();
    }
  }, [loaded, settingsLoaded, setLoaded]);

  /** Periodically saves chat + chat settings */
  useEffect(() => {
    let saveInterval: NodeJS.Timeout;

    if (loaded) {
      saveInterval = setInterval(saveChatToStorage, MESSAGE_SAVE_INTERVAL);
    }

    return () => clearInterval(saveInterval);
  }, [loaded]);

  async function loadChatFromStorage(): Promise<void> {
    const [state, messages] = await Promise.all([
      storage.get('chat-state'),
      storage.get('chat-messages'),
    ]);

    if (messages) {
      // handleMessages(messages); // APHELION EDIT REMOVAL - CHAT_SETTINGS
      // APHELION EDIT ADDITION START - CHAT_SETTINGS - A corrupt history must not stop valid tabs from loading.
      try {
        // Older clients saved storage warnings as part of chat history.
        handleMessages(
          messages.filter((message) => message.type !== MESSAGE_TYPE_STORAGE),
        );
      } catch {
        showStorageProblem("Couldn't restore your chat history.");
      }
      // APHELION EDIT ADDITION END
    }

    // Empty settings, set defaults
    // if (!state) { // APHELION EDIT REMOVAL - CHAT_SETTINGS
    // APHELION EDIT ADDITION START - CHAT_SETTINGS
    if (state === undefined) {
      // APHELION EDIT ADDITION END
      console.log('Initialized chat with default settings');
    } else if (state && 'version' in state && state.version === version) {
      console.log('Loaded chat state from storage:', state);
      startChatStateMigration(state);
    } else {
      // Discard incompatible versions
      console.log('Discarded incompatible chat state from storage:', state);
      throw new Error('Incompatible chat tab format'); // APHELION EDIT ADDITION - CHAT_SETTINGS
    }
  }

  function handleMessages(messages: any[]): void {
    for (const message of messages) {
      if (message.html) {
        message.html = DOMPurify.sanitize(message.html, {
          FORBID_TAGS,
        });
      }
    }

    const batch = [
      ...messages,
      createMessage({
        type: 'internal/reconnected',
      }),
    ];

    chatRenderer.processBatch(batch, {
      prepend: true,
      suppressHighlightSound: true,
    });

    console.log(`Restored chat with ${messages.length} messages`);
  }
}
