import { expect, test } from 'bun:test';
import { prepare } from './index';

const dme = '#include "code\\base.dm"\n#include "modular_nova\\extra.dm"\n';

function compile(base: string, nova = '', lua = '') {
  return prepare(dme, new Map([
    ['code/base.dm', base],
    ['modular_nova/extra.dm', nova],
    ['lua/helpers.lua', lua],
  ]));
}

test('new modular identifiers, engine names and same stems reserve numbered aliases', () => {
  const base = '/datum/proc/read_me()\n/datum/proc/read__me()\n/atom/proc/_Click()\n';
  const nova = '/obj/read_me()\n/obj/proc/ReadMe()\n/obj/var/README2\n';
  const result = compile(base, nova);
  expect(result.aliases.get('read__me')).toBe('ReadMe3');
  expect(result.aliases.get('read_me')).toBe('ReadMe4');
  expect(result.aliases.get('_Click')).toBe('Click2');
  expect(result.dme).toContain('#define read_me ReadMe4\n');
  expect(compile(base, nova + '#define ReadMe3 42\n').aliases.get('read_me')).toBe('ReadMe5');
});

test('preserves signals, switch labels, comments, interpolated calls and references', () => {
  const source = [
    "#warn You're compiling",
    '/datum/proc/ui_act()',
    '#define COMSIG_UI_ACT "ui_act"',
    '/* outer /* nested */ var/ui_act */',
    '// no macro here \\',
    'var/ui_act',
    '\tif("ui_act")',
    '\t\treturn "[src.ui_act()] [PROC_REF(ui_act)]"',
    '\tCRASH("invalid ui_act")',
  ].join('\n');
  expect(compile(source).aliases.get('ui_act')).toBe('UiAct');
});

test('preserves global, verb, macro, Lua, literal dispatch and engine contracts', () => {
  const names = ['do_work', 'use_it', 'is_fast', 'lua_call', 'load_thing', 'by_path',
    'toggle_resting', 'has_var', 'raw_call', 'get_step', 'other_var'];
  const source = names.map(n => '/datum/proc/' + n + '()').join('\n') + '\n' + [
    '/proc/do_work()', '/mob/verb/use_it()', '#define is_fast(x) x',
    'call(x, "load_thing")()', 'text2path("/datum/proc/by_path")',
    'var/has_var', 'var/info = @{"raw_call"}', '/obj/var/other_var',
  ].join('\n');
  expect(compile(source, '', 'd:lua_call()').aliases.size).toBe(0);
});

test('preserves turf methods called by name from the native pathfinder', () => {
  const methods = ['get_nav_cost_flags', 'nav_blocker_can_pass', 'nav_bake'];
  const turfs = Array.from({ length: 51 }, (_, i) => '/turf/test' + i);
  const source = [...turfs, ...methods.map(n => '/turf/proc/' + n + '()'), '/turf/proc/local_only()'];
  expect([...compile(source.join('\n')).aliases.keys()]).toEqual(['local_only']);
});

test('mixed files preserve variables and strings and rewrite just proc tokens', () => {
  const source = '/datum/proc/ui_data()\n\tvar/ui_data = src.ui_data ()\n\treturn "[ui_data] [ui_data()] [PROC_REF(ui_data)]"';
  const result = compile(source);
  expect(result.aliases.get('ui_data')).toBe('UiData');
  expect([...result.overlays.values()]).toEqual([
    '/datum/proc/UiData()\n\tvar/ui_data = src.UiData ()\n\treturn "[ui_data] [UiData()] [PROC_REF(UiData)]"',
  ]);
  expect(result.dme).toContain('#undef ui_data');
  expect(compile(source + '\ncall(src, "ui_data")()').aliases.has('ui_data')).toBeFalse();
});

test('fails on unfinished literals and nested block comments', () => {
  expect(() => compile('var/test = "broken')).toThrow();
  expect(() => compile('/* outer /* inner */')).toThrow();
});
