import { expect, test } from 'bun:test';
import { checkTrees } from './tree';

const base = '\t<object file="code/base.dm:1">datum\n' +
  '\t\t<proc file="code/base.dm:2">do_this</proc>\n' +
  '\t\t<var file="code/base.dm:3">do_this</var>\n' +
  '\t\t<object file="modular/features/example/code/test.dm:1">child\n' +
  '\t\t\t<proc file="modular/features/example/code/test.dm:2">do_this</proc>\n';
const aliases = { do_this: 'DoThis' };
const staged = base.replaceAll('do_this</proc>', 'DoThis</proc>')
  .replaceAll('code/base.dm', 'artifacts\\proc-optimizations\\code\\base.dm');

test('only proc names and the staging prefix can change', () => {
  expect(checkTrees(base, staged, aliases)).toBe(5);
  const child = '\t\t\t<proc file="modular/features/example/code/test.dm:2">DoThis</proc>\n';
  for (const invalid of [
    staged.replace('do_this</var>', 'DoThis</var>'),
    staged.replace('test.dm:2', 'test.dm:3'),
    staged + child,
    staged.replace(child, ''),
  ]) expect(() => checkTrees(base, invalid, aliases), invalid).toThrow();
});

test('DM emits /image procs at depth one', () => {
  const row = '\t<proc file="code/overlays.dm:120">add_overlay</proc>\n';
  expect(checkTrees(row, row.replace('add_overlay', 'AddOverlay'), { add_overlay: 'AddOverlay' })).toBe(1);
});

test('rejects missing or partial transformations and empty dumps', () => {
  expect(() => checkTrees(base, base, aliases)).toThrow();
  expect(() => checkTrees(base, base.replace('do_this', 'DoThis'), aliases)).toThrow();
  expect(() => checkTrees('', '', aliases)).toThrow();
});

test('allows only the deployment trace helpers in the error handler', () => {
  const helpers = ['decode_proc_trace', 'decode_proc_frame']
    .map(name => '\t<proc file="code/modules/error_handler/error_handler.dm:10">' + name + '</proc>\n')
    .join('');
  expect(checkTrees(base, staged + helpers, aliases)).toBe(5);
  expect(() => checkTrees(base, staged + helpers.replace('decode_proc_trace', 'extra'), aliases)).toThrow();
  expect(() => checkTrees(base, staged + helpers.replace('error_handler.dm', 'other.dm'), aliases)).toThrow();
});

test('each listed move needs one global at the original source location', () => {
  const before = '\t<object>datum\n\t\t<proc file="src.dm:1">do_this</proc>\n';
  const after = '\t<object>datum\n\t<proc file="artifacts/proc-optimizations/src.dm:1">DoThis</proc>\n';
  const moves = { do_this: '/datum' };
  expect(checkTrees(before, after, aliases, moves)).toBe(2);
  expect(() => checkTrees(before, after, aliases)).toThrow();
  expect(() => checkTrees(before, after + after, aliases, moves)).toThrow();
  expect(() => checkTrees(before, after.replace(':1', ':2'), aliases, moves)).toThrow();
  expect(() => checkTrees(before, after, aliases, { do_this: '/atom' })).toThrow();
  expect(() => checkTrees(before, after, aliases, { ...moves, missing: '/atom' })).toThrow();
  expect(() => checkTrees(base, staged, aliases, moves)).toThrow();
});
