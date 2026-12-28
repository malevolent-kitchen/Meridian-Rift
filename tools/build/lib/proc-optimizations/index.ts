import { existsSync, renameSync, rmSync } from 'node:fs';
import { dirname, join, posix } from 'node:path';
import { builtins } from './dm-builtins';
import { scanDm } from './dm-source';
import { Candidate, planGlobals, Pronouns, ProcMacros } from './globals';
import type { Audit } from './report';
import { reviewed } from './reviewed';

const output = 'artifacts/proc-optimizations';
const normalize = (file: string) => file.replaceAll('\\', '/');
const testIndex = 'code/modules/unit_tests/_unit_tests.dm';
const plainMethods = new Set(Object.keys(reviewed).filter(name => !name.includes('_')));
const testInclude = /^#include "([\w~\\/-]+\.dm)"/gm;
const batch = 32;

function reserveName(stem: string, reserved: Set<string>) {
  let name = stem;
  for (let n = 2; reserved.has(name.toLowerCase()); n++) name = stem + n;
  reserved.add(name.toLowerCase());
  return name;
}

function allocate(names: Set<string>, reserved: Set<string>) {
  const aliases = new Map<string, string>();
  for (const name of [...names].sort()) {
    const stem = name.replace(/(?:^|_+)([a-zA-Z0-9])/g, (_, c) => c.toUpperCase());
    aliases.set(name, reserveName(stem, reserved));
  }
  return aliases;
}

type Site = { name: string; offset: number };
type Scope = { shadow: Set<string>; calls: Site[] };

function isProcUse(text: string, before: string, end: number) {
  if (text[end] === '(' || /^[ \t]+\(/.test(text.slice(end, end + 64))) {
    // A constructor can end in the same name as a method.
    return !before.includes('new') || !/\bnew[ \t]+[\w./]*$/.test(before);
  }
  if (/[./]proc\/$/.test(before)) return true;
  return /(?:\bPROC_REF\(\s*|\bTYPE_PROC_REF\([^(),\n]+,\s*)$/.test(before)
    && /^\s*\)/.test(text.slice(end, end + 16));
}

const callbackRef = /CALLBACK\([ \t]*([\w.]+),[ \t]*((?:TYPE_PROC_REF\((\/[\w/]+),[ \t]*|PROC_REF\()(\w+)\))(?=[ \t]*[,)])/y;

function directCallback(text: string, source: string, offset: number, macros: ProcMacros) {
  callbackRef.lastIndex = offset;
  const match = callbackRef.exec(source);
  if (!match) return;
  const [, target, ref, owner, name] = match;
  // A macro can add an argument before the proc reference.
  if (macros.has(name) || target.split('.').some(part => macros.has(part))) return;
  const line = text.lastIndexOf('\n', offset) + 1;
  if (text[line - 2] === '\\' || /^\s*#/.test(text.slice(line, offset))) return;
  const to = callbackRef.lastIndex;
  return { name, owner: owner?.replace(/\/$/, ''), from: to - ref.length, to };
}

export function prepare(dme: string, files: Map<string, string>, moveGlobals = true, audit?: Audit) {
  const reserved = new Set(builtins.map(n => n.toLowerCase()));
  const excluded = new Set([
    ...builtins,
    'toggle_resting', // The game also uses this proc as a verb.
    // The native pathfinder calls these three procs by name.
    'get_nav_cost_flags', 'nav_blocker_can_pass', 'nav_bake',
  ]);
  const code = new Map<string, string>();
  const macros = new ProcMacros();
  const plain = audit ? 'all' : moveGlobals ? plainMethods : undefined;
  const declarations: [string, string][] = [];
  const paths = new Set<string>();
  const direct = new Set([...dme.matchAll(/^#include "([^"]+)"/gm)].map(m => normalize(m[1])));
  const tests = new Set<string>();
  const testSource = direct.has(testIndex) ? files.get(testIndex) : undefined;
  // A copy of the test index changes its base directory. Each include must have a known path.
  if (moveGlobals && testSource && !/^[ \t]*#\s*include\b/m.test(testSource.replace(testInclude, ''))) {
    for (const [, path] of testSource.matchAll(testInclude)) {
      const leaf = posix.join(posix.dirname(testIndex), normalize(path));
      if (files.has(leaf) && !direct.has(leaf)) tests.add(leaf);
    }
  }

  for (const [file, source] of files) {
    const lua = file.endsWith('.lua');
    const exclude = (name: string) => {
      if (audit && !excluded.has(name)) audit.blocked.set(name, (lua ? 'Lua reference in ' : 'DM literal in ') + file);
      excluded.add(name);
    };
    if (lua) {
      for (const [token] of source.matchAll(/[a-zA-Z_]\w*/g)) {
        exclude(token);
        reserved.add(token.toLowerCase());
      }
      continue;
    }
    try {
      const text = scanDm(source, reserved, exclude, plain);
      code.set(file, text);
      if (text.includes('#')) macros.collect(text);
      for (const [, owner, name] of text.matchAll(/^\/([\w/]+)\/proc\/(_?[a-zA-Z]\w*)\(/gm)) {
        if (!name.endsWith('_') && (name.includes('_') || plain === 'all' || plain?.has(name))) {
          declarations.push([owner, name]);
        }
      }
      for (const [, path] of text.matchAll(/^\/([\w/]+)(?![\w/(])/gm)) paths.add(path);
    } catch (error) {
      throw new Error(file + ': ' + error);
    }
  }

  // Type paths give an estimate of how many types inherit each proc.
  const widths = new Map<string, number>();
  for (let path of paths) {
    while (path) {
      widths.set(path, (widths.get(path) ?? 0) + 1);
      path = path.slice(0, Math.max(0, path.lastIndexOf('/')));
    }
  }
  const names = new Set<string>();
  for (const [owner, name] of declarations) {
    audit?.count(name, owner, widths);
    if (excluded.has(name)) {
      if (audit && !audit.blocked.has(name)) audit.blocked.set(name, 'reserved name');
    } else if (owner === 'atom' || owner === 'atom/movable' || owner === 'datum' || (widths.get(owner) ?? 0) >= 50) {
      names.add(name);
    }
  }

  const scopes = new Map<string, Scope>();
  const callbacks: (Site & { file: string })[] = [];
  const candidates = new Map<string, Candidate>();
  const pronouns = moveGlobals ? new Pronouns(files, direct) : undefined;
  if (moveGlobals) {
    for (const name of Object.keys(reviewed)) {
      if (names.has(name)) candidates.set(name, new Candidate(reviewed[name][0]));
    }
    if (audit) {
      for (const [owner, name] of declarations) {
        if (names.has(name) && !candidates.has(name)) candidates.set(name, new Candidate('/' + owner));
      }
    }
  }
  for (const [file, text] of code) {
    const scope: Scope = { shadow: new Set(), calls: [] };
    let delegateAt = -1;
    let overlay: boolean | undefined;
    const canOverlay = () => overlay ??= (direct.has(file) || tests.has(file)) && !/^\s*#\s*include\b/m.test(text);
    const token = /[a-zA-Z_]\w*/g;
    for (let hit = token.exec(text); hit; hit = token.exec(text)) {
      const name = hit[0];
      if (!name.includes('_')) {
        reserved.add(name.toLowerCase());
        if (moveGlobals && name === 'CALLBACK' && text[token.lastIndex] === '(') {
          const ref = directCallback(text, files.get(file)!, hit.index, macros);
          if (ref && canOverlay()) {
            const { name, owner, from, to } = ref;
            callbacks.push({ file, name, offset: hit.index });
            const candidate = candidates.get(name);
            if (candidate && (!owner || owner === candidate.owner)) {
              candidate.callbacks.push({ file, from, to });
              delegateAt = to - name.length - 1;
            }
          }
        }
        if (plain !== 'all' && !plain?.has(name)) continue;
      }
      if (name === 'ALL_PRONOUNS' || name === 'GET_TARGET_PRONOUN') pronouns?.checkUse(file, hit.index);
      if (!names.has(name)) continue;
      const candidate = candidates.get(name);
      if (candidate && hit.index !== delegateAt) {
        const reason = canOverlay() ? candidate.accept(file, hit.index, name, text, files.get(file)!, macros)
          : 'nested or indirect include';
        if (reason) {
          audit?.blocked.set(name, reason + ' in ' + file);
          candidates.delete(name);
        }
      }
      const line = text.lastIndexOf('\n', hit.index) + 1;
      const before = text.slice(Math.max(0, Math.min(line, hit.index - 160)), hit.index);
      if (/\/verb\/$|(?:^|\n)\s*\/?proc\/$|#\s*(?:define|undef|ifn?def)\s+$/.test(before)) {
        audit?.blocked.set(name, 'verb, global proc or macro in ' + file);
        names.delete(name);
        continue;
      }
      if (isProcUse(text, before, token.lastIndex)) {
        // A variable can occur after the first call. Keep offsets only for this file.
        scope.calls.push({ name, offset: hit.index });
      } else if (direct.has(file) && canOverlay()) {
        // A macro can use the same argument as a variable and as a proc name.
        if (/[,(][ \t\\\n]*$/.test(before) && macros.isProcArgument(text, hit.index)) {
          audit?.blocked.set(name, 'ambiguous macro argument in ' + file);
          names.delete(name);
        } else scope.shadow.add(name);
      } else {
        audit?.blocked.set(name, 'ambiguous use in ' + file);
        names.delete(name);
      }
    }
    if (scope.shadow.size) scopes.set(file, scope);
  }

  const receiver = reserveName('DeployReceiver', reserved);
  const invoke = reserveName('DeployInvoke', reserved);
  const { globals, edits } = planGlobals(candidates, names, code, receiver, invoke, pronouns);
  if (audit) {
    for (const [name, { def, inPronouns }] of candidates) {
      if (!def || !names.has(name)) continue;
      if (inPronouns && !globals.has(name)) audit.blocked.set(name, 'pronoun table or reader changed');
      else if (!Object.hasOwn(reviewed, name)) audit.suggestions.set(name, def.owner);
    }
  }
  for (const { file, name, offset } of callbacks) {
    if (globals.has(name)) continue;
    if (!edits.has(file)) edits.set(file, []);
    edits.get(file)!.push({ from: offset, to: offset + 'CALLBACK'.length, value: 'new /datum/callback/compiled' });
  }
  // A method without underscores can keep its name as a global proc.
  for (const name of names) if (!name.includes('_')) names.delete(name);
  const aliases = allocate(names, reserved);
  const define = (name: string) => '#define ' + name + ' ' + aliases.get(name) + '\n';
  const overlays = new Map<string, string>();
  function render(file: string) {
    const scope = scopes.get(file);
    const changes = edits.get(file) ?? [];
    if (!scope && !changes.length) return file;
    if (scope) {
      for (const { name, offset } of scope.calls) {
        if (!scope.shadow.has(name) || !aliases.has(name)) continue;
        changes.push({ from: offset, to: offset + name.length, value: aliases.get(name)! });
      }
    }
    const original = files.get(file)!;
    let edited = '', pos = 0;
    for (const { from, to, value } of changes.sort((a, b) => a.from - b.from || a.to - b.to)) {
      if (from < pos) throw new Error('Overlapping proc rewrites in ' + file);
      edited += original.slice(pos, from) + value;
      pos = to;
    }
    if (!pos) return file;
    const staged = output + '/' + file;
    overlays.set(staged, edited + original.slice(pos));
    return staged;
  }
  if (testSource && [...tests].some(file => edits.has(file))) {
    const staged = output + '/' + testIndex;
    const index = testSource.replace(testInclude, (_, path) => {
      const file = posix.join(posix.dirname(testIndex), normalize(path));
      const relative = posix.relative(posix.dirname(staged), tests.has(file) ? render(file) : file);
      return '#include "' + relative.replaceAll('/', '\\') + '"';
    });
    overlays.set(staged, index);
  }
  const body = dme.replace(/^#include "([^"]+)"/gm, (line, path) => {
    const file = normalize(path);
    const staged = file === testIndex && overlays.has(output + '/' + file) ? output + '/' + file : render(file);
    if (staged !== file) line = '#include "' + staged.replaceAll('/', '\\') + '"';
    const scope = scopes.get(file);
    const disabled = scope ? [...scope.shadow].filter(n => aliases.has(n)) : [];
    if (!disabled.length) return line;
    return disabled.map(n => '#undef ' + n + '\n').join('') + line + '\n' + disabled.map(define).join('');
  });
  const owners = [...globals].sort().map(([name, owner]) => '"' + (aliases.get(name) ?? name) + '" = ' + owner);
  // On null, DM must evaluate the arguments once and stop the caller at the original call.
  const header = '#define ' + invoke + '(F, O, T, A...) F((astype(O, T) || call(O, #F)(A)), ##A)\n' +
    '#define DEPLOY_GLOBAL_RECEIVER "' + receiver + '"\n' +
    '#define DEPLOY_GLOBAL_OWNERS alist(' + owners.join(', ') + ')\n' +
    [...aliases.keys()].map(define).join('');
  return { aliases, globals, overlays, dme: header + body };
}

// Keep the temporary DME beside the original so relative paths stay valid.
// @mod REMOVAL START
// export async function compileLocal(dme: string, compile: (file: string) => Promise<void>) {
//   const base = dme.slice(0, -4);
//   const temp = base + '.proc-optimizations-' + process.pid + '.m';
//   const source = await stage(dirname(dme), await Bun.file(dme).text());
// @mod REMOVAL END
// @mod ADDITION START - DOGMOS
export async function compileLocal(dme: string, compile: (file: string) => Promise<void>, prepare = stage) {
  const base = dme.slice(0, -4);
  const temp = base + '.staged-' + process.pid + '.m';
  const source = await prepare(dirname(dme), await Bun.file(dme).text());
// @mod ADDITION END
  try {
    await Bun.write(temp + '.dme', source);
    await compile(temp + '.dme');
    renameSync(temp + '.rsc', base + '.rsc');
    renameSync(temp + '.dmb', base + '.dmb');
  } finally {
    for (const ext of ['.dme', '.dmb', '.rsc', '.rsc.lk']) rmSync(temp + ext, { force: true });
  }
}

export async function readSources(root: string, dme: string) {
  const files = new Map<string, string>([['tgstation.dme', dme]]);
  const paths: string[] = [];
  const sources = new Bun.Glob('**/*.{dm,dme,lua}');
  // The comparison report also scans base revisions from before modular consolidation.
  for (const dir of ['code', 'modular', 'modular_nova', 'modular_aphelion', 'interface', 'lua']) {
    const cwd = join(root, dir);
    if (!existsSync(cwd)) continue;
    for (const file of sources.scanSync({ cwd, dot: true })) {
      // @mod REMOVAL START
      // paths.push(dir + '/' + normalize(file));
      // @mod REMOVAL END
      // @mod ADDITION START - DOGMOS
      const path = dir + '/' + normalize(file);
      // These replace stock procs only in native builds, which never use aliases.
      if (!path.startsWith('modular/modules/dogmos/replacements/')) paths.push(path);
      // @mod ADDITION END
    }
  }
  for (const file of ['__odlint.dm', '_maps/_basemap.dm']) {
    if (existsSync(join(root, file))) paths.push(file);
  }
  // Use a stable order so that the report always shows the same first conflict.
  paths.sort();
  for (let i = 0; i < paths.length; i += batch) {
    const slice = paths.slice(i, i + batch);
    const contents = await Promise.all(slice.map(path => Bun.file(join(root, path)).text()));
    slice.forEach((path, j) => files.set(path, contents[j].replaceAll('\r\n', '\n')));
  }
  for (const [, path] of dme.matchAll(/^#include "([^"]+\.dme?)"/gm)) {
    if (!files.has(normalize(path))) throw new Error('Unscanned DM input: ' + path);
  }
  return files;
}

export async function stage(root: string, dme: string) {
  const start = performance.now();
  const files = await readSources(root, dme);
  const result = prepare(dme, files, process.env.DEPLOY_GLOBAL_PROCS !== '0');
  const { aliases, globals, overlays } = result;
  if (!aliases.size) throw new Error('No proc aliases generated');
  const entries = [...overlays];
  for (let i = 0; i < entries.length; i += batch) {
    await Promise.all(entries.slice(i, i + batch).map(([file, source]) => Bun.write(join(root, file), source)));
  }
  const json = JSON.stringify(Object.fromEntries(aliases));
  await Bun.write(join(root, output, 'aliases.json'), json);
  await Bun.write(join(root, output, 'globals.json'), JSON.stringify(Object.fromEntries([...globals].sort())));

  console.log('Deployment proc optimizations:', aliases.size, 'aliases,', globals.size, 'globals,', overlays.size, 'files in',
    Math.round(performance.now() - start), 'ms');
  return '#define DEPLOY_PROC_OPTIMIZATIONS\n' + result.dme;
}
