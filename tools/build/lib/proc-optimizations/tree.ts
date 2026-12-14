// CI compares each declaration and the number of times it occurs.
// DreamMaker -o writes each declaration on a separate indented line.
export function checkTrees(base: string, staged: string, aliases: Record<string, string>,
  globals: Record<string, string> = {}) {
  const reverse = new Map(Object.entries(aliases).map(([a, b]) => [b, a]));
  const counts = new Map<string, number>();
  let renamed = 0, total = 0;
  function scan(xml: string, optimized: boolean) {
    const stack = [''];
    const expected = new Set(Object.keys(globals));
    const rows = /^(\t+)<(object|mob|obj|turf|area|proc|verb|var)(?: file="([^"]+)")?>([^<\r\n]+)/gm;
    for (const [, tabs, kind, location = '', spelling] of xml.matchAll(rows)) {
      const depth = tabs.length;
      let owner = stack[depth - 1];
      let file = location.replaceAll('\\', '/');
      let name = spelling;
      if (optimized) {
        file = file.replace(/^artifacts\/proc-optimizations\//, '');
        if (kind === 'proc' && depth === 1 && (
          ((name === 'deployment_proc_name' || name === 'deployment_proc_owner') &&
            file.startsWith('code/modules/admin/callproc/callproc.dm:')) ||
          ((name === 'decode_proc_trace' || name === 'decode_proc_frame') &&
            file.startsWith('code/modules/error_handler/error_handler.dm:'))
        )) continue;
        // DreamMaker also puts /image methods at depth 1 without a parent.
        if (kind === 'proc') {
          if (Object.hasOwn(aliases, name)) throw new Error('Untranslated proc ' + name + ' at ' + file);
          const source = reverse.get(name);
          if (source) {
            name = source;
            renamed++;
          }
        }
      }
      if (kind === 'proc' && Object.hasOwn(globals, name)) {
        if (!expected.delete(name) || owner !== (optimized ? '' : globals[name]) ||
            (name.includes('_') && !Object.hasOwn(aliases, name))) {
          throw new Error('Unexpected global proc move: ' + name + ' at ' + file);
        }
        owner = globals[name];
      }
      const path = owner + '/' + name;
      if (kind !== 'proc' && kind !== 'verb' && kind !== 'var') stack[depth] = path;
      const key = kind + ' ' + path + ' ' + file;
      if (!optimized) {
        counts.set(key, (counts.get(key) ?? 0) + 1);
        total++;
      } else {
        const remaining = counts.get(key);
        if (!remaining) throw new Error('Unexpected declaration: ' + key);
        if (remaining === 1) counts.delete(key);
        else counts.set(key, remaining - 1);
      }
    }
    if (expected.size) throw new Error('Missing moved proc: ' + expected.values().next().value);
  }
  scan(base, false);
  scan(staged, true);
  if (!renamed) throw new Error('No compiled aliases found');
  if (counts.size) throw new Error('Missing declaration: ' + counts.keys().next().value);
  return total;
}

if (import.meta.main) {
  const [, , base, staged, map = 'artifacts/proc-optimizations/aliases.json', moves = 'artifacts/proc-optimizations/globals.json'] = process.argv;
  const globals = await Bun.file(moves).json();
  if (!Object.keys(globals).length) throw new Error('CI did not exercise any global proc moves');
  const total = checkTrees(await Bun.file(base).text(), await Bun.file(staged).text(), await Bun.file(map).json(), globals);
  console.log(total, 'declarations matched');
}
