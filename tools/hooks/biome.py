"""Check a full Biome format without touching a contributor's index or files."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

from .tsx_tags import _modular, tag_tsx


def _check_parts(before, after):
    # Include the untagged lines in order. A WAS on the last line of a newly
    # wrapped declaration can keep its text while losing the rest of the owner.
    if len(before) != len(after):
        raise ValueError('Biome wraps or joins lines outside the tagged change')
    for old, new in zip(before, after):
        if (old.kind, old.reason, old.original) != (new.kind, new.reason, new.original):
            raise ValueError(f'line {new.line}: Biome changes which lines or explanations the tags preserve')


def verify(source, formatted, path):
    if tag_tsx(source, formatted, path, check_parts=_check_parts) != formatted:
        raise ValueError('the hook would change the tags again after formatting')


def check(inputs):
    """Format all tagged candidates in one invocation with the repository config."""
    inputs = {path: data for path, data in inputs.items()
              if not _modular(data.decode('utf-8-sig', 'replace').splitlines())}
    if not inputs:
        return
    executable = Path('node_modules/.bin', 'biome.exe' if os.name == 'nt' else 'biome').absolute()
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        for config in ('biome.json', '.editorconfig'):
            shutil.copyfile(config, root / config)

        targets = set()
        for path, data in inputs.items():
            relative = Path(os.fsdecode(path))
            copy = root / relative
            if relative.anchor or '..' in relative.parts:
                raise ValueError('invalid Biome input path')
            copy.parent.mkdir(parents=True, exist_ok=True)
            copy.write_bytes(data)
            targets.add(relative.parts[0])

        # Directory arguments keep the command line short even on a large port.
        subprocess.run([executable, 'format', '--write', '--no-errors-on-unmatched', *sorted(targets)],
                       cwd=root, check=True)
        for path, data in inputs.items():
            name = os.fsdecode(path)
            formatted = (root / name).read_bytes()
            if data == formatted:
                continue
            try:
                verify(data, formatted, name)
            except ValueError as error:
                yield path, data, formatted, f'{error}. Keep the complete edit inside @mod blocks.'
