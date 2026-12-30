import fs from 'node:fs';

/**
 * A file that moves without changing gets a second .rsc entry, and the game can
 * still use the path from the first. rust-g opens icons by that path and fails.
 * This frees the entries of moved and changed files before DreamMaker runs.
 *
 * If a file the last .dmb uses is missing from the .rsc, others get mixed up.
 * So if the compile fails, the old .rsc is put back.
 */
export async function withFreshRsc<T>(
  rscFile: string,
  compile: () => Promise<T>,
) {
  const stale = fs.existsSync(rscFile) ? await findStaleEntries(rscFile) : [];
  if (!stale.length) return compile();

  const backup = rscFile.replace(/rsc$/, 'old.rsc');
  fs.copyFileSync(rscFile, backup);
  try {
    withFile(rscFile, 'r+', (rsc) => {
      for (const start of stale) fs.writeSync(rsc, '\0', start + 4);
    });
    return await compile();
  } catch (error) {
    fs.copyFileSync(backup, rscFile);
    throw error;
  } finally {
    fs.rmSync(backup);
  }
}

/** Finds where each entry starts whose file is gone or no longer matches it. */
async function findStaleEntries(rscFile: string) {
  const entries = withFile(rscFile, 'r', (rsc) => [...usedEntries(rsc)]);
  const stale = await Promise.all(
    entries.map(async ({ start, modified, size, path }) => {
      const file = await fs.promises.stat(path).catch(() => null);
      const matches =
        file?.size === size && Math.floor(file.mtimeMs / 1000) === modified;
      return matches ? [] : start;
    }),
  );
  return stale.flat();
}

/**
 * An entry is a u32 length that counts from byte 5, a byte that is 0 when the
 * entry is free, 9 bytes we don't need, the file's u32 modified time and size,
 * its path, a null and its contents.
 */
function* usedEntries(rsc: number) {
  const entry = Buffer.alloc(1024);
  let start = 0;
  while (fs.readSync(rsc, entry, 0, entry.length, start)) {
    if (entry[4]) {
      yield {
        start,
        modified: entry.readUInt32LE(14),
        size: entry.readUInt32LE(18),
        path: entry.toString('utf8', 22, entry.indexOf(0, 22)),
      };
    }
    start += 5 + entry.readUInt32LE(0);
  }
}

function withFile<T>(name: string, mode: string, use: (file: number) => T) {
  const file = fs.openSync(name, mode);
  try {
    return use(file);
  } finally {
    fs.closeSync(file);
  }
}
