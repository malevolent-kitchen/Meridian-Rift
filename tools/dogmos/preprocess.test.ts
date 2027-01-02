import { afterEach, expect, test } from 'bun:test';
import { existsSync, mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { prepareTgs } from '../build/lib/tgs';
import { applyEdits, stage } from './preprocess';

const roots: string[] = [];
function fixture() {
  const root = mkdtempSync(join(tmpdir(), 'atmos-'));
  roots.push(root);
  return root;
}

async function project(patches: string[] = [], replacements = {}) {
  const root = fixture();
  await Bun.write(
    join(root, 'modular/modules/dogmos/rules.json'),
    JSON.stringify({ patches, replacements }),
  );
  return root;
}

afterEach(() => {
  for (const root of roots.splice(0))
    rmSync(root, { recursive: true, force: true });
});

test('off leaves the project alone without loading native files or reading patches', async () => {
  const root = fixture();
  const input = '#include "missing.dm"\n';
  expect(await stage(root, input, false)).toBe(input);
  expect(existsSync(join(root, 'artifacts'))).toBeFalse();
});

test('the compiler sees a new gas caller and the original file stays unchanged', async () => {
  const root = await project();
  const body =
    '/proc/measurement(datum/gas_mixture/air)\n\treturn air.temperature\n';
  await Bun.write(join(root, 'code/new.dm'), body);
  await Bun.write(
    join(root, 'code/index.dm'),
    '#include "new.dm"\n#include "plain.dm"\n',
  );
  await Bun.write(join(root, 'code/plain.dm'), '/obj/plain\n');
  const dme = '#include "code\\index.dm"\n';
  const result = await stage(root, dme, true);
  expect(result).toContain('#include "artifacts\\dogmos\\code\\index.dm"');
  const file = (path: string) => Bun.file(join(root, path)).text();
  expect(await file('code/new.dm')).toBe(body);
  expect(await file('artifacts/dogmos/code/index.dm')).toContain(
    '..\\..\\..\\code\\plain.dm',
  );
  expect(await file('artifacts/dogmos/code/new.dm')).toContain(
    'return air.return_temperature()',
  );
  await Bun.write(join(root, 'code/new.dm'), '/obj/another\n');
  expect(await stage(root, dme, true)).toContain(dme);
});

test('preserves nearby changes and rejects ambiguous or missing code', () => {
  const patch = '@@ -1,2 +1,2 @@\n /proc/test()\n-\told()\n+\tnew()\n';
  const old = '/proc/test()\n\told()\n';
  const edit = (text: string) => applyEdits('code/test.dm', text, patch);
  expect(edit(`// other change\n${old}`)).toBe(
    '// other change\n/proc/test()\n\tnew()\n',
  );
  expect(() => edit(old + old)).toThrow('code/test.dm');
  expect(() => edit('/proc/test()\n\tchanged()\n')).toThrow('code/test.dm');
});

test('leaves optional generated includes to the compiler', async () => {
  const root = await project();
  const source =
    '#ifdef ALL_TEMPLATES\n#include "_maps/templates.dm"\n#endif\n';
  expect(await stage(root, source, true)).toContain(source);
});

test('rejects malformed patch lines instead of silently dropping a character', () => {
  expect(() =>
    applyEdits('a.dm', 'old\n', '@@ -1 +1 @@\n-old\n!bad\n+new\n'),
  ).toThrow('a.dm');
});

test('a missing rules file fails the enabled build', async () => {
  const root = fixture();
  await expect(stage(root, '', true)).rejects.toThrow('rules.json');
});

test('stops on an upstream engine change and names the file to review', async () => {
  const root = await project([], { 'engine.dm': 'old' });
  await Bun.write(join(root, 'engine.dm'), 'changed\n');
  await expect(stage(root, '#include "engine.dm"\n', true)).rejects.toThrow(
    'engine.dm',
  );
});

test('names the patch to edit if the old lines change', async () => {
  const root = await project(['example.patch']);
  const mod = join(root, 'modular/modules/dogmos');
  await Bun.write(
    join(mod, 'patches/example.patch'),
    '--- a/a.dm\n+++ b/a.dm\n@@ -1 +1 @@\n-old\n+new\n',
  );
  await Bun.write(join(root, 'a.dm'), 'edited\n');
  await expect(stage(root, '#include "a.dm"\n', true)).rejects.toThrow(
    'example.patch',
  );
});

test('routes a shared child through every parent regardless of discovery order', async () => {
  const root = await project();
  await Bun.write(join(root, 'a.dm'), '#include "child.dm"\n');
  await Bun.write(join(root, 'b.dm'), '#include "a.dm"\n');
  await Bun.write(
    join(root, 'child.dm'),
    '/proc/read(datum/gas_mixture/mix)\n\treturn mix.temperature\n',
  );
  const projectFile = '#include "a.dm"\n#include "b.dm"\n';
  const dme = await stage(root, projectFile, true);
  expect(dme).toContain('artifacts\\dogmos\\a.dm');
  expect(dme).toContain('artifacts\\dogmos\\b.dm');
  expect(await stage(root, projectFile, false)).toBe(projectFile);
});

test('a missing patch group stops conversion', async () => {
  const root = await project(['missing.patch']);
  await expect(stage(root, '', true)).rejects.toThrow('missing.patch');
});

test('finds an inherited mixture in another file and skips commented includes', async () => {
  const root = await project();
  const comment = '/*\n#include "../outside.dm"\n#include "caller.dm"\n*/\n';
  await Bun.write(
    join(root, 'caller.dm'),
    '/obj/tank/small/proc/read()\n\treturn contents_air.volume\n',
  );
  await Bun.write(
    join(root, 'tank.dm'),
    '/obj/tank\n\tvar/datum/gas_mixture/contents_air\n',
  );
  const projectFile = comment + '#include "caller.dm"\n#include "tank.dm"\n';
  const result = await stage(root, projectFile, true);
  expect(result).toContain(comment);
  expect(
    await Bun.file(join(root, 'artifacts/dogmos/caller.dm')).text(),
  ).toContain('contents_air.return_volume()');
});

test('TGS stages Dogmos and preserves native callback names', async () => {
  const root = await project();
  const dme = join(root, 'tgstation.dme');
  await Bun.write(dme, '#include "code\\test.dm"\n');
  await Bun.write(join(root, 'code/test.dm'), '/datum/proc/dogmos_react()\n');
  for (const file of [
    'code/__DEFINES/dogmos_bindings.dm',
    'code/__DEFINES/dogmos_contract.dm',
    'dogmos.lock.json',
    'dogmos-linux.lock.json',
    'dogmos.dll',
    'libdogmos_in_process.so',
  ]) {
    await Bun.write(join(root, file), Bun.file(file));
  }
  const previous = process.env.USE_DOGMOS;
  try {
    process.env.USE_DOGMOS = '1';
    await prepareTgs(dme, true);
    expect(await Bun.file(dme).text()).toBe(
      '#define TGS\n#define DOGMOS_BUILD\n#include "code\\test.dm"\n',
    );
  } finally {
    if (previous === undefined) delete process.env.USE_DOGMOS;
    else process.env.USE_DOGMOS = previous;
  }
}, 30000);
