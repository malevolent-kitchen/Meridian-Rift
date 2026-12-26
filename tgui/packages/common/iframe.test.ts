// THIS IS AN APHELION UI FILE
import { expect, it } from 'bun:test';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';

const page = readFileSync(
  join(import.meta.dir, '..', '..', 'public', 'iframe.html'),
  'utf8',
);
const script = page.match(/<script[^>]*>([\s\S]*)<\/script>/)![1];

/** Runs the real storage page over `records`, which stands in for its database */
function openPage(records: Map<string, unknown>) {
  const succeed = (result: unknown) => {
    const request: { result: unknown; onsuccess?: () => void } = { result };
    queueMicrotask(() => request.onsuccess?.());
    return request;
  };
  const find = (query: any) =>
    [...records.keys()].filter((id) =>
      query.partsOf
        ? id.startsWith(`["${query.partsOf}",`)
        : id === JSON.stringify(query),
    );
  const store = {
    get: (key: any) => succeed(records.get(JSON.stringify(key))),
    getAll: (query: any) => succeed(find(query).map((id) => records.get(id))),
    put: (value: any, key: any) => records.set(JSON.stringify(key), value),
    delete: (query: any) => {
      for (const id of find(query)) records.delete(id);
    },
  };
  const db = { transaction: () => ({ objectStore: () => store }) };

  let receive: (event: any) => void = () => {};
  new Function(
    'window',
    'document',
    'navigator',
    'indexedDB',
    'IDBKeyRange',
    script,
  )(
    {
      addEventListener: (_type: string, listener: typeof receive) => {
        receive = listener;
      },
      parent: { postMessage: () => {} },
    },
    {},
    {},
    { open: () => succeed(db) },
    { bound: ([key]: [string]) => ({ partsOf: key }) },
  );
  return {
    set: (value: unknown) =>
      receive({ data: { type: 'set', key: 'chat-messages', value } }),
    get: () =>
      new Promise((resolve) => {
        const postMessage = (reply: any) => resolve(reply.value);
        receive({
          data: { type: 'get', key: 'chat-messages' },
          source: { postMessage },
        });
      }),
  };
}

const lines = (count: number) =>
  Array.from({ length: count }, (_, index) => ({
    html: `${index} `.padEnd(290, 'x'),
  }));

it('saves a long log in parts, so Chromium keeps it inside its database', async () => {
  const records = new Map<string, unknown>();
  const { get, set } = openPage(records);
  set(lines(1000));
  expect(await get()).toEqual(lines(1000));
  expect(records.size).toBeGreaterThan(1);

  set(lines(2));
  expect(await get()).toEqual(lines(2));
  expect(records.size).toBe(1);
});

it('replaces a long log that was saved in one piece', async () => {
  const records = new Map<string, unknown>([['"chat-messages"', lines(900)]]);
  const { get, set } = openPage(records);
  expect(await get()).toEqual(lines(900));
  set(lines(1000));
  expect(await get()).toEqual(lines(1000));
});
