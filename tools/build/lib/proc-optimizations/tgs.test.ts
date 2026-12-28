import { afterEach, beforeEach, expect, test } from 'bun:test';
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { prepareTgs } from '../tgs';
import { compileLocal, readSources } from './index';

const initial = '#include "code\\test.dm"\n';
const previous = process.env.DEPLOY_GLOBAL_PROCS;
const previousDogmos = process.env.USE_DOGMOS; // @mod ADDITION - DOGMOS
let root: string, dme: string, file: string;
const read = (path: string) => readFileSync(path, 'utf8');
const manifest = (name: string) => JSON.parse(read(join(root, 'artifacts/proc-optimizations', name)));

beforeEach(() => {
  root = mkdtempSync(join(tmpdir(), 'proc-optimizations-'));
  dme = join(root, 'tgstation.dme');
  file = join(root, 'code/test.dm');
  mkdirSync(join(root, 'code'));
  writeFileSync(dme, initial);
  delete process.env.DEPLOY_GLOBAL_PROCS;
  delete process.env.USE_DOGMOS; // @mod ADDITION - DOGMOS
});

afterEach(() => {
  if (previous === undefined) delete process.env.DEPLOY_GLOBAL_PROCS;
  else process.env.DEPLOY_GLOBAL_PROCS = previous;
  if (previousDogmos !== undefined) process.env.USE_DOGMOS = previousDogmos; // @mod ADDITION - DOGMOS
  rmSync(root, { recursive: true });
});

function compile(staged: string) {
  writeFileSync(staged.replace(/\.dme$/, '.dmb'), 'compiled');
  writeFileSync(staged.replace(/\.dme$/, '.rsc'), 'resources');
}

test.each([
  ['modular/modules/example/code', 'modular/overrides/code'],
  ['modular_nova/modules/example/code', 'modular_aphelion/master_files/code'],
])('the source scanner reads %s and %s for comparison reports', async (feature, override) => {
  const paths = [feature + '/test.dm', override + '/test.dm'];
  for (const dir of [feature, override]) {
    mkdirSync(join(root, dir), { recursive: true });
    writeFileSync(join(root, dir, 'test.dm'), dir);
  }
  const includes = paths.map(path => '#include "' + path.replaceAll('/', '\\') + '"\n').join('');
  const sources = await readSources(root, includes);
  expect(paths.map(path => sources.get(path))).toEqual([feature, override]);
});

test('local builds publish the compiler output only after success', async () => {
  writeFileSync(file, '/datum/proc/read_me()\n');
  writeFileSync(join(root, 'tgstation.dmb'), 'old');
  await expect(compileLocal(dme, async () => { throw new Error('failed'); })).rejects.toThrow('failed');
  expect(read(join(root, 'tgstation.dmb'))).toBe('old');
  await compileLocal(dme, async staged => {
    const text = read(staged);
    expect(text).toContain('#define read_me ReadMe');
    expect(text).not.toContain('#define TGS');
    compile(staged);
  });
  expect(read(join(root, 'tgstation.dmb'))).toBe('compiled');
  expect(read(join(root, 'tgstation.rsc'))).toBe('resources');
  expect(read(dme)).toBe(initial);
});

test('TGS skips aliases outside deployment mode or with the rollback switch', async () => {
  await prepareTgs(dme, false, '1');
  expect(read(dme)).toBe('#define TGS\n' + initial);
  writeFileSync(dme, initial);
  await prepareTgs(dme, true, '0');
  expect(read(dme)).toBe('#define TGS\n' + initial);
});

test('TGS regenerates aliases from a fresh DME and leaves the source intact', async () => {
  const src = '/datum/proc/test_name()\n';
  writeFileSync(file, src);
  await prepareTgs(dme, true);
  expect(read(dme)).toContain('#define test_name TestName\n');
  expect(read(dme)).toContain('#define DEPLOY_PROC_OPTIMIZATIONS\n');
  expect(manifest('aliases.json')).toEqual({ test_name: 'TestName' });
  expect(read(file)).toBe(src);
  await expect(prepareTgs(dme, true, '1')).rejects.toThrow();
  writeFileSync(dme, initial);
  writeFileSync(file, src + '/datum/proc/TestName()\n');
  await prepareTgs(dme, true, '1');
  expect(read(dme)).toContain('#define test_name TestName2\n');
});

test('TGS leaves the DME intact if the scan fails', async () => {
  const unscanned = initial + '#include "external\\unscanned.dm"\n';
  writeFileSync(file, '/datum/proc/test_name()\n');
  writeFileSync(dme, unscanned);
  await expect(prepareTgs(dme, true)).rejects.toThrow('unscanned.dm');
  expect(read(dme)).toBe(unscanned);
  writeFileSync(dme, initial);
  writeFileSync(file, '/* broken');
  await expect(prepareTgs(dme, true)).rejects.toThrow('test.dm');
  expect(read(dme)).toBe(initial);
});

// @mod ADDITION START - DOGMOS
test('native replacements do not disable stock optimizations or compile as optimized sources', async () => {
  const replacements = 'modular/modules/dogmos/replacements';
  mkdirSync(join(root, replacements), { recursive: true });
  writeFileSync(join(root, replacements, 'test.dm'), '/datum/proc/read_me()\n\treturn "read_me"\n');
  writeFileSync(file, '/datum/proc/read_me()\n');
  await prepareTgs(dme, true);
  expect(manifest('aliases.json')).toEqual({ read_me: 'ReadMe' });
  writeFileSync(dme, initial + '#include "' + replacements + '/test.dm"\n');
  await expect(prepareTgs(dme, true)).rejects.toThrow('Unscanned DM input');
});
// @mod ADDITION END

test('TGS and local builds share the global pass and discard stale moves', async () => {
  const src = '/atom/proc/get_material_slots()\n\treturn material_slots?.Copy()\n/obj/read()\n\treturn get_material_slots()\n';
  writeFileSync(file, src);
  await prepareTgs(dme, true);
  const staged = read(dme);
  expect(staged).toContain('"GetMaterialSlots" = /atom');
  expect(manifest('globals.json')).toEqual({ get_material_slots: '/atom' });
  writeFileSync(dme, initial);
  await compileLocal(dme, async path => {
    expect('#define TGS\n' + read(path)).toBe(staged);
    compile(path);
  });
  process.env.DEPLOY_GLOBAL_PROCS = '0';
  await prepareTgs(dme, true);
  expect(manifest('globals.json')).toEqual({});
  expect(read(dme)).toContain('#define get_material_slots GetMaterialSlots');
  expect(read(dme)).not.toContain('artifacts\\proc-optimizations\\code\\test.dm');
  expect(read(file)).toBe(src);
});
