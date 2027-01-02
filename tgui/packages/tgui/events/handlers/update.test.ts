// THIS IS AN APHELION UI FILE

import { afterEach, expect, mock, test } from 'bun:test';
import { gameDataAtom, store, suspendedAtom } from '../store';
import { update } from './update';

const send = (payload: object) =>
  update(payload as Parameters<typeof update>[0]);
const settings = () => store.get(gameDataAtom).settings;

const originalData = store.get(gameDataAtom);
const originalSuspended = store.get(suspendedAtom);

afterEach(() => {
  store.set(gameDataAtom, originalData);
  store.set(suspendedAtom, originalSuspended);
});

test('a changed part takes its place, the others stay as they are, and a null one goes', () => {
  store.set(gameDataAtom, {});
  store.set(suspendedAtom, false);
  send({
    data: { name: 'Ann', settings: { looks: { hair: 'red' }, texts: ['a'] } },
  });
  const { texts } = settings();

  const heard = mock(() => {});
  const stop = store.sub(gameDataAtom, heard);
  send({ data: [], data_parts: { settings: { looks: { hair: 'blue' } } } });
  stop();
  expect(heard).toHaveBeenCalledTimes(1);
  expect(store.get(gameDataAtom)).toEqual({
    name: 'Ann',
    settings: { looks: { hair: 'blue' }, texts: ['a'] },
  });
  expect(settings().texts).toBe(texts);

  send({ data: [], data_parts: { settings: { looks: null } } });
  expect(settings()).toEqual({ texts: ['a'] });
});
