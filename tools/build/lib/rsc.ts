import fs from 'node:fs';

/**
 * If you move a file without actually changing it, DreamMaker will happily
 * add the new path to the .rsc and leave the old one in there as well.
 * BYOND can then give us the old path, which is how we ended up with
 * rust-g looking for sneakers in modular_nova.
 *
 * We can get around this by freeing up stale entries before compiling.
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
    // We still want to be able to run the last working .dmb.
    // Leaving these entries marked as free can cause it to load the wrong files.
    fs.copyFileSync(backup, rscFile);
    throw error;
  } finally {
    fs.rmSync(backup);
  }
}

/** Returns the offsets of any entries we need to free up. */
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
 * For anyone wondering where all these magic numbers came from,
 * this is what an entry in the .rsc looks like.
 *
 *  0 - Length (u32), excluding the first 5 bytes
 *  4 - 0 if the entry is free
 *  5 - 9 bytes we don't care about
 * 14 - Last modified time in seconds (u32)
 * 18 - File size (u32)
 * 22 - Null terminated file path, followed by the file itself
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
