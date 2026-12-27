import { expect, test } from 'bun:test';
import { prepare } from './index';
import { Audit, compare, compiledNames, inspect, summary } from './report';

const dme = '#include "code\\base.dm"\n#include "modular\\features\\example\\code\\extra.dm"\n';
const slot = '/atom/proc/get_material_slots()\n\treturn material_slots?.Copy()\n';
const sensor = '/datum/proc/read_sensor()\n\treturn 1\n';
const files = (source: string, extra = '') => new Map([['code/base.dm', source], ['modular/features/example/code/extra.dm', extra]]);

test('the report cannot change the deployment plan or approve a method', () => {
  const source = sensor + slot + '/atom/proc/PlainName()\n\treturn 42\n';
  const uses = '/obj/proc/sample()\n\treturn CALLBACK(src, PROC_REF(read_sensor))\n';
  const input = files(source, uses);
  const audit = new Audit();
  const plan = prepare(dme, input, true, audit);
  expect(plan).toEqual(prepare(dme, input));
  expect([...plan.globals]).toEqual([['get_material_slots', '/atom']]);
  expect([...audit.suggestions]).toEqual([['read_sensor', '/datum'], ['PlainName', '/atom']]);
});

test('the report lists only new candidates and omits deleted methods', () => {
  const base = inspect(dme, files(slot + sensor, '/obj/read_sensor()\n'));
  const current = inspect(dme, files(sensor));
  expect(compare(current, base).losses).toBeEmpty();
  expect(compare(current, base).candidates.map(row => row.name)).toEqual(['read_sensor']);
  expect(compare(current, current).candidates).toBeEmpty();
  expect(compare(current).candidates).toHaveLength(1);
});

test('CI omits methods outside the production compiler tree', () => {
  const tree = '\t<object>datum\n\t\t<proc file="base.dm:1">read_sensor</proc>\n\t\t<var>debug_only</var>\n';
  const current = inspect(dme, files(sensor + '/datum/proc/debug_only()\n\treturn 0\n'));
  const result = compare(current, undefined, compiledNames(tree));
  expect(result.candidates.map(row => row.name)).toEqual(['read_sensor']);
  expect(() => compiledNames('')).toThrow();
});

test('unsafe definitions, references and calls cannot become candidates', () => {
  for (const extra of ['/obj/read_sensor()', '/datum/proc/read_sensor()', '\treturn ..()',
    '\treturn args', '\treturn PROC_REF(read_sensor)', '\treturn a:read_sensor()',
    '\treturn "read_sensor"', '\treturn hascall(src, "read_sensor")']) {
    expect(inspect(dme, files(sensor + extra)).audit.suggestions.size, extra).toBe(0);
  }
  expect(inspect(dme, files(sensor.replace('read_sensor', 'ReadSensor'), 'var/name = "ReadSensor"'))
    .audit.suggestions.size).toBe(0);
});

test('one override costs one global entry per type and preserves the alias', () => {
  const source = slot + '/atom\n/obj/example\n/mob/example\n/area/example\n/turf/example\n/datum/example\n';
  const base = inspect(dme, files(source));
  const current = inspect(dme, files(source, '/obj/example/get_material_slots()\n'));
  expect(compare(current, base).losses).toEqual([{
    name: 'get_material_slots', bytes: 60, reason: 'Global — override or second definition in modular/features/example/code/extra.dm',
  }]);
});

test('an excluded name can cost both entries, with a reason for each', () => {
  const base = inspect(dme, files(slot));
  const current = inspect(dme, files(slot, '/proc/read()\n\treturn "get_material_slots"\n'));
  const result = compare(current, base);
  expect(result.losses.map(row => row.bytes)).toEqual([12, 12]);
  const text = summary(result, true);
  expect(text).toContain('Alias');
  expect(text).toContain('Global');
  expect(text).toContain('DM literal in modular/features/example/code/extra.dm');
  const lua = files(slot);
  lua.set('lua/helper.lua', 'object:get_material_slots()');
  expect(compare(inspect(dme, lua), base).losses[0].reason).toContain('Lua reference in lua/helper.lua');
});

test('a change to a reviewed definition needs a new review', () => {
  const current = inspect(dme, files(slot.replace('Copy', 'Cut')));
  expect(compare(current, inspect(dme, files(slot))).losses[0].reason).toContain('definition');
  expect(current.audit.suggestions.size).toBe(0);
});

test('a new unrelated method does not increase the estimate for a lost global', () => {
  const base = inspect(dme, files(slot));
  const current = inspect(dme, files(slot, '/datum/other/proc/get_material_slots()\n'));
  expect(compare(current, base).losses.map(row => row.bytes)).toEqual([12]);
});

test('the report explains a loss at the 50-path limit', () => {
  const source = sensor.replace('/datum/', '/obj/widget/');
  const paths = Array.from({ length: 50 }, (_, i) => '/obj/widget/v' + i);
  const base = inspect(dme, files(source, paths.join('\n')));
  const current = inspect(dme, files(source, paths.slice(1).join('\n')));
  const result = compare(current, base);
  expect(result.losses[0].reason).toContain('50 type paths');
  expect(summary(result, true)).toContain('600 B');
});
