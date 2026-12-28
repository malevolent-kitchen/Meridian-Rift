import { scanDm } from './scan';

type Scope = Map<string, string>;
export type Fields = Map<string, Scope>;

const declaration = /(?:^|[(,\s])((?:\w+\/)+)(\w+)\b/g;
export const gasAccess = /\.(?:temperature|volume|moles|assert_gas(?:es)?)\b/;
const field =
  /(?<![\w.:])([a-zA-Z_]\w*)(\[\w+\])?((?:\??\.\w+(?:\[\w+\])?)*)(\??\.)(temperature|volume|moles)\b/g;
// Dogmos stores every gas. Only omit standalone list initialization with
// side-effect-free arguments. An immutable mixture can override cleanup.
const initialize = /^\s*(\w+)(?:\.(\w+))?\.assert_gas(?:es)?\(([^()]+)\)\s*$/;
const gasArgument = /^\s*(?:\w+|\/datum\/gas\/\w+(?:\/\w+)*)\s*$/;
const mixture = /^datum\/gas_mixture(?:\/|$)/;
const moleAlias = 'air.moles';
const typeOf = (prefix: string) =>
  prefix
    .replace(
      /^(?:var\/)?(?:(?:static|tmp|private|protected|final|global)\/)*/,
      '',
    )
    .replace(/\/$/, '');

function indexed(type: string, index?: string) {
  if (!index) return type;
  return type.startsWith('list/') ? type.slice(5) : '';
}

// A type and its methods can live in separate files. Index declarations once
// per project. Never infer a mixture from a name such as "air" or "contents".
export function indexMixtures(source: string, fields: Fields) {
  if (!source.includes('var/')) return;
  let owner = '';
  for (const code of scanDm(source).split('\n')) {
    if (/^[^\s#~]/.test(code)) {
      owner = code.match(/^\/([\w/]+)\s*$/)?.[1] ?? '';
    }
    if (!owner || !code.includes('var/')) continue;
    const match = code.match(/^\s+var\/((?:\w+\/)+)(\w+)\b/);
    if (!match) continue;
    const type = typeOf(match[1]);
    if (!/^(?:list\/)?(?:datum|obj|mob|turf|area|atom)(?:\/|$)/.test(type))
      continue;
    const members = fields.get(owner) ?? new Map();
    members.set(match[2], type);
    fields.set(owner, members);
  }
}

function memberType(fields: Fields, path: string, name: string) {
  while (path) {
    const type = fields.get(path)?.get(name);
    if (type) return type;
    const slash = path.lastIndexOf('/');
    if (slash < 0) break;
    path = path.slice(0, slash);
  }
  return '';
}

function convertLine(
  line: string,
  code: string,
  names: Scope,
  fields: Fields,
): string {
  let out = '',
    start = 0,
    suffix = '';
  const owner = names.get('src') ?? '';
  const init = code.match(initialize);
  if (
    init &&
    !code.includes('\n') &&
    line === code &&
    init[3].split(',').every((arg) => gasArgument.test(arg))
  ) {
    const receiver = names.get(init[1]) ?? memberType(fields, owner, init[1]);
    if (
      mixture.test(init[2] ? memberType(fields, receiver, init[2]) : receiver)
    )
      return '';
  }
  for (const match of code.matchAll(field)) {
    if (match.index < start) continue;
    const [whole, name, index, chain, dot, key] = match;
    const base = names.get(name) ?? memberType(fields, owner, name);
    let type = indexed(base === moleAlias ? 'datum/gas_mixture' : base, index);
    for (const [, member, memberIndex] of chain.matchAll(
      /\.(\w+)(\[\w+\])?/g,
    )) {
      type = indexed(memberType(fields, type, member), memberIndex);
    }
    if (
      !mixture.test(type) &&
      !(key === 'temperature' && /^turf(?:\/|$)/.test(type))
    )
      continue;

    let end = match.index + whole.length;
    const prefix = line.slice(match.index, end - key.length);
    const before = code.slice(0, match.index);
    if (/(?:\+\+|--|\binitial\s*\()\s*$/.test(before)) continue;

    let gas = '';
    if (key === 'moles') {
      if (code[end] !== '[') {
        if (/\blength\(\s*$/.test(before) && /^\s*\)/.test(code.slice(end))) {
          out += line.slice(start, match.index) + prefix + 'get_gases()';
          start = end;
          continue;
        }
        // Only direct iteration is a snapshot. A saved list can be a writable alias.
        const loop = before.match(/^\s*for\s*\(([^()]+)\s+in\s+$/);
        if (loop && /^\s*(?:\)|&(?!&))/.test(code.slice(end))) {
          out +=
            line.slice(start, match.index) +
            prefix +
            (loop[1].includes(',') ? 'get_moles_list()' : 'get_gases()');
          start = end;
        }
        continue;
      }
      const first = ++end;
      let depth = 1;
      while (depth && end < code.length) {
        if (code[end] === '[') depth++;
        if (code[end++] === ']') depth--;
      }
      if (depth || end === first + 1) continue;
      gas = convertLine(
        line.slice(first, end - 1),
        code.slice(first, end - 1),
        names,
        fields,
      );
    }

    const get = gas ? 'get_moles(' + gas + ')' : 'return_' + key + '()';
    const after = code.slice(end);
    // Absent native gases read as zero, while an absent stock key is null.
    const nullCheck = gas && /\bisnull\(\s*$/.exec(before);
    if (nullCheck && /^\s*\)/.test(after)) {
      out += line.slice(start, nullCheck.index) + '!(' + prefix + get;
      start = end;
      continue;
    }
    const assignment = line.slice(end).match(/^[ \t]*([+*/-]?)=(?!=)[ \t]*/);
    if (!assignment) {
      if (/^\s*(?:[|&%^*]+=|<<=|>>=|\+\+|--|[+*/-]?=(?!=))/.test(after))
        continue;
      out += line.slice(start, match.index) + prefix + get;
      start = end;
      continue;
    }

    // A setter cannot preserve the result of a write inside another expression.
    const op = assignment[1];
    if (
      dot !== '.' ||
      before.trim() ||
      after.includes(';') ||
      !after.slice(assignment[0].length).trim()
    )
      continue;
    if (gas && op && op !== '+' && op !== '-') continue;
    out += line.slice(start, match.index) + prefix;
    start = end + assignment[0].length;
    if (gas) {
      out += (op ? 'adjust_moles(' : 'set_moles(') + gas + ', ';
      if (op === '-') out += '-(';
      suffix = op === '-' ? '))' : ')';
    } else {
      out += 'set_' + key + '(';
      if (op) out += prefix + get + ' ' + op + ' ';
      const group = op && !/^[\w.]+\s*$/.test(code.slice(start));
      if (group) out += '(';
      suffix = group ? '))' : ')';
    }
  }
  if (!suffix) return out + line.slice(start);
  const end = code.trimEnd().length;
  return out + line.slice(start, end) + suffix + line.slice(end);
}

// Group continuation lines before inserting a closing parenthesis. The scanner
// hides delimiters in comments and literal text, including escaped newlines.
function statementEnd(lines: string[], first: number) {
  let depth = 0;
  for (let i = first; i < lines.length; i++) {
    const line = lines[i];
    if (i !== first && line.trimStart().startsWith('#')) return -1;
    for (const token of line.matchAll(/[()[\]]/g)) {
      depth += token[0] === '(' || token[0] === '[' ? 1 : -1;
    }
    if (depth <= 0 && !line.endsWith('\\')) return i;
  }
  return -1;
}

export function convert(source: string, fields?: Fields): string {
  if (!gasAccess.test(source)) return source;
  if (!fields) {
    fields = new Map();
    indexMixtures(source, fields);
  }
  const original = source.split('\n');
  const masked = scanDm(source).split('\n');
  const scopes: { indent: number; names: Scope }[] = [];
  const output: string[] = [];
  let directive = false;
  for (let i = 0; i < masked.length; i++) {
    const first = masked[i];
    if (directive || first.trimStart().startsWith('#') || !first.trim()) {
      directive = first.trimEnd().endsWith('\\');
      output.push(original[i]);
      continue;
    }
    const end = statementEnd(masked, i);
    if (end < 0) {
      output.push(original[i]);
      continue;
    }
    let code = end === i ? first : masked.slice(i, end + 1).join('\n');
    let line = end === i ? original[i] : original.slice(i, end + 1).join('\n');
    i = end;
    // A literal can span unindented lines. Keep the scope of its first line.
    const indent = first.startsWith('~')
      ? (scopes.at(-1)?.indent ?? 0)
      : first.length - first.trimStart().length;
    if (!indent) scopes.length = 0;
    while (scopes.length && scopes.at(-1)!.indent > indent) scopes.pop();
    const parent = scopes.at(-1);
    const loop = /^\s*for\s*\(/.test(code);
    const level = indent + (loop ? 1 : 0);
    if (!parent || parent.indent < level)
      scopes.push({ indent: level, names: new Map(parent?.names) });
    const names = scopes.at(-1)!.names;
    if (!indent) {
      const path = code.match(/^\/([\w/]+)/)?.[1];
      if (path)
        names.set(
          'src',
          code.includes('(')
            ? path.replace(/\/(?:(?:proc|verb)\/)?\w+$/, '')
            : path,
        );
      if (path && code.includes('(')) {
        // Plain arguments also shadow members, even with a default value.
        for (const [, param] of code.matchAll(
          /[(,]\s*(\w+)\s*(?=[,)=]|\bas\b)/g,
        ))
          names.set(param, '');
      }
    }
    for (const [, path, name] of code.matchAll(declaration)) {
      if (path.startsWith('var/') || !indent || loop)
        names.set(name, typeOf(path));
    }
    // Capture the original mixture even if the caller later reassigns or shadows air.
    if (
      names.get('air') === 'datum/gas_mixture' &&
      /^\s*var\/list\/cached_moles = air\.moles\s*$/.test(code)
    ) {
      names.set('cached_moles', moleAlias);
      output.push(
        line.replace(
          'var/list/cached_moles = air.moles',
          'var/datum/gas_mixture/cached_moles = air',
        ),
      );
      continue;
    }
    if (names.get('cached_moles') === moleAlias) {
      const uses = [...code.matchAll(/(?<![.\w:])cached_moles\b/g)];
      for (const { index, 0: alias } of uses.reverse()) {
        const end = index + alias.length;
        line = line.slice(0, end) + '.moles' + line.slice(end);
        code = code.slice(0, end) + '.moles' + code.slice(end);
      }
    }
    if (code.trimEnd().endsWith('\\')) output.push(line);
    else {
      const result =
        names.size && code.includes('.')
          ? convertLine(line, code, names, fields)
          : line;
      if (result) output.push(result);
    }
  }
  return output.join('\n');
}
