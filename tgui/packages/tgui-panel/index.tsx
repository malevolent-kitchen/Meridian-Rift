/**
 * @file
 * @copyright 2020 Aleksej Komarov
 * @license MIT
 */

import './styles/main.scss';
import './styles/themes/light.scss';

import { createRoot } from 'react-dom/client';
import { setupGlobalEvents } from 'tgui-core/events';
import { captureExternalLinks } from 'tgui-core/links';
import { setupHotReloading } from 'tgui-dev-server/link/client';
import { App } from './app';
import { setupChatWidthNotice } from './chatWidth'; // APHELION EDIT ADDITION - CHAT_WIDTH
import { bus } from './events/listeners';
import { setupPanelFocusHacks } from './panelFocus';
import { wsSend } from './websocket/helpers';

const root = createRoot(document.getElementById('react-root')!);

function render(component: React.ReactElement) {
  root.render(component);
}

function setupApp() {
  // Delay setup
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', setupApp);
    return;
  }

  setupGlobalEvents({
    ignoreWindowFocus: true,
  });

  setupPanelFocusHacks();
  setupChatWidthNotice(); // APHELION EDIT ADDITION - CHAT_WIDTH
  captureExternalLinks();

  render(<App />);

  // Dispatch incoming messages as store actions
  // APHELION EDIT ADDITION START - ITEM_MUSIC
  // subscribe flushes commands queued while this bundle loaded. Those offsets
  // are already stale, and a queued stop may even follow a queued start.
  let flushing = true;
  let skippedMusic = false;
  // APHELION EDIT ADDITION END - ITEM_MUSIC
  Byond.subscribe((type, payload) => {
    // APHELION EDIT ADDITION START - ITEM_MUSIC
    if (flushing && type === 'audio/itemMusic') {
      skippedMusic = true;
      return;
    }
    // APHELION EDIT ADDITION END - ITEM_MUSIC
    bus.dispatch({ type, payload });
    wsSend({ type, payload });
  });
  // APHELION EDIT ADDITION START - ITEM_MUSIC
  flushing = false;
  if (skippedMusic) Byond.sendMessage('audio/itemMusicResync');
  // APHELION EDIT ADDITION END - ITEM_MUSIC

  // Unhide the panel
  Byond.winset('output_selector.legacy_output_selector', {
    left: 'output_browser',
  });

  Byond.winget('output_browser').then((output: { size: string }) => {
    Byond.winset('browseroutput', {
      size: output.size,
    });
  });

  // Enable hot module reloading
  if (import.meta.webpackHot) {
    setupHotReloading();

    import.meta.webpackHot.accept(['./app'], () => {
      render(<App />);
    });
  }
}

setupApp();
