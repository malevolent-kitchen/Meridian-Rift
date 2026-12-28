"""Regression tests for live DM directives in the build and include checker."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

TOOLS = Path(__file__).resolve().parents[1]
if __package__ == 'tools.hooks':
    from ..build_bt import parse_defines
    from .mod_tags import tag_dm
else:
    if not __package__:
        sys.path.insert(0, str(TOOLS))
    from build_bt import parse_defines
    from hooks.mod_tags import tag_dm


class DirectiveTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        (self.root / 'code').mkdir()

    def test_defines_after_real_hook_replacement(self):
        source = tag_dm(b'#define AI_TWO 2\n', b'#define AI_TWO 5\n#define AI_THREE 3\n')
        self.assertIn(b'/* // @mod REMOVAL START', source)
        (self.root / 'code/values.dm').write_bytes(source)
        (self.root / 'code/values.bt.json').write_text(
            '{"type":"leaf","behavior":"/datum/test","vars":{"value":"AI_TWO","extra":"AI_THREE"}}',
            encoding='utf-8')
        compiled = self.root / 'build/behavior_trees/code/values.bt.compiled.json'
        compiled.parent.mkdir(parents=True)
        compiled.write_bytes(b'{"type":"/datum/test","value":5,"extra":3}\n')
        result = subprocess.run([sys.executable, '-B', str(TOOLS / 'build_bt.py'), '--check',
                                 '--repo-root', str(self.root)], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_nested_comments_and_strings_are_not_directives(self):
        (self.root / 'code/values.dm').write_text(
            '/* // @mod REMOVAL START - superseded\n'
            '/* nested comment */\n#define HIDDEN 1\n*/ // @mod REMOVAL END\n'
            'var/text = {"\n#define HIDDEN 2\n"}\n'
            '#define TOKEN "/*" // @mod ADDITION\n'
            '#define LIVE 3 // @mod WAS: #define LIVE 2\n#define LIVE 4\n',
            encoding='utf-8')
        defines = parse_defines(self.root)
        self.assertNotIn('HIDDEN', defines)
        self.assertEqual(defines['LIVE'], 3)
        self.assertEqual(defines['TOKEN'], '/*')

    def check_includes(self, body, error=None):
        schema = dict(file='code/_unit_tests.dm', scannable_directory='code/', subdirectories=False,
                      excluded_files=[], forbidden_includes=['*/blocked.dm'])
        (self.root / 'code/blocked.dm').touch()
        (self.root / 'code/a.dm').touch()
        folder = self.root / 'code/~nova/nested'
        folder.mkdir(parents=True, exist_ok=True)
        (folder / 'b.dm').touch()
        text = f'// BEGIN_INCLUDE\n{body}// END_INCLUDE\n'
        (self.root / schema['file']).write_text(text, encoding='utf-8')
        script = TOOLS / 'ticked_file_enforcement/ticked_file_enforcement.py'
        result = subprocess.run([sys.executable, '-B', str(script)], input=json.dumps(schema),
                                cwd=self.root, capture_output=True, text=True)
        self.assertEqual(result.returncode, int(error is not None), result.stdout + result.stderr)
        if error is not None:
            self.assertIn(error, result.stdout)

    def test_removed_includes_are_neither_live_nor_sorted(self):
        self.check_includes(
            '// #include "blocked.dm" // @mod REMOVAL - disabled\n'
            '#include "a.dm" // @mod WAS: #include "old.dm"\n'
            '/* // @mod REMOVAL START - old list\n#include "blocked.dm"\n'
            '// END_INCLUDE\n#include "a.dm"\n*/ // @mod REMOVAL END\n'
            '// @mod ADDITION START - local tests\n#include "~nova\\nested\\b.dm"\n'
            '// @mod ADDITION END - local tests\n')

    def test_removed_include_cannot_satisfy_a_required_file(self):
        for removed in ('// #include "a.dm" // @mod REMOVAL\n',
                        '/* // @mod REMOVAL START\n#include "a.dm"\n*/ // @mod REMOVAL END\n'):
            with self.subTest(removed=removed):
                self.check_includes(removed + '#include "~nova\\nested\\b.dm"\n', 'Missing include for a.dm')

    def test_active_tagged_forbidden_include(self):
        self.check_includes('#include "a.dm"\n#include "blocked.dm" // @mod ADDITION - local tests\n'
                            '#include "~nova\\nested\\b.dm"\n', 'blocked.dm should NOT be included')

    def test_out_of_order_reports_actual_line_after_skipped_markers(self):
        self.check_includes('// NOVA EDIT ADDITION START\n#include "~nova\\nested\\b.dm"\n'
                            '// NOVA EDIT ADDITION END\n#include "a.dm" // @mod ADDITION\n',
                            'include at line 3 is out of order')


if __name__ == '__main__':
    unittest.main()
