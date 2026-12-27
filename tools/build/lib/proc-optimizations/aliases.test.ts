import { expect, test } from 'bun:test';
import { prepare } from './index';

const dme = '#include "code\\base.dm"\n#include "modular\\features\\example\\code\\extra.dm"\n';

function plan(base: string, feature = '', lua = '') {
  return prepare(dme, new Map([
    ['code/base.dm', base],
    ['modular/features/example/code/extra.dm', feature],
    ['lua/helpers.lua', lua],
  ]));
}

test('numbered aliases avoid collisions with modular names, engine names and other aliases', () => {
  const base = '/datum/proc/read_me()\n/datum/proc/read__me()\n/atom/proc/_Click()\n';
  const feature = '/obj/read_me()\n/obj/proc/ReadMe()\n/obj/var/README2\n';
  const result = plan(base, feature);
  expect([...result.aliases]).toEqual([['_Click', 'Click2'], ['read__me', 'ReadMe3'], ['read_me', 'ReadMe4']]);
  expect(result.dme).toContain('#define read_me ReadMe4\n');
  expect(plan(base, feature + '#define ReadMe3 42\n').aliases.get('read_me')).toBe('ReadMe5');
});

test('signals, switch labels and comments do not block aliases', () => {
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
  expect(plan(source).aliases.get('ui_act')).toBe('UiAct');
});

test('globals, verbs, macros, Lua, strings and engine calls keep their names', () => {
  const names = ['do_work', 'use_it', 'is_fast', 'lua_call', 'load_thing', 'by_path',
    'toggle_resting', 'raw_call', 'get_step'];
  const source = names.map(n => '/datum/proc/' + n + '()').join('\n') + '\n' + [
    '/proc/do_work()', '/mob/verb/use_it()', '#define is_fast(x) x',
    'call(x, "load_thing")()', 'text2path("/datum/proc/by_path")',
    'var/info = @{"raw_call"}',
  ].join('\n');
  expect(plan(source, '', 'd:lua_call()').aliases.size).toBe(0);
});

test('preserves turf methods called by name from the native pathfinder', () => {
  const methods = ['get_nav_cost_flags', 'nav_blocker_can_pass', 'nav_bake'];
  const turfs = Array.from({ length: 51 }, (_, i) => '/turf/test' + i);
  const source = [...turfs, ...methods.map(n => '/turf/proc/' + n + '()'), '/turf/proc/local_only()'];
  expect([...plan(source.join('\n')).aliases.keys()]).toEqual(['local_only']);
});

test('mixed files preserve variables and strings and rewrite just proc tokens', () => {
  const source = '/datum/proc/ui_data()\n\tvar/ui_data = src.ui_data ()\n\treturn "[ui_data] [ui_data()] [PROC_REF(ui_data)]"';
  const result = plan(source);
  expect(result.aliases.get('ui_data')).toBe('UiData');
  expect([...result.overlays.values()]).toEqual([
    '/datum/proc/UiData()\n\tvar/ui_data = src.UiData ()\n\treturn "[ui_data] [UiData()] [PROC_REF(UiData)]"',
  ]);
  expect(result.dme).toContain('#undef ui_data');
  expect(plan(source + '\ncall(src, "ui_data")()').aliases.has('ui_data')).toBeFalse();
});

test('new mixed names need no list entry, even if the first call precedes the variable', () => {
  const source = '/datum/proc/read_sensor()\n\treturn 1\n';
  const extra = '/obj/read_sensor()\n\tvar/read_sensor = src.read_sensor()\n\treturn read_sensor\n';
  for (const move of [false, true]) {
    const result = prepare(dme, new Map([['code/base.dm', source], ['modular/features/example/code/extra.dm', extra]]), move);
    expect(result.aliases.get('read_sensor')).toBe('ReadSensor');
    expect([...result.overlays.values()]).toEqual([extra.replaceAll('read_sensor()', 'ReadSensor()')]);
    expect(result.dme).toContain('#undef read_sensor\n#include "artifacts');
    expect(result.globals.size).toBe(0);
  }
});

test('an object path and a proc can share a name', () => {
  const source = '/datum/proc/read_sensor()\n/obj/read_sensor\n/proc/run()\n' +
    '\tvar/obj/thing = new\n\tthing.read_sensor()\n\treturn new /obj/read_sensor()\n';
  const result = plan(source);
  expect([...result.overlays.values()]).toEqual([source.replace('proc/read_sensor()', 'proc/ReadSensor()')
    .replace('thing.read_sensor()', 'thing.ReadSensor()')]);
});

test('ambiguous macro arguments and nested includes keep the source name', () => {
  const source = '/datum/proc/read_sensor()\n';
  for (const extra of [
    '#define GET(X) TYPE_PROC_REF(/datum, X)\n/obj/read()\n\treturn GET(read_sensor)',
    '#define WRAP(X) X()\n/obj/read()\n\treturn WRAP(read_sensor)',
    '#define RUN(X) call(src, #X)()\n/obj/read()\n\treturn RUN(read_sensor)',
    '#define PICK(X) X()\n#define WRAP(X) PICK(X)\n/obj/read()\n\treturn WRAP( read_sensor )',
    '#include "extra.dm"\nvar/read_sensor',
  ]) expect(plan(source, extra).aliases.has('read_sensor'), extra).toBeFalse();
});

test('a long constructor path does not turn into a proc call', () => {
  const path = '/obj' + '/nested'.repeat(30) + '/read_sensor';
  const source = '/datum/proc/read_sensor()\n' + path + '\n/proc/run()\n\treturn new ' + path + '()\n';
  expect([...plan(source).overlays.values()]).toEqual([source.replace('proc/read_sensor()', 'proc/ReadSensor()')]);
});

test('fails on unfinished literals and nested block comments', () => {
  expect(() => plan('var/test = "broken')).toThrow('code/base.dm');
  expect(() => plan('/* outer /* inner */')).toThrow('code/base.dm');
});

test('a variable with the same name does not hide a proc path', () => {
  const source = '/datum/proc/ui_data()\n\tvar/ui_data = /datum/proc/ui_data\n\treturn nameof(.proc/ui_data)';
  expect(plan(source).overlays.get('artifacts/proc-optimizations/code/base.dm')).toBe(
    '/datum/proc/UiData()\n\tvar/ui_data = /datum/proc/UiData\n\treturn nameof(.proc/UiData)');
});

test('nested reference macros keep ambiguous names intact', () => {
  const source = '#define REFERENCE(X) TYPE_PROC_REF(/datum, X)\n#define WRAP(A, X) REFERENCE(X)\n' +
    '#define PATH(X) /datum/proc/##X\n/datum/proc/ui_data()\n\tvar/ui_data = 1\n\treturn ';
  for (const ref of ['WRAP(src, ui_data)', 'WRAP(list(1, 2), ui_data)', 'PATH(ui_data)']) {
    for (const move of [false, true]) {
      expect(prepare(dme, new Map([['code/base.dm', source + ref]]), move).aliases.has('ui_data'), ref).toBeFalse();
    }
  }
});

test('a global callback can take a variable that shares a method name', () => {
  const source = '#define GLOBAL_PROC_REF(X) (/proc/##X)\n#define NAMEOF(D, X) (#X || ##D.##X)\n' +
    '#define SAVE(X) CALLBACK(GLOBAL_PROC, GLOBAL_PROC_REF(save), NAMEOF(src, X))\n' +
    '/datum/proc/can_use()\n\tvar/can_use = 1\n\treturn SAVE(can_use)';
  expect(plan(source).aliases.get('can_use')).toBe('CanUse');
});
