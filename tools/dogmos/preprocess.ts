import { readFileSync } from 'node:fs';
import { join, posix } from 'node:path';
import { convert, type Fields, gasAccess, indexMixtures } from './gas';
import { scanDm } from './scan';

const modulePath = 'modular/modules/dogmos';
const output = 'artifacts/dogmos';
const include = /^([ \t]*#include[ \t]+")([^"\n]+)(")/gm;

// Only a real directive can add a file to the build. A block comment or
// multiline string can contain a complete example of an include.
function activeIncludes(source: string) {
  const masked = scanDm(source);
  return [...source.matchAll(include)].filter(
    (match) => masked[match.index + match[1].indexOf('#')] === '#',
  );
}

// Use the actual lines, not their line numbers. Refuse ambiguous matches.
export function applyEdits(
  file: string,
  source: string,
  patch: string,
): string {
  const text = `\n${source}${source.endsWith('\n') ? '' : '\n'}`;
  let result = '',
    offset = 1;
  const sections = patch.replace(/\n$/, '').split(/^@@ [^\n]*@@.*\n/m);
  if (sections.shift() !== '' || !sections.length)
    throw new Error(`Invalid patch for ${file}`);
  for (const [i, section] of sections.entries()) {
    const lines = section.replace(/\n$/, '').split('\n');
    if (
      lines.some((s) => !/^[ +-]/.test(s)) ||
      !lines.some((s) => /^[+-]/.test(s))
    ) {
      throw new Error(`Invalid patch line in ${file}`);
    }
    const before = `${lines
      .filter((s) => s[0] !== '+')
      .map((s) => s.slice(1))
      .join('\n')}\n`;
    const after = `${lines
      .filter((s) => s[0] !== '-')
      .map((s) => s.slice(1))
      .join('\n')}\n`;
    const at = text.indexOf(`\n${before}`) + 1;
    if (!before.trim() || at < offset || text.indexOf(`\n${before}`, at) >= 0) {
      throw new Error(
        'Dogmos cannot apply change ' +
          (i + 1) +
          ' to ' +
          file +
          '. Compare the converted source with this block. See the Dogmos module guide.\n' +
          before,
      );
    }
    result += text.slice(offset, at) + after;
    offset = at + before.length;
  }
  return result + text.slice(offset);
}

function readPatches(root: string, files: string[]) {
  const patches = new Map<string, { file: string; body: string }>();
  const dir = join(root, modulePath, 'patches');
  for (const file of files) {
    const content = readFileSync(join(dir, file), 'utf8').replaceAll(
      '\r\n',
      '\n',
    );
    const parts = content.split(/^--- a\/(.+)\n\+\+\+ b\/\1\n/m);
    if (parts[0] || parts.length === 1)
      throw new Error(`Invalid Dogmos patch in ${file}`);
    for (let i = 1; i < parts.length; i += 2) {
      if (patches.has(parts[i]))
        throw new Error(`Duplicate Dogmos patch for ${parts[i]}`);
      patches.set(parts[i], { file, body: parts[i + 1] });
    }
  }
  return patches;
}

const resolve = (file: string, child: string) =>
  posix.join(posix.dirname(file), child.replaceAll('\\', '/'));

// Read the include graph once. Keep only the source that can need a copy.
// A field declaration can follow the method that uses it in the DME.
export async function readProject(
  root: string,
  source: string,
  required = new Set<string>(),
) {
  const files: string[] = [];
  const seen = new Set<string>();
  const includedBy = new Map<string, string[]>();
  function collect(file: string, body: string) {
    for (const [, , child] of activeIncludes(body)) {
      if (!/\.dme?$/i.test(child)) continue;
      const path = resolve(file, child);
      if (
        path.startsWith('../') ||
        /^[\\/]/.test(child) ||
        path.includes(':')
      ) {
        throw new Error(
          'DM include outside the project in ' +
            (file || 'the DME') +
            ': ' +
            child,
        );
      }
      if (file) {
        const parents = includedBy.get(path) ?? [];
        parents.push(file);
        includedBy.set(path, parents);
      }
      if (seen.has(path)) continue;
      seen.add(path);
      files.push(path);
    }
  }
  collect('', source);
  const fields: Fields = new Map();
  const candidates = new Map<string, string>();
  for (let i = 0; i < files.length; ) {
    const batch = files.slice(i, i + 32);
    i += batch.length;
    await Promise.all(
      batch.map(async (file) => {
        // Some map includes only exist with ALL_TEMPLATES. DreamMaker resolves
        // the active branches. A missing patch target still fails below.
        const raw = await Bun.file(join(root, file))
          .text()
          .catch((error) => {
            if (error.code !== 'ENOENT') throw error;
          });
        if (raw === undefined) return;
        const original = raw.replaceAll('\r\n', '\n');
        if (original.includes('#include')) collect(file, original);
        try {
          indexMixtures(original, fields);
        } catch (error) {
          throw new Error(`Dogmos cannot read ${file}: ${error}`);
        }
        if (
          required.has(file) ||
          original.includes('#include') ||
          gasAccess.test(original)
        ) {
          candidates.set(file, original);
        }
      }),
    );
  }
  return { fields, includedBy, candidates };
}

// Keep the DME at the project root so maps and resources still resolve.
// Only changed files and their parent include lists need temporary copies.
export async function stage(
  root: string,
  source: string,
  enabled: boolean,
): Promise<string> {
  if (!enabled) return source;
  return (await preprocess(root, source)).dme;
}

async function preprocess(root: string, source: string) {
  const manifest = join(root, modulePath, 'rules.json');
  const rules: { patches: string[]; replacements: Record<string, string> } =
    JSON.parse(readFileSync(manifest, 'utf8'));
  const patches = readPatches(root, rules.patches);
  const hashes = rules.replacements;
  const changed = new Map<string, string>();
  const required = new Set([...patches.keys(), ...Object.keys(hashes)]);
  const { fields, includedBy, candidates } = await readProject(
    root,
    source,
    required,
  );
  const parents = new Map<string, string>();
  for (const [file, original] of candidates) {
    if (Object.hasOwn(hashes, file)) {
      const hash = new Bun.CryptoHasher('sha256')
        .update(original)
        .digest('hex');
      if (hash !== hashes[file])
        throw new Error(
          'Review the upstream changes in ' +
            file +
            ' before updating its replacement. After review, use this SHA-256 in ' +
            manifest +
            ': ' +
            hash,
        );
      const target = `${modulePath}/replacements/${posix.basename(file)}`;
      if (!(await Bun.file(join(root, target)).exists()))
        throw new Error(`Missing replacement ${target}`);
      changed.set(file, target);
      delete hashes[file];
      continue;
    }
    // Native fixtures intentionally inspect raw turf fields alongside the heat graph.
    if (/^code\/modules\/unit_tests\/dogmos_\w+\.dm$/.test(file)) continue;
    const patch = patches.get(file);
    let text: string;
    try {
      text = convert(original, fields);
    } catch (error) {
      throw new Error(`Dogmos cannot read ${file}: ${error}`);
    }
    if (patch) {
      text = applyEdits(`${file} in ${patch.file}`, text, patch.body);
      patches.delete(file);
    }
    if (text.includes('#include')) {
      parents.set(file, text);
    }
    if (text !== original) {
      const path = `${output}/${file}`;
      changed.set(file, path);
      if (!parents.has(file)) await Bun.write(join(root, path), text);
    }
  }
  const missing = [...patches.keys(), ...Object.keys(hashes)];
  if (missing.length)
    throw new Error(
      'Dogmos cannot find these source files in the project: ' +
        missing.join(', '),
    );

  function render(file: string, body: string) {
    const base = file ? posix.dirname(`${output}/${file}`) : '.';
    const directives = new Set(
      activeIncludes(body).map((match) => match.index),
    );
    return body.replace(include, (line, prefix, name, quote, index) => {
      if (!directives.has(index)) return line;
      const target = resolve(file, name);
      if (!file && !changed.has(target)) return line;
      const relative = posix.relative(base, changed.get(target) ?? target);
      return prefix + relative.replaceAll('/', '\\') + quote;
    });
  }
  // A file may be included by multiple parents, in any order. Visit each
  // affected parent once, then render after all destinations are known.
  for (const child of changed.keys()) {
    for (const parent of includedBy.get(child) ?? [])
      changed.set(parent, `${output}/${parent}`);
  }
  for (const [file, body] of parents) {
    const path = changed.get(file);
    if (path) await Bun.write(join(root, path), render(file, body));
  }
  return { dme: `#define DOGMOS_BUILD\n${render('', source)}`, changed };
}

// Show a converted source file or the full manifest for patch maintenance.
if (import.meta.main) {
  const source = await Bun.file('tgstation.dme').text();
  if (Bun.argv[2] === '--before' && Bun.argv[3]) {
    const { fields } = await readProject('.', source);
    console.log(
      convert(
        (await Bun.file(Bun.argv[3]).text()).replaceAll('\r\n', '\n'),
        fields,
      ),
    );
  } else {
    const { changed } = await preprocess('.', source);
    console.log(JSON.stringify(Object.fromEntries(changed)));
  }
}
