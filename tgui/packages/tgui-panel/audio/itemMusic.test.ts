// THIS IS AN APHELION UI FILE
import { afterEach, beforeEach, expect, it, mock, spyOn } from 'bun:test';
import { roundrestart } from '../events/handlers/roundrestart';
import { itemMusic, stopItemMusic } from './itemMusic';

const original = globalThis.Audio;
const created: TestAudio[] = [];
let now = 0;
const start = {
  id: 1,
  url: 'https://media.example.org/song.ogg',
  volume: 0.4,
  offset: 15,
};

class TestAudio {
  src = '';
  volume = 1;
  currentTime = 0;
  duration = 90;
  readyState = 0;
  buffered: TimeRanges = {
    length: 1,
    start: () => 0,
    end: () => this.duration,
  };
  seeking = false;
  paused = false;
  playbackRate = 1;
  loop = false;
  onloadedmetadata: (() => void) | null = null;
  onended: (() => void) | null = null;
  onerror: (() => void) | null = null;
  onplaying: (() => void) | null = null;
  onwaiting: (() => void) | null = null;
  ontimeupdate: (() => void) | null = null;
  pause = mock(() => {});
  play = mock(() => Promise.resolve());
  load = mock(() => {});
  removeAttribute(name: string) {
    if (name === 'src') this.src = '';
  }
  constructor() {
    created.push(this);
  }
}

beforeEach(() => {
  now = 1000;
  globalThis.Audio = TestAudio as unknown as typeof Audio;
  spyOn(performance, 'now').mockImplementation(() => now);
  itemMusic(start);
});

afterEach(() => {
  stopItemMusic();
  globalThis.Audio = original;
  mock.restore();
  created.length = 0;
});

it('seeks past load time, updates gain without reloading and ignores old gains', () => {
  const audio = created[0];
  expect(audio.src).toBe(start.url);
  expect(audio.volume).toBe(0.4);
  expect(audio.play).not.toHaveBeenCalled();
  itemMusic({ id: 1, volume: 0.25 });
  itemMusic({ id: 2, volume: 0.1 });
  now += 1250;
  audio.onloadedmetadata?.();
  expect(audio.currentTime).toBe(16.25);
  expect(audio.volume).toBe(0.25);
  expect(audio.play).toHaveBeenCalledTimes(1);
  expect(created).toHaveLength(1);
});

it('resyncs a duplicate ready without restarting the same session', () => {
  itemMusic({ ...start, offset: 16, volume: 0.2 });
  expect(created).toHaveLength(1);
  expect(created[0].volume).toBe(0.2);
  itemMusic({ id: 0 });
  expect(created[0].src).toBe('');
});

it('stops while loading and ignores late callbacks', () => {
  const audio = created[0];
  const loaded = audio.onloadedmetadata!;
  itemMusic({ id: 0 });
  loaded();
  expect(audio.src).toBe('');
  expect(audio.load).toHaveBeenCalled();
  expect(audio.play).not.toHaveBeenCalled();
});

it('isolates two starts of the same file, including a late rejection', async () => {
  const old = created[0];
  old.play.mockRejectedValueOnce(new Error('aborted'));
  const failed = old.onerror!;
  old.onloadedmetadata!();
  itemMusic({ ...start, id: 2, offset: 3 });
  failed();
  await Promise.resolve();
  expect(old.src).toBe('');
  expect(created[1].src).toBe(start.url);
  created[1].onloadedmetadata!();
  expect(created[1].currentTime).toBe(3);
});

it('corrects a stall once and avoids a seek loop', () => {
  const audio = created[0];
  audio.onloadedmetadata!();
  audio.onplaying!();
  audio.onwaiting!();
  now += 1900;
  audio.onplaying!();
  audio.ontimeupdate?.();
  expect(audio.currentTime).toBe(15);
  audio.currentTime += 0.2;
  now += 200;
  audio.ontimeupdate?.();
  expect(audio.currentTime).toBeCloseTo(17.1);
  audio.seeking = true;
  audio.onwaiting!();
  audio.seeking = false;
  audio.onplaying!();
  expect(audio.ontimeupdate).toBeNull();
});

it('waits for shared playback to resume before correcting a stall', () => {
  const audio = created[0];
  audio.onloadedmetadata!();
  audio.onplaying!();
  audio.onwaiting!();
  now += 900;
  audio.currentTime += 0.1;
  audio.ontimeupdate!();
  expect(audio.currentTime).toBeCloseTo(15.1);
  audio.onplaying!();
  audio.currentTime += 0.1;
  audio.ontimeupdate!();
  expect(audio.currentTime).toBeCloseTo(15.9);
});

it('corrects a slow initial seek once after the audio clock advances', () => {
  const audio = created[0];
  audio.onloadedmetadata!();
  now += 1100;
  audio.onplaying!();
  audio.seeking = true;
  now += 850;
  audio.ontimeupdate?.();
  audio.seeking = false;
  audio.currentTime += 0.5;
  now += 500;
  audio.ontimeupdate?.();
  expect(audio.currentTime).toBeCloseTo(17.45);
  expect(audio.ontimeupdate).toBeNull();
  now += 1000;
  audio.onplaying!();
  expect(audio.ontimeupdate).toBeNull();
});

it('releases the position callback on stop', () => {
  const audio = created[0];
  audio.onloadedmetadata!();
  audio.onplaying!();
  const late = audio.ontimeupdate!;
  expect(late).toBeFunction();
  stopItemMusic();
  expect(audio.ontimeupdate).toBeNull();
  now += 3000;
  audio.currentTime = 16;
  late();
  expect(audio.currentTime).toBe(16);
});

it('keeps failures silent until an explicit stop permits reentry', () => {
  const audio = created[0];
  audio.onerror!();
  itemMusic({ id: 1, volume: 0.5 });
  itemMusic(start);
  expect(audio.src).toBe('');
  expect(created).toHaveLength(1);
  itemMusic({ id: 0 });
  itemMusic(start);
  expect(created).toHaveLength(2);
});

it('releases rejected playback', async () => {
  const audio = created[0];
  audio.play.mockRejectedValueOnce(new Error('autoplay blocked'));
  audio.onloadedmetadata!();
  await Promise.resolve();
  expect(audio.src).toBe('');
});

it('never starts a track past its end and releases at natural end', () => {
  created[0].duration = 10;
  created[0].onloadedmetadata!();
  expect(created[0].play).not.toHaveBeenCalled();
  expect(created[0].src).toBe('');
  itemMusic({ ...start, id: 3 });
  created[1].onended!();
  expect(created[1].src).toBe('');
});

it('unloads audio on round restart', () => {
  roundrestart();
  expect(created[0].pause).toHaveBeenCalled();
  expect(created[0].src).toBe('');
});

const personal = { ...start, id: 2, offset: 0, personal: 'start' } as const;
const resume = { ...personal, personal: 'resume' } as const;

it('loops from zero without catching up on a slow load or a stall', () => {
  itemMusic(personal);
  const loop = created[1];
  now += 4500;
  loop.onloadedmetadata!();
  expect(loop.loop).toBe(true);
  expect(loop.currentTime).toBe(0);
  expect(loop.play).toHaveBeenCalledTimes(1);
  loop.currentTime = 3.25;
  now += 8000;
  loop.onwaiting?.();
  loop.onplaying?.();
  itemMusic({ id: 2, volume: 0.1 });
  itemMusic({ ...resume, volume: 0.2 });
  expect(loop.ontimeupdate).toBeNull();
  expect(loop.volume).toBe(0.2);
  expect(loop.currentTime).toBe(3.25);
  expect(created).toHaveLength(2);
});

it('resumes at the actual playhead across multiple synchronized cues', () => {
  itemMusic(personal);
  const loop = created[1];
  loop.onloadedmetadata!();
  loop.currentTime = 27.75;
  itemMusic(start);
  expect(loop.src).toBe('');
  now += 1300;
  created[2].onloadedmetadata!();
  expect(created[2].loop).toBe(false);
  expect(created[2].currentTime).toBeCloseTo(16.3);
  itemMusic({ ...start, id: 3 });
  created[3].onloadedmetadata!();
  now += 90000;
  itemMusic(resume);
  now += 3000;
  created[4].onloadedmetadata!();
  expect(created[4].currentTime).toBe(27.75);
  expect(created[4].loop).toBe(true);
  expect(created.filter((audio) => audio.src)).toHaveLength(1);
});

it('keeps the position across throttled starts and interrupted loads', () => {
  itemMusic(personal);
  created[1].onloadedmetadata!();
  created[1].currentTime = 7.5;
  itemMusic({ id: 0, suspend: true });
  expect(created[1].src).toBe('');
  itemMusic(start);
  itemMusic(resume);
  const late = created[3].onloadedmetadata!;
  itemMusic(start);
  late();
  expect(created[3].play).not.toHaveBeenCalled();
  itemMusic(resume);
  created[5].onloadedmetadata!();
  expect(created[5].currentTime).toBe(7.5);
});

it('starts fresh on a new visit, stop, session change or round restart', () => {
  for (const reset of ['visit', 'stop', 'session', 'round']) {
    itemMusic(personal);
    const previous = created[created.length - 1];
    previous.onloadedmetadata!();
    previous.currentTime = 42;
    itemMusic(start);
    if (reset === 'stop') itemMusic({ id: 0 });
    if (reset === 'round') roundrestart();
    itemMusic(
      reset === 'visit'
        ? personal
        : { ...resume, id: reset === 'session' ? 4 : 2 },
    );
    const loop = created[created.length - 1];
    loop.onloadedmetadata!();
    expect(loop.currentTime).toBe(0);
    stopItemMusic();
  }
});

// Snow music uses the same server messages as a radio, with an optional cue.
const village = {
  ...personal,
  volume: 0.06,
  snowMusic: { part: 0, session: 2 },
} as const;
const first = {
  ...start,
  id: 3,
  volume: 0.1,
  offset: 13.15,
  snowMusic: {
    part: 1,
    session: 3,
    warmAt: 41.61,
    nextUrl: 'https://media.example.org/next.ogg',
  },
} as const;
const second = {
  ...first,
  id: 5,
  url: first.snowMusic.nextUrl,
  offset: 0,
  snowMusic: { part: 2, session: 3 },
} as const;

const secondWithFinale = {
  ...second,
  snowMusic: {
    ...second.snowMusic,
    warmAt: 32,
    nextUrl: 'https://media.example.org/three.ogg',
  },
} as const;
const third = {
  ...second,
  id: 6,
  url: secondWithFinale.snowMusic.nextUrl,
  snowMusic: { part: 3, session: 3 },
} as const;

function playing(audio: TestAudio) {
  audio.duration = 180;
  audio.onloadedmetadata!();
  audio.onplaying?.();
  return audio;
}

function clock() {
  let id = 0;
  const timers = new Map<number, { at: number; fn: () => void }>();
  spyOn(window, 'setTimeout').mockImplementation(((
    fn: () => void,
    delay = 0,
  ) => {
    timers.set(++id, { at: now + delay, fn });
    return id;
  }) as typeof window.setTimeout);
  spyOn(window, 'clearTimeout').mockImplementation(((key: number) => {
    timers.delete(key);
  }) as typeof window.clearTimeout);
  return (elapsed: number) => {
    now += elapsed;
    for (const [key, timer] of Array.from(timers)) {
      if (timer.at > now || !timers.delete(key)) continue;
      timer.fn();
    }
  };
}

it('joins each boss loop at the decoded offset, including a slow load across the end', () => {
  const tick = clock();
  for (const track of [first, second, third]) {
    itemMusic({ ...track, offset: 3 * 126.52 - 0.1 });
    const loop = created.at(-1)!;
    loop.duration = 126.52;
    tick(350);
    loop.onloadedmetadata!();
    loop.onplaying!();
    expect(loop.loop).toBe(true);
    expect(loop.currentTime).toBeCloseTo(0.25);
    expect(loop.play).toHaveBeenCalledTimes(1);
    stopItemMusic();
  }
});

it('keeps the same playhead and speed through a stall, duplicate start and natural wrap', () => {
  const tick = clock();
  for (const track of [first, second, third]) {
    itemMusic(track);
    const loop = playing(created.at(-1)!);
    tick(600);
    loop.currentTime += 0.1;
    loop.ontimeupdate?.();
    expect(loop.currentTime).toBeCloseTo(track.offset + 0.1);
    loop.onwaiting!();
    tick(1500);
    loop.onplaying!();
    loop.currentTime += 0.2;
    loop.ontimeupdate?.();
    expect(loop.currentTime).toBeCloseTo(track.offset + 0.3);
    itemMusic({ ...track, volume: 0.03, offset: 35 });
    loop.currentTime = 0.05;
    tick(180000);
    loop.ontimeupdate?.();
    expect(loop.currentTime).toBe(0.05);
    expect(loop.volume).toBe(0.03);
    expect(loop.playbackRate).toBe(1);
    expect(loop.pause).not.toHaveBeenCalled();
    expect(loop.play).toHaveBeenCalledTimes(1);
    stopItemMusic();
  }
});

it('recovers in the quiet lead-ins without skipping the snap or the crash', () => {
  const tick = clock();
  itemMusic(third);
  const audio = playing(created[1]);
  audio.currentTime = 1.3;
  tick(3851);
  expect(audio.currentTime).toBeCloseTo(3.97);
  audio.currentTime = 4.18;
  tick(800);
  expect(audio.currentTime).toBeCloseTo(4.77);
  tick(60000);
  expect(audio.currentTime).toBeCloseTo(4.77);
  expect(audio.playbackRate).toBe(1);
  expect(audio.play).toHaveBeenCalledTimes(1);
});

it('protects the crash and only rescues a still-late downbeat after recovery', () => {
  const tick = clock();
  for (const [atCrash, atBeat, expected] of [
    [4.1, 4.87, 4.985],
    [4.1, 4.81, 4.81],
    [4.1, 4.84, 4.985],
    [4.1, 4.96, 4.96],
    [4.55, 4.87, 4.87],
  ]) {
    itemMusic(third);
    const audio = playing(created.at(-1)!);
    audio.currentTime = 3.8;
    tick(3851);
    audio.currentTime = atCrash;
    tick(800);
    audio.currentTime = atBeat;
    tick(450);
    expect(audio.currentTime).toBeCloseTo(expected);
    stopItemMusic();
  }
});

it('only skips to an impact when drift exceeds 350 ms', () => {
  const tick = clock();
  for (const [snap, crash, expectedSnap, expectedCrash] of [
    [3.501, 4.301, 3.501, 4.301],
    [3.5, 4.3, 3.5, 4.3],
    [3.499999, 4.299999, 3.97, 4.77],
  ]) {
    itemMusic(third);
    const audio = playing(created.at(-1)!);
    audio.currentTime = snap;
    tick(3850);
    expect(audio.currentTime).toBeCloseTo(expectedSnap, 6);
    audio.currentTime = crash;
    tick(800);
    expect(audio.currentTime).toBeCloseTo(expectedCrash, 6);
    stopItemMusic();
  }
});

it('expires a delayed downbeat check exactly when movement unlocks', () => {
  const tick = clock();
  for (const [elapsed, expected] of [
    [5299, 4.985],
    [5300, 4.84],
    [5320, 4.84],
  ]) {
    itemMusic(third);
    const audio = playing(created.at(-1)!);
    audio.currentTime = 3.8;
    tick(3850);
    audio.currentTime = 4.1;
    tick(800);
    expect(audio.currentTime).toBeCloseTo(4.77);
    audio.currentTime = 4.84;
    tick(elapsed - 4650);
    expect(audio.currentTime).toBe(expected);
    stopItemMusic();
  }
});

it('leaves a short replacement recording alone when it loops during the freeze', () => {
  const tick = clock();
  itemMusic(third);
  const audio = created.at(-1)!;
  audio.duration = 4.3;
  audio.onloadedmetadata!();
  audio.onplaying!();
  audio.currentTime = 0.04;
  tick(4340);
  expect(audio.currentTime).toBe(0.04);
});

it('leaves normal playback and the opening on subsequent loops alone', () => {
  const tick = clock();
  for (const offset of [0, 180]) {
    itemMusic({ ...third, offset });
    const audio = playing(created.at(-1)!);
    audio.currentTime = offset ? 1 : 3.74;
    tick(3851);
    expect(audio.currentTime).toBe(offset ? 1 : 3.74);
    audio.currentTime = offset ? 4.07 : 4.55;
    tick(800);
    expect(audio.currentTime).toBe(offset ? 4.07 : 4.55);
    stopItemMusic();
  }
});

it('does not jump over a missed snap or seek into a buffer gap', () => {
  const tick = clock();
  itemMusic(third);
  const audio = playing(created[1]);
  audio.currentTime = 2;
  audio.buffered = {
    length: 2,
    start: (i) => (i ? 4.1 : 0),
    end: (i) => (i ? 180 : 3.99),
  };
  tick(3851);
  expect(audio.currentTime).toBe(2);
  audio.currentTime = 3.94;
  tick(800);
  expect(audio.currentTime).toBe(3.94);
});

it('accounts for a late arrival and ignores stale freeze timers', () => {
  const tick = clock();
  itemMusic({ ...third, offset: 2 });
  const audio = playing(created[1]);
  audio.currentTime = 3;
  tick(1851);
  expect(audio.currentTime).toBeCloseTo(3.97);
  audio.currentTime = 4.12;
  itemMusic(village);
  playing(created[2]);
  tick(800);
  expect(audio.currentTime).toBe(4.12);
  expect(created[2].currentTime).toBe(0);
});

it('never seeks a paused, waiting or seeking track, or after the intro', () => {
  const tick = clock();
  for (const state of ['paused', 'waiting', 'seeking', 'late', 'stopped']) {
    itemMusic(third);
    const audio = playing(created.at(-1)!);
    audio.currentTime = 1;
    if (state === 'paused') audio.paused = true;
    if (state === 'waiting') audio.onwaiting!();
    if (state === 'seeking') audio.seeking = true;
    if (state === 'stopped') stopItemMusic();
    tick(state === 'late' ? 6000 : 3851);
    expect(audio.currentTime).toBe(1);
    stopItemMusic();
  }
});

it('blends the two recordings once even when the first is mid-loop', () => {
  const tick = clock();
  itemMusic(first);
  const old = playing(created[1]);
  itemMusic(second);
  tick(60);
  const next = playing(created[2]);
  expect(next.currentTime).toBeCloseTo(0.06);
  expect(next.volume).toBe(0);
  tick(345);
  expect(next.volume).toBeCloseTo(0.05);
  expect(old.volume).toBeCloseTo(0.05);
  itemMusic({ ...second, volume: 0.08 });
  tick(345);
  expect(old.src).toBe('');
  expect(next.volume).toBeCloseTo(0.08);
  expect(next.play).toHaveBeenCalledTimes(1);
});

it('bookmarks the outgoing village at release and fades back from that position', () => {
  const tick = clock();
  itemMusic(village);
  const loop = playing(created[1]);
  loop.currentTime = 27;
  itemMusic(first);
  const boss = playing(created[2]);
  tick(250);
  expect(loop.volume).toBeCloseTo(0.03);
  expect(boss.volume).toBeCloseTo(0.05);
  loop.currentTime = 27.5;
  tick(250);
  expect(loop.src).toBe('');
  itemMusic({ ...village, personal: 'resume' });
  const returned = playing(created[3]);
  expect(returned.currentTime).toBe(27.5);
  tick(375);
  expect(returned.volume).toBeCloseTo(0.03);
  tick(375);
  expect(boss.src).toBe('');
  expect(returned.volume).toBeCloseTo(0.06);
});

it('scales both sides of the village return when the listener turns the volume down', () => {
  const tick = clock();
  itemMusic(first);
  const boss = playing(created[1]);
  itemMusic(village);
  const loop = playing(created[2]);
  tick(375);
  itemMusic({ id: village.id, volume: 0.006 });
  expect(boss.volume).toBeCloseTo(0.005, 5);
  expect(loop.volume).toBeCloseTo(0.003, 5);
  itemMusic({ id: village.id, volume: village.volume });
  expect(boss.volume).toBeCloseTo(0.05, 5);
  expect(loop.volume).toBeCloseTo(0.03, 5);
  tick(375);
  expect(boss.src).toBe('');
  expect(loop.volume).toBe(village.volume);
});

it('reduces the old track even before the next track can play', () => {
  const tick = clock();
  itemMusic(village);
  const loop = playing(created[1]);
  itemMusic(first);
  tick(50);
  itemMusic({ id: first.id, volume: 0.01 });
  expect(loop.volume).toBeCloseTo(0.006, 5);
  expect(created[2].volume).toBe(0);
  tick(450);
  expect(loop.src).toBe('');
});

it('releases stalled village transitions on schedule and preserves a suspended bookmark', () => {
  const tick = clock();
  itemMusic(village);
  const loop = playing(created[1]);
  loop.currentTime = 42;
  itemMusic(first);
  tick(500);
  expect(loop.src).toBe('');
  playing(created[2]);
  itemMusic({ ...village, personal: 'resume' });
  tick(750);
  expect(created[2].src).toBe('');
  itemMusic({ id: 0, suspend: true });
  itemMusic({ ...village, personal: 'resume' });
  expect(playing(created[4]).currentTime).toBe(42);
});

it('keeps the spare silent across loops until the server changes recordings', () => {
  const tick = clock();
  itemMusic({ ...first, offset: 41 });
  const one = playing(created[1]);
  tick(200);
  one.currentTime = 41.2;
  one.ontimeupdate?.();
  expect(created).toHaveLength(2);
  tick(500);
  one.currentTime = 41.7;
  one.ontimeupdate?.();
  const standby = created[2];
  expect(standby.src).toBe(second.url);
  expect(standby.volume).toBe(0);
  standby.readyState = 1;
  standby.duration = 182;
  one.currentTime = 0.1;
  tick(180000);
  one.ontimeupdate?.();
  expect(one.loop).toBe(true);
  expect(one.play).toHaveBeenCalledTimes(1);
  expect(one.pause).not.toHaveBeenCalled();
  expect(standby.play).not.toHaveBeenCalled();
  itemMusic({ ...second, offset: 0.2 });
  expect(created).toHaveLength(3);
  expect(standby.play).toHaveBeenCalledTimes(1);
  expect(standby.currentTime).toBeCloseTo(0.2);
  standby.onplaying!();
  tick(750);
  itemMusic({ ...second, offset: 95.2 });
  expect(standby.loop).toBe(true);
  expect(standby.play).toHaveBeenCalledTimes(1);
  expect(standby.volume).toBe(0.1);
  expect(one.src).toBe('');
});

it('preloads both successors in one fight and starts the freeze on the shared clock', () => {
  const tick = clock();
  itemMusic({ ...first, offset: 104 });
  const opening = playing(created[1]);
  const middle = created[2];
  expect(middle.src).toBe(second.url);
  itemMusic({ ...secondWithFinale, offset: 31 });
  playing(middle);
  tick(750);
  middle.ontimeupdate?.();
  expect(opening.src).toBe('');
  expect(created).toHaveLength(3);
  tick(250);
  middle.ontimeupdate?.();
  const finale = created[3];
  expect(finale.src).toBe(third.url);
  expect(finale.volume).toBe(0);
  finale.readyState = 1;
  tick(180000);
  middle.ontimeupdate?.();
  expect(finale.play).not.toHaveBeenCalled();

  itemMusic({ ...third, offset: 0.2 });
  expect(created).toHaveLength(4);
  expect(finale.currentTime).toBeCloseTo(0.2);
  finale.onplaying!();
  tick(100);
  expect(middle.volume).toBeCloseTo(0.05);
  expect(finale.volume).toBeCloseTo(0.05);
  tick(100);
  expect(middle.src).toBe('');
  expect(finale.volume).toBe(third.volume);
  itemMusic({ ...third, offset: 5.3 });
  expect(finale.play).toHaveBeenCalledTimes(1);
  expect(finale.currentTime).toBeCloseTo(0.2);
});

it('replaces a discarded preload when the listener rejoins phase two', () => {
  const tick = clock();
  const late = { ...secondWithFinale, offset: 35 };
  for (const interruption of [village, { id: 0, suspend: true }] as const) {
    itemMusic(late);
    playing(created.at(-1)!);
    const discarded = created.at(-1)!;
    expect(discarded.src).toBe(third.url);
    itemMusic(interruption);
    expect(discarded.src).toBe('');
    if (interruption === village) playing(created.at(-1)!);
    tick(750);
    itemMusic(late);
    const returned = playing(created.at(-1)!);
    tick(500);
    returned.ontimeupdate?.();
    const spare = created.at(-1)!;
    expect(spare.src).toBe(third.url);
    expect(spare.play).not.toHaveBeenCalled();
    spare.readyState = 4;
    itemMusic(third);
    expect(spare.play).toHaveBeenCalledTimes(1);
    stopItemMusic();
  }
});

it('starts the prepared freeze at zero without flushing the decoder with a seek', () => {
  clock();
  itemMusic({ ...secondWithFinale, offset: 35 });
  playing(created[1]);
  const spare = created[2];
  spare.readyState = 4;
  const seek = mock(() => {});
  Object.defineProperty(spare, 'currentTime', { get: () => 0, set: seek });
  itemMusic(third);
  expect(spare.play).toHaveBeenCalledTimes(1);
  expect(seek).not.toHaveBeenCalled();
});

it('warms immediately for a late arrival on a later loop', () => {
  clock();
  itemMusic({ ...first, offset: 130 });
  const loop = created[1];
  loop.duration = 126.52;
  loop.onloadedmetadata!();
  loop.onplaying!();
  expect(loop.currentTime).toBeCloseTo(3.48);
  expect(created[2].src).toBe(second.url);
  expect(created[2].play).not.toHaveBeenCalled();
});

it('lets the outgoing boss recording end without looping into the next track', () => {
  const tick = clock();
  for (const track of [second, village]) {
    itemMusic(first);
    const old = playing(created.at(-1)!);
    old.currentTime = old.duration - 0.1;
    itemMusic(track);
    const next = playing(created.at(-1)!);
    expect(old.loop).toBe(false);
    expect(next.loop).toBe(true);
    tick(100);
    old.onended!();
    tick(650);
    expect(old.src).toBe('');
    expect(next.src).toBe(track.url);
    expect(next.volume).toBe(track.volume);
    expect(next.pause).not.toHaveBeenCalled();
    stopItemMusic();
  }
});

it('matches a preload by both encounter and URL and handles unready metadata', () => {
  const tick = clock();
  for (const change of [
    { url: start.url },
    { snowMusic: { ...second.snowMusic, session: 9 } },
    {},
  ]) {
    itemMusic({ ...first, offset: 110 });
    playing(created.at(-1)!);
    const spare = created.at(-1)!;
    tick(5000);
    itemMusic({ ...second, ...change });
    const incoming = created.at(-1)!;
    expect(incoming === spare).toBe(!Object.keys(change).length);
    tick(80);
    playing(incoming);
    expect(incoming.currentTime).toBeCloseTo(0.08);
    stopItemMusic();
  }
});

it('drops failed speculation without disturbing the live track or retrying the preload', () => {
  const tick = clock();
  itemMusic({ ...first, offset: 110 });
  const live = playing(created[1]);
  const spare = created[2];
  spare.onerror!();
  live.ontimeupdate?.();
  expect(live.src).toBe(first.url);
  expect(spare.src).toBe('');
  expect(created).toHaveLength(3);
  itemMusic(second);
  const next = playing(created[3]);
  tick(750);
  expect(next.volume).toBe(0.1);
});

it('does not retry a failed preload when the listener rejoins the same phase', () => {
  clock();
  const late = { ...secondWithFinale, offset: 35 };
  itemMusic(late);
  playing(created[1]);
  created[2].onerror!();
  itemMusic({ id: 0, suspend: true });
  itemMusic(late);
  playing(created[3]);
  expect(created).toHaveLength(4);
  itemMusic(third);
  expect(created[4].src).toBe(third.url);
});

it('ignores stale callbacks on another interruption, including a rejected play', async () => {
  const tick = clock();
  itemMusic(village);
  const loop = playing(created[1]);
  loop.currentTime = 12;
  itemMusic(first);
  const boss = created[2];
  boss.play.mockRejectedValueOnce(new Error('interrupted'));
  playing(boss);
  tick(200);
  const stale = boss.onplaying!;
  itemMusic(second);
  const next = playing(created[3]);
  expect(loop.src).toBe('');
  expect(boss.volume).toBeCloseTo(0.04);
  stale();
  await Promise.resolve();
  tick(750);
  expect(next.volume).toBe(0.1);
  expect(boss.src).toBe('');
  itemMusic({ ...village, personal: 'resume' });
  expect(playing(created[4]).currentTime).toBe(12);
});

it('cancels both sides of a fade on failure, stop, suspension or round restart', () => {
  const tick = clock();
  for (const action of ['error', 'stop', 'suspend', 'restart']) {
    itemMusic(village);
    playing(created.at(-1)!);
    itemMusic(first);
    const incoming = playing(created.at(-1)!);
    tick(80);
    if (action === 'error') incoming.onerror!();
    if (action === 'stop') itemMusic({ id: 0 });
    if (action === 'suspend') itemMusic({ id: 0, suspend: true });
    if (action === 'restart') roundrestart();
    tick(1200);
    expect(created.every((audio) => !audio.src)).toBe(true);
    stopItemMusic();
  }
});

it('never fades radios, unrelated encounters or shared village playlist changes', () => {
  const tick = clock();
  itemMusic(first);
  playing(created[1]);
  itemMusic({ ...first, id: 4, snowMusic: { ...first.snowMusic, session: 4 } });
  expect(created[1].src).toBe('');
  playing(created[2]);
  itemMusic(start);
  expect(created[2].src).toBe('');
  const shared = { ...start, id: 6, snowMusic: village.snowMusic };
  itemMusic(shared);
  expect(created[3].src).toBe('');
  tick(1500);
  expect(playing(created[4]).currentTime).toBeCloseTo(16.5);
  itemMusic({ ...shared, id: 7 });
  expect(created[4].src).toBe('');
});

it('clears the outgoing passage on mute and ignores an obsolete volume packet', () => {
  const tick = clock();
  itemMusic(first);
  const old = playing(created[1]);
  itemMusic(second);
  const next = playing(created[2]);
  tick(30);
  itemMusic({ id: 3, volume: 0 });
  expect(old.src).toBe(first.url);
  itemMusic({ id: second.id, volume: 0 });
  tick(80);
  expect(old.src).toBe('');
  expect(next.src).toBe('');
});

it('does not leave an audible tail on a muted replacement start', () => {
  clock();
  itemMusic(first);
  const old = playing(created[1]);
  itemMusic({ ...village, volume: 0 });
  expect(old.src).toBe('');
  expect(created).toHaveLength(2);
});

it('defers a late preload until the village has let go of the spare', () => {
  const tick = clock();
  itemMusic(village);
  playing(created[1]);
  itemMusic({ ...first, offset: 110 });
  const boss = playing(created[2]);
  tick(200);
  boss.currentTime += 0.2;
  boss.ontimeupdate?.();
  expect(created).toHaveLength(3);
  tick(300);
  boss.currentTime += 0.3;
  boss.ontimeupdate?.();
  expect(created[1].src).toBe('');
  expect(created[3].src).toBe(second.url);
  const stale = created[3].onerror!;
  roundrestart();
  stale();
  expect(created.every((audio) => !audio.src)).toBe(true);
});

it('does not lose the saved position when a village return interrupts its own fade', () => {
  const tick = clock();
  itemMusic(village);
  const loop = playing(created[1]);
  itemMusic(first);
  playing(created[2]);
  tick(200);
  loop.currentTime = 31.7;
  itemMusic({ ...village, personal: 'resume' });
  const back = playing(created[3]);
  expect(back.currentTime).toBeCloseTo(31.7);
  tick(750);
  expect(back.volume).toBeCloseTo(0.06);
  expect(created.filter((audio) => audio.src)).toHaveLength(1);
});

it('releases an inaudible boss immediately on leaving the clearing', () => {
  const tick = clock();
  for (const reason of ['loading', 'waiting', 'seeking', 'paused']) {
    itemMusic(first);
    const old = created.at(-1)!;
    old.onloadedmetadata!();
    if (reason !== 'loading') old.onplaying!();
    if (reason === 'waiting') old.onwaiting!();
    if (reason === 'seeking') old.seeking = true;
    if (reason === 'paused') old.paused = true;
    const stale = old.onplaying!;
    itemMusic(village);
    expect(old.src).toBe('');
    stale();
    const loop = playing(created.at(-1)!);
    tick(750);
    expect(loop.volume).toBeCloseTo(0.06);
    stopItemMusic();
  }
});

it('retires an outgoing decoder that stalls during the overlap', () => {
  clock();
  itemMusic(first);
  const old = playing(created[1]);
  itemMusic(village);
  playing(created[2]);
  old.onwaiting?.();
  expect(old.src).toBe('');
});
