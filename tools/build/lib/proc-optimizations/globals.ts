import { createHash } from 'node:crypto';
import { reviewed } from './reviewed';

type Edit = { from: number; to: number; value: string };
type Definition = {
  file: string;
  owner: string;
  start: number;
  params: number;
  end: number;
  body: number;
  members: Set<string>;
};
type Call = { file: string; from: number; to: number; target: string; comma: string; close?: number; breaks?: number[] };
const fingerprint = (raw: string) => createHash('sha256').update(raw).digest('hex').slice(0, 16);
const receiverNames = new Set([
  'src', 'type', 'args', 'vars', 'parent_type', '__TYPE__', '__PROC__', '__IMPLIED_TYPE__', 'PROC_REF', 'VERB_REF',
  ...Object.values(reviewed).flatMap(([, , members]) => members?.split(' ') ?? []),
]);

// A macro can use the current object. Include each branch of a conditional definition.
export class ProcMacros {
  private bodies = new Map<string, string>();
  private procRefs = new Set(['PROC_REF', 'TYPE_PROC_REF']);

  collect(text: string) {
    for (const [, name, params, body] of text.matchAll(/^[ \t]*#[ \t]*define[ \t]+(\w+)(\([^()\n]*\))?((?:[^\n]*\\\n)*[^\n]*)/gm)) {
      // Macro parameters can shadow members such as args.
      const parameters = new Set(params?.match(/\w+/g));
      if (/\b(?:TYPE_)?PROC_REF\s*\(|(?:\.|\w\/)proc\/|::[ \t]*##/.test(body)) this.procRefs.add(name);
      // A macro can call a parameter or pass its name to call(). Ignore variable expressions such as #X || obj.##X.
      if (parameters.size) {
        for (const [, callee, quoted] of body.matchAll(/\b(\w+)\s*\(|(?<!#)#\s*(\w+)(?=\s*[,)]|\s*$)/g)) {
          if (parameters.has(callee ?? quoted)) this.procRefs.add(name);
        }
      }
      // A typed proc reference has an explicit owner.
      const stripped = body.replace(/\bTYPE_PROC_REF\(\s*\/[\w/]+,\s*\w+\s*\)/g, '');
      const expansion = parameters.size ? stripped.replace(/\b\w+/g, word => parameters.has(word) ? '' : word) : stripped;
      this.bodies.set(name, (this.bodies.get(name) ?? '') + '\n' + expansion);
    }
  }

  has(name: string) {
    return this.bodies.has(name);
  }

  isProcArgument(text: string, offset: number) {
    // An earlier argument can contain a call or a list.
    let depth = 0;
    for (let i = offset - 1; i >= 0; i--) {
      if (text[i] === ')') depth++;
      if (text[i] !== '(') continue;
      if (depth) {
        depth--;
        continue;
      }
      let end = i;
      while (end && /[ \t]/.test(text[end - 1])) end--;
      let start = end;
      while (start && /\w/.test(text[start - 1])) start--;
      const name = text.slice(start, end);
      // A macro from an external include can supply a proc reference.
      return this.has(name) ? this.wrapsProcRef(name) : /^[A-Z][A-Z_0-9]*$/.test(name);
    }
    return false;
  }

  private wrapsProcRef(name: string) {
    const pending = new Set([name]);
    for (const token of pending) {
      if (this.procRefs.has(token)) return true;
      const body = this.bodies.get(token);
      if (!body) continue;
      for (const child of body.matchAll(/\b[a-zA-Z_]\w*/g)) {
        if (this.bodies.has(child[0])) pending.add(child[0]);
      }
    }
    return false;
  }

  usesReceiver(code: string) {
    const pending = new Set(code.match(/\b[a-zA-Z_]\w*/g));
    for (const token of pending) {
      const expansion = this.bodies.get(token);
      if (!expansion) continue;
      if (expansion.includes('..(')) return true;
      for (const match of expansion.matchAll(/\b[a-zA-Z_]\w*/g)) {
        const child = match[0];
        if (receiverNames.has(child) && !/[./:]/.test(expansion[match.index - 1])) return true;
        pending.add(child);
      }
    }
    return false;
  }
}

// If a proc other than REPLACE_PRONOUNS reads this table, keep the methods.
const tableFile = 'code/__DEFINES/pronouns.dm';
const helperFile = 'code/__HELPERS/pronouns.dm';
const lookup = '#define GET_TARGET_PRONOUN(target, pronoun, gender) ';
const reader = lookup + 'call(target, ALL_PRONOUNS[pronoun])(gender)';

export class Pronouns {
  private entries = new Map<string, string>();
  private expectedUses = new Set<string>();

  constructor(files: Map<string, string>, direct: Set<string>) {
    const source = files.get(tableFile);
    const helpers = files.get(helperFile);
    if (!direct.has(tableFile) || !direct.has(helperFile) || !source || !helpers?.startsWith(reader + '\n')) return;
    const start = source.indexOf('#define ALL_PRONOUNS');
    const table = source.slice(start).trimEnd();
    if (fingerprint(table) !== 'fd9111e77ff6f535') return;
    for (const [, key, name] of table.matchAll(/"(%PRONOUN_\w+)" = TYPE_PROC_REF\(\/datum, (\w+)\)/g)) {
      this.entries.set(name, key);
    }
    this.expectedUses.add(tableFile + ':' + (start + '#define '.length));
    this.expectedUses.add(helperFile + ':' + reader.indexOf('GET_TARGET_PRONOUN'));
    this.expectedUses.add(helperFile + ':' + reader.indexOf('ALL_PRONOUNS'));
    this.expectedUses.add(helperFile + ':' + helpers.indexOf('GET_TARGET_PRONOUN(targeted_atom, pronoun_regex.match, gender)'));
  }

  checkUse(file: string, offset: number) {
    if (!this.expectedUses.delete(file + ':' + offset)) this.entries.clear();
  }

  canMove(name: string) {
    return this.expectedUses.size === 0 && this.entries.has(name);
  }

  dispatch(globals: Map<string, string>, invoke: string) {
    let value = 'null';
    for (const [name, key] of [...this.entries].reverse()) {
      const call = globals.has(name) ? `${invoke}(${name}, target, /datum, gender)` : `target.${name}(gender)`;
      value = `((pronoun) == "${key}" ? ${call} : ${value})`;
    }
    return { from: 0, to: reader.length, value: lookup + value };
  }
}

// Hash the original definition. The scanner masks strings and comments.
function definition(file: string, start: number, text: string, source: string, name: string, owner: string) {
  const record = Object.hasOwn(reviewed, name) ? reviewed[name] : undefined;
  const next = /\n(?=\S)/g;
  next.lastIndex = start;
  const boundary = next.exec(text)?.index;
  // If a directive splits the body, the hash covers only part of the method.
  if (boundary !== undefined && text[boundary + 1] === '#') {
    const following = /^[ \t]*[^#\s]/gm;
    following.lastIndex = boundary + 1;
    if ((following.exec(text)?.[0].length ?? 0) > 1) return;
  }
  const block = text.slice(start, boundary).trimEnd();
  if (!block.includes('\n')) return;
  const end = source.indexOf('\n', start + block.length);
  const raw = source.slice(start, end < 0 ? undefined : end).trimEnd();
  const actual = record && fingerprint(raw);
  if (record && actual !== record[1]) {
    console.warn('The proc optimizer kept ' + owner + '/proc/' + name + ' in ' + file +
      '. Review the changed definition and its members before you use hash ' + actual + '.');
    return;
  }
  const body = start + block.indexOf('\n') + 1;
  const params = start + block.indexOf('(') + 1;
  return { file, owner, start, params, end: start + raw.length, body, members: new Set(record?.[2]?.split(' ')) };
}

// A multiline declaration can end with a separate line for the closing parenthesis.
function enclosingHeader(text: string, line: number) {
  while (line > 1) {
    line = text.lastIndexOf('\n', line - 2) + 1;
    if (/[^\s)]/.test(text[line])) break;
  }
  return text.slice(line, line + 256);
}

// Only a variable or a field can safely supply the receiver twice.
function callSite(file: string, offset: number, name: string, text: string, source: string,
  macros: ProcMacros): Call | undefined {
  const line = text.lastIndexOf('\n', offset) + 1;
  const left = text.slice(line, offset);
  const open = offset + name.length;
  if (text[open] !== '(' || !/^[ \t]/.test(left) || /^\s*#/.test(left)) return;
  const after = source.slice(open + 1, open + 128);
  if (/^\s*(?:arglist\b|\/[*/])/.test(after) || !after.trim()) return;
  const comma = /^\s*\)/.test(after) ? '' : ', ';
  const member = left.match(/([a-zA-Z_]\w*(?:\.[a-zA-Z_]\w*)*)(\??\.)$/);
  const target = member?.[1] ?? '';
  const from = offset - (member?.[0].length ?? 0);
  const prefix = text.slice(line, from);
  if (/[./\\\]]\s*$|\bnew\s*$/.test(prefix) ||
      (member && (/[\w)?]/.test(text[from - 1]) || source.slice(from, offset) !== member[0]))) return;
  // A colon can select a method or end a branch of a multiline ternary.
  if (prefix.trimEnd().endsWith(':')) {
    let start = line;
    while (start >= 2 && text[start - 2] === '\\') start = text.lastIndexOf('\n', start - 2) + 1;
    if (!/\s\?\s+[^:]*\s:\s+$/.test(text.slice(start, from))) return;
  }
  // An indented line can continue a macro or define an override.
  const header = enclosingHeader(text, line);
  if (/^#\s*define\b/.test(header) || (!target && !/^(?:\/[\w/]+|GAME_VERB)\(/.test(header))) return;
  const call: Call = { file, from, to: open + 1, target, comma };
  if (!target || (target === 'src' && member?.[2] === '.')) return call;
  if (target.split('.').some(part => macros.has(part))) return;
  const optional = member?.[2] === '?.';
  let depth = 1;
  for (let i = open + 1; i < text.length; i++) {
    if (text[i] === '\n' && comma) (call.breaks ??= []).push(i);
    if (text[i] === '(') depth++;
    if (text[i] === ')') depth--;
    if (depth) continue;
    // DM needs a continuation for each line of macro arguments. Do not join comments or multiline strings.
    if (call.breaks && /[\\@#]|\/[*/]|\{"/.test(source.slice(open, i))) return;
    if (optional) {
      if (/^[ \t]*[.:\[]/.test(text.slice(i + 1))) return;
      call.close = i + 1;
    }
    return call;
  }
}

// One unsupported use keeps the method and all its calls on the object.
export class Candidate {
  constructor(readonly owner: string) {}

  def?: Definition;
  calls: Call[] = [];
  callbacks: { file: string; from: number; to: number }[] = [];
  inPronouns = false;

  accept(file: string, offset: number, name: string, text: string, source: string, macros: ProcMacros) {
    const start = text.lastIndexOf('\n', offset) + 1;
    const prefix = text.slice(start, offset);
    if (file === tableFile && prefix.endsWith('TYPE_PROC_REF(/datum, ')) {
      if (this.inPronouns) return 'second pronoun reference';
      this.inPronouns = true;
      return;
    }
    if (prefix === this.owner + '/proc/' && !this.def) {
      this.def = definition(file, start, text, source, name, this.owner);
      if (!this.def) return 'changed or unsupported definition';
      const body = text.slice(this.def.params, this.def.end);
      if (macros.usesReceiver(body)) return 'macro uses the receiver';
      if (!Object.hasOwn(reviewed, name) && /\.\.\s*\(|\b(?:args|__PROC__|__TYPE__|__IMPLIED_TYPE__)\b/.test(body)) {
        return 'method needs its original context';
      }
      return;
    }
    const call = callSite(file, offset, name, text, source, macros);
    if (!call) return /^\/[\w/]+\/$/.test(prefix) && text[offset + name.length] === '('
      ? 'override or second definition' : 'unsupported call or reference';
    this.calls.push(call);
  }
}

export function planGlobals(
  candidates: Map<string, Candidate>,
  names: Set<string>,
  code: Map<string, string>,
  receiver: string,
  invoke: string,
  pronouns?: Pronouns,
) {
  const globals = new Map<string, string>();
  const definitions = new Map<string, Definition[]>();
  const edits = new Map<string, Edit[]>();
  function put(file: string, edit: Edit) {
    if (!edits.has(file)) edits.set(file, []);
    edits.get(file)!.push(edit);
  }

  let rewritePronouns = false;
  for (const [name, { def, callbacks, inPronouns }] of candidates) {
    if (!Object.hasOwn(reviewed, name) || !names.has(name) || !def) continue;
    if (inPronouns) {
      if (!pronouns?.canMove(name) ||
          candidates.get('REPLACE_PRONOUNS')?.def?.file !== helperFile) continue;
      rewritePronouns = true;
    }
    const { owner, params } = def;
    globals.set(name, owner);
    for (const { file, from, to } of callbacks) {
      put(file, { from, to, value: `nameof(/proc/${name})` });
    }
    if (!definitions.has(def.file)) definitions.set(def.file, []);
    definitions.get(def.file)!.push(def);
    const comma = code.get(def.file)![params] === ')' ? '' : ', ';
    const value = `/proc/${name}(${owner.slice(1)}/${receiver}${comma}`;
    put(def.file, { from: def.start, to: params, value });
  }

  if (rewritePronouns) put(helperFile, pronouns!.dispatch(globals, invoke));

  // Recursive calls need the complete set of globals.
  const continued = new Set<string>();
  for (const [name, owner] of globals) {
    for (const { file, from, to, target, comma, close, breaks } of candidates.get(name)!.calls) {
      const outer = definitions.get(file)?.find(d => d.body <= from && from < d.end);
      let arg = target || 'src';
      if (outer) {
        const root = arg.split('.')[0];
        if (root === 'src') arg = receiver + arg.slice(3);
        else if (outer.members.has(root)) arg = receiver + '.' + arg;
      }
      let value = `${name}(${arg}`;
      if (arg !== receiver && arg !== 'src') {
        for (const at of breaks ?? []) {
          const key = file + ':' + at;
          if (continued.has(key)) continue;
          continued.add(key);
          put(file, { from: at, to: at, value: ' \\' });
        }
        // A chain such as get_armor().get_rating_list() needs a direct call.
        value = comma
          ? `${invoke}(${name}, ${arg}, ${owner}`
          : `${name}(astype(${arg}, ${owner}) || call(${arg}, "${name}")()`;
      }
      if (close) {
        value = `(isnull(${arg}) ? null : ${value}`;
        put(file, { from: close, to: close, value: ')' });
      }
      put(file, { from, to, value: value + comma });
    }
  }

  for (const [file, defs] of definitions) {
    const text = code.get(file)!;
    // A call or a callback can contain several tokens. Do not change them twice.
    const replaced = edits.get(file)!.filter(e => e.from < e.to).sort((a, b) => a.from - b.from);
    let next = 0;
    for (const { owner, params, body, end, members } of defs.sort((a, b) => a.start - b.start)) {
      for (const token of text.slice(params, end).matchAll(/\b[a-zA-Z_]\w*/g)) {
        const word = token[0];
        const from = params + token.index;
        while (next < replaced.length && replaced[next].to <= from) next++;
        if (replaced[next]?.from <= from || /[.:/]/.test(text[from - 1])) continue;
        if (from < body && word !== 'src' && !/=\s*$/.test(text.slice(params, from))) continue;
        if (word === 'PROC_REF' && text[from + word.length] === '(') {
          put(file, { from, to: from + word.length + 1, value: `TYPE_PROC_REF(${owner}, ` });
        } else if (word === 'src') {
          put(file, { from, to: from + 3, value: receiver });
        } else if (members.has(word)) {
          if (/\bPROC_REF\(\s*$/.test(text.slice(body, from))) continue;
          if (word === 'icon' && /^\s*\(/.test(text.slice(from + word.length, end))) continue;
          // In animate(src, transform = transform), the first transform is an argument name.
          if (/[(,]\s*$/.test(text.slice(body, from)) && /^\s*=(?!=)/.test(text.slice(from + word.length, end))) continue;
          put(file, { from, to: from, value: receiver + '.' });
        }
      }
    }
  }
  return { globals, edits };
}
