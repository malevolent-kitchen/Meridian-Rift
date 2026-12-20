// THIS IS AN APHELION UI FILE
import { createLogger } from 'tgui/logging';

const logger = createLogger('ItemMusic');
const driftLimit = 0.35;
const freezeRelease = 5.3; // Matches freeze_release in snow_anomaly.dm.
const fadeGrace = 75;

type SnowMusic = {
  part: 0 | 1 | 2 | 3;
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
const freezeTimers: number[] = [];
let bookmark: { id: number; seconds: number } | null = null;
let standby: HTMLAudioElement | null = null;
let failedPreload: SnowMusic | null = null;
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
  cancelFreezeTimers();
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
  failedPreload = null;
  bookmark = null;
}

function transition(from?: SnowMusic, to?: SnowMusic) {
  if (!from || !to) return 0;
  if (!from.part) return to.part ? 500 : 0;
  if (!to.part) return 750;
  if (from.session !== to.session || to.part !== from.part + 1) return 0;
  // Let the intake of breath at the start of the freeze come through.
  return to.part === 3 ? 200 : 750;
}

/** Give a cold decoder a bounded head start. The outgoing deadline is
 * measured from the packet, even when playing never fires. */
function crossfade(
  incoming: HTMLAudioElement,
  outgoing: HTMLAudioElement | null,
  previousId: number,
  duration: number,
  received: number,
  startVolume: number,
) {
  const initial = outgoing?.volume ?? 0;
  let target = startVolume;
  let tailVolume = initial;
  let start = received + fadeGrace;
  const deadline = received + duration;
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
      outgoing.volume = tailVolume * (1 - progress);
      if (progress === 1) retire();
    }
    if (playingAt !== undefined) {
      const gain = Math.min(
        1,
        (now - playingAt) / Math.max(fadeGrace, deadline - playingAt),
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
      step();
    },
    volume(value: number) {
      // The two tracks can have different base gains. Scale the fading track
      // by the slider change without boosting it above its original level.
      tailVolume = startVolume ? initial * Math.min(1, value / startVolume) : 0;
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

/** Prepare the next recording while in range. Only the server can start it. */
function prepareNext(
  currentTrack: HTMLAudioElement,
  cue: SnowMusic,
  elapsed: () => number,
) {
  const { nextUrl, warmAt, session } = cue;
  if (!nextUrl || warmAt === undefined) return;
  // Leaving the clearing discards the spare. A failed request, however,
  // should not be retried on every trip across the boundary.
  if (failedPreload?.session === session && failedPreload.part === cue.part) {
    return;
  }

  const warm = () => {
    // A listener can join on a later loop, close to the phase change.
    if (currentTrack !== current || elapsed() < warmAt || fade) return;
    currentTrack.ontimeupdate = null;
    const audio = new Audio();
    standby = audio;
    audio.volume = 0;
    audio.preload = 'auto';
    audio.onerror = () => {
      if (standby !== audio) return;
      failedPreload = cue;
      standby = null;
      release(audio);
    };
    audio.src = nextUrl;
  };
  currentTrack.ontimeupdate = warm;
  warm();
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
    if (selection.snowMusic && !message.volume) stopItemMusic();
    else if (fade) fade.volume(message.volume);
    else if (current) current.volume = message.volume;
    return;
  }
  if ('url' in message) startTrack(message);
}

function startTrack(message: Start) {
  const cue = message.snowMusic;
  if (cue && !message.volume) {
    stopItemMusic();
    return;
  }
  cancelFreezeTimers();
  const received = performance.now();
  const previous = selection;
  const duration = transition(previous?.snowMusic, cue);
  fade?.cancel();
  fade = null;
  const from = previous?.snowMusic;
  const prepared =
    standby &&
    cue &&
    from?.session === cue.session &&
    from.part + 1 === cue.part &&
    from.nextUrl === message.url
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
  // A fading boss track may finish, but must never start another lap.
  else if (previous?.snowMusic?.part) old.loop = false;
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

  const position = () => message.offset + (performance.now() - received) / 1000;
  audio.loop = !!(message.personal || cue?.part);
  let sync = true;
  audio.onwaiting = () => {
    if (current !== audio) return;
    playing = false;
    if (!audio.seeking) sync = true;
  };
  audio.onplaying = () => {
    if (current !== audio) return;
    playing = true;
    if (!audio.loop && sync) {
      sync = false;
      followClock(audio, position);
    }
    fade?.play();
  };
  if (message.personal) {
    if (message.personal === 'start' || bookmark?.id !== message.id) {
      bookmark = { id: message.id, seconds: 0 };
    }
    const seconds = bookmark.seconds;
    audio.onloadedmetadata = () => {
      if (current !== audio) return;
      if (seconds > 0 && seconds < audio.duration) audio.currentTime = seconds;
      audio.play().catch(fail);
    };
    audio.src = message.url;
    return;
  }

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
    // A long battle can span several loops. Join at the shared offset
    // without restarting the opening cues on a later lap.
    const target = audio.loop ? position() % audio.duration : position();
    if (!Number.isFinite(target) || target >= audio.duration) {
      ended();
      return;
    }
    // A prepared track is already at zero. Seeking for a few milliseconds
    // of dispatch time makes the decoder discard its ready opening.
    if (!prepared || target >= 0.01) audio.currentTime = target;
    if (cue?.part === 3) alignFreeze(audio, position);
    else if (cue?.nextUrl) prepareNext(audio, cue, position);
    audio.play().catch(fail);
  };
  audio.onended = ended;
  // A prepared element may have delivered loadedmetadata before confirmation.
  if (prepared && audio.readyState > 0) load();
  else audio.onloadedmetadata = load;
  if (!prepared) audio.src = message.url;
}

// The recording has brief dips before the snap and crash. Only a decoder
// that has fallen well behind should skip ahead into one of those dips.
function alignFreeze(audio: HTMLAudioElement, position: () => number) {
  // A shorter recording could wrap before a delayed check fires.
  if (audio.duration < freezeRelease) return;

  // The downbeat is just 200 ms after the crash. Only shorten that tail
  // if we already rescued the crash and the decoder is still struggling.
  let recoveredCrash = false;
  for (const cue of [4, 4.8, 5]) {
    const downbeat = cue === 5;
    const delay = (downbeat ? 5.1 : cue - 0.15) - position();
    if (delay <= 0) continue;
    const timer = window.setTimeout(() => {
      const elapsed = position();
      const target = downbeat ? 4.985 : cue - 0.03;
      const playhead = audio.currentTime;
      if (
        audio !== current ||
        !playing ||
        audio.seeking ||
        audio.paused ||
        elapsed >= freezeRelease ||
        playhead >= target
      ) {
        return;
      }

      if (downbeat) {
        if (!recoveredCrash || playhead < 4.83 || playhead > 4.91) return;
      } else {
        // Subtracting fractional seconds can put exactly 350 ms over the limit.
        const driftUs = Math.round((elapsed - playhead) * 1_000_000);
        if (driftUs <= driftLimit * 1_000_000 || elapsed > cue + driftLimit) {
          return;
        }
        // Don't skip the snap if the first check couldn't recover it.
        if (cue === 4.8 && playhead < 4.05) return;
      }

      // Preserve the attack, and never turn a clock correction into a fetch.
      const buffered = audio.buffered;
      for (let i = 0; i < buffered.length; i++) {
        if (buffered.start(i) <= target && buffered.end(i) >= cue + 0.2) {
          audio.currentTime = target;
          if (cue === 4.8) recoveredCrash = true;
          break;
        }
      }
    }, delay * 1000);
    freezeTimers.push(timer);
  }
}

function cancelFreezeTimers() {
  for (const timer of freezeTimers) window.clearTimeout(timer);
  freezeTimers.length = 0;
}

// A corrective seek for shared, non-looping music must not start another seek.
function followClock(audio: HTMLAudioElement, position: () => number) {
  const started = audio.currentTime;
  audio.ontimeupdate = () => {
    if (
      current !== audio ||
      !playing ||
      audio.seeking ||
      audio.currentTime <= started
    )
      return;
    audio.ontimeupdate = null;
    const target = position();
    if (Math.abs(audio.currentTime - target) > driftLimit) {
      audio.currentTime = Math.min(target, audio.duration);
    }
  };
}
