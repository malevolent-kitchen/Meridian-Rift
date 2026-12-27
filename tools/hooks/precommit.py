"""Tag staged core DM edits and run MapMerge on staged maps."""
import argparse
import io
import os
from pathlib import Path
import subprocess
import sys
import tempfile

from .mod_tags import tag_dm


APPLY = ('apply', '--whitespace=nowarn', '--no-ignore-whitespace')
GIT_ERRORS = (OSError, subprocess.CalledProcessError)


def git(*args, data=b''):
    return subprocess.run(['git', *args], input=data, stdout=subprocess.PIPE, check=True).stdout


def staged_files():
    # Disable rename detection so a move is a deletion and a new file, never a rewrite.
    fields = iter(git('diff', '--cached', '--raw', '--no-abbrev', '--no-renames',
                      '--diff-filter=AMU', '-z').split(b'\0'))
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
        if (status == b'M' and before != staged and path.endswith(b'.dm')
                and path.startswith((b'code/', b'interface/')) and b'/~' not in path):
            files.append((path, before, staged))
    return files, maps


def tag_changes(files):
    if not files:
        return
    # Ask Git for the actual staged blobs in one batch, even for git commit -a.
    queries = b''.join(before + b'\n' + staged + b'\n' for _, before, staged in files)
    blobs = io.BytesIO(git('cat-file', '--batch', data=queries))

    def read_blob(oid):
        header = blobs.readline().split()
        if header[:2] != [oid, b'blob']:
            raise ValueError(f'Cannot read Git blob {oid.decode()}.')
        data = blobs.read(int(header[2]))
        blobs.read(1)  # cat-file delimiter
        return data

    for path, before, staged in files:
        original, current = read_blob(before), read_blob(staged)
        try:
            tagged = tag_dm(original, current)
        except ValueError as error:
            raise ValueError(f'{os.fsdecode(path)}: {error}') from error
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
        if b'\r\n' not in staged:  # .gitattributes sets *.dm text eol=lf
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


def run(check):
    git_dir = Path(os.fsdecode(git('rev-parse', '--absolute-git-dir').rstrip(b'\r\n')))
    states = ('MERGE_HEAD', 'CHERRY_PICK_HEAD', 'REVERT_HEAD', 'rebase-apply', 'rebase-merge', 'sequencer')
    if not check and any((git_dir / state).exists() for state in states):
        print('Skipping automatic edits during merge, rebase, cherry-pick or revert.')
        return 0

    files, maps = staged_files()
    changes = list(tag_changes(files))
    if check:
        for path, _, _ in changes:
            print(f'{os.fsdecode(path)}: missing @mod tags', file=sys.stderr)
        return int(bool(changes))

    if not (changes or maps):
        return 0
    default = git_dir / 'index'
    index = Path(os.environ.get('GIT_INDEX_FILE', default)).resolve()
    if Path(f'{index}.lock').exists():
        raise ValueError('The Git index is locked. Wait for other Git operations to finish and retry.')

    if maps:
        # pygit2 always opens the normal index. Check dependencies before any DM writes.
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

    # Open the repository only after Git has written any updated DM entries.
    return merge_maps(Repository(str(git_dir))) if maps else 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='report missing tags without writing or running MapMerge')
    try:
        return run(parser.parse_args().check)
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        print(f'Pre-commit stopped: {error}', file=sys.stderr)
        return 1


if __name__ == '__main__':
    sys.exit(main())
