"""Integration tests for the Git hook. All commits and hook installs stay in temporary repositories."""
from contextlib import chdir
import importlib.util
import json
import os
from pathlib import Path
import shlex
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

if __package__:
    from . import precommit
else:
    sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
    from hooks import precommit


SOURCE = b'/proc/example()\n\tvar/x = 1\n\tvar/y = 2\n\treturn x + y\n'
EDIT = SOURCE.replace(b'x = 1', b'x = 3')
TAGGED = EDIT.replace(b'x = 3', b'x = 3 // @mod WAS: var/x = 1')
DM = 'code/example.dm'
MAP = b'"a" = (/turf/open/space,/area/space)\n\n(1,1,1) = {"\na\n"}\n'


class PrecommitTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.env = {k: v for k, v in os.environ.items() if not k.startswith(('GIT_', 'GITHUB_'))}
        self.env.update(GIT_CONFIG_NOSYSTEM='1', GIT_CONFIG_GLOBAL=os.devnull)
        self.git('init', '-q')
        self.git('config', 'user.name', 'Test')
        self.git('config', 'user.email', 'test@example.invalid')
        self.git('config', 'core.autocrlf', 'false')
        self.write('.gitattributes', b'*.dm text eol=lf\n')
        self.write(DM, SOURCE)
        self.write('notes.txt', b'original\n')

    def git(self, *args, fail=False, stderr=False):
        result = subprocess.run(['git', *args], cwd=self.root, env=self.env, capture_output=True)
        self.assertEqual(result.returncode == 0, not fail, (args, result.stdout, result.stderr))
        return result.stderr if fail or stderr else result.stdout

    def write(self, name, data, stage=True):
        file = self.root / name
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_bytes(data)
        if stage:
            self.git('--literal-pathspecs', 'add', '--', name)
        return file

    def install(self, *, missing_pygit2=False):
        self.git('commit', '-qm', 'seed')
        # Exercise the real launcher without downloading a Python environment for every fixture.
        launcher = Path(__file__).with_name('pre-commit.hook').read_text(encoding='utf-8')
        python = shlex.quote(Path(sys.executable).as_posix())
        tools = shlex.quote(Path(__file__).resolve().parents[1].as_posix())
        setup = 'import sys, runpy; sys.path.insert(0, sys.argv.pop(1)); '
        if missing_pygit2:
            setup += 'sys.modules["pygit2"] = None; '
        run_module = setup + 'runpy.run_module(sys.argv.pop(1), run_name="__main__")'
        shim = (f'#!/bin/sh\n[ "$1" = -m ] || exit 1\nshift\n'
                f'exec {python} -B -c {shlex.quote(run_module)} {tools} "$@"\n')
        for path, script in [('.git/hooks/pre-commit', launcher), ('tools/bootstrap/python', shim)]:
            self.write(path, script.encode(), stage=False).chmod(0o755)

    def hook(self, *args, fail=False):
        return self.git('hook', 'run', 'pre-commit', '--', *args, fail=fail, stderr=True).replace(b'\r\n', b'\n')

    def test_check_is_read_only_and_apply_is_idempotent(self):
        name = 'interface/odd [1] ☃.dm'
        self.write(name, b'old')
        self.install()
        file = self.write(name, b'new')
        index = self.root / '.git/index'
        snapshot = index.read_bytes()
        self.assertIn(b'missing @mod', self.hook('--check', fail=True))
        self.assertEqual(index.read_bytes(), snapshot)
        self.assertEqual(file.read_bytes(), b'new')
        os.utime(file, (1234567890, 1234567890))  # touched after staging, content unchanged
        self.hook()
        self.hook('--check')
        self.hook()
        self.assertEqual(file.read_bytes(), b'new // @mod WAS: old')
        self.assertEqual(self.git('show', ':' + name), file.read_bytes())

    def test_only_existing_core_dm(self):
        skipped = ['modular/features/example/a.dm', 'modular/overrides/code/a.dm',
                   'code/modules/unit_tests/~nova/a.dm', 'code/__DEFINES/~nova_defines/a.dm',
                   'code/__DEFINES/~aphelion_defines/a.dm',
                   'tools/a.dm', 'code/a.txt', 'tgui/public/a.js', 'tgui/a/vendor/a.ts',
                   'docs/foo.yml', '.github/ISSUE_TEMPLATE/test.yml', 'outside/test.tsx']
        for name in skipped:
            self.write(name, SOURCE)
        self.write('code/old.dm', SOURCE)
        self.install()
        self.git('mv', 'code/old.dm', 'code/renamed.dm')
        self.git('rm', DM)
        for name in skipped + ['code/new.dm']:
            self.write(name, EDIT)
        self.hook('--check')
        self.hook()
        self.assertNotIn(b'@mod', self.git('diff', '--cached'))

    def test_modular_ui_directories_leave_upstream_siblings_eligible(self):
        ui = 'tgui/packages/tgui/'
        interfaces = ui + 'interfaces/'
        features = interfaces + 'PreferencesMenu/preferences/features/'
        modular = [
            interfaces + 'BugReport/form-hints.ts',
            interfaces + 'PowerMonitor/Area.tsx',
            features + 'character_preferences/nova/birthday_opt_out.tsx',
            features + 'character_preferences/aphelion/body_hair.tsx',
            features + 'game_preferences/nova/sounds.tsx',
            features + 'game_preferences/aphelion/admin_notify.tsx',
            ui + 'styles/meridianos/tests/selection-contrast.test.tsx',
        ]
        upstream = [interfaces + 'PowerMonitor.tsx', features + 'game_preferences/nova.tsx']
        for name in modular + upstream:
            self.write(name, b'const value = 1;\n')
        self.install()
        for name in modular + upstream:
            self.write(name, b'const value = 2;\n')
        self.hook()
        for name in upstream:
            self.assertIn(b'@mod WAS: const value = 1;', self.git('show', ':' + name))
        for name in modular:
            self.assertEqual(self.git('show', ':' + name), b'const value = 2;\n', name)
        self.git('commit', '-qm', 'mixed UI changes')
        self.hook('--check', '--base', 'HEAD^')

    def test_biome_only_needs_no_tool_for_untagged_or_excluded_edits(self):
        ui = 'tgui/example.ts'
        vendor = 'tgui/vendor/lib.js'
        module = 'tgui/module.ts'
        self.write(module, b'// THIS IS AN APHELION UI FILE\n')
        for path in (ui, vendor):
            self.write(path, b'const value = 1;\n')
        self.install()
        self.write(DM, TAGGED)
        self.write(module, b'// THIS IS AN APHELION UI FILE\nconst text = "@mod";\n')
        self.write(vendor, b'const value = 2; // @mod WAS: const value = 1;\n')
        self.write(ui, b'const value = 2;\n')
        staged = self.git('diff', '--cached')
        self.hook('--check-biome')
        self.assertIn(b'missing @mod', self.hook('--check-biome', '--check', fail=True))
        self.assertEqual(self.git('diff', '--cached'), staged)
        self.git('commit', '--no-verify', '-qm', 'untagged')
        self.write(ui, b'const value = 3; // @mod WAS: const value = 2;\n')
        self.hook('--check-biome', '--base', 'HEAD^')

    def test_biome_failure_keeps_other_diagnostics(self):
        ui = 'tgui/example.ts'
        self.write(ui, b'const x = 1;\n')
        self.install()
        self.write(DM, EDIT)
        self.write(ui, b'const x = 2; // @mod WAS: const x = 1;\n')
        # The temporary repo has no Biome installation or configuration.
        summary = self.root / 'summary.md'
        self.env['GITHUB_STEP_SUMMARY'] = str(summary)
        self.hook('--check', '--check-biome', fail=True)
        text = summary.read_text(encoding='utf-8')
        self.assertIn('Could not verify Biome formatting', text)
        self.assertIn('+\tvar/x = 3 // @mod WAS: var/x = 1', text)

    def test_biome_checks_index_or_head_without_reading_unstaged_edits(self):
        ui = 'tgui/with space.ts'
        self.write(ui, b'const value = 1;\n')
        self.git('commit', '-qm', 'seed')
        committed = b'const value = 2; // @mod WAS: const value = 1;\n'
        self.write(ui, committed)
        self.git('commit', '-qm', 'tagged')
        staged = committed.replace(b'= 2', b'= 3')
        self.write(ui, staged)
        file = self.write(ui, b'unstaged\n', stage=False)
        index = self.root / '.git/index'
        snapshot = index.read_bytes()
        with (
            chdir(self.root),
            patch.dict(os.environ, self.env, clear=True),
            patch(f'{precommit.__package__}.biome.check', return_value=()) as check,
        ):
            for base, expected in ((None, staged), ('HEAD^', committed)):
                self.assertEqual(precommit.run(check=False, base=base, check_biome=True), 0)
                check.assert_called_once_with({ui.encode(): expected})
                check.reset_mock()
        self.assertEqual(index.read_bytes(), snapshot)
        self.assertEqual(file.read_bytes(), b'unstaged\n')

    def test_dm_only_commit_marks_multiline_replacement_without_mapmerge(self):
        self.install(missing_pygit2=True)
        file = self.write(DM, b'/proc/example()\n\treturn 3\n')
        expected = (b'/proc/example()\n\t/* // @mod REMOVAL START\n'
                    b'\tvar/x = 1\n\tvar/y = 2\n\treturn x + y\n'
                    b'\t*/ // @mod REMOVAL END\n'
                    b'\t// @mod ADDITION START\n\treturn 3\n\t// @mod ADDITION END\n')
        self.git('commit', '-qm', 'multiline DM replacement')
        self.assertEqual(self.git('show', 'HEAD:' + DM), expected)
        self.assertEqual(file.read_bytes(), expected)

    def test_commit_preserves_partial_and_unrelated_edits(self):
        self.install()
        self.write(DM, EDIT)
        file = self.write(DM, EDIT.replace(b'x + y', b'x - y'), stage=False)
        self.write('notes.txt', b'staged\n')
        notes = self.write('notes.txt', b'unstaged\n', stage=False)
        self.git('commit', '-qm', 'partial')
        self.assertEqual(self.git('show', 'HEAD:' + DM), TAGGED)
        self.assertEqual(file.read_bytes(), TAGGED.replace(b'x + y', b'x - y'))
        self.assertEqual(self.git('show', 'HEAD:notes.txt'), b'staged\n')
        self.assertEqual(notes.read_bytes(), b'unstaged\n')
        self.assertEqual(self.git('diff', '--cached'), b'')

    def test_locked_index_leaves_partial_edits_unchanged(self):
        self.install()
        self.write(DM, EDIT)
        pending = EDIT.replace(b'x + y', b'x - y').replace(b'\n', b'\r\n')
        file = self.write(DM, pending, stage=False)
        lock = self.root / '.git/index.lock'
        lock.touch()
        self.assertIn(b'index is locked', self.hook(fail=True))
        lock.unlink()
        self.assertEqual(file.read_bytes(), pending)
        self.assertEqual(self.git('show', ':' + DM), EDIT)

    def test_final_index_failure_rolls_back_partial_working_file(self):
        self.install()
        self.write(DM, EDIT)
        pending = EDIT.replace(b'x + y', b'x - y')
        file = self.write(DM, pending, stage=False)
        real_git = precommit.git

        def fail_index_write(*args, **kwargs):
            if args[0] == 'apply' and '--cached' in args and '--check' not in args:
                self.assertEqual(file.read_bytes(), TAGGED.replace(b'x + y', b'x - y'))
                raise OSError('injected index write failure')
            return real_git(*args, **kwargs)

        with (
            chdir(self.root),
            patch.dict(os.environ, self.env, clear=True),
            patch.object(precommit, 'git', fail_index_write),
            self.assertRaisesRegex(OSError, 'injected index write failure'),
        ):
            precommit.run(check=False)
        self.assertEqual(file.read_bytes(), pending)
        self.assertEqual(self.git('show', ':' + DM), EDIT)

    def test_overlap_stops_before_writing_any_file(self):
        self.write('code/another.dm', SOURCE)
        self.install()
        first = self.write('code/another.dm', EDIT)
        self.write(DM, EDIT)
        second = self.write(DM, b'other\n', stage=False)
        before = self.git('diff', '--cached')
        self.assertIn(b'unstaged changes overlap', self.hook(fail=True))
        self.assertEqual(self.git('diff', '--cached'), before)
        self.assertEqual(first.read_bytes(), EDIT)
        self.assertEqual(second.read_bytes(), b'other\n')

    def test_unsafe_input_warns_but_check_still_fails(self):
        self.install()
        original = b'var/text = {"first\nsecond\n'
        self.write(DM, original)
        warning = self.hook()
        self.assertIn(b'Warning: ' + DM.encode(), warning)
        self.assertEqual(self.git('show', ':' + DM), original)
        self.assertIn(DM.encode(), self.hook('--check', fail=True))

    def test_commit_the_exact_correction_from_ci(self):
        self.install()
        base = self.git('rev-parse', 'HEAD').decode().strip()
        self.write(DM, EDIT)
        self.git('commit', '--no-verify', '-qm', 'untagged')
        self.assertIn(b'+' + TAGGED.splitlines()[1], self.hook('--check', '--base', base, fail=True))
        self.write(DM, TAGGED)
        self.git('commit', '-qm', 'apply CI correction')
        self.assertEqual(self.git('show', 'HEAD:' + DM), TAGGED)
        self.hook('--check', '--base', base)

    def test_single_tagged_include_passes_ticked_file_enforcement(self):
        index = 'code/modules/unit_tests/_unit_tests.dm'
        name = 'code/modules/unit_tests/aaa_example.dm'
        before = b'// BEGIN_INCLUDE\n// END_INCLUDE\n'
        self.write(index, before)
        self.install()
        self.write(name, SOURCE)
        self.write(index, before.replace(b'// END', b'#include "aaa_example.dm"\n// END'))
        self.hook()
        self.assertIn(b'#include "aaa_example.dm" // @mod ADDITION', self.git('show', ':' + index))
        script = Path(__file__).resolve().parents[1] / 'ticked_file_enforcement/ticked_file_enforcement.py'
        schema = dict(file=index, scannable_directory='code/modules/unit_tests/', subdirectories=False,
                      excluded_files=[], forbidden_includes=[])
        for forbidden in (False, True):
            if forbidden:
                schema['forbidden_includes'] = ['*aaa_example.dm']
            result = subprocess.run([sys.executable, str(script)], input=json.dumps(schema).encode(),
                                    cwd=self.root, env=self.env, capture_output=True)
            self.assertEqual(result.returncode, int(forbidden), (result.stdout, result.stderr))
            if forbidden:
                self.assertIn(b'should NOT be included', result.stdout)

    def test_mixed_checks_report_complete_edits_and_preserve_unstaged_files(self):
        ui = 'tgui/packages/tgui/interfaces/Example.tsx'
        action = '.github/actions/example/action.yaml'
        script = '.github/workflows/build.yml'
        self.write(ui, b'const value = <span>old</span>;\n')
        self.write(action, b'name: old\n')
        self.write(script, b'run: |\n  echo old\n')
        self.install()
        long_line = b'const value = <span>' + b'x' * 480 + b'</span>;'
        self.write(ui, long_line + b'\n')
        self.write(action, b'name: new\n')
        self.write(script, b'run: |\n  echo new\n')
        self.write(DM, EDIT)
        before = self.git('diff', '--cached')
        output = self.hook('--check', fail=True)
        for path in (ui, action, script, DM):
            self.assertIn(b'--- edited/' + path.encode(), output)
            self.assertIn(b'+++ expected/' + path.encode(), output)
        self.assertIn(b'+// @mod ADDITION START\n ' + long_line + b'\n+// @mod ADDITION END\n', output)
        self.assertIn(b'+const value = <span>old</span>;\n+*/ // @mod REMOVAL END\n', output)
        self.assertIn(b'+name: new # @mod WAS: name: old', output)
        self.assertIn(b'+# @mod REMOVAL START', output)
        self.assertIn(b'+\tvar/x = 3 // @mod WAS: var/x = 1', output)
        self.assertIn(b'@@ -1', output)
        self.assertEqual(self.git('diff', '--cached'), before)
        self.assertEqual(self.git('diff'), b'')
        self.hook()
        self.hook('--check')
        self.git('commit', '-qm', 'tagged')
        self.hook('--check', '--base', 'HEAD^')
        self.assertEqual(self.git('diff'), b'')
        self.assertEqual(self.git('diff', '--cached'), b'')

    def test_ci_compares_commits_even_with_a_dirty_index(self):
        self.install()
        self.write(DM, EDIT)
        self.git('commit', '--no-verify', '-qm', 'untagged')
        self.write(DM, TAGGED)
        snapshot = self.git('diff', '--cached')
        summary = self.root / 'summary.md'
        self.env['GITHUB_STEP_SUMMARY'] = str(summary)
        error = self.hook('--check', '--base', 'HEAD^', fail=True)
        text = summary.read_text(encoding='utf-8')
        self.assertIn('~~~diff', text)
        self.assertIn('-\tvar/x = 3\n+\tvar/x = 3 // @mod WAS: var/x = 1\n', text)
        self.assertIn(b'-\tvar/x = 3\n+\tvar/x = 3 // @mod WAS: var/x = 1\n', error)
        self.assertEqual(snapshot, self.git('diff', '--cached'))
        self.assertEqual((self.root / DM).read_bytes(), TAGGED)
        self.assertIn(b'--base requires', self.hook('--base', 'HEAD^', fail=True))

    def test_ambiguous_edits_show_real_changes_and_keep_checking(self):
        path = '.github/workflows/test.yml'
        self.write(path, b'name: old\n')
        self.install()
        self.write(path, b'name: [broken\n')
        self.write(DM, EDIT)
        result = self.hook('--check', fail=True)
        self.assertIn(b'invalid workflow YAML', result)
        self.assertIn(b'-name: old\n+name: [broken\n', result)
        self.assertIn(b'+\tvar/x = 3 // @mod WAS: var/x = 1', result)
        self.assertIn(b'invalid workflow YAML', self.hook())
        self.assertEqual(self.git('show', ':' + DM), TAGGED)
        self.assertEqual(self.git('show', ':' + path), b'name: [broken\n')

    def test_merge_and_rebase_leave_files_alone(self):
        self.install()
        self.write(DM, EDIT)
        for state in ['MERGE_HEAD', 'rebase-merge', 'rebase-apply', 'CHERRY_PICK_HEAD', 'REVERT_HEAD', 'SQUASH_MSG', 'sequencer']:
            marker = self.root / '.git' / state
            marker.touch()
            self.hook()
            marker.unlink()
            self.assertEqual(self.git('show', ':' + DM), EDIT)
            self.assertEqual((self.root / DM).read_bytes(), EDIT)

    def test_commit_all_uses_temporary_index(self):
        self.install()
        self.write(DM, EDIT, stage=False)
        self.git('commit', '-qam', 'all')
        self.assertEqual(self.git('show', 'HEAD:' + DM), TAGGED)
        self.assertEqual(self.git('diff', '--cached'), b'')
        self.assertEqual(self.git('diff'), b'')

    def test_path_commit_does_not_leave_an_untagged_index(self):
        self.install()
        self.write(DM, EDIT, stage=False)
        error = self.git('commit', '-qm', 'only', '--', DM, fail=True)
        self.assertIn(b'without paths', error)
        self.assertEqual(self.git('show', ':' + DM), SOURCE)
        self.assertEqual((self.root / DM).read_bytes(), EDIT)

    def test_alternate_index_does_not_touch_default(self):
        self.install()
        self.env['GIT_INDEX_FILE'] = str(self.root / '.git/alternate')
        self.git('read-tree', 'HEAD')
        self.write(DM, EDIT)
        self.hook()
        self.assertEqual(self.git('show', ':' + DM), TAGGED)
        self.write('new.dmm', MAP)
        self.assertIn(b'MapMerge needs the normal index', self.hook(fail=True))
        del self.env['GIT_INDEX_FILE']
        self.assertEqual(self.git('diff', '--cached'), b'')
        self.assertEqual(self.git('show', ':' + DM), SOURCE)

    def test_missing_mapmerge_stops_before_writing_tags(self):
        self.install(missing_pygit2=True)
        file = self.write(DM, EDIT)
        self.write('new.dmm', MAP)
        before = self.git('diff', '--cached')
        self.assertIn(b'MapMerge dependencies unavailable', self.hook(fail=True))
        self.assertEqual(self.git('diff', '--cached'), before)
        self.assertEqual(file.read_bytes(), EDIT)

    @unittest.skipUnless(importlib.util.find_spec('pygit2') and importlib.util.find_spec('bidict'),
                         'MapMerge needs the dependencies from tools/requirements.txt')
    def test_squash_and_replay_still_run_mapmerge(self):
        self.install()
        self.write(DM, EDIT)
        for state in ('SQUASH_MSG', 'CHERRY_PICK_HEAD', 'REVERT_HEAD', 'rebase-merge'):
            marker = self.root / '.git' / state
            marker.touch()
            self.write('new.dmm', MAP)
            self.hook()
            marker.unlink()
            self.assertTrue(self.git('show', ':new.dmm').startswith(b'//MAP CONVERTED'), state)
            self.assertEqual(self.git('show', ':' + DM), EDIT)

    @unittest.skipUnless(importlib.util.find_spec('pygit2') and importlib.util.find_spec('bidict'),
                         'MapMerge needs the dependencies from tools/requirements.txt')
    def test_map_only_commit_preserves_unstaged_dm(self):
        self.install()
        dm = self.write(DM, EDIT, stage=False)
        file = self.write('new.dmm', MAP)
        self.git('commit', '-qm', 'map only')
        self.assertTrue(file.read_bytes().startswith(b'//MAP CONVERTED'))
        self.assertEqual(self.git('show', 'HEAD:new.dmm'), file.read_bytes())
        self.assertEqual(self.git('show', 'HEAD:' + DM), SOURCE)
        self.assertEqual(dm.read_bytes(), EDIT)

    @unittest.skipUnless(importlib.util.find_spec('pygit2') and importlib.util.find_spec('bidict'),
                         'MapMerge needs the dependencies from tools/requirements.txt')
    def test_mapmerge_still_runs_on_mixed_commit(self):
        self.install()
        self.write(DM, EDIT)
        file = self.write('new.dmm', MAP)
        self.hook('--check', fail=True)
        self.assertEqual(file.read_bytes(), MAP)
        self.assertEqual(self.git('show', ':new.dmm'), MAP)
        self.git('commit', '-qm', 'mixed')
        self.assertEqual(self.git('show', 'HEAD:' + DM), TAGGED)
        self.assertTrue(file.read_bytes().startswith(b'//MAP CONVERTED'))
        self.assertEqual(self.git('show', 'HEAD:new.dmm'), file.read_bytes())


if __name__ == '__main__':
    unittest.main()
