import { createHash } from 'node:crypto';
import { reviewed } from './reviewed';

type Edit = { from: number; to: number; value: string };
type Definition = {
  file: string;
  start: number;
  end: number;
  body: number;
  members: Set<string>;
};
type Call = { file: string; offset: number; from: number; target: string; comma: string; close?: number };
const fingerprint = (raw: string) => createHash('sha256').update(raw).digest('hex').slice(0, 16);

// Only REPLACE_PRONOUNS reads this table. Its regular expression selects the key.
// If other code reads the table, keep the original methods.
const tableFile = 'code/__DEFINES/pronouns.dm';
const helperFile = 'code/__HELPERS/pronouns.dm';
const lookup = '#define GET_TARGET_PRONOUN(target, pronoun, gender) ';
const reader = lookup + 'call(target, ALL_PRONOUNS[pronoun])(gender)';

export class Pronouns {
  entries = new Map<string, string>();
  private uses = new Map<string, Set<number>>();

  constructor(files: Map<string, string>, direct: Set<string>) {
    if (!direct.has(tableFile) || !direct.has(helperFile) || !files.get(helperFile)?.startsWith(reader + '\n')) return;
    const source = files.get(tableFile)!;
    const table = source.slice(source.indexOf('#define ALL_PRONOUNS')).trimEnd();
    if (fingerprint(table) !== 'fd9111e77ff6f535') return;
    for (const [, key, name] of table.matchAll(/"(%PRONOUN_\w+)" = TYPE_PROC_REF\(\/datum, (\w+)\)/g)) {
      this.entries.set(name, key);
    }
    const helpers = files.get(helperFile)!;
    this.uses.set(tableFile, new Set([source.indexOf('#define ALL_PRONOUNS') + '#define '.length]));
    this.uses.set(helperFile, new Set([
      reader.indexOf('GET_TARGET_PRONOUN'), reader.indexOf('ALL_PRONOUNS'),
      helpers.indexOf('GET_TARGET_PRONOUN(targeted_atom, pronoun_regex.match, gender)'),
    ]));
  }

  checkUse(file: string, offset: number) {
    if (!this.uses.get(file)?.delete(offset)) this.entries.clear();
  }

  canMove(name: string) {
    return this.entries.has(name) && [...this.uses.values()].every(offsets => !offsets.size);
  }

  dispatch(globals: Map<string, string>) {
    let value = 'null';
    for (const [name, key] of [...this.entries].reverse()) {
      const call = globals.has(name) ? name + '(target, gender)' : 'target.' + name + '(gender)';
      value = '((pronoun) == "' + key + '" ? ' + call + ' : ' + value + ')';
    }
    return { from: 0, to: reader.length, value: lookup + value };
  }
}

// Include the full last statement in the hash. Use the original text.
// A change to a string that scanDm hides must also change the hash.
function definition(file: string, start: number, text: string, source: string, name: string) {
  const [, digest, members] = reviewed[name];
  const next = /\n(?=\S)/g;
  next.lastIndex = start;
  const boundary = next.exec(text)?.index;
  // A directive can split a method body. If the body continues after the
  // directive, reject the method. A partial hash cannot detect all changes.
  if (boundary !== undefined && text[boundary + 1] === '#') {
    const following = /^[ \t]*[^#\s]/gm;
    following.lastIndex = boundary + 1;
    if ((following.exec(text)?.[0].length ?? 0) > 1) return;
  }
  const block = text.slice(start, boundary).trimEnd();
  const end = source.indexOf('\n', start + block.length);
  const raw = source.slice(start, end < 0 ? undefined : end).trimEnd();
  if (!block.includes('\n') || fingerprint(raw) !== digest) {
    return;
  }
  const body = start + block.indexOf('\n') + 1;
  return { file, start, end: start + raw.length, body, members: new Set(members.split(' ')) };
}

// An optional call can read a variable or a field twice. Do not evaluate
// a macro, an index, a function call or another optional expression twice.
function callSite(file: string, offset: number, name: string, text: string, source: string,
  macros: Set<string>): Call | undefined {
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
  // A ternary expression can continue on the next line. Accept its colon
  // only if the question mark occurs in the same statement.
  if (prefix.trimEnd().endsWith(':')) {
    let start = line;
    while (start >= 2 && text[start - 2] === '\\') start = text.lastIndexOf('\n', start - 2) + 1;
    if (!/\s\?\s+[^:]*\s:\s+$/.test(text.slice(start, from))) return;
  }
  // An indented line can continue a macro or define an override.
  let at = line;
  while (at > 1) {
    at = text.lastIndexOf('\n', at - 2) + 1;
    if (/\S/.test(text[at])) break;
  }
  if (text[at] === ')' && at > 1) {
    do {
      at = text.lastIndexOf('\n', at - 2) + 1;
    } while (at > 1 && /\s/.test(text[at]));
  }
  const header = text.slice(at, at + 256);
  if (/^#\s*define\b/.test(header) || (!target && !/^(?:\/[\w/]+|GAME_VERB)\(/.test(header))) return;
  let close: number | undefined;
  if (member?.[2] === '?.') {
    if (target.split('.').some(part => macros.has(part))) return;
    let depth = 1;
    for (let i = open + 1; i < text.length; i++) {
      if (text[i] === '(') depth++;
      if (text[i] === ')' && !--depth) {
        close = i + 1;
        break;
      }
    }
    if (!close || /^[ \t]*[.:\[]/.test(text.slice(close, close + 16))) return;
  }
  return { file, offset, from, target, comma, close };
}

// A call can occur before the method definition. If the scan finds a second
// definition or an unsupported use, it removes the name from this scan.
// The preprocessor then keeps the method and all its calls on the object.
export class Candidate {
  def?: Definition;
  calls: Call[] = [];
  inPronouns = false;

  accept(file: string, offset: number, name: string, text: string, source: string, macros: Set<string>) {
    const start = text.lastIndexOf('\n', offset) + 1;
    if (file === tableFile && text.slice(start, offset).endsWith('TYPE_PROC_REF(/datum, ')) {
      if (this.inPronouns) return false;
      this.inPronouns = true;
      return true;
    }
    if (text.slice(start, offset) === reviewed[name][0] + '/proc/') {
      if (this.def) return false;
      this.def = definition(file, start, text, source, name);
      return !!this.def;
    }
    const call = callSite(file, offset, name, text, source, macros);
    if (!call) return false;
    this.calls.push(call);
    return true;
  }
}

export function planGlobals(
  candidates: Map<string, Candidate>,
  aliases: Map<string, string>,
  code: Map<string, string>,
  receiver: string,
  pronouns?: Pronouns,
) {
  const globals = new Map<string, string>();
  const definitions = new Map<string, Definition[]>();
  const edits = new Map<string, Edit[]>();
  function put(file: string, edit: Edit) {
    if (!edits.has(file)) edits.set(file, []);
    edits.get(file)!.push(edit);
  }

  // Examine all uses in all three source trees before the first change.
  let rewritePronouns = false;
  for (const [name, { def, calls, inPronouns }] of candidates) {
    if (!aliases.has(name) || !def || (!calls.length && !inPronouns)) continue;
    if (inPronouns) {
      if (!pronouns?.canMove(name) ||
          candidates.get('REPLACE_PRONOUNS')?.def?.file !== helperFile) continue;
      rewritePronouns = true;
    }
    const owner = reviewed[name][0];
    globals.set(name, owner);
    if (!definitions.has(def.file)) definitions.set(def.file, []);
    definitions.get(def.file)!.push(def);
    const to = def.start + owner.length + '/proc/'.length + name.length + 1;
    const comma = code.get(def.file)![to] === ')' ? '' : ', ';
    put(def.file, { from: def.start, to, value: '/proc/' + name + '(' + owner.slice(1) + '/' + receiver + comma });
    // DM evaluates the arguments before it reports a null receiver.
    // Examine the receiver on the first line, even if the method does not read src.
    put(def.file, { from: def.body, to: def.body,
      value: '\tif(!istype(' + receiver + ')) { CRASH("Invalid receiver for ' + owner + '/proc/' + name + '") }; ' });
  }

  if (rewritePronouns) put(helperFile, pronouns!.dispatch(globals));

  // First select all methods. Then change each call once. This sequence
  // also works if a method calls itself or two methods call each other.
  for (const name of globals.keys()) {
    for (const { file, from, offset, target, comma, close } of candidates.get(name)!.calls) {
      const outer = definitions.get(file)?.find(d => d.body <= from && from < d.end);
      let arg = target || 'src';
      if (outer) {
        const root = arg.split('.')[0];
        if (root === 'src') arg = receiver + arg.slice(3);
        else if (outer.members.has(root)) arg = receiver + '.' + arg;
      }
      const guard = close ? '(isnull(' + arg + ') ? null : ' : '';
      put(file, { from, to: offset + name.length + 1, value: guard + name + '(' + arg + comma });
      if (close) put(file, { from: close, to: close, value: ')' });
    }
  }

  for (const [file, defs] of definitions) {
    const text = code.get(file)!;
    const replaced = new Set(edits.get(file)!.filter(e => e.from !== e.to).map(e => e.from));
    for (const { body, end, members } of defs) {
      for (const token of text.slice(body, end).matchAll(/\b[a-zA-Z_]\w*/g)) {
        const word = token[0];
        const from = body + token.index;
        if (replaced.has(from) || /[.:/]/.test(text[from - 1])) continue;
        if (word === 'src') {
          put(file, { from, to: from + 3, value: receiver });
        } else if (members.has(word)) {
          // In animate(src, transform = transform), the first transform is an argument name.
          if (/[(,]\s*$/.test(text.slice(body, from)) && /^\s*=(?!=)/.test(text.slice(from + word.length, end))) continue;
          put(file, { from, to: from, value: receiver + '.' });
        }
      }
    }
  }
  return { globals, edits };
}
