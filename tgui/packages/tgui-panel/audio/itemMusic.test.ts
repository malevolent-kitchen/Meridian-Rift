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
