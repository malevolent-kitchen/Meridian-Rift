import { appendFileSync } from 'node:fs';
import { join } from 'node:path';
import { prepare, readSources } from './index';

// The DM type tree has parents that do not occur in the path.
const children = new Map([
  ['datum', ['atom', 'area', 'turf', 'mob', 'obj']],
  ['atom', ['area', 'turf', 'mob', 'obj']],
  ['atom/movable', ['mob', 'obj']],
]);

export class Audit {
  types = new Map<string, number>();
  blocked = new Map<string, string>();
  suggestions = new Map<string, string>();

  count(name: string, owner: string, widths: Map<string, number>) {
    let count = widths.get(owner) ?? 1;
    for (const child of children.get(owner) ?? []) count += widths.get(child) ?? 0;
    this.types.set(name, (this.types.get(name) ?? 0) + count);
  }
}

export function inspect(dme: string, files: Map<string, string>) {
  const audit = new Audit();
  const { aliases, globals } = prepare(dme, files, true, audit);
  return { audit, aliases, globals };
}

type Snapshot = ReturnType<typeof inspect>;
type Entry = { name: string; bytes: number; reason: string };

export function compare(current: Snapshot, base?: Snapshot, production?: Set<string>) {
  const { types, blocked, suggestions } = current.audit;
  const losses: Entry[] = [], candidates: Entry[] = [];
  const active = (name: string) => types.has(name) && (!production || production.has(name));
  if (base) {
    for (const kind of ['aliases', 'globals'] as const) {
      const label = kind === 'aliases' ? 'Alias' : 'Global';
      for (const name of base[kind].keys()) {
        if (current[kind].has(name) || !active(name)) continue;
        const reason = blocked.get(name) ?? 'fewer than 50 type paths';
        // A new method with the same name did not contribute to the original savings.
        losses.push({ name, bytes: 12 * base.audit.types.get(name)!, reason: label + ' — ' + reason });
      }
    }
  }
  for (const [name, owner] of suggestions) {
    if (base?.audit.suggestions.get(name) === owner || !active(name)) continue;
    candidates.push({ name, bytes: 12 * types.get(name)!, reason: owner + '/proc/' + name });
  }
  const bySize = (a: Entry, b: Entry) => b.bytes - a.bytes || a.name.localeCompare(b.name);
  return { losses: losses.sort(bySize), candidates: candidates.sort(bySize) };
}

const size = (bytes: number) => bytes < 1024 ? bytes + ' B' : (bytes / 1024).toFixed(1) + ' KiB';

export function summary({ losses, candidates }: ReturnType<typeof compare>, hasBase: boolean) {
  const lines = ['## Deployment proc optimizations', '',
    'Estimates use 12 bytes per type path for each optimization. Each global candidate needs a manual review.', ''];
  if (!hasBase) lines.push('No base revision. This report lists all candidates.', '');
  for (const [title, entries] of [['Lost optimizations', losses], ['Global candidates', candidates]] as const) {
    const bytes = entries.reduce((sum, row) => sum + row.bytes, 0);
    lines.push(`### ${title} (${entries.length}, ${size(bytes)})`, '');
    for (const { name, bytes, reason } of entries.slice(0, 25)) {
      const detail = reason.replace(/[`\r\n]/g, ' ');
      lines.push(`- \`${name}\` (${size(bytes)}) — \`${detail}\``);
    }
    if (entries.length > 25) lines.push('See the report artifact for the full list.');
    lines.push('');
  }
  return lines.join('\n');
}

export function compiledNames(xml: string) {
  const names = new Set<string>();
  for (const [, name] of xml.matchAll(/^\t+<proc(?: file="[^"]+")?>([^<\r\n]+)/gm)) names.add(name);
  if (!names.size) throw new Error('The production tree contains no procs.');
  return names;
}

async function snapshot(root: string, file = 'tgstation.dme') {
  const dme = await Bun.file(join(root, file)).text();
  return inspect(dme, await readSources(root, dme));
}

if (import.meta.main) {
  const [, , root, dme, xml] = process.argv;
  const base = root ? await snapshot(root) : undefined;
  const current = await snapshot('.', dme);
  const result = compare(current, base, xml ? compiledNames(await Bun.file(xml).text()) : undefined);
  await Bun.write('artifacts/proc-optimizations/report.json', JSON.stringify(result, null, 2));
  const text = summary(result, !!base);
  if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY, text);
  else console.log(text);
}
