// THIS IS AN APHELION UI FILE
import { createLogger } from 'tgui/logging';

const logger = createLogger('ItemMusic');
const driftLimit = 0.35;
const retryFade = 75;
const maxRetryTail = 150;

type SnowMusic = {
  part: 0 | 1 | 2;
  session: number;
  nextUrl?: string;
  warmAt?: number;
};

type Start = {
  id: number;
  volume: number;
  url: string;
  offset: number;
  personal?: 'start' | 'resume';
  snowMusic?: SnowMusic;
};

type MusicMessage =
  | { id: 0; suspend?: boolean }
  | { id: number; volume: number }
  | Start;

// Keep the selection after a failure or natural end. Only a new start can
// retry a request, advance the score, or bring back the village.
let selection: Start | null = null;
let current: HTMLAudioElement | null = null;
let playing = false;
let bookmark: { id: number; seconds: number } | null = null;
let standby: HTMLAudioElement | null = null;
let warmedSession = 0;
let fade: ReturnType<typeof crossfade> | null = null;

function detach(audio: HTMLAudioElement) {
  audio.onloadedmetadata = null;
  audio.onplaying = null;
  audio.onwaiting = null;
  audio.ontimeupdate = null;
  audio.onerror = null;
  audio.onended = null;
}

function release(audio: HTMLAudioElement | null, id?: number) {
  if (!audio) return;
  // A second interruption during loading must preserve the previous position.
  if (bookmark && bookmark.id === id && audio.currentTime > 0) {
    bookmark.seconds = audio.currentTime;
  }
  detach(audio);
  audio.pause();
  audio.removeAttribute('src');
  audio.load();
}

function clearPlayers() {
  fade?.cancel();
  fade = null;
  release(standby);
  standby = null;
  release(current, selection?.id);
  current = null;
}

export function stopItemMusic() {
  clearPlayers();
  selection = null;
  warmedSession = 0;
  bookmark = null;
}

function transition(from?: SnowMusic, to?: SnowMusic) {
  if (!from || !to) return 0;
  if (!from.part) return to.part ? 500 : 0;
  if (!to.part) return 750;
  return from.session === to.session && from.part === to.part ? retryFade : 0;
}

/** Give a cold decoder a bounded head start. The outgoing deadline is
 * measured from the packet, even when playing never fires. */
function crossfade(
  incoming: HTMLAudioElement,
  outgoing: HTMLAudioElement | null,
  previousId: number,
  duration: number,
  received: number,
  target: number,
) {
  const initial = outgoing?.volume ?? 0;
  // If the load stalls, begin fading the old passage after one retry window.
  let start = received + retryFade;
  let deadline = received + (duration === retryFade ? maxRetryTail : duration);
  let playingAt: number | undefined;
  let cancelled = false;
  let timer: number | undefined;
  incoming.volume = 0;
  if (outgoing) {
    detach(outgoing);
    outgoing.onwaiting = retire;
    outgoing.onended = retire;
    outgoing.onerror = retire;
    timer = window.setTimeout(step, start - received);
  }

  function retire() {
    release(outgoing, previousId);
    outgoing = null;
  }

  function step() {
    if (cancelled) return;
    const now = performance.now();
    const progress = Math.min(
      1,
      Math.max(0, (now - start) / (deadline - start)),
    );
    if (outgoing) {
      outgoing.volume = initial * (1 - progress);
      if (progress === 1) retire();
    }
    if (playingAt !== undefined) {
      const gain = Math.min(
        1,
        (now - playingAt) / Math.max(retryFade, deadline - playingAt),
      );
      incoming.volume = target * gain;
      if (gain === 1) {
        cancelled = true;
        fade = null;
        return;
      }
    }
    if (outgoing || playingAt !== undefined) {
      timer = window.setTimeout(
        step,
        outgoing ? Math.min(10, deadline - now) : 10,
      );
    }
  }

  return {
    play() {
      if (playingAt !== undefined) return;
      playingAt = performance.now();
      window.clearTimeout(timer);
      start = Math.min(start, playingAt);
      deadline = Math.min(deadline, start + duration);
      step();
    },
    volume(value: number) {
      target = value;
      window.clearTimeout(timer);
      step();
    },
    cancel() {
      cancelled = true;
      window.clearTimeout(timer);
      retire();
    },
  };
}

/** A speculative load never plays, and must yield its slot to a real retry. */
function prepareNext(cue: SnowMusic, seconds: number) {
  if (
    cue.part !== 1 ||
    !cue.nextUrl ||
    cue.warmAt === undefined ||
    seconds < cue.warmAt ||
    warmedSession === cue.session ||
    fade
  )
    return;
  warmedSession = cue.session;
  const audio = new Audio();
  standby = audio;
  audio.volume = 0;
  audio.preload = 'auto';
  audio.onerror = () => {
    if (standby !== audio) return;
    standby = null;
    release(audio);
  };
  audio.src = cue.nextUrl;
}

/** One item channel, independent of the admin music player. */
export function itemMusic(message: MusicMessage) {
  if (!('volume' in message)) {
    if (message.suspend) {
      clearPlayers();
      selection = null;
    } else {
      stopItemMusic();
    }
    return;
  }
  if (selection?.id === message.id) {
    // Mute must silence the outgoing passage as well as the new track.
    if (!message.volume && selection.snowMusic) {
      stopItemMusic();
      return;
    }
    if (fade) fade.volume(message.volume);
    else if (current) current.volume = message.volume;
    return;
  }
  if (!('url' in message)) return;

  const received = performance.now();
  const cue = message.snowMusic;
  const previous = selection;
  const duration = transition(previous?.snowMusic, cue);
  fade?.cancel();
  fade = null;
  const prepared =
    standby &&
    cue?.part === 2 &&
    cue.session === warmedSession &&
    previous?.snowMusic?.nextUrl === message.url
      ? standby
      : null;
  if (!prepared) release(standby);
  standby = null;
  // A pending play() must never become audible after the visitor leaves.
  const old =
    duration && playing && current && !current.paused && !current.seeking
      ? current
      : null;
  if (!old) release(current, previous?.id);
  playing = false;
  const audio = prepared ?? new Audio();
  selection = message;
  current = audio;
  if (duration && previous) {
    fade = crossfade(
      audio,
      old,
      previous.id,
      duration,
      received,
      message.volume,
    );
  } else {
    audio.volume = message.volume;
  }
  const fail = () => {
    if (current !== audio) return;
    logger.log('Item music could not play');
    clearPlayers();
  };
  audio.onerror = fail;
  audio.preload = 'auto';
  if (message.personal) {
    audio.onwaiting = () => {
      if (current === audio) playing = false;
    };
    if (message.personal === 'start' || bookmark?.id !== message.id) {
      bookmark = { id: message.id, seconds: 0 };
    }
    const seconds = bookmark.seconds;
    audio.loop = true;
    audio.onplaying = () => {
      if (current !== audio) return;
      playing = true;
      fade?.play();
    };
    audio.onloadedmetadata = () => {
      if (current !== audio) return;
      if (seconds > 0 && seconds < audio.duration) audio.currentTime = seconds;
      audio.play().catch(fail);
    };
    audio.src = message.url;
    return;
  }

  const position = () => message.offset + (performance.now() - received) / 1000;
  const ended = () => {
    if (current !== audio) return;
    fade?.cancel();
    fade = null;
    release(audio);
    current = null;
  };
  const load = () => {
    if (current !== audio) return;
    audio.onloadedmetadata = null;
    const target = position();
    if (target >= audio.duration) {
      ended();
      return;
    }
    audio.currentTime = target;
    audio.play().catch(fail);
  };
  // The playing event can precede decoder output. Correct a stall once,
  // after the media clock advances, without triggering a seek loop.
  let sync = true;
  const boss = !!cue?.part;
  audio.onwaiting = () => {
    if (current !== audio) return;
    playing = false;
    if (!audio.seeking) sync = true;
  };
  audio.onplaying = () => {
    if (current !== audio) return;
    playing = true;
    fade?.play();
    if (!sync) return;
    sync = false;
    const started = audio.currentTime;
    if (cue) prepareNext(cue, started);
    let needsCorrection = true;
    audio.ontimeupdate = () => {
      if (current !== audio || !playing || audio.seeking) return;
      const target = position();
      const drift = target - audio.currentTime;
      if (needsCorrection) {
        if (audio.currentTime <= started) return;
        needsCorrection = false;
        if (!boss) audio.ontimeupdate = null;
        if (Math.abs(drift) > driftLimit) {
          audio.currentTime = Math.min(target, audio.duration);
          return;
        }
      }
      if (!boss) return;
      if (cue) prepareNext(cue, audio.currentTime);
      // A loaded decoder can lose time without a waiting event. Catch up
      // gently instead of skipping a beat on an uninterrupted recording.
      if (drift > 0.12 && audio.playbackRate === 1) audio.playbackRate = 1.02;
      if (drift < 0.06 && audio.playbackRate !== 1) audio.playbackRate = 1;
    };
  };
  audio.onended = ended;
  // A prepared element may have delivered loadedmetadata before confirmation.
  if (prepared && audio.readyState > 0) load();
  else audio.onloadedmetadata = load;
  if (!prepared) audio.src = message.url;
}
