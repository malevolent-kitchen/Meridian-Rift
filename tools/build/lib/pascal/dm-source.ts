// Keep offsets into the original file for the few includes that need token edits.
// Scan interpolation as code, including nested lists, quotes and comments.
export function scanDm(source: string, reserve: Set<string>, exclude: Set<string>) {
  const code = /["'@\/{\[\]]|#(?=(?:warn|error)\b)/g;
  const quoted = /[\\\["'\n]/g;
  const block = /\/\*|\*\//g;
  const stack: string[] = [];
  const parts: string[] = [];
  let start = 0;
  let i = 0;

  function mask(from: number, to: number, literal = false) {
    const text = source.slice(from, to);
    if (literal) {
      // Exact string dispatch and proc paths are external contracts. Signal IDs,
      // switch labels and associative keys are data and stay in their original form.
      for (const match of text.matchAll(/[a-zA-Z_]\w*/g)) {
        const name = match[0];
        if (!name.includes('_')) {
          reserve.add(name.toLowerCase());
          continue;
        }
        if (!text.endsWith('/proc/' + name + '"') &&
            !['"' + name + '"', '@"' + name + '"', '@{"' + name + '"}', '{"' + name + '"}'].includes(text) &&
            !(text.startsWith('@') && text.includes(name))) continue;
        const prefix = source.slice(source.lastIndexOf('\n', from) + 1, from).trim();
        if (/^#define\s+COMSIG_\w+$/.test(prefix) || prefix === 'if(' ||
            (!prefix && /^\s*=([^=]|$)/.test(source.slice(to, to + 8)))) continue;
        exclude.add(name);
      }
    }
    parts.push(source.slice(start, from), text.replace(/[^\n]+/g, s => ' '.repeat(s.length)));
    start = to;
  }

  let segment = 0;
  while (i < source.length) {
    const state = stack.at(-1);
    const inString = state && state !== ']';
    const pattern = inString ? quoted : code;
    pattern.lastIndex = i;
    if (!pattern.test(source)) break;
    i = pattern.lastIndex - 1;
    const ch = source[i], next = source[i + 1];
    if (inString) {
      if (ch === '\\') {
        i += 2;
        if (next === '\n') while (source[i] === '\n') i++;
      } else if (ch === '[' && state !== "'") {
        mask(segment, i + 1, true);
        stack.push(']');
        i++;
      } else if (source.startsWith(state, i)) {
        i += state.length;
        mask(segment, i, true);
        stack.pop();
      } else {
        if (ch === '\n' && state !== '"}') throw new Error('Unclosed string near ' + i);
        i++;
      }
      continue;
    }
    if (ch === '#' || (ch === '/' && next === '/')) {
      let end = source.indexOf('\n', i + 2);
      while (end >= 0 && source[end - 1] === '\\') end = source.indexOf('\n', end + 1);
      mask(i, end < 0 ? source.length : end);
      i = start;
    } else if (ch === '/' && next === '*') {
      block.lastIndex = i + 2;
      let depth = 1;
      while (depth && block.test(source)) depth += source[block.lastIndex - 2] === '/' ? 1 : -1;
      if (depth) throw new Error('Unclosed comment near ' + i);
      mask(i, block.lastIndex);
      i = start;
    } else if (ch === '@' && next) {
      let close = next, content = i + 2;
      if (next === '{' && source[content] === '"') {
        close = '"}';
        content++;
      } else if (next === '(') {
        const end = source.indexOf(')', content);
        if (end < 0) throw new Error('Unclosed raw delimiter');
        close = source.slice(content, end);
        content = end + 1;
      }
      const end = source.indexOf(close, content);
      if (!close || end < 0) throw new Error('Unclosed raw string near ' + i);
      mask(i, end + close.length, true);
      i = start;
    } else if (ch === '{' && next === '"') {
      segment = i;
      stack.push('"}');
      i += 2;
    } else {
      if (ch === '"' || ch === "'") {
        segment = i;
        stack.push(ch);
      } else if (state === ']' && ch === '[') {
        stack.push(']');
      } else if (state === ']' && ch === ']') {
        stack.pop();
        segment = i;
      }
      i++;
    }
  }
  if (stack.length) throw new Error('Unclosed DM literal or interpolation');
  parts.push(source.slice(start));
  return parts.join('');
}
