"""Regression cases for whole-file Biome formatting of tagged sources."""
from pathlib import Path
import unittest
from unittest.mock import patch

from . import biome
from .tsx_tags import tag_tsx


class BiomeTests(unittest.TestCase):
    def test_wrapped_declaration_keeps_its_whole_original(self):
        old = b"export type Channel = 'Say' | 'Radio';\n"
        new = b"export type Channel = 'Say' | 'Radio' | 'Me' | 'Whis' | 'LOOC' | 'Do' | 'OOC' | 'Admin' | 'Pray';\n"
        tagged = tag_tsx(old, new, 'channels.ts')
        self.assertIn(b'// @mod REMOVAL START\n' + old, tagged)
        self.assertIn(b'// @mod ADDITION START\n' + new, tagged)
        formatted = tagged.replace(b" = 'Say' | 'Radio' |", b" =\n  | 'Say'\n  | 'Radio'\n  |")
        self.assertEqual(tag_tsx(old, formatted, 'channels.ts'), formatted)
        biome.verify(tagged, formatted, 'channels.ts')

    def test_sibling_was_cannot_move_to_the_next_element(self):
        old = b'const view = (\n  <>\n    <X />\n    <X wide />\n  </>\n);\n'
        new = old.replace(b'<X />', b'<X fill />')
        tagged = tag_tsx(old, new, 'Example.tsx')
        self.assertIn(b'{/* @mod ADDITION START */}\n    <X fill />\n    {/* @mod ADDITION END */}', tagged)
        self.assertEqual(tag_tsx(old, tagged, 'Example.tsx'), tagged)

    def test_accepts_formatting_inside_addition_and_unambiguous_moved_markers(self):
        src = b'<>\n  <Card selected />{/* @mod WAS - Choice: <Card /> */}\n</>'
        biome.verify(src, src.replace(b'>{/*', b'>\n  {/*'), 'Choice.tsx')
        src = b'// @mod ADDITION START\nconst x = [1,2];\n// @mod ADDITION END\n'
        biome.verify(src, src.replace(b'1,2', b'1, 2'), 'a.ts')

    def test_rejects_rebinding_lost_reasons_and_changed_originals(self):
        src = b'const x = 2; // @mod WAS - One: const x = 1;\nconst y = 2; // @mod ADDITION - Two\n'
        for changed in (
            src.replace(b' - One', b''),
            src.replace(b'Two', b'Three'),
            src.replace(b'x = 1', b'x = 0'),
            src.replace(b'const x = 2;', b'const x =\n  2;'),
            src.replace(b'const x = 2;', b'const other = 2;\nconst x = 2;'),
        ):
            with self.subTest(changed=changed), self.assertRaises(ValueError):
                biome.verify(src, changed, 'a.js')
        jsx = b'<>\n  <Box fill />{/* @mod WAS: <Box /> */}\n  <Box wide />\n</>'
        with self.assertRaises(ValueError):
            biome.verify(jsx, jsx.replace(b'>{/*', b'>\n  {/*'), 'example.jsx')

    def test_one_isolated_batch_only_rechecks_changed_bytes(self):
        inputs = {b'tgui/one.ts': b'a(); // @mod ADDITION\n',
                  b'tools/build/two.ts': b'b(); // @mod ADDITION\n'}

        def run(command, *, cwd, **kwargs):
            self.assertIn('--write', command)
            self.assertNotEqual(Path(cwd).resolve(), Path.cwd())
            self.assertTrue((Path(cwd) / 'biome.json').exists())
            for path, data in inputs.items():
                self.assertEqual((Path(cwd) / path.decode()).read_bytes(), data)
            (Path(cwd) / 'tgui/one.ts').write_bytes(b'a();\n')

        with (patch.object(biome.subprocess, 'run', side_effect=run) as process,
              patch.object(biome, 'verify', wraps=biome.verify) as verify):
            problems = list(biome.check(inputs))
        process.assert_called_once()
        verify.assert_called_once()
        self.assertEqual(len(problems), 1)
        self.assertEqual(problems[0][:3], (b'tgui/one.ts', inputs[b'tgui/one.ts'], b'a();\n'))
        self.assertFalse(Path(process.call_args.kwargs['cwd']).exists())
