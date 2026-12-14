import { DME_NAME } from '../build';
import { prepareDogmos } from './byond'; // APHELION EDIT ADDITION - DOGMOS

/**
 * Prepends the defines to the .dme.
 * Does not clean them up, as this is intended for TGS which
 * clones new copies anyway.
 */
export async function prependDefines(...defines: string[]): Promise<void> {
  const file = Bun.file(`${DME_NAME}.dme`);

  // APHELION EDIT ADDITION START - DOGMOS
  const dmeContents =
    process.env.USE_DOGMOS === '1'
      ? await prepareDogmos(`${DME_NAME}.dme`)
      : await file.text();
  // APHELION EDIT ADDITION END
  const textToWrite = defines.map((define) => `#define ${define}\n`);

  await file.write(`${textToWrite.join('')}\n${dmeContents}`);
}
