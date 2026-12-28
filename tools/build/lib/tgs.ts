// @mod REMOVAL START - PROC_OPTIMIZATIONS
// import { DME_NAME } from "../build";
//
// /**
//  * Prepends the defines to the .dme.
//  * Does not clean them up, as this is intended for TGS which
//  * clones new copies anyway.
//  */
// export async function prependDefines(...defines: string[]): Promise<void> {
//   const file = Bun.file(`${DME_NAME}.dme`);
//
//   const dmeContents = await file.text();
//   const textToWrite = defines.map((define) => `#define ${define}\n`);
//
//   await file.write(`${textToWrite.join("")}\n${dmeContents}`);
// }
// @mod REMOVAL END
// @mod ADDITION START - PROC_OPTIMIZATIONS
import { dirname, join } from 'node:path';

// Write the DME last so that a preprocessor error stops the deployment.
export async function prepareTgs(dme: string, tgs: boolean, flag?: string) {
  const file = Bun.file(dme);
  let source = await file.text();
  if (source.startsWith('#define TGS\n')) {
    throw new Error('TGS needs a fresh, unprepared DME');
  }
  // The native engine calls DM procs by name. Do not alias them on TGS.
  if (process.env.USE_DOGMOS === '1') {
    const { prepareDogmos } = await import('./byond');
    source = await prepareDogmos(dirname(dme), source);
  } else if (tgs && flag !== '0') {
    const { stage } = await import('./proc-optimizations');
    source = await stage(dirname(dme), source);
  }
  await file.write('#define TGS\n' + source);
}

// CI needs the deployment DME only.
if (import.meta.main) {
  if (process.env.CI !== 'true') throw new Error('Use -DDEPLOY_PROC_OPTIMIZATIONS for local builds');
  await prepareTgs(join(process.cwd(), 'tgstation.dme'), true);
}
// @mod ADDITION END
