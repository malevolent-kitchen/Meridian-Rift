import { existsSync, renameSync, rmSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { builtins } from './dm-builtins';
import { scanDm } from './dm-source';

const output = 'artifacts/pascal';
const normalize = (file: string) => file.replaceAll('\\', '/');

// These common names also occur as variables or type components. In mixed
// files limit substitutions to calls, declarations, and proc references.
const mixed = new Set([
  'transition_filter', 'ui_data', 'update_static_data', 'ui_state', 'smooth_icon',
  'log_message', 'manual_emote', 'in_contents_of', 'drop_location', 'has_gravity',
  'update_icon', 'update_icon_state', 'update_overlays', 'update_greyscale',
  'can_atmos_pass', 'balloon_alert', 'visible_message', 'fire_nuclear_particle',
  'stop_pulling', 'throw_at', 'has_ally', 'can_speak', 'say_mod', 'translate_language',
  'custom_fire_overlay', 'grind_results', 'modify_fantasy_variable', 'remove_id',
  'worn_overlays', 'adjust_visor', 'can_use', 'use_energy', 'charge_cell', 'examine_status',
]);

function allocate(names: Set<string>, reserved: Set<string>) {
  const aliases = new Map<string, string>();
  for (const name of [...names].sort()) {
    const stem = name.replace(/(?:^|_+)([a-zA-Z0-9])/g, (_, c) => c.toUpperCase());
    let alias = stem;
    for (let n = 2; reserved.has(alias.toLowerCase()); n++) alias = stem + n;
    reserved.add(alias.toLowerCase());
    aliases.set(name, alias);
  }
  return aliases;
}

type Site = { name: string; offset: number };
type Scope = { shadow: Set<string>; calls: Site[] };

export function prepare(dme: string, files: Map<string, string>) {
  const reserved = new Set(builtins.map(n => n.toLowerCase()));
  const excluded = new Set([
    ...builtins,
    'toggle_resting', // Also exposed as a verb.
    // navmap_pathfinder calls these by name from native code.
    'get_nav_cost_flags', 'nav_blocker_can_pass', 'nav_bake',
  ]);
  const code = new Map<string, string>();
  const declarations: [string, string][] = [];
  const paths = new Set<string>();
  const direct = new Set([...dme.matchAll(/^#include "([^"]+)"/gm)].map(m => normalize(m[1])));

  for (const [file, source] of files) {
    if (file.endsWith('.lua')) {
      for (const [token] of source.matchAll(/[a-zA-Z_]\w*/g)) {
        excluded.add(token);
        reserved.add(token.toLowerCase());
      }
      continue;
    }
    try {
      const text = scanDm(source, reserved, excluded);
      code.set(file, text);
      for (const [, owner, name] of text.matchAll(/^\/([\w/]+)\/proc\/(_?[a-zA-Z]\w*)\(/gm)) {
        if (name.includes('_') && !name.endsWith('_')) declarations.push([owner, name]);
      }
      for (const [, path] of text.matchAll(/^\/([\w/]+)(?![\w/(])/gm)) paths.add(path);
    } catch (error) {
      throw new Error(file + ': ' + error);
    }
  }

  // Use explicit type paths as a cheap proxy for fan-out. No compiler dump
  // or source-control metadata is required, including on TGS test merges.
  const widths = new Map<string, number>();
  for (let path of paths) {
    while (path) {
      widths.set(path, (widths.get(path) ?? 0) + 1);
      path = path.slice(0, Math.max(0, path.lastIndexOf('/')));
    }
  }
  const names = new Set<string>();
  for (const [owner, name] of declarations) {
    if (!excluded.has(name) && (owner === 'atom' || owner === 'atom/movable' ||
        owner === 'datum' || (widths.get(owner) ?? 0) >= 50)) names.add(name);
  }

  const scopes = new Map<string, Scope>();
  for (const [file, text] of code) {
    const scope: Scope = { shadow: new Set(), calls: [] };
    const token = /[a-zA-Z_]\w*/g;
    for (let hit = token.exec(text); hit; hit = token.exec(text)) {
      const name = hit[0];
      if (!name.includes('_')) {
        reserved.add(name.toLowerCase());
        continue;
      }
      if (!names.has(name)) continue;
      const before = text.slice(Math.max(0, hit.index - 160), hit.index);
      if (/\/verb\/$|(?:^|\n)\s*\/?proc\/$|#\s*(?:define|undef|ifn?def)\s+$/.test(before)) {
        names.delete(name);
        continue;
      }
      const end = token.lastIndex;
      const call = text[end] === '(' || (mixed.has(name) && /^[ \t]+\(/.test(text.slice(end, end + 64))) ||
        (/(?:\bPROC_REF\(\s*|\bTYPE_PROC_REF\([^(),\n]+,\s*)$/.test(before)
          && /^\s*\)/.test(text.slice(end, end + 16)));
      if (call) {
        if (mixed.has(name)) scope.calls.push({ name, offset: hit.index });
      } else if (mixed.has(name) && direct.has(file) && !/^\s*#include\s+/m.test(text)) {
        scope.shadow.add(name);
      } else {
        names.delete(name);
      }
    }
    if (scope.shadow.size) scopes.set(file, scope);
  }

  const aliases = allocate(names, reserved);
  const define = (name: string) => '#define ' + name + ' ' + aliases.get(name) + '\n';
  const overlays = new Map<string, string>();
  const body = dme.replace(/^#include "([^"]+)"/gm, (line, path) => {
    const file = normalize(path);
    const scope = scopes.get(file);
    if (!scope) return line;
    const disabled = [...scope.shadow].filter(n => aliases.has(n));
    if (!disabled.length) return line;
    const original = files.get(file)!;
    let edited = '', pos = 0;
    for (const { name, offset } of scope.calls) {
      if (!scope.shadow.has(name) || !aliases.has(name)) continue;
      edited += original.slice(pos, offset) + aliases.get(name);
      pos = offset + name.length;
    }
    if (pos) {
      const staged = output + '/' + file;
      overlays.set(staged, edited + original.slice(pos));
      line = '#include "' + staged.replaceAll('/', '\\') + '"';
    }
    return disabled.map(n => '#undef ' + n + '\n').join('') + line + '\n' + disabled.map(define).join('');
  });
  const header = [...aliases.keys()].map(define).join('');
  return { aliases, overlays, dme: header + body };
}

// DreamMaker names the outputs after its input file. Compile beside the original
// DME so that relative includes still work and a local checkout stays unchanged.
export async function compileLocal(dme: string, compile: (file: string) => Promise<void>) {
  const base = dme.slice(0, -4);
  const temp = base + '.pascal-' + process.pid + '.m';
  const source = await stage(dirname(dme), await Bun.file(dme).text());
  try {
    await Bun.write(temp + '.dme', source);
    await compile(temp + '.dme');
    renameSync(temp + '.rsc', base + '.rsc');
    renameSync(temp + '.dmb', base + '.dmb');
  } finally {
    for (const ext of ['.dme', '.dmb', '.rsc', '.rsc.lk']) rmSync(temp + ext, { force: true });
  }
}

export async function stage(root: string, dme: string) {
  const start = performance.now();
  const files = new Map<string, string>([['tgstation.dme', dme]]);
  const paths: string[] = [];
  const sources = new Bun.Glob('**/*.{dm,dme,lua}');
  for (const dir of ['code', 'modular_nova', 'modular_aphelion', 'interface', 'lua']) {
    const cwd = join(root, dir);
    if (!existsSync(cwd)) continue;
    for (const file of sources.scanSync({ cwd, dot: true })) {
      paths.push(dir + '/' + normalize(file));
    }
  }
  for (const file of ['__odlint.dm', '_maps/_basemap.dm']) {
    if (existsSync(join(root, file))) paths.push(file);
  }
  // Bound concurrent reads on cold checkouts without opening thousands of files.
  const batch = 32;
  for (let i = 0; i < paths.length; i += batch) {
    await Promise.all(paths.slice(i, i + batch).map(async path => {
      const source = await Bun.file(join(root, path)).text();
      files.set(path, source.replaceAll('\r\n', '\n'));
    }));
  }
  for (const [, path] of dme.matchAll(/^#include "([^"]+\.dme?)"/gm)) {
    if (!files.has(normalize(path))) throw new Error('Unscanned DM input: ' + path);
  }
  const result = prepare(dme, files);
  const { aliases, overlays } = result;
  if (!aliases.size) throw new Error('No proc aliases generated');
  for (const [file, source] of overlays) await Bun.write(join(root, file), source);
  const json = JSON.stringify(Object.fromEntries(aliases));
  await Bun.write(join(root, output, 'aliases.json'), json);

  console.log('PascalCase:', aliases.size, 'aliases,', overlays.size, 'mixed files in',
    Math.round(performance.now() - start), 'ms');
  return '#define DEPLOY_PASCAL_PROCS\n' + result.dme;
}
