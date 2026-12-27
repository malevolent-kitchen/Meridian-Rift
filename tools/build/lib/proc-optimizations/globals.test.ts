import { expect, test } from 'bun:test';
import { prepare } from './index';
import { reviewed } from './reviewed';

const slot = '/atom/proc/get_material_slots()\n\treturn material_slots?.Copy()\n';
const call = '/obj/read()\n\treturn get_material_slots()\n';
const dme = '#include "code\\base.dm"\n#include "modular\\features\\example\\code\\other.dm"\n';
const base = 'code/base.dm';
const other = 'modular/features/example/code/other.dm';
const stagedBase = 'artifacts/proc-optimizations/' + base;
const stagedOther = 'artifacts/proc-optimizations/' + other;

async function readDm(path: string) {
  const source = await Bun.file(new URL('../../../../' + path, import.meta.url)).text();
  return source.replaceAll('\r\n', '\n');
}

function plan(source = slot, extra = call, indirect = '', enable = true) {
  return prepare(dme, new Map([
    [base, source], [other, extra], ['code/modules/unit_tests/nested.dm', indirect],
  ]), enable);
}

test('moves a reviewed method and its callers without changing line numbers', () => {
  const caller = call + '/proc/read(atom/a)\n\treturn "[a.get_material_slots()]"\n';
  const result = plan(slot, caller);
  expect(result.globals.get('get_material_slots')).toBe('/atom');
  expect(result.dme).toContain('"GetMaterialSlots" = /atom');
  expect(result.dme).toContain('F((astype(O, T) || call(O, #F)(A)), ##A)');
  expect(result.overlays.get(stagedBase)).toBe(
    '/proc/get_material_slots(atom/DeployReceiver)\n\treturn DeployReceiver.material_slots?.Copy()\n');
  expect(result.overlays.get(stagedOther)).toBe(
    caller.replace('return get_material_slots()', 'return get_material_slots(src)')
      .replace('a.get_material_slots()', 'get_material_slots(astype(a, /atom) || call(a, "get_material_slots")())'));
});

test('plain names need no alias and a second definition or string call keeps the method', () => {
  const get = '/datum/proc/GetComponents(c_type)\n\tvar/list/components = _datum_components?[c_type]\n' +
    '\tif(!components)\n\t\treturn list()\n\treturn islist(components) ? components : list(components)\n';
  const use = '/obj/read()\n\treturn src.GetComponents(/datum/component)\n';
  const result = plan(get, use);
  expect(result.globals.get('GetComponents')).toBe('/datum');
  expect(result.aliases.has('GetComponents')).toBeFalse();
  expect(result.dme).toContain('"GetComponents" = /datum');
  expect(result.overlays.get(stagedOther)).toContain('GetComponents(src, /datum/component)');
  for (const more of ['/obj/GetComponents(t)', '/proc/GetComponents()', '\tcall(src, "GetComponents")()']) {
    expect(plan(get, use + more).globals.size).toBe(0);
  }
  expect(plan(get, use, '', false).globals.size).toBe(0);
});

test('only a callback can refer to a moved method by name', () => {
  const use = '/obj/read()\n\treturn CALLBACK(src, PROC_REF(get_material_slots))\n';
  const result = plan(slot, use);
  expect(result.overlays.get(stagedOther)).toContain('CALLBACK(src, nameof(/proc/get_material_slots))');
  expect(plan(slot, use.replace('CALLBACK', 'VERB_CALLBACK')).globals.size).toBe(0);
  expect(plan(slot, use.replace('PROC_REF(', 'TYPE_PROC_REF(/datum, ')).globals.size).toBe(0);
});

test('only direct method references can skip callback name resolution', () => {
  const refs = [
    'CALLBACK(src, PROC_REF(after_smash), victim)',
    'CALLBACK(table, TYPE_PROC_REF(/obj/structure, after_smash))',
  ];
  const generic = [
    'CALLBACK(src, stored_name)', 'CALLBACK(src, WRAP(after_smash))',
    'CALLBACK(TARGET, PROC_REF(after_smash))', 'CALLBACK(src, PROC_REF(HOOK))',
    'CALLBACK(src, use_first ? PROC_REF(after_smash) : PROC_REF(other))',
    'CALLBACK(GLOBAL_PROC, GLOBAL_PROC_REF(done))', 'CALLBACK(arglist(args))',
    'VERB_CALLBACK(src, PROC_REF(after_smash))', 'new /datum/callback(src, stored_name)',
    'CALLBACK(src, PROC_REF(after_smash) || fallback)', '// CALLBACK(src, PROC_REF(after_smash))',
    'var/message = "CALLBACK(src, PROC_REF(after_smash))"',
  ];
  const source = (direct: string[]) => '#define WRAPPED(X) CALLBACK(src, PROC_REF(X))\n' +
    '#define TARGET src, stored_name\n#define HOOK after_smash\n' +
    '/datum/proc/after_smash(victim)\n/obj/after_smash(victim)\n/obj/read()\n\t' +
    [...direct, ...generic].join('\n\t');
  const expected = source(refs.map(ref => ref.replace('CALLBACK', 'new /datum/callback/compiled')));
  expect(plan(slot, source(refs)).overlays.get(stagedOther)).toBe(expected);
});

test('a stored or wrapped reference keeps the method on its object', () => {
  for (const use of [
    'var/hook = PROC_REF(get_material_slots)\n\tcall(src, hook)()',
    'call(src, TYPE_PROC_REF(/atom, get_material_slots))()',
    'INVOKE_ASYNC(src, PROC_REF(get_material_slots))',
    'RegisterSignal(src, SIGNAL, PROC_REF(get_material_slots))',
    'call_async(src, PROC_REF(get_material_slots), list())',
    'CALLBACK(src, WRAP(PROC_REF(get_material_slots)))',
    'CALLBACK(src, PROC_REF(get_material_slots) || fallback)',
    '#define TARGET src, stored_name\n\tCALLBACK(TARGET, PROC_REF(get_material_slots))',
    'CALLBACK(src, choice ? PROC_REF(get_material_slots) : PROC_REF(other))',
    'var/path = /atom::get_material_slots()',
    'call(src, .proc/get_material_slots)()',
  ]) {
    const result = plan(slot, call + '\t' + use);
    expect(result.globals.has('get_material_slots'), use).toBeFalse();
  }
});

test('one unsupported use anywhere keeps the method and every caller intact', () => {
  for (const use of [
    '/obj/get_material_slots()', '/obj/proc/get_material_slots()', '/obj\n\tget_material_slots()',
    '/proc/get_material_slots()', '/obj/verb/get_material_slots()', 'var/path = /atom/proc/get_material_slots',
    '\tPROC_REF(get_material_slots)', '\tTYPE_PROC_REF(/atom, get_material_slots)',
    '\tthing?.part.get_material_slots()', '\tthing:get_material_slots()', '\tthing : get_material_slots()',
    '\tget_thing()?.get_material_slots()', '\tget_thing().get_material_slots()', '\titems[i].get_material_slots()',
    '\tthing?.get_material_slots(side_effect()).Copy()', '\tthing?.get_material_slots(arglist(args))',
    '\tthing?.get_material_slots() /* keep the chain */ .Copy()',
    '#define THING get_thing()\n/obj/read()\n\tTHING?.get_material_slots()',
    '#define THING get_thing()\n/obj/read()\n\tTHING.get_material_slots()',
    '#define READ(target) \\\n\t(target).get_material_slots()',
    '\tvar/list/actions = list(\n\t\t"get_material_slots" = TRUE,\n\t)\n\tfor(var/key in actions)\n\t\tcall(src, key)()',
    '\tthing.get_material_slots(list(\n\t\tvalue, // comment\n\t))',
    '\tthing.get_material_slots(arglist(args))', '#define GET(X) X.get_material_slots()',
    '#define GET(X) \\\n\tX.get_material_slots()',
    '\thascall(src, "get_material_slots")', '\tcall(src, "get_material_slots")()',
  ]) {
    const result = plan(slot, call + use);
    expect(result.globals.size, use).toBe(0);
    expect(result.overlays.size, use).toBe(0);
  }
  expect(plan(slot, call, call).globals.size).toBe(0);
  expect(plan(slot, call + '#include "nested.dm"').globals.size).toBe(0);
});

test('the hash covers the entire definition but excludes later directives', () => {
  expect(plan(slot + '\tsleep(1)\n').globals.size).toBe(0);
  expect(plan(slot + '#ifdef ADDITION\n\tsleep(1)\n#endif\n').globals.size).toBe(0);
  expect(plan(slot + '#undef LOCAL_CONSTANT\n').globals.size).toBe(1);
  expect(plan(slot.replace('Copy()', 'Cut()')).globals.size).toBe(0);
});

test('nested macros cannot introduce an implicit receiver after review', () => {
  const macros = '#define Copy() INDIRECT()\n#define INDIRECT() ';
  for (const expansion of ['"[type]"', 'src', 'icon', 'PROC_REF(run)', 'VERB_REF(run)']) {
    expect(plan(slot, macros + expansion + '\n' + call).globals.size, expansion).toBe(0);
  }
  expect(plan(slot, macros + 'other.icon\n' + call).globals.size).toBe(1);
  expect(plan(slot, '#define Copy(args...) list(args)\n' + call).globals.size).toBe(1);
});

test('nested macro calls need one continuation per line', () => {
  const input = call + '\ta.get_material_slots(b.get_material_slots(list(\n\t\tvalue,\n\t)))\n';
  const output = plan(slot, input).overlays.get(stagedOther)!;
  expect(output).toContain('list( \\\n\t\tvalue, \\\n\t)))');
});

test('simple optional calls keep arguments lazy and member chains stay intact', () => {
  const result = plan(slot, '/obj/read()\n\towner.item.get_material_slots()\n' +
    '\treturn owner.item?.get_material_slots(side_effect(")") /* ) */)\n');
  const output = result.overlays.get(stagedOther);
  expect(output).toContain('\tget_material_slots(astype(owner.item, /atom) || call(owner.item, "get_material_slots")())\n');
  expect(output).toContain('return (isnull(owner.item) ? null : DeployInvoke(get_material_slots, owner.item, /atom, side_effect(")") /* ) */))');
});

test('a continued ternary is distinct from dynamic dispatch', () => {
  const caller = '/obj/read()\n\treturn override \\\n\t\t? custom_slots() \\\n\t\t: get_material_slots()\n';
  expect(plan(slot, caller).overlays.get(stagedOther)).toContain(': get_material_slots(src)');
  expect(plan(slot, caller + '\tthing : get_material_slots()\n').globals.size).toBe(0);
});

test('the unit test index keeps its guards and redirects only the changed test', () => {
  const dir = 'code/modules/unit_tests/';
  const index = dir + '_unit_tests.dm';
  const source = '#ifdef UNIT_TESTS\n#include "~nova\\test.dm"\n#include "other.dm"\n#endif\n';
  const files = new Map([[base, slot], [index, source], [dir + '~nova/test.dm', call], [dir + 'other.dm', '']]);
  const input = dme + '#include "' + index + '"\n';
  const result = prepare(input, files);
  expect(result.dme).toContain('artifacts\\proc-optimizations\\code\\modules\\unit_tests\\_unit_tests.dm');
  expect(result.overlays.get('artifacts/proc-optimizations/' + dir + '~nova/test.dm')).toContain('get_material_slots(src)');
  expect(result.overlays.get('artifacts/proc-optimizations/' + index)).toContain('#ifdef UNIT_TESTS\n#include "~nova\\test.dm"');
  expect(result.overlays.get('artifacts/proc-optimizations/' + index)).toContain('code\\modules\\unit_tests\\other.dm"');
  expect(files.get(index)).toBe(source);
  files.set(index, source + '#include TEST_FILE\n');
  expect(prepare(input, files).globals.size).toBe(0);
  files.set(index, source);
  files.set(dir + '~nova/test.dm', call + '#include "another.dm"\n');
  expect(prepare(input, files).globals.size).toBe(0);
});

test('the file order does not affect the result', () => {
  const forward = new Map([[other, call], [base, slot]]);
  expect(prepare(dme, forward)).toEqual(prepare(dme, new Map([[base, slot], [other, call]])));
  const override: [string, string] = ['modular/overrides/code/override.dm', '/obj/get_material_slots()\n'];
  for (const order of [[override, ...forward], [...forward, override]]) {
    const result = prepare(dme, new Map(order));
    expect(result.globals.size).toBe(0);
    expect(result.overlays.size).toBe(0);
  }
});

test('pronoun overrides keep their methods and a second reader prevents the rewrite', async () => {
  const table = 'code/__DEFINES/pronouns.dm';
  const helpers = 'code/__HELPERS/pronouns.dm';
  const files = new Map([[table, await readDm(table)], [helpers, await readDm(helpers)]]);
  files.set(base, '/obj/p_Their(temp_gender)\n\treturn "her"\n/obj/read()\n\treturn p_They()\n');
  const input = dme + '#include "' + table + '"\n#include "' + helpers + '"\n';
  const result = prepare(input, files);
  expect(result.globals.get('p_They')).toBe('/datum');
  expect(result.globals.has('p_Their')).toBeFalse();
  const output = result.overlays.get('artifacts/proc-optimizations/' + helpers);
  expect(output).toContain('DeployInvoke(p_They, target, /datum, gender)');
  expect(output).toContain('target.p_Their(gender)');
  files.set(other, '/obj/dynamic()\n\treturn ALL_PRONOUNS\n');
  expect(prepare(input, files).globals.has('p_They')).toBeFalse();
  files.delete(other);
  files.set(table, files.get(table)!.replace('p_Their),', 'p_They),'));
  expect(prepare(input, files).globals.has('p_They')).toBeFalse();
});

test('a moved method can pass its icon to the icon constructor', () => {
  const source = '/atom/proc/test_copy_icon()\n\treturn icon(icon, icon_state)';
  reviewed.test_copy_icon = ['/atom', Bun.SHA256.hash(source, 'hex').slice(0, 16), 'icon icon_state'];
  try {
    expect(plan(source, '').overlays.get(stagedBase)).toContain('return icon(DeployReceiver.icon, DeployReceiver.icon_state)');
  } finally {
    delete reviewed.test_copy_icon;
  }
});

test('recursive interpolation passes the current receiver once', () => {
  const source = '/datum/proc/test_format_nested(value)\n' +
    '\treturn "[islist(value) ? "list([test_format_nested(value[1])])" : value]"';
  const digest = Bun.SHA256.hash(source, 'hex').slice(0, 16);
  reviewed.test_format_nested = ['/datum', digest, 'test_format_nested'];
  try {
    const result = plan(source, '');
    expect(result.overlays.get(stagedBase)).toContain('list([test_format_nested(DeployReceiver, value[1])])');
  } finally {
    delete reviewed.test_format_nested;
  }
});

test('reserves receiver and global names and composes with mixed aliases', () => {
  const result = plan(slot + '/atom/proc/ui_data()\n',
    '/obj/proc/GetMaterialSlots()\n/obj/read()\n\tvar/DeployReceiver\n\tvar/ui_data = ui_data(get_material_slots())');
  expect(result.dme).toContain('"GetMaterialSlots2" = /atom');
  expect(result.overlays.get(stagedBase)).toContain('atom/DeployReceiver2');
  expect(result.overlays.get(stagedOther)).toContain('var/ui_data = UiData(get_material_slots(src))');
});

test('calls from one moved method can still dispatch to an object method', () => {
  const wrapper = '/atom/movable/proc/set_light_range_power_color(range, power, color)\n' +
    '\tset_light_range(range)\n\tset_light_power(power)\n\tset_light_color(color)\n';
  const power = '/atom/proc/set_light_power(new_power)\n' +
    '\tif(new_power == light_power || light_flags & LIGHT_FROZEN)\n\t\treturn\n' +
    '\tif(SEND_SIGNAL(src, COMSIG_ATOM_SET_LIGHT_POWER, new_power) & COMPONENT_BLOCK_LIGHT_UPDATE)\n' +
    '\t\treturn\n\t. = light_power\n\tlight_power = new_power\n' +
    '\tSEND_SIGNAL(src, COMSIG_ATOM_UPDATE_LIGHT_POWER, .)\n\treturn .\n';
  const caller = '/obj/test()\n\tset_light_range_power_color(1, 2, 3)\n';
  const both = plan(wrapper + power, caller);
  expect(both.globals.size).toBe(2);
  expect(both.overlays.get(stagedBase)).toContain('set_light_power(DeployReceiver, power)');
  const one = plan(wrapper + power, caller + '/obj/set_light_power(level)\n');
  expect(one.globals.size).toBe(1);
  expect(one.overlays.get(stagedBase)).toContain('DeployReceiver.set_light_power(power)');
});
