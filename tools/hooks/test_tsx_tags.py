"""Regression cases for comment placement across TypeScript and JSX contexts."""

import unittest

if __package__:
    from .tsx_tags import tag_tsx
else:
    import sys
    from pathlib import Path
    sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
    from hooks.tsx_tags import tag_tsx


class TagTSXTests(unittest.TestCase):
    def check(self, before, staged, expected, path="Example.tsx"):
        before, staged, expected = (s.encode() for s in (before, staged, expected))
        tagged = tag_tsx(before, staged, path)
        self.assertEqual(tagged, expected)
        self.assertEqual(tag_tsx(before, tagged, path), tagged)
        self.assertEqual(tag_tsx(tagged, tagged, path), tagged)

    def test_glob_removal_uses_a_line_comment(self):
        original = "  inputs: ['code/**/*.bt.json'],"
        saved = "  // inputs: ['code/**/*.bt.json'], // @mod REMOVAL"
        before = "const target = {\n" + original + "\n};"
        self.check(before, "const target = {\n};", "const target = {\n" + saved + "\n};")
        expanded = "  inputs: [\n    'code/**/*.bt.json',\n    'tools/build_bt.py',\n  ],"
        self.check(before, "const target = {\n" + expanded + "\n};",
                   "const target = {\n" + saved + "\n  // @mod ADDITION START\n"
                   + expanded + "\n  // @mod ADDITION END\n};")

    def test_typescript_and_javascript(self):
        self.check("const value = <number>x;", "const value = <number>y;",
                   "const value = <number>y; // @mod WAS: const value = <number>x;", "types.ts")
        self.check("a();\n", "a();\nb();\n", "a();\nb(); // @mod ADDITION\n", "a.js")
        self.check("a();", "", "/* // @mod REMOVAL START\na();\n*/ // @mod REMOVAL END")
        self.check("\ufeffconst α = 1;\r\n", "\ufeffconst α = 2;\r\n",
                   "\ufeffconst α = 2; // @mod WAS: const α = 1;\r\n")

    def test_ts_markers_keep_originals_and_explanations(self):
        upstream = "const limit = 3; // upstream"
        note = " // @mod WAS - Timing: " + upstream
        old = "const limit = 5;" + note
        self.check(old, "const limit = 6;", "const limit = 6;" + note)
        self.check(old, "const limit = 7; // @mod WAS: " + upstream, "const limit = 7;" + note)
        self.check(old, upstream + note, upstream)
        self.check(old, "", "/* // @mod REMOVAL START - Timing\n" + upstream + "\n*/ // @mod REMOVAL END")
        self.check("a(); // @mod ADDITION - Why", "b();", "b(); // @mod ADDITION - Why")
        self.check("a(); // @mod ADDITION - Why", "", "")
        self.check("a();\nb();", "c();\nd();", "/* // @mod REMOVAL START\na();\nb();\n"
                   "*/ // @mod REMOVAL END\n// @mod ADDITION START\nc();\nd();\n// @mod ADDITION END")

    def test_adjacent_settings_and_attributes(self):
        self.check("const a = 1; // @mod WAS - A: const a = 0;\nconst b = 2;",
                   "const a = 5;\nconst b = 6;",
                   "const a = 5; // @mod WAS - A: const a = 0;\nconst b = 6; // @mod WAS: const b = 2;")
        self.check("<Box\n  x={1}\n  y={2}\n/>", "<Box\n  x={3}\n  y={4}\n/>",
                   "<Box\n  x={3} // @mod WAS: x={1}\n  y={4} // @mod WAS: y={2}\n/>")
        self.check("<Box\n/>", "<Box\n  x={3}\n/>", "<Box\n  x={3} // @mod ADDITION\n/>")

    def test_biome_moves_opening_line_comments(self):
        for before, after, tail in (
            ("if (old) {", "if (ready) {", "  run();\n}"),
            ("return foo(", "return bar(", "  value,\n);"),
            ("const a = [", "const b = [", "  value,\n];"),
        ):
            with self.subTest(after=after):
                marker = "// @mod WAS - Timing: " + before
                inline = after + " " + marker + "\n" + tail
                moved = after + "\n  " + marker + "\n" + tail
                self.check(inline, moved, moved)
                self.check(before + "\n" + tail, moved, moved)
                self.check(moved, moved.replace(after, before), before + "\n" + tail)
                self.check(moved, moved.replace(" - Timing", ""), moved)
                self.check(inline, inline.replace(after, before), before + "\n" + tail)
        inline = "function f() { // @mod ADDITION\n  run();\n}"
        moved = "function f() {\n  // @mod ADDITION\n  run();\n}"
        self.check(inline, moved, moved)
        self.check(inline, moved.replace("run", "start"),
                   moved.replace("run();", "start(); // @mod WAS: run();"))

    def test_biome_callback_followed_by_another_edit(self):
        old = "list.map((entry) => ("
        new = "list.map((entry, index) => ("
        tail = "\n  <X />\n));"
        marker = "// @mod WAS: " + old
        tagged = new + "\n  " + marker + tail
        self.check(old + tail, new + tail, tagged)
        self.check(new + " " + marker + tail, tagged.replace("<X />", "<Y />"),
                   tagged.replace("<X />", "<Y /> // @mod WAS: <X />"))

    def test_biome_moves_jsx_comments_without_changing_their_target(self):
        inline = "<Window>{/* @mod WAS: <Window compact> */}\n  <X />{/* @mod ADDITION */}\n</Window>"
        moved = "<Window>\n  {/* @mod WAS: <Window compact> */}\n  <X />\n  {/* @mod ADDITION */}\n</Window>"
        self.check(inline, moved, moved)
        self.check(moved, moved.replace("<X />", "<Y />"), moved.replace("<X />", "<Y />"))
        siblings = "<>\n  <X fill />{/* @mod WAS: <X /> */}\n  <X />\n</>"
        wrapped = siblings.replace(">{/*", ">\n  {/*")
        self.check(siblings, wrapped, wrapped)
        self.check(wrapped, wrapped.replace(" fill", ""), "<>\n  <X />\n  <X />\n</>")

    def test_formatted_was_cannot_become_a_leading_tag_for_the_next_sibling(self):
        inline = "<>\n  <X fill />{/* @mod WAS - color: <X /> */}\n  <X wide />\n</>;\nconst z = 1;"
        moved = inline.replace(">{/*", ">\n  {/*")
        identical = inline.replace("wide", "fill")
        for before, staged in (
            (inline, moved),
            (inline, moved.replace("z = 1", "z = 2")),
            (identical, moved.replace("wide", "fill")),
            (inline, moved.replace("fill", "thin").replace("wide", "tall")),
        ):
            with self.subTest(staged=staged), self.assertRaisesRegex(ValueError, "ambiguous JSX @mod owner"):
                tag_tsx(before.encode(), staged.encode(), "Example.tsx")
        # A historical leading marker already belongs to the second X.
        changed = moved.replace("wide", "compact")
        self.check(moved, changed, changed)
        trailing = "<>\n  <X fill />\n  <X wide />{/* @mod WAS - color: <X /> */}\n</>;\nconst z = 1;"
        self.check(moved, trailing, trailing)

    def test_moved_tags_distinguish_identical_siblings(self):
        for label in ("ADDITION", "WAS - color: <X tiny />"):
            marker = "{/* @mod " + label + " */}"
            old = "<>\n  <X fill />" + marker + "\n  <X fill />\n</>"
            other = "<>\n  <X fill />\n  <X fill />\n  " + marker + "\n</>"
            for staged in (other, other.replace("fill", "wide", 1)):
                with self.subTest(staged=staged), self.assertRaisesRegex(ValueError, "ambiguous JSX @mod owner"):
                    tag_tsx(old.encode(), staged.encode(), "Example.tsx")

    def test_swapping_siblings_cannot_transfer_an_explanation(self):
        old = "<>\n  <X fill />{/* @mod ADDITION - color */}\n  <X wide />\n</>"
        swapped = "<>\n  <X wide />\n  {/* @mod ADDITION - color */}\n  <X fill />\n</>"
        with self.assertRaisesRegex(ValueError, "ambiguous JSX @mod owner"):
            tag_tsx(old.encode(), swapped.encode(), "Example.tsx")

    def test_new_additions_do_not_displace_existing_markers(self):
        old = ("<>\n  <A>\n    <X />{/* @mod ADDITION */}\n  </A>\n"
               "  <B>\n    <Y />{/* @mod ADDITION */}\n  </B>\n</>")
        inserted = old.replace("    <X />", "    <Z />\n    <X />")
        self.check(old, inserted, inserted.replace("<Z />", "<Z />{/* @mod ADDITION */}"))
        moved = old.replace(">{/*", ">\n    {/*")
        self.check(old, moved, moved)

    def test_edit_an_addition_while_inserting_a_sibling(self):
        old = "<>\n  <Y />\n  <X />{/* @mod ADDITION */}\n</>"
        staged = "<>\n  <A />\n  <Y />\n  <B />{/* @mod ADDITION */}\n</>"
        self.check(old, staged, staged.replace("<A />", "<A />{/* @mod ADDITION */}"))

    def test_check_parts_compares_only_the_original_and_staged_parse(self):
        calls = []
        tag_tsx(b"a();", b"b();", "Example.tsx", check_parts=lambda a, b: calls.append((a[0].text, b[0].text)))
        self.assertEqual(calls, [(("a();",), ("b();",))])

    def test_children_do_not_gain_a_space(self):
        self.check("<>\n</>", "<>\n  <div>text</div>\n</>",
                   "<>\n  <div>text</div>{/* @mod ADDITION */}\n</>", "a.jsx")
        self.check("<>\n  Hi\n</>", "<>\n  Bye\n</>", "<>\n  Bye{/* @mod WAS: Hi */}\n</>")
        self.check("<>\n  <B />{/* @mod WAS - Size: <A /> */}\n</>", "<>\n  <C />\n</>",
                   "<>\n  <C />{/* @mod WAS - Size: <A /> */}\n</>")
        self.check("<>\n<A />\n</>", "<>\n</>",
                   "<>\n{/* @mod REMOVAL START\n<A />\n@mod REMOVAL END */}\n</>")

    def test_jsx_blocks_and_javascript_within_children(self):
        removed = "  {/* @mod REMOVAL START\n  <A />\n  <B />\n  @mod REMOVAL END */}\n"
        added = "  {/* @mod ADDITION START */}\n  <C />\n  <D />\n  {/* @mod ADDITION END */}\n"
        self.check("<>\n  <A />\n  <B />\n</>", "<>\n  <C />\n  <D />\n</>",
                   "<>\n" + removed + added + "</>")
        old = "<>\n" + removed + added + "</>"
        self.check(old, old.replace("<C />", "<E />"), old.replace("<C />", "<E />"))
        self.check("<A>{ready && (\n  <X />\n)}</A>", "<A>{ready && (\n  <Y />\n)}</A>",
                   "<A>{ready && (\n  <Y /> // @mod WAS: <X />\n)}</A>")

    def test_hand_written_markers(self):
        for line in ("<Box /* @mod ADDITION */ />", "a(); // @mod ADDITION - title",
                     "// @mod ADDITION START\nb();\n// @mod ADDITION END"):
            self.check("", line, line)
        hand = "<>\n  {/* @mod WAS - Size: <Box x={1} /> */}\n  <Box x={3} />\n</>"
        self.check("<>\n  <Box x={1} />\n</>", hand, hand)
        changed = hand.replace("x={3}", "x={4}")
        self.check(hand, changed, changed)
        removed = "// @mod REMOVAL START\n// /** doc */\n// fn();\n// @mod REMOVAL END"
        self.check("/** doc */\nfn();", removed, removed)

    def test_expression_inside_a_jsx_prop_uses_plain_comments(self):
        old = "<Box child={\n  <A />\n}/>"
        new = "<Box child={\n  build(\n    <B />\n  )\n}/>"
        self.check(old, new, "<Box child={\n  /* // @mod REMOVAL START\n  <A />\n"
                   "  */ // @mod REMOVAL END\n  // @mod ADDITION START\n  build(\n    <B />\n"
                   "  )\n  // @mod ADDITION END\n}/>")

    def test_only_comments_may_form_a_block_boundary(self):
        for old, staged in (
            ("a();", "x(); /* // @mod REMOVAL START\na();\n*/ // @mod REMOVAL END"),
            ("a();", "/* // @mod REMOVAL START\na();\n*/ x(); // @mod REMOVAL END"),
            ("<>\n<X />\n</>", "<>\n{/* @mod REMOVAL START\n<X />\n@mod REMOVAL END */}<Y />\n</>"),
            ("", "a(); // @mod ADDITION START\nb();\n// @mod ADDITION END"),
            ("", "a(); // @mod ADDITION - note // @mod ADDITION"),
            ("a();", "b(); // @MOD ADDITION"),
            ("a();", "x(); /* @mod WAS: a(); */ y();"),
        ):
            with self.subTest(staged=staged), self.assertRaisesRegex(ValueError, r"^line \d+:"):
                tag_tsx(old.encode(), staged.encode(), "Example.tsx")

    def test_nested_blocks_are_not_retagged(self):
        block = "// @mod ADDITION START\nfirst(); // @mod ADDITION\nsecond();\n// @mod ADDITION END\n"
        self.check(block + "x();", block + "y();", block + "y(); // @mod WAS: x();")
        with self.assertRaisesRegex(ValueError, r"^line 1:"):
            tag_tsx(block.encode(), block.replace("second", "third").encode(), "Example.tsx")

    def test_reordered_settings_cannot_swap_notes(self):
        old = "const a = 1; // @mod ADDITION - low\nconst b = 2; // @mod ADDITION - high"
        new = "const b = 3; // @mod ADDITION - low\nconst a = 4; // @mod ADDITION - high"
        with self.assertRaisesRegex(ValueError, r"^line 1: reordered"):
            tag_tsx(old.encode(), new.encode(), "Example.ts")

    def test_module_ui_headers(self):
        for header in ("// THIS IS A NOVA SECTOR UI FILE", "// THIS IS AN APHELION UI FILE",
                       "// APHELION MODULE - BUG_REPORTING\n// THIS IS AN APHELION UI FILE"):
            self.check(header + "\na();", header + "\nb();", header + "\nb();")
            # Existing modules stay outside source validation, even with mixed endings.
            self.check(header + "\na();\n", header + "\nb();\r\n", header + "\nb();\r\n")

    def test_adding_a_missing_module_header(self):
        header = "// THIS IS AN APHELION UI FILE\n"
        self.check("a();", header + "a();", header + "a();")
        self.check("// license\na();", "// license\n" + header + "a();", "// license\n" + header + "a();")
        # A new header cannot hide simultaneous edits to upstream code.
        self.assertIn(b"@mod", tag_tsx(b"a();", (header + "b();").encode(), "Example.tsx"))
        tagged = tag_tsx(b"a();\n", (header + "// misc\na();\nb();\n").encode(), "Example.tsx")
        self.assertIn(b"@mod ADDITION START", tagged)
        edited = tagged.replace(b"a();", b"c();")
        self.assertIn(b"@mod WAS: a();", tag_tsx(tagged, edited, "Example.tsx"))

    def test_comment_like_strings_and_grammar_limitations(self):
        old = 'const a = "// @mod ADDITION";'
        new = 'const a = "// @mod WAS: hello";'
        self.check(old, new, new + " // @mod WAS: " + old)
        template = 'const msg = \x60\u03b1 // @MOD ADDITION\x60;'
        self.check("", template, template + " // @mod ADDITION")
        signature = "type T = { callback: (boolean) => void };\n"
        self.check(signature, signature + "a();", signature + "a(); // @mod ADDITION")

    def test_refuse_unsafe_or_irreversible_edits(self):
        for old, new in (
            ("const a = 1;", "const a = ;"),
            ("const a = 1;", "const a = 3; // @mod WAS: const a = 2;"),
            ("a();", "a();\n// @mod ADDITION START\nb();"),
            ("a();", "// @mod REMOVAL START\na();\n// @mod REMOVAL END"),
            ("const s = \x60a\nb\nc\x60;", "const s = \x60a\nx\nc\x60;"),
            ("<>\n  a\n  b\n</>", "<>\n  x\n  b\n</>"),
            ("<>\n  <X /* why */ />\n</>", "<>\n  <Y />\n</>"),
            ("/** doc */\na();", ""),
            ("f(); // @mod ADDITION - note\ne(); // @mod ADDITION\nf(); // @mod ADDITION - note\nd();\na();",
             "f(); // @mod ADDITION - note\nd();\na();\na();"),
        ):
            with self.subTest(staged=new), self.assertRaisesRegex(ValueError, r"^line \d+:"):
                tag_tsx(old.encode(), new.encode(), "Example.tsx")
