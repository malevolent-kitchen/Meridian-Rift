// THIS IS AN APHELION UI FILE
import { createLogger } from 'tgui/logging';

const logger = createLogger('ItemMusic');
const driftLimit = 0.35;

type MusicMessage =
  | { id: 0; suspend?: boolean }
  | { id: number; volume: number }
  | {
      id: number;
      volume: number;
      url: string;
      offset: number;
      personal?: 'start' | 'resume';
    };

let current: HTMLAudioElement | null = null;
let session = 0;
// Only one ambient position is needed, even through multiple boss phases.
let bookmark: { id: number; seconds: number } | null = null;

export function stopItemMusic() {
  bookmark = null;
  session = 0;
  releaseAudio();
}

// Keep the session ID after a failure. A repeated start must not retry a failed request.
function releaseAudio() {
  const audio = current;
  if (!audio) return;
  // A second interruption during loading must preserve the previous position.
  if (bookmark?.id === session && audio.currentTime > 0) {
    bookmark.seconds = audio.currentTime;
  }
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
    if (message.suspend) {
      releaseAudio();
      session = 0;
    } else {
      stopItemMusic();
    }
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
  const fail = () => {
    if (current !== audio) return;
    logger.log('Item music could not play');
    releaseAudio();
  };

  audio.volume = message.volume;
  audio.onerror = fail;
  audio.preload = 'auto';
  if (message.personal) {
    if (message.personal === 'start' || bookmark?.id !== session) {
      bookmark = { id: session, seconds: 0 };
    }
    // Local playback never skips the intro or seeks past buffering time.
    const seconds = bookmark.seconds;
    audio.loop = true;
    audio.onloadedmetadata = () => {
      if (current !== audio) return;
      if (seconds > 0 && seconds < audio.duration) audio.currentTime = seconds;
      audio.play().catch(fail);
    };
    audio.src = message.url;
    return;
  }

  const received = performance.now();
  const position = () => message.offset + (performance.now() - received) / 1000;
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
  audio.onended = () => {
    if (current === audio) releaseAudio();
  };
  audio.src = message.url;
}
