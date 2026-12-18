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
  seeking = false;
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
    itemMusic(reset === 'visit' ? personal : { ...resume, id: reset === 'session' ? 4 : 2 });
    const loop = created[created.length - 1];
    loop.onloadedmetadata!();
    expect(loop.currentTime).toBe(0);
    stopItemMusic();
  }
});
