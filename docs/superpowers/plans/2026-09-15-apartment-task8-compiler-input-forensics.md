# Apartment Task 8: compiler-input forensics and bounded next experiments

Date: 2026-09-15. Diagnostic worker: task8_compiler_forensics_astra.

## Result and authority boundary

The focused failure is a real, repeat-observed compiler rejection. The available evidence does **not** establish a defect in status_display.dm, an apartment type declaration, or a particular BYOND internal limit. Do not patch header_regex, remove static typing, rename unrelated variables, or prune tests to make this diagnostic disappear.

The smallest useful next investigation is a frozen-input comparison of the current wrapper, a literal canonical tgstation.dme compile, and a copied-root DME retaining the same four TEST_FOCUS declarations. Fresh task-owned outputs and complete source/resource inventories are prerequisites. No experiment described below was executed in this diagnostic wave.

One separate harness defect is proved: Get-FrozenManifest stops at the first Appendix A file subheading and therefore reads zero of the 289 paths. Its heading boundary needs a narrow correction before Full289 can be attempted. It cannot explain Focus, which never calls that parser.

Only this report was created. No source, tests, runner, build files, maps, or user outputs were edited; no compiler build, runtime, matrix, process stop, commit, push, reset, or worktree creation was performed. The only native compiler invocation was dm.exe with no arguments to obtain its version/help.

All work was in:

~~~text
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra
branch: apartments
HEAD: ba753dfefccab2f4f489119f1bdc3f5b6047c50d
~~~

The binding spec, Task 8 plan section, recovery handoff, authenticated-source-recovery brief, systemic-boundary-correction brief, complete latest Luna report and orchestration ledger, and all 2,990 lines of the stable runner were read. Their semantic, warning-policy, process-ownership, exact-selection, and no-runtime-before-accepted-compile gates remain binding. Historical completion claims in the append-only reports are not current proof.

## 1. Source ownership and preprocessor chain

The actual owner of the failing reference is **not** /obj/machinery/status_display:

~~~dm
// code/game/machinery/status_display.dm:297
/obj/effect/overlay/status_display_text
    // Other fields omitted here.
    var/static/regex/header_regex = regex("^-.*-$") // line 312

/obj/effect/overlay/status_display_text/Initialize(mapload, maptext_y, message, text_color, header_text_color, xoffset = 0, line_pair, status_key)
    // Parent initialization and maptext setup; then the non-scrolling branch:
    var/color = header_regex.Find(message) ? header_text_color : text_color // line 345
~~~

The declaration and call belong to the same type. The Initialize argument list and locals do not shadow header_regex. There is no preprocessor guard around either declaration or call. The owner follows the ordinary /obj/effect/overlay -> /obj/effect -> /obj -> /atom/movable hierarchy; no parent_type replacement for that owner was found. The inspected overlay/effect/object ancestors do not redefine this variable.

Repository-wide searches of code, modular_nova, and modular_aphelion found only the declaration and call for header_regex, no alternate status_display_text type owner, and no define/undef for header_regex, regex, static, Find, or status_display_text. The custom /regex/format_component in code/modules/wiremod/components/list/format.dm is a subtype with a context field and callback, not a replacement of the built-in /regex root. The Nova status-display extension changes /obj/machinery/status_display picture handling and never changes this overlay type.

The apartment files changed between the neighboring successful and failed compiles have no matching owner, regex declaration, or macro collision. apartment_anti_grief.dm has its bounded APARTMENT_JSON_TEST_MAX_BYTES define/undef and TESTING conditionals; apartment_task8_pool.dm has no preprocessor directives. condo_preview.dm gates the new observation locals under UNIT_TESTS. This is negative search evidence, not a proof that the compiler cannot be sensitive to another declaration's shape.

Relevant include order in the current canonical tgstation.dme:

| DME line | Input |
| --- | --- |
| 5 | code/genesis_call.dme |
| 20 | __odlint.dm |
| 21 | _maps/_basemap.dm |
| 22-23 | BYOND compatibility, then code/_compile_options.dm |
| 727 | code/_globalvars/lists/status_display.dm |
| 2593 | code/game/machinery/status_display.dm |
| 7019 | code/modules/unit_tests/_unit_tests.dm |
| 7310 | modular_aphelion/modules/storage_navigation/code/storage_exit.dm |
| 7429 | Nova status-display extension |

The unit-test aggregator includes apartment_anti_grief at line 385, existing Task 9 construction at 387, and apartment_task8_pool at 392. Focus does not omit those sources: it changes runtime test_flags after the entire DME has been included.

code/_compile_options.dm:159-160 turns CIBUILDING into UNIT_TESTS on native BYOND. _unit_tests.dm:4 includes its content for UNIT_TESTS or SPACEMAN_DMM; line 42 defines:

~~~dm
#define TEST_FOCUS(test_path) ##test_path { test_flags = UNIT_TEST_FOCUS; }
~~~

TESTING is a separate diagnostic conditional. Replacing -DTESTING with -DCITESTING is not a controlled equivalent: CITESTING defines TESTING later in _compile_options.dm, after earlier TESTING-conditioned blocks and the warning. Keep the archived flags.

tgstation.dme's first-include warning is important but is **not** proof of this failure. code/genesis_call.dme documents a static-initialization ordering hack. The wrapper adds a define and an enclosing DME include, but no DM declaration before the genesis call. Thus genesis remains the first executable declaration. __MAIN__ differs between compiling a root and including it, but no __MAIN__ use was found in tgstation.dme or the searched source trees. Include direction is an experimental variable, not an established violation causing header_regex.

## 2. Authenticated archives and what they actually compare

All eight files in each of the following four directories were read/parsed, hashed, and compared. Full inventory arrays were compared row-by-row, not sampled:

~~~text
data/task8-warning-policy-compile-focus-20260915T043230144Z/
data/task8-warning-policy-compile-focus-20260915T044247703Z/
data/task8-warning-policy-compile-focus-20260915T044638026Z/
data/task8-warning-policy-compile-focus-20260915T071116569Z/
~~~

Each contains compiler-gate.json, diagnostics.json, index.json, result.json, source-pre.json, source-post.json, stdout.log, and stderr.log. They do not contain the compiled source bodies or retained DMB/RSC bodies. InputText does allow exact reconstruction of the 369-byte ASCII wrapper. Do not mistake a source hash for recoverable source bytes.

All four invoked the same 46,080-byte compiler:

~~~text
C:\Program Files (x86)\BYOND\bin\dm.exe
File version: 5.0.516.1687
Banner: DM compiler version 516.1687
SHA256: 8CAC7E8BD48219F8A7FB622535A1CE1A914D0A9A3E909BC9CEB84B3074709DC0
Arguments: -full_paths -DCBT -DCIBUILDING -DTESTING task8-runtime-correction-focus.dme
Working directory: apartments-astra, as above
~~~

The current installed executable hash and version were independently rechecked. The repository's dependencies.sh and .tgs.yml pin 516.1685; this difference is real but does not prove 516.1687 is defective. Do not change compiler versions during the first discrimination.

| Archive suffix | Compiler PID/start UTC | Terminal result | Recorded source digest |
| --- | --- | --- | --- |
| 043230144 | 32192 / 04:32:41.5372116 | 0 errors, 3 warnings; native 0; DMB present | F2BC53D5C4B9F63400119C7BB926528ABE9262582C6ED40FA41DE3ECA1914D68 |
| 044247703 | 41968 / 04:42:59.3470342 | condo_preview:154 undefined var; native FFFFFFFF | F20E1627C652EE46AE28247D143CD6133DBDCF96EEC3C98593DC6CC25D69B1D9 |
| 044638026 | 35736 / 04:46:49.4737096 | status_display:345 invalid variable; native FFFFFFFF | FAB50FE0BC83B612C551CFBA2F2CB6E5047B653803581A51C9937FF36B62223A |
| 071116569 | 61224 / 07:11:29.1271444 | same status_display error; native FFFFFFFF | same FAB50FE0... |

All inventories contain 11,270 entries and each archive's pre/post JSON is identical. The later two source manifests are byte-identical. The earlier three runner identities were 15A0996325B19C73D5030838350A7B5FB34DD7CA50D8D685DE0782E3352525BE; B0 used the current runner BE46ADE6A59F75D17542CD844290C0C6F88D4E7C80DE1BD7CA68BD42B76A993A.

Only these three recorded input paths differ between 043230144 and 044638026:

| Path | Successful bytes / SHA256 | Failed and current bytes / SHA256 |
| --- | --- | --- |
| code/modules/unit_tests/~nova/apartment_anti_grief.dm | 646478 / 842604178C23DFCDDE2C0B087BB9C81B56279DC1128F65D0E8179BC8C6ADC978 | 646502 / D54770CBC28B0ADC3AF9F1B55AFE32F3DFD542A5572B6631F4DACD505A2CBAF8 |
| code/modules/unit_tests/~nova/apartment_task8_pool.dm | 66868 / 65C0E1DEA2968025DD99FC2DBECCDDC679C684313B067E2AF4759A1A1E157AB2 | 66884 / 0882B57DED432E766349D616BDDA87CC771076B714792299AC6CD373BC64CE82 |
| modular_nova/modules/condos/condo_preview.dm | 11311 / E18EAC65C0FAFEB0262141825C6948C82DDB35A671CCAE72308B2D5D6856810A | 11634 / 3FBFF0FECB001AE608FAC3D49CEB70767BF333DE06D8666672DFFAF90D0B4119 |

The intervening condo_preview error names an actual untyped chained access. The current source at 154 instead first obtains a typed /datum/apartment_living_arrival_barrier local from room.vars and then reads that local's violation_reason. That is a distinct source correction, not evidence that header_regex needs equivalent surgery.

The current three LastWrite UTC values are 04:45:51.855, 04:46:21.466, and 04:46:21.268 respectively. All have LF-only newlines and no BOM. Historical source manifests omit timestamps, so their earlier metadata cannot be reconstructed from these manifests.

Freshly hashing **every currently present member** of B0's inventory gave 11,269 exact matches and no differences. The only missing member is its intentionally removed generated wrapper. The failing status-display file is 45,009 bytes, SHA256 58427B467EEB6D93B35342293E3AD898F7F31EA4EE74A34EE67E9A0248803DBB, and matches both successful and failed inventories. Current tgstation.dme is 633,235 LF-only bytes, SHA256 FF209438ED32D022A1F3B7F0ACB69E89D2D7126A208E881C24574EB9D5DDB5C9.

### Exact B0 terminal evidence

Archive 071116569's result is not a timeout or an ambiguous signed-exit conversion:

~~~text
NativeStatusObserved=true; NativeWaitStatus=0; NativeApiSucceeded=true
NativeExitUInt32=4294967295; NativeExitHex=0xFFFFFFFF
ManagedExitInt32=-1; ManagedExitBits=4294967295; NativeExitBitsMatch=true
TimedOut=false; ProcessCompleted=true; StreamsComplete=true (collector claims)
StartedUtc=2026-09-15T07:11:28.7750875Z
EndedUtc=2026-09-15T07:13:14.8829148Z
ElapsedSeconds=106.1078273
Observed child conhost=54100, created 07:11:29.1564361Z
No DMB; partial RSC=233897904 bytes
RSC SHA256=0736AD6BB8F3545F0B5FC9C9A0992755961E89D66A2E7F22FC347B30652CC100
~~~

Useful independently rechecked B0 artifact hashes:

~~~text
compiler-gate.json  7B425876A3E69BAC4ABAB1C40F1E1F4C2685DAFA8C46BD0A40922D825B4AB943
result.json         D9484CF4C718F9D0BFAB18ABE15A7DEE2ED1D29CB70DBC0E2E765A5AB5A65F08
diagnostics.json    4B6F2AA7EBC960D587E5CD4D02DBFB8A148F421503F0011597B429E4515E8FC6
source-pre.json     CE294194CE2AADAE622BCE497A3EC0F9C3F638C4F9F63BB83A9CC754FD115CF6
source-post.json    CE294194CE2AADAE622BCE497A3EC0F9C3F638C4F9F63BB83A9CC754FD115CF6
stdout.log          BB2F7C672606066D7219DF56D84BECCED6A9345CF60A6A2042F7BCD78274A333
~~~

The old gate's message saying summary counts disagree while printing 1/3 versus 1/3 is misleading diagnostic wording. It does not convert the genuine compiler error and nonzero native exit into success.

### Prior cosmic archives

The retained data/task8-cosmic-B1/A/B2/R manifests, input DMEs, result JSON, and stdout were also read. All four retained wrapper bodies have the same 369-byte hash as the current focus input.

B1/B2 have 11,261 source entries and identical byte digest 6F3531DB885CDB50C61DCF7F7540022D83A04185E609F19C3ED62BB727876614; both fail at cosmic_runes.dm:77 loc_connections. Only apartment_anti_grief.dm's timestamp differs between their metadata arrays. A changes that file's bytes and compiles with four warnings; R changes that file again and compiles with three. A's digest is 313011877DB65C6192D41294DF00DBA6ED7AF4DE7473B526250D7AE18E931CE4; R's is 2CB38D6636AD49267DA7531C10E5D5F364D149B94EBEDB95BD8355585B6443ED.

Their inherited-environment digest is A545F06A7BDE9E4C99EB6659C8DF469086CF8F18E82357A13AF43B00B593D1A7. Their field named LoadedByondModules contains installed DLL file records, not demonstrated process module enumeration. These archives establish input-sensitive outcomes under their recorded scope; they do not prove a static-slot limit, hash collision, compiler allocation bug, or ownership defect at either victim file.

## 3. Missing controls: inputs, processes, output/resource state

Get-InventoryFiles at runner line 155 includes only tgstation.dme, the active wrapper, and .dm/.dme/.dmm/.dmf files under code, modular_nova, _maps, and interface. This is **not** a complete source superset:

- It omits directly included modular_aphelion/modules/storage_navigation/code/storage_exit.dm, currently 2,576 bytes, SHA256 B4FF10E1FD95B5DD434C4ECBF1E5E5A71C566E3BE635817ABF5B17EAD6169FDC.
- It omits directly included root __odlint.dm, currently 530 bytes, SHA256 555DEA81E76325C05F90B302FF7B292A36D61CA5753241619EBBB42A65FD1009. Its active contents do not define native code under the archived flags, but it is still a read input.
- It omits compiled resources, including icons, audio, HTML/TGUI resources and any extension outside those four source extensions.
- It retains hashes, not source bodies, source timestamps, file identities, or a complete observed include/read closure.

The runner does not set a task-specific compiler cache/environment. It writes DMB/RSC at the worktree root, not in the unique evidence directory. Assert-OutputAbsent checks basename.lk, while an observed resource-lock filename is basename.rsc.lk. The inherited tgstation.rsc.lk is zero bytes and predates these compiles (creation/write 2026-09-14T13:48:36Z). Its presence on a different basename is not evidence that it caused the error. Do not delete it.

RSC hashes differ even between the two identical recorded-source failures; the old RSC bodies are unavailable here. This does not prove resource corruption. The missing resource inventory and output-format nondeterminism have not been distinguished.

Invoke-TaskProcess at line 1084 retains the compiler root handle, but reconstructs RootCommandLine rather than storing CIM-observed root parent/raw command line; it does not capture the actual child environment or loaded modules. Descendant records are not a retained-handle registry through reparenting. Reading a redirected file does not itself prove EOF from all inherited writers. Those collector boundaries in the systemic brief must be met before using a prospective pass as authority to run tests.

### Read-only concurrency census

At approximately 07:30 UTC on 2026-09-15, CIM showed the following user/other-task processes. They were not stopped or modified:

| PID / parent | Creation UTC | Observed command line |
| --- | --- | --- |
| 12200 / 37628 | 07:28:31.401035 | "C:\Program Files (x86)\BYOND\bin\dm.exe" custom-sprite-facing-20260915-verified.test.dme |
| 39372 / 35812 | 07:28:39.388617 | "C:\Program Files (x86)\BYOND\bin\dreamdaemon.exe" tgstation.test.dmb -close -trusted -verbose -params log-directory=ci |
| 53888 / 54212 | 2026-09-14T13:44:24.474989 | "C:\Program Files (x86)\BYOND\bin\dreammaker.exe" "C:\Users\Pol\Documents\Meridian-Rift\modular_nova\master_files\icons\mob\clothing\species\vox\eyes.dmi" |
| 12548 / 24796 | 2026-09-13T11:04:01.687915 | "C:\Program Files (x86)\BYOND\bin\dreamseeker.exe" "byond://mr.a13.info:1337/" -pager |
| 48256 / 34248 | 07:23:40.186358 | "C:\Program Files (x86)\BYOND\bin\dreamseeker.exe" byond://127.0.0.1:55327 |

A later targeted census found neither 12200 nor 39372 nor their recorded parents. That is not historical attribution of the B0 launch. The relative DME/DMB command lines did not expose those processes' working directories; do not assume they touched apartments-astra or infer that current concurrency existed during B0.

## 4. Canonical invocation and exact selection

tools/build/lib/byond.ts invokes the chosen native compiler with the -D arguments followed by the DME filename; it checks the matching DMB/RSC are writable. tools/build/build.ts:269 compiles tgstation.dme with CBT plus requested defines. Its DmTestTarget at 290 **copies** tgstation.dme to tgstation.test.dme, then compiles that copied root with CBT/CIBUILDING plus caller defines. It does not wrap an include of tgstation.dme.

The canonical CI artifact workflow calls:

~~~text
tools/build/build.sh --ci dm -DCIBUILDING -DANSICOLORS -Werror -ITG0001 -I"loop_checks"
~~~

Those -I switches belong to the repository build tool's ignored-warning parameter, not native include search paths. The build target can run asset generation and mutate output caches. Do not use it for the first byte-controlled compiler probes.

The installed native help was obtained with no source argument:

~~~text
-clean                  clean compile
-l                      list all included source files
-o                      show the DM object tree
-code_tree              show the code tree
-full_paths             show full diagnostic file paths
-D<name>[=value]         set a define
-ignore / -warn / -error change warning handling
~~~

There is no advertised native output-directory or forced-include switch. In particular, do not invent -o OUTPUT or treat the build tool's -I as native forced inclusion. The experiments below obtain fresh outputs by using a task-owned plain source/resource snapshot, not by overwriting live tgstation outputs.

RunUnitTests at unit_test.dm:393 scans subtype compile-time test_flags and selects focused paths. No runtime exact-allowlist parameter exists there. world.params handles configuration/logging and other world options, not a test-name allowlist. Map ignored_unit_tests becomes skipped_tests (map_config.dm:285 onward), but RunUnitTest first constructs each test and then records a skipped result. That cannot preserve exact four/289 output membership with no extras.

Therefore:

1. A byte-identical canonical tgstation.dme can be compiled diagnostically with TESTING/CIBUILDING, but its unselected test output must never be run as the exact-four/289 proof.
2. Exact selection is already supported through TEST_FOCUS. A generated copy of the canonical DME plus the exact existing focus declarations uses the repository's copied-DME pattern and existing preprocessor mechanism without editing source or the shared test runner.
3. This copied-root variant is a candidate harness correction, not a proved fix. A passing canonical no-focus compile alone does not establish that the wrapper is defective.

### Independently proved Full289 parser correction

Current runner line 320:

~~~powershell
if($started -and $line -match '^### ') { break }
~~~

Appendix A starts at audit line 478, and line 482 is its first level-three filename grouping. No test path has been read when that condition breaks. A fresh read-only reproduction returned 0 paths. Changing only the boundary to the **next level-two section**:

~~~powershell
if($started -and $line -match '^## ') { break }
~~~

returns exactly 289 paths and 289 unique paths. Retain both count assertions and exact path-set validation; do not flatten the audit or replace selection with a live broad scan.

This was also verified by extracting the actual function with PowerShell's parser, invoking it unchanged in memory (raw=0, unique=0), then invoking only the heading-condition replacement in memory (289/289). The actual PowerShell-sorted output produced the LF-final hash below. The runner file was never written.

For an explicit canonical serialization of the corrected set, ordinal-sort paths, join with LF, append one final LF, and UTF-8 encode without BOM:

~~~text
SHA256: 6003D2E5EDAA10C52A784D11FE04496EFF89C416655CF1701AAEB5A87C008D31
~~~

The no-final-LF serialization instead hashes to 6A3EAEDCDBD79C3D196ADF8E451A834E49275EBD68EDD7EF444A103C2D145AB7. Do not compare those two serializations as if their bytes were equal. The current runner's culture-sensitive Sort-Object should either be preserved and verified against the archived set or replaced with explicit ordinal sorting in a separately reviewed harness-only change.

## 5. Minimal bounded Luna experiments

This is an **adaptive compiler-only sequence**, not authorization for a runtime/full-build matrix. Request/record parent approval of the prospective harness and snapshot preparation first. Run one compiler at a time; inspect each terminal archive before launching the next. Maximum initial sequence: two identical wrapper probes, one canonical probe, one same-selection copied-root probe; at most one conditional -clean probe if all four remain deterministically rejected. No source mutation or 289/runtime run belongs in this sequence.

### Prerequisites and output ownership

1. Recheck exact worktree/branch/HEAD, stable runner hash, current source hashes, and Git status. Archive the dirty patch and input bodies without restoring anything from Git. Preserve untracked test files that are actually included.
2. Create one new task-owned directory below apartments-astra/data, for example data/task8-compiler-forensics-<UTC>-<random>/. Keep project/, evidence/, bodies/, and scratch/ beneath it. This is a plain snapshot, **not** a Git worktree. Do not copy .git, other worktrees, credentials, live data/config secrets, or user cache directories. Do not place it in game-managed tmp/.
3. Populate project with byte copies of the complete compile-input/resource closure. A conservative extension-agnostic superset must cover code, modular_nova, modular_aphelion, _maps, interface, icons, sound, html, strings, tgui/public, root DME/DM includes, and any additional include/resource roots discovered from the DME/source. Resolve every path, reject reparse traversal and external/escaping paths, retain relative include layout and resource paths. Do not use hardlinks or junctions to live mutable source. Include ignored/generated resource bodies when referenced. Missing inputs stop preparation; do not silently omit or regenerate them.
4. Capture length/hash, resolved path, file identity, CreationUtc/LastWriteUtc, attributes, and relevant ACL information for all source/resource bodies before copying; verify the copies and preserve supported metadata. Keep immutable bodies and a sorted inventory outside project. Hold read-sharing handles denying ordinary writes/deletes on inputs across each compile, as required by the authenticated-source-recovery brief. Hash them again after the compile. A double hash without a lease is not equivalent to a frozen input snapshot. Include generated input DME bytes separately.
5. Freeze one child environment for the entire sequence. Set only child TEMP/TMP to the task's scratch path, retaining the same value for every probe. Do not overwrite USERPROFILE, APPDATA, LOCALAPPDATA, HOME, CODEX_HOME, or global BYOND caches. Record non-sensitive effective values relevant to loading (PATH, system directories, TEMP/TMP, architecture/locale); protect any full-environment comparison digest with a private keyed digest and never archive secret values. Actual compiler cache locations are not established: call this “fresh task output/scratch”, not a proven globally cold compiler cache.
6. For each basename, require .dmb, .rsc, .rsc.lk, .lk and other observed compiler outputs to be absent before launch. The task's project path is fixed across repeats. After exact compiler-tree exit and stream EOF, inventory/hash and archive the task-owned outputs, including partial RSCs and scratch changes, before removing them from active output positions. Use hash-guarded moves of exact validated task-owned files into that probe's new artifact directory. Never delete a pre-existing lock, source, or unknown file. Recheck absence before the next probe. Do not infer an empty output path from the absence of DMB alone.
7. Capture before/during/after compiler/user process census. Keep observed root PID, start/creation UTC, parent PID, executable resolved path/hash, **actual raw command line**, requested argv separately, native wait/exit bits, retained handles for observed descendants, and actual loaded modules with hashes (or mark module attribution unavailable). If another compiler/server's resource/path ownership cannot be separated, defer launch; never stop it. An unrelated client/GUI is not automatically a blocker.
8. Keep the existing 900-second hard bound and warning policy. At timeout or loss of attribution, start no further trial; retain handles/evidence and report the exact surviving processes. Only separately authorized, positively identified task-owned process termination is permissible; never issue a name-based kill. After root exit, require all observed descendant identities closed and redirected streams at genuine EOF. Failure to establish either invalidates the trial.

Preparation and any harness correction must be reviewed before use. Do not dot-source the current runner blindly: its bottom-level dispatch performs work. Add the smallest explicit compiler-probe input/working-directory path to the stable harness, reuse its strict diagnostic/native-status checks, and close its known collection gaps; do not silently bypass them with a bare shell invocation.

Keep the checked live worktree as the source-authority/Git root, distinct from the task snapshot's compiler working directory/input root. Do not globally reassign TaskRoot to the snapshot and accidentally change Git/protected-path semantics. Normalize diagnostics against the observed snapshot root while retaining the same protected source-relative paths and warning rules. Freeze and hash the reviewed collector before W1; any collector change during the sequence invalidates the comparison.

### Exact input bytes

W (same basename as B0, in task project/) is reconstructed from B0 result.json InputText, encoded ASCII with LF and final LF:

~~~dm
#define FORCE_MAP "runtimestation_minimal"
#include "tgstation.dme"
TEST_FOCUS(/datum/unit_test/apartment_escrow_nested_living_evacuation_boundary)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_order)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_preflight_failure)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_post_physical_failures)
~~~

Require 369 bytes, SHA256 BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F. Retain this same file and metadata between W1/W2; do not regenerate it between repeats.

F uses the same generated filename and output basename as W. Its bytes are exactly:

~~~text
ASCII bytes of W's first line, including LF
+ raw current canonical tgstation.dme bytes
+ ASCII bytes of W's four TEST_FOCUS lines, including final LF
~~~

The canonical body already ends in LF; do not normalize it. This exact F body was calculated in memory, not written: 633,579 bytes, SHA256 02B86328D88CA5BFD51256769566B21646B3ECCBA99DFFE8158EB8FAB332DDE4. The only intended preprocessing composition change is replacing W's include of tgstation.dme with the canonical body's bytes. No canonical include is reordered, and the first executable declaration remains genesis.

Publish F only over the generated task-owned W after verifying its preimage hash and closed process/output ownership. Keep both immutable input bodies and a transition journal. Never modify the live root DME.

C is the unmodified 633,235-byte canonical tgstation.dme in project/. It receives FORCE_MAP through a native define so that removing the focus declarations does not also change the mapping conditional. It is diagnostic only.

### Exact native launch payloads

Use these argv arrays in the corrected, bounded collector. They are exact native invocations, not new pre-existing runner switches. All executions have the same absolute compiler path stated above and the same task-owned project/ working directory.

~~~powershell
# W1 and W2: exact same bytes, paths, arguments and child environment.
$taskArgsW = @(
    '-full_paths', '-DCBT', '-DCIBUILDING', '-DTESTING',
    'task8-runtime-correction-focus.dme'
)

# C: literal canonical DME with the same map macro value, no focus overrides.
$taskArgsC = @(
    '-full_paths', '-DCBT', '-DCIBUILDING', '-DTESTING',
    '-DFORCE_MAP="runtimestation_minimal"', 'tgstation.dme'
)

# F: task8-runtime-correction-focus.dme now contains the exact copied-root F body.
$taskArgsF = $taskArgsW

# K: conditional only; restore/authenticate W first, then add only -clean.
$taskArgsK = @('-clean') + $taskArgsW
~~~

Use an argument-list-preserving launcher, such as ProcessStartInfo.ArgumentList on the recorded PowerShell/.NET version, not string-joining arguments. FORCE_MAP's literal quote characters must reach the compiler in that one argument. For example, the collector's launch setup is:

~~~powershell
$taskStartInfo = [Diagnostics.ProcessStartInfo]::new()
$taskStartInfo.FileName = 'C:\Program Files (x86)\BYOND\bin\dm.exe'
$taskStartInfo.WorkingDirectory = $taskProject
$taskStartInfo.UseShellExecute = $false
$taskStartInfo.CreateNoWindow = $true
$taskStartInfo.RedirectStandardOutput = $true
$taskStartInfo.RedirectStandardError = $true
foreach($taskArg in $taskArguments) { [void]$taskStartInfo.ArgumentList.Add($taskArg) }
$taskStartInfo.Environment['TEMP'] = $taskScratch
$taskStartInfo.Environment['TMP'] = $taskScratch
~~~

This is launch setup, not a complete collector: concurrent stream draining, native handle retention, actual command-line/module observation, timeout ownership, input leases and terminal gates remain mandatory. If the installed collector runtime lacks ArgumentList, stop and implement/test correct Windows argument encoding; do not hand-escape a guessed command line.

For comparison only, the shell equivalents for the unquoted-define cases are:

~~~powershell
# DO NOT run bare: use the bounded collector and task project cwd described above.
& 'C:\Program Files (x86)\BYOND\bin\dm.exe' -full_paths -DCBT -DCIBUILDING -DTESTING task8-runtime-correction-focus.dme
& 'C:\Program Files (x86)\BYOND\bin\dm.exe' -clean -full_paths -DCBT -DCIBUILDING -DTESTING task8-runtime-correction-focus.dme
~~~

The collector must create a new evidence directory for W1, W2, C, F, or K and persist input bytes, exact argv, environment comparison identity, pre/post complete inventory, process/module evidence, raw stdout/stderr, native result, diagnostics/gate, and complete output bodies. A staged-directory path change from historical B0 is explicit: W1/W2 are a prospective baseline, not a recreation of B0's full missing environment.

### Adaptive order and interpretation

| Trial/outcome | What it proves; next action |
| --- | --- |
| W1 and W2 disagree, or any input/process/environment guard fails | No deterministic baseline. Stop; investigate that exact mismatch. Do not proceed to source changes or call one pass a fix. |
| W1 and W2 both pass in fresh task paths | Current bytes can compile in this new envelope. Historical B0 differs in unrecorded/path/resource/environment conditions. Stop this sequence; separately isolate the path/output/environment delta before recommending a lasting correction. |
| W1 and W2 both fail at the same header_regex site | Confirms repeatability under a stronger captured envelope. Proceed once to C, then once to F; no source changes. |
| C passes, F passes, W repeatedly fails | Strong evidence for generated-input composition sensitivity with exact-four selection retained by F. This is a candidate copied-root harness correction. Request one bounded return-to-W/return-to-F confirmation before adoption; it still does not prove a BYOND internal cause. |
| C passes, F fails like W | Removing focus declarations or another main-input difference matters; copied-root construction alone is not a fix. Do not run C as four/289 proof. Stop for an approved minimal focus-declaration investigation. |
| C fails like W, F passes | Focused copied-root composition affects acceptance but does not establish canonical all-tests compilation. Do not claim a general build fix; stop for review. |
| C and F also fail at header_regex | Nested wrapper inclusion alone is insufficient to explain the rejection. An optional K with only -clean added is the last probe in this bounded sequence. |
| K alone passes | A clean-mode sensitivity candidate, not proof of a stale RSC or global cache cause. Require a separately approved no-clean/clean return comparison under the same fresh-output policy before adding -clean permanently. |
| K also fails, or any probe fails at a new site | Preserve the complete archive and stop. The next task is controlled apartment-delta reduction or vendor-quality reproducer work, not an unrelated core-file patch or build/version matrix. |

A pass requires genuine native zero, zero compiler errors, exactly the applicable accepted baseline warnings, fresh nonempty DMB, completed attributed process tree/streams, and unchanged complete inputs. An error-bearing compile is not accepted because its rejection was “expected.” Failed probes may be valid diagnostic evidence only. Do not auto-launch runtime on any of these outputs.

## 6. Corrections allowed by the evidence, and return to Task 8

Proved now, harness only:

- Correct Get-FrozenManifest's section boundary and preserve exact 289 assertions. The read-only reproduction above supplies the failing and passing parser cases; add focused parser tests before changing the runner.
- Repair incomplete inventory and wrong resource-lock preflight/collection coverage as evidence-integrity work. Neither is established as the cause of header_regex.

Not proved now:

- Adding -clean.
- Replacing the wrapper with a copied-root generated DME.
- Changing compiler version, test selection, apartment instrumentation, or the status-display source.

If the copied-root candidate is subsequently confirmed, the smallest implementation is confined to generated-input construction and its expected hash/length metadata in the harness: preserve the canonical bytes/include order and append the exact existing focus declarations. Do not add a production runtime selector. Full289 can use the same construction with the corrected frozen manifest; for the current canonical bytes and ordinal-sorted frozen paths its prospective copied-root body is 656,524 bytes, SHA256 ADFA05BB53E559836A4E5E3D050F26A74188F9D2D9DCB6DEA35FA5A83DC864A2. That body has not been written or compiled.

If a controlled source delta is eventually required, historical Cgood hashes alone cannot supply its three old bodies. Follow the authenticated-source-recovery brief's prospective B/A/B method with archived bodies and guarded publication, and trace the actual apartment declaration/observer change. Do not infer causality from an unrelated compiler victim or rename variables until something passes.

Any chosen harness correction still needs a fresh exact-four compile and the systemic boundary checks before focused runtime; then a separately authorized exact-289 compile/runtime, normal-debug path, canonical build/test/lint gates and native/client evidence where required. Nothing in this report completes Task 8 or waives a warning, semantic assertion, process boundary, or source ownership rule.

## Verification of this diagnostic handoff

Performed: complete required-document/runner reads; current branch/HEAD inspection; native version/help and compiler hash; exact B0 and three neighboring archive parsing/hashing; full manifest-row comparisons; fresh hashing of all 11,269 remaining B0-scope inputs; targeted macro/type/include/selection/build-source inspection; current process/lock census; read-only failing/passing Full289 parser reproduction; in-memory generated-body hash calculations.

Not performed: any compile with a DME argument, runtime/client trial, asset build, full test suite, new process termination, source change, or adoption of the proposed compiler-input correction. The systematic-debugging skill kept the investigation at source/launch causality; verification-before-completion limited the handoff to evidence actually obtained.
