"""Tag staged upstream edits and run MapMerge on staged maps."""
import argparse
from difflib import unified_diff
from functools import partial
import io
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile


UI_ROOTS = (b'tgui/', b'tools/build/')
UI_EXTENSIONS = (b'.ts', b'.tsx', b'.js', b'.jsx')
APPLY = ('apply', '--whitespace=nowarn', '--no-ignore-whitespace')
GIT_ERRORS = (OSError, subprocess.CalledProcessError)

# Match directory boundaries. For example, PowerMonitor.tsx is upstream.
PREFERENCE_FEATURES = b'tgui/packages/tgui/interfaces/PreferencesMenu/preferences/features/'
SKIP_UI_DIRS = (
    b'tgui/public/',
    b'tools/build/lib/proc-optimizations/',
    b'tgui/packages/tgui/styles/meridianos/',
    b'tgui/packages/tgui/interfaces/BugReport/',
    b'tgui/packages/tgui/interfaces/PowerMonitor/',
    PREFERENCE_FEATURES + b'character_preferences/nova/',
    PREFERENCE_FEATURES + b'character_preferences/aphelion/',
    PREFERENCE_FEATURES + b'game_preferences/nova/',
    PREFERENCE_FEATURES + b'game_preferences/aphelion/',
)


def git(*args, data=b''):
    return subprocess.run(['git', *args], input=data, stdout=subprocess.PIPE, check=True).stdout


def tagger_for(path):
    if b'/~' in path:
        return None
    if path.endswith(b'.dm') and path.startswith((b'code/', b'interface/')):
        from .mod_tags import tag_dm
        return tag_dm
    if path.endswith((b'.yaml', b'.yml')) and path.startswith((b'.github/workflows/', b'.github/actions/')):
        from .workflow_tags import tag_workflow
        return tag_workflow
    if (path.startswith(UI_ROOTS) and path.endswith(UI_EXTENSIONS)
            and not path.startswith(SKIP_UI_DIRS)
            and b'/vendor/' not in path and not path.endswith(b'.min.js')):
        from .tsx_tags import tag_tsx
        return partial(tag_tsx, path=os.fsdecode(path))
    return None


def changed_files(base, *, ui_only=False):
    # CI compares two immutable commits. Local checks and writes use the active index.
    revisions = (base, 'HEAD') if base else ('--cached',)
    paths = UI_ROOTS if ui_only else ()
    # Disable rename detection so a move is a deletion and a new file, never a rewrite.
    fields = iter(git('diff', *revisions, '--raw', '--no-abbrev', '--no-renames',
                      '--diff-filter=AMU', '-z', '--', *paths).split(b'\0'))
    files = []
    maps = False
    while header := next(fields):
        path = next(fields)
        _, mode, before, staged, status = header.split()
        if status == b'U':
            raise ValueError('Resolve merge conflicts before committing.')
        if mode not in (b'100644', b'100755'):
            continue
        if path.endswith(b'.dmm'):
            maps = True
        if status == b'M' and before != staged and (tagger := tagger_for(path)):
            files.append((path, before, staged, tagger))
    return files, maps


def source_blobs(files):
    if not files:
        return
    # Ask Git for the actual staged blobs in one batch, even for git commit -a.
    queries = b''.join(before + b'\n' + staged + b'\n' for _, before, staged, _ in files)
    blobs = io.BytesIO(git('cat-file', '--batch', data=queries))

    def read_blob(oid):
        header = blobs.readline().split()
        if header[:2] != [oid, b'blob']:
            raise ValueError(f'Cannot read Git blob {oid.decode()}.')
        data = blobs.read(int(header[2]))
        blobs.read(1)  # cat-file delimiter
        return data

    for path, before, staged, tagger in files:
        yield path, tagger, read_blob(before), read_blob(staged)


def report(path, left, right, error=None, *, labels=None):
    """Show the complete proposed fix, or the actual edit if it needs human review."""
    name = os.fsdecode(path)
    labels = labels or (('base', 'edited') if error else ('edited', 'expected'))
    lines = unified_diff(left.decode('utf-8-sig', 'replace').splitlines(keepends=True),
                         right.decode('utf-8-sig', 'replace').splitlines(keepends=True),
                         *(f'{label}/{name}' for label in labels), n=2)
    diff = ''.join(line if line.endswith('\n') else line + '\n\\ No newline at end of file\n'
                   for line in lines)
    return f'{name}: {error or "missing @mod tags"}\n{diff}'


def check_tags(files, base, check, check_biome):
    problems = []
    candidates = {}
    for path, tagger, original, current in source_blobs(files):
        if check_biome and path.endswith(UI_EXTENSIONS) and b'@mod' in current:
            candidates[path] = current
        if not check:
            continue
        try:
            expected = tagger(original, current)
        except ValueError as error:
            problems.append(report(path, original, current, error))
        else:
            if current != expected:
                problems.append(report(path, current, expected))
    if candidates:
        from . import biome
        try:
            for path, source, formatted, error in biome.check(candidates):
                problems.append(report(path, source, formatted, error, labels=('edited', 'biome')))
        except (OSError, ValueError, subprocess.CalledProcessError) as error:
            # Keep diagnostics from the other files even when Biome cannot run.
            problems.append(f'Could not verify Biome formatting. Check the TGUI installation and syntax. {error}')
    if not problems:
        return 0
    details = '\n'.join(problems)
    summary = os.environ.get('GITHUB_STEP_SUMMARY')
    if summary:
        # Keep source text inside one code fence even if it includes Markdown.
        fence = '~' * max(3, 1 + max(map(len, re.findall(r'~+', details)), default=0))
        body = f'## Edit tags\n\n{fence}diff\n{details}{fence}\n'
        if len(body.encode('utf-8', 'replace')) > 1_000_000:
            body = '## Edit tags\n\nThe full diff is in the **Check edit tags** log.\n'
        with open(summary, 'a', encoding='utf-8', errors='replace') as output:
            output.write(body)
    print(details, file=sys.stderr)
    if base:
        print("Apply the expected lines to the original change and commit it again. "
              "For manual edits, inspect the base and edited lines above.", file=sys.stderr)
    else:
        print("Run tools/bootstrap/python -m hooks.precommit to apply the staged fixes. "
              "Check any remaining errors by hand.", file=sys.stderr)
    return 1


def tag_changes(files):
    for path, tagger, original, current in source_blobs(files):
        try:
            tagged = tagger(original, current)
        except ValueError as error:
            # A correction from CI can look like a changed original against HEAD.
            print(f'Warning: {os.fsdecode(path)}: {error}. Leaving this file as staged.', file=sys.stderr)
            continue
        if tagged != current:
            yield path, current, tagged


def patch(path, before, after):
    """Match the entire file so Git cannot apply a tag to a different identical line."""
    def side(prefix, data):
        if not data:
            return b'0,0', b''
        lines = data.removesuffix(b'\n').split(b'\n')
        body = prefix + (b'\n' + prefix).join(lines) + b'\n'
        if not data.endswith(b'\n'):
            body += b'\\ No newline at end of file\n'
        return b'1,%d' % len(lines), body

    # Git's C-quoted patch paths, including tabs, newlines and literal quotes.
    name = b''.join(b'\\%03o' % c if c < 32 or c in (34, 92) else bytes([c]) for c in path)
    old, removed = side(b'-', before)
    new, added = side(b'+', after)
    return b'--- "a/%s"\n+++ "b/%s"\n@@ -%s +%s @@\n' % (name, name, old, new) + removed + added


def merge_unstaged(path, work, staged, tagged):
    with tempfile.TemporaryDirectory() as directory:
        inputs = []
        for name, data in [('working', work), ('staged', staged), ('tagged', tagged)]:
            file = Path(directory, name)
            file.write_bytes(data)
            inputs.append(file)
        try:
            return git('merge-file', '-p', *inputs)
        except subprocess.CalledProcessError:
            raise ValueError(
                f'{path}: unstaged changes overlap the generated @mod tags. '
                'Set those edits aside or tag the staged lines manually and retry.'
            ) from None


def apply_partial(indexed, working):
    """Update both versions without staging unrelated working changes."""
    git(*APPLY, '--cached', '--check', data=indexed)
    git(*APPLY, '--check', data=working)
    git(*APPLY, data=working)
    try:
        git(*APPLY, '--cached', data=indexed)
    except GIT_ERRORS:
        # A concurrent index lock can still prevent the final write. Git verifies
        # the full tagged files before reverting, protecting any intervening edits.
        try:
            git(*APPLY, '--reverse', data=working)
        except GIT_ERRORS:
            raise ValueError('Index write failed and working files changed. Review git diff before retrying.') from None
        raise


def apply_tags(changes):
    indexed, working = [], []
    for path, staged, tagged in changes:
        file = Path(os.fsdecode(path))
        if file.is_symlink() or not file.is_file():
            raise ValueError(f'{file}: expected a regular working file. Check unstaged changes.')
        work = file.read_bytes()
        if b'\r\n' not in staged:  # All supported extensions use text eol=lf.
            work = work.replace(b'\r\n', b'\n')
        change = patch(path, staged, tagged)
        indexed.append(change)
        if work == staged:
            working.append(change)
        else:
            merged = merge_unstaged(file, work, staged, tagged)
            working.append(patch(path, work, merged))

    data = b''.join(indexed)
    if indexed == working:
        # --index also checks stat data. Refresh timestamps without staging content.
        git('--literal-pathspecs', 'add', '--refresh', '--pathspec-from-file=-', '--pathspec-file-nul',
            data=b''.join(path + b'\0' for path, _, _ in changes))
        git(*APPLY, '--index', data=data)
    else:
        apply_partial(data, b''.join(working))
    for path, _, _ in changes:
        print(f'Added @mod tags to {os.fsdecode(path)}', file=sys.stderr)


def run(check, base=None, check_biome=False):
    files, maps = changed_files(base, ui_only=check_biome and not check)
    if check or check_biome:
        return check_tags(files, base, check, check_biome)

    git_dir = Path(os.fsdecode(git('rev-parse', '--absolute-git-dir').rstrip(b'\r\n')))
    states = ('MERGE_HEAD', 'SQUASH_MSG', 'CHERRY_PICK_HEAD', 'REVERT_HEAD',
              'rebase-apply', 'rebase-merge', 'sequencer')
    if files and any((git_dir / state).exists() for state in states):
        print('Skipping edit tags during merge, rebase, cherry-pick or revert.')
        files = []  # MapMerge handles its own merge checks.

    changes = list(tag_changes(files))
    if not (changes or maps):
        return 0
    default = git_dir / 'index'
    index = Path(os.environ.get('GIT_INDEX_FILE', default)).resolve()
    if Path(f'{index}.lock').exists():
        raise ValueError('The Git index is locked. Wait for other Git operations to finish and retry.')

    if maps:
        # pygit2 always opens the normal index. Check dependencies before any writes.
        if index != default.resolve():
            raise ValueError('MapMerge needs the normal index. Stage maps and use git commit without paths or -a.')
        try:
            from pygit2 import Repository
            from mapmerge2.precommit import main as merge_maps
        except ImportError as error:
            raise ValueError(f'MapMerge dependencies unavailable ({error}). Use tools/bootstrap/python.') from None

    if changes:
        if index.name.startswith('next-index-') and index.name.endswith('.lock'):
            # Git discards this temporary index after committing the given paths.
            raise ValueError('For automatic @mod tags, stage the files and run git commit without paths.')
        apply_tags(changes)

    # Open the repository only after Git has written any updated entries.
    return merge_maps(Repository(str(git_dir))) if maps else 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='report missing tags without writing or running MapMerge')
    parser.add_argument('--check-biome', action='store_true', help='verify edit tags survive Biome formatting')
    parser.add_argument('--base', help='compare this commit to HEAD instead of checking the index')
    args = parser.parse_args()
    if args.base is not None and (not (args.check or args.check_biome) or not args.base or args.base.startswith('-')):
        parser.error('--base requires --check or --check-biome and a commit name')
    try:
        return run(args.check, args.base, args.check_biome)
    except (ImportError, OSError, ValueError, subprocess.CalledProcessError) as error:
        print(f'Pre-commit stopped: {error}', file=sys.stderr)
        return 1


if __name__ == '__main__':
    sys.exit(main())
