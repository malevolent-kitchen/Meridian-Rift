// THIS IS AN APHELION UI FILE
import {
  afterEach,
  beforeEach,
  expect,
  type Mock,
  spyOn,
  test,
} from 'bun:test';
import { preferenceAsset, unpackPreferences } from './preferenceAsset';
import type { ServerData } from './types';

test('restores feature and marking names in their original order', () => {
  const file = unpackPreferences({
    species_feature_names: ['ears', 'tail'],
    species: {
      human: { enabled_features: [1, 0] },
      moth: { enabled_features: [] },
    },
    limbs_and_markings: {
      marking_choices: { leg: ['Stripes', 'Spots'], arm: ['Spots'] },
      marking_icon_ids: { Spots: 1, Stripes: 2 },
    },
  } as unknown as ServerData);
  expect(file.species.human.enabled_features).toEqual(['tail', 'ears']);
  expect(file.species.moth.enabled_features).toEqual([]);
  expect(file.limbs_and_markings?.marking_icons).toEqual({
    leg: {
      Stripes: 'body_marking___leg___2',
      Spots: 'body_marking___leg___1',
    },
    arm: { Spots: 'body_marking___arm___1' },
  });
  expect(unpackPreferences(file)).toBe(file);
});

const a = 'asset.0123456789abcdef0123456789abcdef.json';
const b = 'https://example.test/fe/asset.fedcba9876543210fedcba9876543210.json';

let fetched: Mock<typeof fetch>;
beforeEach(() => {
  let count = 0;
  fetched = spyOn(globalThis, 'fetch').mockImplementation((async () =>
    Response.json(++count)) as unknown as typeof fetch);
});
afterEach(() => {
  fetched.mockRestore();
});

test('reuses one hashed build and reloads a replacement or a plain name', async () => {
  const read = preferenceAsset<number>();
  const first = read(a);
  expect(read(a)).toBe(first);
  expect(await first).toBe(1);
  expect(await read(a)).toBe(1);
  expect(await read(b)).toBe(2);
  expect(await read(a)).toBe(3);
  expect(await read('preferences.json')).toBe(4);
  expect(await read('preferences.json')).toBe(5);
  expect(fetched).toHaveBeenCalledTimes(5);
});

test('a bad response is retried and a late failure cannot evict a newer build', async () => {
  const read = preferenceAsset<number>();
  fetched.mockResolvedValueOnce(new Response('invalid'));
  await expect(read(a)).rejects.toThrow();
  expect(await read(a)).toBe(1);
  fetched.mockResolvedValueOnce(new Response('invalid'));
  const old = read(b);
  const next = read(a);
  await expect(old).rejects.toThrow();
  expect(read(a)).toBe(next);
  expect(await next).toBe(2);
  expect(fetched).toHaveBeenCalledTimes(4);
});
