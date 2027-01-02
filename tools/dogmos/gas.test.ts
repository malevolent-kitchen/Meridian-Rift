import { expect, test } from 'bun:test';
import * as gas from './gas';

test('new code can read and write a typed mixture without registering the file', () => {
  const src =
    '/obj/example/proc/tick(datum/gas_mixture/air)\n' +
    '\tvar/datum/gas_mixture/out = new\n' +
    '\tout.temperature = air?.temperature || T20C\n' +
    '\tout.volume += air.volume\n' +
    '\tout.moles[/datum/gas/oxygen] = air.moles[types[i]]\n' +
    '\tout.moles[id] -= amount\n';
  expect(gas.convert(src)).toBe(
    '/obj/example/proc/tick(datum/gas_mixture/air)\n' +
      '\tvar/datum/gas_mixture/out = new\n' +
      '\tout.set_temperature(air?.return_temperature() || T20C)\n' +
      '\tout.set_volume(out.return_volume() + air.return_volume())\n' +
      '\tout.set_moles(/datum/gas/oxygen, air.get_moles(types[i]))\n' +
      '\tout.adjust_moles(id, -(amount))\n',
  );
});

test('only rewrites the typed value, including inside interpolated strings', () => {
  const src =
    '/obj/proc/check(datum/gas_mixture/mix, turf/t)\n' +
    '\t// mix.temperature\n\tvar/name = "mix.temperature [mix.temperature]"\n' +
    '\tt.temperature = 2\n\tmix.set_temperature(t.temperature)\n' +
    '\tvar/a = other.mix.temperature\n' +
    '/obj/proc/other(obj/item/reagent_containers/mix)\n\treturn mix.volume\n';
  expect(gas.convert(src)).toBe(
    src
      .replace('[mix.temperature]', '[mix.return_temperature()]')
      .replace('t.temperature = 2', 't.set_temperature(2)')
      .replace('(t.temperature)', '(t.return_temperature())'),
  );
});

test('reads vent, turf air and turf material temperatures through their owners', () => {
  const src =
    '/turf/open\n\tvar/datum/gas_mixture/air\n' +
    '/obj/machinery/atmospherics/components\n\tvar/list/datum/gas_mixture/airs\n' +
    '/mob/proc/enter(obj/machinery/atmospherics/components/pipe, turf/open/t)\n' +
    '\treturn "[pipe.airs[1].temperature] [t.air?.temperature] [t.temperature]"\n';
  expect(gas.convert(src)).toBe(
    src.replaceAll('.temperature]', '.return_temperature()]'),
  );
});

test('preserves nested scopes and does not change unrelated fields or comments', () => {
  const src =
    '/proc/test(turf/t)\n\tif(t)\n\t\tvar/datum/gas_mixture/sample = new\n' +
    '\t\tsample.temperature = T20C // sample.temperature\n' +
    '\treturn sample.temperature\n';
  expect(gas.convert(src)).toBe(
    src.replace('temperature = T20C', 'set_temperature(T20C)'),
  );
});

test('never changes an unknown list, a dynamic receiver or a comparison into a write', () => {
  const src =
    '/proc/test(datum/gas_mixture/mix)\n\tvar/list/live = mix.moles\n' +
    '\treturn other().volume == mix.volume && mix.temperature == 4\n';
  expect(gas.convert(src)).toBe(
    src
      .replace('mix.volume', 'mix.return_volume()')
      .replace('mix.temperature', 'mix.return_temperature()'),
  );
});

test('keeps inclusive comparisons distinct from compound writes', () => {
  const src =
    '/proc/test(datum/gas_mixture/mix)\n\treturn mix.volume >= 1 && mix.temperature <= T20C\n';
  expect(gas.convert(src)).toContain(
    'return mix.return_volume() >= 1 && mix.return_temperature() <= T20C',
  );
});

test('a nested local can hide the typed argument without leaking its type', () => {
  const src =
    '/proc/example(datum/gas_mixture/sample)\n' +
    '\tif(another)\n\t\tvar/obj/item/sample = another\n\t\treturn sample.volume\n' +
    '\treturn sample.temperature\n';
  expect(gas.convert(src)).toBe(
    src.replace('sample.temperature', 'sample.return_temperature()'),
  );
});

test('a type path in a call is not a local declaration', () => {
  const src =
    '/proc/example(obj/item/immutable)\n\tinspect(/datum/gas_mixture/immutable)\n' +
    '\treturn immutable.volume\n';
  expect(gas.convert(src)).toBe(src);
});

test('keeps comments, raw strings, nested quotes, and macro bodies intact', () => {
  const src =
    '/proc/example(datum/gas_mixture/air)\n' +
    '\t/* outer /* air.volume */ air.volume */\n' +
    '\tvar/note = @"air.volume"\n' +
    '\tvar/text = "air.temperature [helper("air.volume", air.volume)]"\n' +
    '#define SAMPLE(x) \\\n\tair.temperature\n';
  expect(gas.convert(src)).toBe(
    src.replace(', air.volume)', ', air.return_volume())'),
  );
});

test('does not turn unsupported writes into calls with different meaning', () => {
  for (const expr of [
    '++air.temperature',
    'air.volume *= max(1, \\',
    'air.volume = 1; other()',
    'initial(air.volume)',
    'air.volume |= 2',
  ]) {
    const src = `/proc/example(datum/gas_mixture/air)\n\t${expr}\n`;
    expect(gas.convert(src)).toBe(src);
  }
});

test('uses each argument once, groups arithmetic, and preserves trailing comments', () => {
  const src =
    '/proc/example(datum/gas_mixture/mix)\n' +
    '\tmix.temperature *= mix.volume + 2 // units\n' +
    '\tmix.moles[next_gas()] -= sample() + 3\n';
  expect(gas.convert(src)).toBe(
    '/proc/example(datum/gas_mixture/mix)\n' +
      '\tmix.set_temperature(mix.return_temperature() * (mix.return_volume() + 2)) // units\n' +
      '\tmix.adjust_moles(next_gas(), -(sample() + 3))\n',
  );
});

test('a loop declaration cannot change the type of an outer local', () => {
  const src =
    '/proc/read(obj/item/sample, list/mixes)\n' +
    '\tfor(var/datum/gas_mixture/sample in mixes)\n\t\tuse(sample.temperature)\n' +
    '\treturn sample.temperature\n';
  expect(gas.convert(src)).toBe(
    src.replace('use(sample.temperature)', 'use(sample.return_temperature())'),
  );
});

test('converts full expressions and preserves comments, including inside writes', () => {
  const src =
    '/proc/set(datum/gas_mixture/mix, datum/gas_mixture/other)\n' +
    '\tmix.temperature = max(\n\t\tother.temperature, // )\n\t\tT20C)\n' +
    '\tmix.volume = /* keep */ 100\n' +
    '\tmix.moles[lookup(other.temperature)] = other.moles[gas_ids[i]]\n';
  expect(gas.convert(src)).toBe(
    '/proc/set(datum/gas_mixture/mix, datum/gas_mixture/other)\n' +
      '\tmix.set_temperature(max(\n\t\tother.return_temperature(), // )\n\t\tT20C))\n' +
      '\tmix.set_volume(/* keep */ 100)\n' +
      '\tmix.set_moles(lookup(other.return_temperature()), other.get_moles(gas_ids[i]))\n',
  );
});

test('finds type members across files, including derived types and typed lists', () => {
  const fields = new Map();
  gas.indexMixtures(
    '/obj/tank\n\tvar/datum/gas_mixture/stored\n\tvar/list/datum/gas_mixture/chambers\n',
    fields,
  );
  const src =
    '/obj/tank/small/proc/heat(obj/tank/other, obj/item/box)\n' +
    '\tstored.temperature += other.stored.volume\n' +
    '\tchambers[i].volume = src.stored.volume\n' +
    '\treturn box.stored.temperature\n' +
    '/obj/unrelated/proc/read()\n\treturn stored.temperature\n';
  expect(gas.convert(src, fields)).toBe(
    src
      .replace(
        'stored.temperature += other.stored.volume',
        'stored.set_temperature(stored.return_temperature() + other.stored.return_volume())',
      )
      .replace(
        'chambers[i].volume = src.stored.volume',
        'chambers[i].set_volume(src.stored.return_volume())',
      ),
  );
});

test('converts read-only gas loops and leaves unknown list aliases alone', () => {
  const src =
    '/proc/read(datum/gas_mixture/sample)\n' +
    '\tfor(var/id in sample.moles)\n\t\tuse(id)\n' +
    '\tfor(var/id, amount in sample.moles)\n\t\tuse(amount)\n' +
    '\tvar/list/live = sample.moles\n';
  expect(gas.convert(src)).toBe(
    src
      .replace('in sample.moles', 'in sample.get_gases()')
      .replace('in sample.moles', 'in sample.get_moles_list()'),
  );
});

test('respects a local declared with a different type from the member', () => {
  const src =
    '/obj/test\n\tvar/datum/gas_mixture/air\n' +
    '/obj/test/proc/check(obj/item/air)\n\treturn air.volume + src.air.volume\n';
  expect(gas.convert(src)).toBe(
    src.replace('src.air.volume', 'src.air.return_volume()'),
  );
});

test('a plain argument with a default hides a gas member', () => {
  const src =
    '/obj/test\n\tvar/datum/gas_mixture/air\n/obj/test/proc/use(air = null)\n\treturn air.temperature\n';
  expect(gas.convert(src)).toBe(src);
});

test('does not insert a setter before a conditional part of an expression', () => {
  const src =
    '/proc/use(datum/gas_mixture/mix)\n\tmix.temperature = max(\n#ifdef HIGH\n\t\t1,\n#endif\n\t\tT20C)\n';
  expect(gas.convert(src)).toBe(src);
});

test('only omits gas list initialization if its arguments have no side effects', () => {
  const src =
    '/proc/use(datum/gas_mixture/mix)\n\tmix.assert_gases(/datum/gas/oxygen, type)\n' +
    '\tmix.assert_gas(next_gas())\n\tmix.assert_gas(x/y)\n\tmix.garbage_collect()\n';
  expect(gas.convert(src)).toBe(
    src.replace('\tmix.assert_gases(/datum/gas/oxygen, type)\n', ''),
  );
});

test('omits the singular initializer on a typed member', () => {
  const src =
    '/obj/tank\n\tvar/datum/gas_mixture/inside\n/obj/tank/proc/check()\n\tinside.assert_gas(/datum/gas/oxygen)\n\treturn TRUE\n';
  expect(gas.convert(src)).toBe(
    src.replace('\tinside.assert_gas(/datum/gas/oxygen)\n', ''),
  );
});

test('uses declared mixture types with storage modifiers and indexed owners', () => {
  const src =
    '/obj/tank\n\tvar/tmp/datum/gas_mixture/gas\n' +
    '/obj/proc/read(list/obj/tank/tanks, obj/tank/single)\n' +
    '\tvar/static/datum/gas_mixture/local = new\n' +
    '\treturn local.volume + tanks[i].gas.temperature + single.gas.volume\n';
  expect(gas.convert(src)).toBe(
    src
      .replace('local.volume', 'local.return_volume()')
      .replace('gas.temperature', 'gas.return_temperature()')
      .replace('gas.volume', 'gas.return_volume()'),
  );
});

test('multiline text cannot end the scope of an argument or local', () => {
  const src =
    '/proc/read(datum/gas_mixture/mix)\n\tvar/label = {"\n' +
    'Example mix.volume [mix.temperature]\n"}\n\treturn mix.volume\n';
  expect(gas.convert(src)).toBe(
    src
      .replace('[mix.temperature]', '[mix.return_temperature()]')
      .replace('return mix.volume', 'return mix.return_volume()'),
  );
});

test('follows nested typed members and lists, preserving optional access', () => {
  const source =
    '/obj/controller\n\tvar/list/obj/tank/tanks\n' +
    '/obj/tank\n\tvar/datum/gas_mixture/contents_air\n' +
    '/proc/read(obj/controller/panel)\n\treturn panel?.tanks[1].contents_air.volume\n';
  expect(gas.convert(source)).toBe(
    source.replace('.volume', '.return_volume()'),
  );
});

test('counts present gases and translates null checks for missing keys', () => {
  const source =
    '/proc/test(datum/gas_mixture/mix)\n' +
    '\treturn length(mix.moles) && isnull(mix.moles[gas])\n';
  expect(gas.convert(source)).toBe(
    source
      .replace('length(mix.moles)', 'length(mix.get_gases())')
      .replace('isnull(mix.moles[gas])', '!(mix.get_moles(gas))'),
  );
});

test('routes cached reaction gas writes to the live mixture only within scope', () => {
  const source =
    '/proc/test(datum/gas_mixture/air)\n' +
    '\tvar/list/cached_moles = air.moles // alias\n' +
    '\tcached_moles[gas] += cached_moles[other] // cached_moles\n' +
    '/proc/other(list/cached_moles)\n\treturn cached_moles[gas]\n';
  expect(gas.convert(source)).toBe(
    '/proc/test(datum/gas_mixture/air)\n' +
      '\tvar/datum/gas_mixture/cached_moles = air // alias\n' +
      '\tcached_moles.adjust_moles(gas, cached_moles.get_moles(other)) // cached_moles\n' +
      '/proc/other(list/cached_moles)\n\treturn cached_moles[gas]\n',
  );
});

test('the cached list keeps its original mixture when air changes or is shadowed', () => {
  const source =
    '/proc/test(datum/gas_mixture/air, datum/gas_mixture/other)\n' +
    '\tvar/list/cached_moles = air.moles\n' +
    '\tair = other\n' +
    '\tcached_moles[gas] = air.moles[gas]\n' +
    '\tif(other)\n' +
    '\t\tvar/datum/gas_mixture/air = new\n' +
    '\t\treturn cached_moles[gas] + air.volume\n';
  expect(gas.convert(source)).toBe(
    '/proc/test(datum/gas_mixture/air, datum/gas_mixture/other)\n' +
      '\tvar/datum/gas_mixture/cached_moles = air\n' +
      '\tair = other\n' +
      '\tcached_moles.set_moles(gas, air.get_moles(gas))\n' +
      '\tif(other)\n' +
      '\t\tvar/datum/gas_mixture/air = new\n' +
      '\t\treturn cached_moles.get_moles(gas) + air.return_volume()\n',
  );
});
