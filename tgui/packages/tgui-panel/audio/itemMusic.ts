// THIS IS AN APHELION UI FILE
import { createLogger } from 'tgui/logging';

const logger = createLogger('ItemMusic');
const driftLimit = 0.35;

type MusicMessage =
  | { id: 0 }
  | { id: number; volume: number }
  | { id: number; volume: number; url: string; offset: number };

let current: HTMLAudioElement | null = null;
let session = 0;

export function stopItemMusic() {
  session = 0;
  releaseAudio();
}

// Keep the session ID after a failure. A repeated start must not retry a failed request.
function releaseAudio() {
  const audio = current;
  if (!audio) return;
  current = null;
  audio.onloadedmetadata = null;
  audio.onplaying = null;
  audio.onwaiting = null;
  audio.ontimeupdate = null;
  audio.onerror = null;
  audio.onended = null;
  audio.pause();
  audio.removeAttribute('src');
  audio.load();
}

/** One item channel, independent of the admin music player. */
export function itemMusic(message: MusicMessage) {
  if (!('volume' in message)) {
    stopItemMusic();
    return;
  }
  // The server can repeat a start when a live panel reports its status.
  if (session === message.id) {
    if (current) current.volume = message.volume;
    return;
  }
  if (!('url' in message)) return;

  releaseAudio();
  const audio = new Audio();
  current = audio;
  session = message.id;
  const received = performance.now();
  const position = () => message.offset + (performance.now() - received) / 1000;
  const fail = () => {
    if (current !== audio) return;
    logger.log('Item music could not play');
    releaseAudio();
  };

  audio.volume = message.volume;
  audio.onloadedmetadata = () => {
    if (current !== audio) return;
    const target = position();
    if (target >= audio.duration) {
      releaseAudio();
      return;
    }
    audio.currentTime = target;
    audio.play().catch(fail);
  };
  // The playing event can precede the first decoder output. Wait for the
  // media clock to advance. A corrective seek must not start another seek.
  let sync = true;
  audio.onwaiting = () => {
    if (!audio.seeking) sync = true;
  };
  audio.onplaying = () => {
    if (current !== audio || !sync) return;
    sync = false;
    const started = audio.currentTime;
    audio.ontimeupdate = () => {
      if (current !== audio || audio.seeking || audio.currentTime <= started)
        return;
      audio.ontimeupdate = null;
      const target = position();
      if (Math.abs(audio.currentTime - target) > driftLimit) {
        audio.currentTime = Math.min(target, audio.duration);
      }
    };
  };
  audio.onerror = fail;
  audio.onended = () => {
    if (current === audio) releaseAudio();
  };
  audio.preload = 'auto';
  audio.src = message.url;
}
