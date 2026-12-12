import { expect, test } from 'bun:test';
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { prepareTgs } from '../tgs';
import * as pascal from './index';

test('local compilation uses a separate DME and publishes standard filenames only on success', async () => {
  const dir = mkdtempSync(join(tmpdir(), 'pascal-'));
  const dme = join(dir, 'tgstation.dme');
  const initial = '#include "code\\test.dm"\n';
  const output = join(dir, 'tgstation.dmb');
  try {
    writeFileSync(dme, initial);
    mkdirSync(join(dir, 'code'));
    writeFileSync(join(dir, 'code/test.dm'), '/datum/proc/read_me()\n');
    writeFileSync(output, 'old');
    expect(typeof pascal.compileLocal).toBe('function');
    await expect(pascal.compileLocal(dme, async () => { throw new Error('failed'); })).rejects.toThrow();
    expect(readFileSync(output, 'utf8')).toBe('old');
    await pascal.compileLocal(dme, async staged => {
      const text = readFileSync(staged, 'utf8');
      expect(text).toContain('#define read_me ReadMe');
      expect(text).not.toContain('#define TGS');
      writeFileSync(staged.replace(/\.dme$/, '.dmb'), 'compiled');
      writeFileSync(staged.replace(/\.dme$/, '.rsc'), 'resources');
    });
    expect(readFileSync(output, 'utf8')).toBe('compiled');
    expect(readFileSync(join(dir, 'tgstation.rsc'), 'utf8')).toBe('resources');
    expect(readFileSync(dme, 'utf8')).toBe(initial);
  } finally {
    rmSync(dir, { recursive: true });
  }
});

test('TGS stages aliases by default, preserves a rollback switch and regenerates after edits', async () => {
  const root = mkdtempSync(join(tmpdir(), 'tgs-'));
  const dme = join(root, 'test.dme');
  const initial = '#include "code\\test.dm"\n';
  const read = () => readFileSync(dme, 'utf8');
  try {
    writeFileSync(dme, initial);
    await prepareTgs(dme, false, '1');
    expect(read()).toBe('#define TGS\n' + initial);
    writeFileSync(dme, initial);
    await prepareTgs(dme, true, '0');
    expect(read()).toBe('#define TGS\n' + initial);
    writeFileSync(dme, initial);
    mkdirSync(join(root, 'code'));
    const file = join(root, 'code/test.dm');
    const src = '/datum/proc/test_name()\n';
    writeFileSync(file, src);
    await prepareTgs(dme, true);
    expect(read()).toContain('#define test_name TestName\n');
    expect(read()).toContain('#define DEPLOY_PASCAL_PROCS\n');
    expect(readFileSync(join(root, 'artifacts/pascal/aliases.json'), 'utf8')).toContain('TestName');
    expect(readFileSync(file, 'utf8')).toBe(src);
    await expect(prepareTgs(dme, true, '1')).rejects.toThrow();
    writeFileSync(dme, initial);
    writeFileSync(file, src + '/datum/proc/TestName()\n');
    await prepareTgs(dme, true, '1');
    expect(read()).toContain('#define test_name TestName2\n');
    writeFileSync(dme, initial + '#include "external\\unscanned.dm"\n');
    await expect(prepareTgs(dme, true)).rejects.toThrow();
    writeFileSync(dme, initial);
    writeFileSync(file, '/* broken');
    await expect(prepareTgs(dme, true, '1')).rejects.toThrow();
    expect(read()).toBe(initial);
  } finally {
    rmSync(root, { recursive: true });
  }
});
