// CI only. Compare the multiset of declarations, including repeated overrides.
// DreamMaker -o writes one declaration per indented line, interleaved with values.
export function checkTrees(base: string, staged: string, aliases: Record<string, string>) {
  const reverse = new Map(Object.entries(aliases).map(([a, b]) => [b, a]));
  const counts = new Map<string, number>();
  let renamed = 0, total = 0;
  function scan(xml: string, optimized: boolean) {
    const stack = [''];
    const rows = /^(\t+)<(object|mob|obj|turf|area|proc|verb|var)(?: file="([^"]+)")?>([^<\r\n]+)/gm;
    for (const [, tabs, kind, location = '', spelling] of xml.matchAll(rows)) {
      const depth = tabs.length;
      const owner = stack[depth - 1];
      let file = location.replaceAll('\\', '/');
      let name = spelling;
      if (optimized) {
        file = file.replace(/^artifacts\/pascal\//, '');
        if (kind === 'proc' && depth === 1 && (
          (name === 'deployment_proc_name' && file.startsWith('code/modules/admin/callproc/callproc.dm:')) ||
          ((name === 'decode_proc_trace' || name === 'decode_proc_frame') &&
            file.startsWith('code/modules/error_handler/error_handler.dm:'))
        )) continue;
        // DreamMaker also emits /image methods at depth 1 without a container.
        if (kind === 'proc') {
          if (Object.hasOwn(aliases, name)) throw new Error('Untranslated proc ' + name + ' at ' + file);
          const source = reverse.get(name);
          if (source) {
            name = source;
            renamed++;
          }
        }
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
  }
  scan(base, false);
  scan(staged, true);
  if (!renamed) throw new Error('No compiled aliases found');
  if (counts.size) throw new Error('Missing declaration: ' + counts.keys().next().value);
  return total;
}

if (import.meta.main) {
  const [, , base, staged, map = 'artifacts/pascal/aliases.json'] = process.argv;
  const total = checkTrees(await Bun.file(base).text(), await Bun.file(staged).text(), await Bun.file(map).json());
  console.log(total, 'declarations matched');
}
