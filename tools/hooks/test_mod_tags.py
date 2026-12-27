"""Regression cases for the DM tagger. No checkout or Git index required."""

import unittest

if __package__:
    from .mod_tags import tag_dm
else:
    from mod_tags import tag_dm


class TagDMTests(unittest.TestCase):
    def check(self, before, staged, expected):
        before, staged, expected = (s.encode() for s in (before, staged, expected))
        tagged = tag_dm(before, staged)
        self.assertEqual(tagged, expected)
        self.assertEqual(tag_dm(before, tagged), tagged)
        self.assertEqual(tag_dm(tagged, tagged), tagged)

    def test_inline_edits(self):
        self.check("a\n", "a\n\tb\n", "a\n\tb // @mod ADD\n")
        self.check("\tx = 1 // upstream\n", "\tx = 2 // why\n",
                   "\tx = 2 // why // @mod WAS: x = 1 // upstream\n")
        self.check("#define A 1", "#define A 2", "#define A 2 // @mod WAS: #define A 1")
        self.check("\ufeffα\r\nb\r\n", "\ufeffβ\r\nb\r\n", "\ufeffβ // @mod WAS: α\r\nb\r\n")

    def test_adjacent_thresholds_stay_inline(self):
        old = "#define XING_THRESHOLD_AMBER 45\n#define XING_THRESHOLD_RED 27\n"
        staged = "#define XING_THRESHOLD_AMBER 60\n#define XING_THRESHOLD_RED 37\n"
        tagged = ("#define XING_THRESHOLD_AMBER 60 // @mod WAS: #define XING_THRESHOLD_AMBER 45\n"
                  "#define XING_THRESHOLD_RED 37 // @mod WAS: #define XING_THRESHOLD_RED 27\n")
        self.check(old, staged, tagged)
        explained = tagged.replace("WAS:", "WAS - RUN/WALK SPEED:")
        self.check(old, explained, explained)
        self.check(explained, staged.replace(" 60", " 65"), explained.replace(" 60", " 65"))

    def test_adjacent_defines_with_expressions(self):
        self.check("#define DELAY (10 MINUTES)\n#define CAP (BASE * 2) // limit\n",
                   "#define DELAY (20 MINUTES)\n#define CAP (BASE * 3)\n",
                   "#define DELAY (20 MINUTES) // @mod WAS: #define DELAY (10 MINUTES)\n"
                   "#define CAP (BASE * 3) // @mod WAS: #define CAP (BASE * 2) // limit\n")

    def test_define_beside_an_existing_edit(self):
        old = ("#define A (10 SECONDS) // @mod WAS - Timing: #define A (5 SECONDS)\n"
               "#define B (20 SECONDS)\n")
        self.check(old, "#define A (15 SECONDS)\n#define B (30 SECONDS)\n",
                   "#define A (15 SECONDS) // @mod WAS - Timing: #define A (5 SECONDS)\n"
                   "#define B (30 SECONDS) // @mod WAS: #define B (20 SECONDS)\n")

    def test_independent_settings_keep_comments_and_keys(self):
        self.check("\tvar/x = 1 // upstream\n\tsrc.limit = 3\n",
                   "\tvar/x = 2\n\tsrc.limit = 4 // note\n",
                   "\tvar/x = 2 // @mod WAS: var/x = 1 // upstream\n"
                   "\tsrc.limit = 4 // note // @mod WAS: src.limit = 3\n")
        self.check('\t"Settler" = 10,\n\t"Ashwalker" = 15,\n',
                   '\t"Settler" = 7,\n\t"Ashwalker" = 13,\n',
                   '\t"Settler" = 7, // @mod WAS: "Settler" = 10,\n'
                   '\t"Ashwalker" = 13, // @mod WAS: "Ashwalker" = 15,\n')
        self.check('data["field"] = old // @mod WAS - why: data["field"] = first\nenabled = FALSE\n',
                   'data["field"] = foo\nenabled = TRUE\n',
                   'data["field"] = foo // @mod WAS - why: data["field"] = first\n'
                   'enabled = TRUE // @mod WAS: enabled = FALSE\n')

    def test_reordered_settings_cannot_swap_explanations(self):
        for old, staged in (
            ("x = 2 // @mod ADD - x note\ny = 3 // @mod WAS - y note: y = 2\n", "y = 4\nx = 5\n"),
            ("#define A 2 // @mod WAS: #define A 1\n#define B 3 // @mod WAS: #define B 2\n",
             "#define B 4\n#define A 5\n"),
        ):
            with self.subTest(staged=staged), self.assertRaisesRegex(ValueError, "boundaries"):
                tag_dm(old.encode(), staged.encode())

    def test_partial_swap_keeps_notes_with_their_settings(self):
        old = "x = 2 // @mod ADD - x note\ny = 3 // @mod ADD - y note\n"
        moved = "y = 4 // @mod ADD - y note\nx = 5 // @mod ADD - x note\n"
        self.check(old, moved, moved)
        for incomplete in ("y = 4\nx = 5 // @mod ADD - x note\n",
                           "y = 4 // @mod ADD - x note\nx = 5\n"):
            with self.assertRaisesRegex(ValueError, "reordered settings"):
                tag_dm(old.encode(), incomplete.encode())

    def test_opposite_order_in_another_type_is_not_a_swap(self):
        existing = "/datum/one\n\tx = 2 // @mod ADD - x\n\ty = 3 // @mod ADD - y\n\n/datum/two\n"
        self.check(existing, existing + "\ty = 4\n\tx = 5\n",
                   existing + "\t// @mod ADD START\n\ty = 4\n\tx = 5\n\t// @mod ADD END\n")

    def test_equal_counts_do_not_imply_independent_edits(self):
        for old, staged in (
            ("x = 1\ny = 2\n", "a = 3\nb = 4\n"),
            ("x = 1\ny = 2\n", "y = 3\nx = 4\n"),
            ("x = 1\nx = 2\n", "x = 3\nx = 4\n"),
            ("x = 1\ny = 2\n", "x = 3\n\ty = 4\n"),
            ("if(foo)\n\treturn 1\n", "if(bar)\n\treturn 2\n"),
            ("x = list(\n\ty = 2,\n)\n", "x = pick(\n\ty = 4,\n)\n"),
            ("x = 1,\ny = 2,\n", "x = 3,\ny = 4,\n"),
            ("data[i] = 1\ndata[j] = 2\n", "data[i] = 3\ndata[j] = 4\n"),
            ("#define A(x) 1\n#define B(x) 2\n", "#define A(x) 3\n#define B(x) 4\n"),
            ("x = f()\ny = g()\n", "x = a()\ny = b()\n"),
        ):
            with self.subTest(staged=staged):
                tagged = tag_dm(old.encode(), staged.encode())
                self.assertIn(b"/* // @mod REMOVE START", tagged)
                self.assertIn(b"// @mod ADD START", tagged)
                self.assertNotIn(b"@mod WAS", tagged)
                self.assertEqual(tag_dm(old.encode(), tagged), tagged)
        manual = "a() // @mod WAS: x()\nb() // @mod WAS: y()\n"
        self.check("x()\ny()\n", manual, manual)

    def test_blocks_keep_source_and_indentation(self):
        self.check("a\n", "a\n\tif(a)\n\t\tb\n", "a\n\t// @mod ADD START\n"
                   "\tif(a)\n\t\tb\n\t// @mod ADD END\n")
        self.check("a\n\tb\n", "a\n",
                   "a\n\t/* // @mod REMOVE START\n\tb\n\t*/ // @mod REMOVE END\n")
        self.check("\tx\n\t\ty // upstream\n", "\tz\n",
                   "\t/* // @mod REMOVE START\n\tx\n\t\ty // upstream\n\t*/ // @mod REMOVE END\n"
                   "\t// @mod ADD START\n\tz\n\t// @mod ADD END\n")
        self.check("\told\n", "\t\tnew\n",
                   "\t\t/* // @mod REMOVE START\n\told\n\t\t*/ // @mod REMOVE END\n"
                   "\t\t// @mod ADD START\n\t\tnew\n\t\t// @mod ADD END\n")

    def test_removal_preserves_type_scope(self):
        head = "/datum/demo\n\tvar/base\n"
        tail = "\tvar/trailer\n"
        for old, new in (("\tvar/a\n// saved\n\tvar/b\n", "\tvar/c\n\tvar/d\n"),
                         ("\tvar/a\n\tvar/b\n", "\tvar/c\n// staged\n\tvar/d\n"),
                         ("\tvar/a\n/datum/old_demo\n\tvar/b\n", "\tvar/c\n/datum/new_demo\n\tvar/d\n"),
                         ("// deleted\n", ""), ("\n", "")):
            remove = "\t/* // @mod REMOVE START\n" + old + "\t*/ // @mod REMOVE END\n"
            add = "\t// @mod ADD START\n" + new + "\t// @mod ADD END\n" if new else ""
            self.check(head + old + tail, head + new + tail, head + remove + add + tail)

    def test_repeated_edits_keep_first_original_and_note(self):
        for suffix in ("// @mod WAS: original // note", "// @mod WAS - why: original",
                       "// @mod - issue: color - WAS: original // @mod WAS: upstream",
                       "// @mod ADD - explanation"):
            with self.subTest(suffix=suffix):
                old = f"\tone {suffix}\n"
                expected = f"\ttwo {suffix}\n"
                self.check(old, "\ttwo\n", expected)
                self.check(old, expected, expected)
        self.check("one // @mod WAS: original\n", "original\n", "original\n")
        self.check("one // @mod ADD\n", "", "")

    def test_restore_with_or_without_the_suffix(self):
        old = "\ttwo // @mod WAS - why: one // original\nx\n"
        self.check(old, "\tone // original // @mod WAS - why: one // original\nx\n",
                   "\tone // original\nx\n")
        self.check(old, "\tone // original // @mod WAS - why: one // original\ny\n",
                   "\tone // original\ny // @mod WAS: x\n")
        historical = "a // @mod WAS: a\n"
        self.check(historical + "x\n", historical + "y\n", historical + "y // @mod WAS: x\n")

    def test_blank_lines_are_reversible(self):
        self.check("x\n", "x\n\n", "x\n// @mod ADD START\n\n// @mod ADD END\n")
        self.check("x\n\n", "x\n", "x\n/* // @mod REMOVE START\n\n*/ // @mod REMOVE END\n")

    def test_keep_local_notes_on_repeated_additions(self):
        old = "a // @mod ADD - color\nb // @mod ADD - color\n"
        self.check(old, "c\nb // @mod ADD - color\n", "c // @mod ADD - color\nb // @mod ADD - color\n")
        self.check("a // @mod ADD - color\n", "b // @mod ADD\n", "b // @mod ADD - color\n")
        self.check("a // @mod WAS - why: x\n", "b // @mod WAS: x\n", "b // @mod WAS - why: x\n")

    def test_adjacent_edits_preserve_notes_pairwise(self):
        for old, expected in (
            ("x // @mod ADD - color\ny // @mod ADD - color\n",
             "a // @mod ADD - color\nb // @mod ADD - color\n"),
            ("x // @mod WAS - why: first\ny // @mod WAS - why: second\n",
             "a // @mod WAS - why: first\nb // @mod WAS - why: second\n"),
        ):
            self.check(old, expected.replace(" - color", "").replace(" - why", ""), expected)
            self.check(old, "a\nb\n", expected)
        with self.assertRaisesRegex(ValueError, "explanation"):
            tag_dm(b"x // @mod ADD - one\ny // @mod ADD - two\n", b"z // @mod ADD\n")

    def test_expand_or_remove_an_edit(self):
        saved = "/* // @mod REMOVE START - why\noriginal\n*/ // @mod REMOVE END\n"
        added = "// @mod ADD START\nx\ny\n// @mod ADD END\n"
        self.check("a // @mod WAS - why: original\n", "x\ny\n", saved + added)
        self.check("a // @mod WAS - why: original\nb\n", "b\n", saved + "b\n")
        self.check("a // @mod ADD - why\n", "x\ny\n",
                   "// @mod ADD START - why\nx\ny\n// @mod ADD END\n")

    def test_one_change_between_identical_lines(self):
        prefix, suffix = "\tfoo()\n" * 5, "\tfoo()\n" * 9
        self.check(prefix + "\tfoo()\n" + suffix, prefix + "\tbar()\n" + suffix,
                   prefix + "\tbar() // @mod WAS: foo()\n" + suffix)

    def test_duplicate_removals_are_idempotent(self):
        removed = "/* // @mod REMOVE START\nx\n*/ // @mod REMOVE END\n"
        self.check("x\n" + removed, removed, removed + removed)
        self.check("x\n" + removed, "z\nq\n" + removed,
                   removed + "// @mod ADD START\nz\nq\n// @mod ADD END\n" + removed)

    def test_manual_single_line_removal_must_match(self):
        for old, removed in (
            ("var/old = TRUE\n", "// var/old = TRUE // @mod REMOVE\n"),
            ("\tfoo // note\n", "\t// foo // note // @mod REMOVE - why\n"),
            ("\tfoo\n", "\t//foo // @mod REMOVE\n"),
        ):
            self.check(old, removed, removed)
            self.check(removed, old, old)
        with self.assertRaisesRegex(ValueError, "line 1"):
            tag_dm(b"\tfoo\n", b"// foo // @mod REMOVE\n")

    def test_repeated_markers_with_notes(self):
        removed = "/* // @mod REMOVE START\ny\n*/ // @mod REMOVE END\n"
        extra = "x // @mod ADD - color\n"
        self.check("y\n" + removed, removed + extra, removed + removed + extra)
        with self.assertRaisesRegex(ValueError, "ambiguously"):
            tag_dm(b"x // @mod ADD\nx // @mod ADD - color\n", b"x\nx // @mod ADD\n")

    def test_removal_allows_nested_comments_but_never_exposes_code(self):
        def remove(text):
            return "/* // @mod REMOVE START\n" + text + "*/ // @mod REMOVE END\n"

        old = "/**\n * Documentation /* nested */\n */\ncall()\n"
        self.check(old, remove(old), remove(old))
        for unsafe in ("// */\nexposed()\n// /*\n", "// */ exposed() /*\n", "// /*\n"):
            with self.subTest(unsafe=unsafe), self.assertRaisesRegex(ValueError, "line 1"):
                tag_dm(unsafe.encode(), remove(unsafe).encode())

    def test_added_arguments_keep_the_call_optimizable(self):
        start = "\tbuilding_icon = get_bodyshape_icon(\n"
        end = "\t\tbase_icon = building_icon,\n\t)\n"
        args = "\t\tworn_state = t_state,\n\t\tsource_file = file2use,\n"
        self.check(start + end, start + args + end,
                   start + args.replace(",\n", ", // @mod ADD\n") + end)
        with self.assertRaisesRegex(ValueError, "line 2"):
            tag_dm((start + end).encode(), (start + "\n" + args + end).encode())

    def test_existing_add_block_and_adjacent_edit(self):
        added = "// @mod ADD START - color\none\ntwo\n// @mod ADD END\n"
        changed = added.replace("two", "three\nfour")
        self.check(added + "old\n", changed + "new\n", changed + "new // @mod WAS: old\n")
        self.check(added, changed, changed)
        self.check(added, changed.replace(" - color", ""), changed)
        self.check("zero\n", "zero\n" + added, "zero\n" + added)

    def test_unrelated_historical_comments(self):
        legacy = ("// @mod CHANGE START\nx\n// @mod CHANGE END\n"
                  "x // @mod CHANGE - original unavailable\n"
                  "// @mod REMOVE - code\n//foo // @mod REMOVE - reason\n"
                  "#define A \\\n\tx /* @mod ADD START */ \\\n\ty /* @mod ADD END */\n")
        legacy += "/* // @mod REMOVE START\n/* nested */\nx\n*/ // @mod REMOVE END\n"
        self.check(legacy + "old\n", legacy + "new\n", legacy + "new // @mod WAS: old\n")

    def test_comment_like_strings_are_not_tags(self):
        for line in ('x = "https://example.test/a"', 'x = "// @mod ADD"',
                     'x = "quoted \\" // @mod ADD"', "x = 'icons/a.dmi'"):
            with self.subTest(line=line):
                self.check("a\n", line + "\n", line + " // @mod WAS: a\n")

    def test_manually_tagged_whole_macro_and_unrelated_quoted_text(self):
        old = "#define F \\\n\t1\n"
        new = ("/* // @mod REMOVE START\n" + old + "*/ // @mod REMOVE END\n"
               "// @mod ADD START\n#define F \\\n\t2\n// @mod ADD END\n")
        self.check(old, new, new)
        context = ('x = {"\n*\\"}\n// @mod ADD START\n"}\n'
                   'x = "[pick("a // @mod ADD", "b")]"\n')
        context += "x = @(END)literal (text)\n// @mod ADD START\nEND\n"
        self.check(context + "a\n", context + "b\n", context + "b // @mod WAS: a\n")

    def test_reject_unsafe_edits(self):
        for prefix, end in (("x = @(END) (text)\n", "END\n"), ("/*\n", "*/\n"), ("/* /* inner */\n", "*/\n"), ('x = {"\n', '"}\n'), ('x = @{"\n', '"}\n'),
                            ("#define F \\\n", ""), ("#define F \\\n", " \\\n\treturn\n")):
            with self.subTest(prefix=prefix, end=end), self.assertRaisesRegex(ValueError, "line 2"):
                tag_dm((prefix + "old" + end).encode(), (prefix + "new" + end).encode())
        with self.assertRaisesRegex(ValueError, "line 1"):
            tag_dm(b'x = "*/"\ny\n', b'z\n')

    def test_reject_damaged_or_ambiguous_markers(self):
        saved = b"/* // @mod REMOVE START\nold\n*/ // @mod REMOVE END\n"
        for before, staged in (
            (b"a // @mod WAS: old\n", b"b // @mod WAS: newer\n"),
            (saved, saved.replace(b"old", b"new")),
            (b"a // @mod WAS - why */: old\n", b"b\nc\n"),
            (b"old\n", saved.replace(b"START", b"START - why */")),
            (b"old\n", b"new // @mod ADD\n"),
            (b"", b"// @mod ADD START\nx\n"),
            (b"", b"// @mod ADD END\n"),
            (b"", b"x // @mod ADD START\ny\nz // @mod ADD END\n"),
            (b"// x // @mod REMOVE - why\n", b"// y // @mod REMOVE - why\n"),
            (b"// @mod ADD START\nx // @mod ADD - why\n// @mod ADD END\n",
             b"// @mod ADD START\ny\n// @mod ADD END\n"),
            (b"", b"x // @mod WAS:\n"),
            (b"", b"x // @mod AD\n"),
            (b"", b"x // @mod ADD - why // @mod REMOVE\n"),
            (b"", b"// @mod ADD START - why // @mod REMOVE\nx\n// @mod ADD END\n"),
            (b"", b"// @mod ADD START\nx\n// @mod ADD END - why // @mod ADD\n"),
            (b"", b"x // NOVA EDIT ADDITION\n"),
            (b"", b"// @mod ADD START\nx // @mod ADD\n// @mod ADD END\n"),
            (b"a // @mod WAS: old\nb\n", b"x\ny\n"),
        ):
            with self.subTest(staged=staged), self.assertRaisesRegex(ValueError, "line [0-9]+"):
                tag_dm(before, staged)

    def test_reject_non_text(self):
        for staged in (b"a\x00b", b"\xff\n", b"a\r\nb\n"):
            with self.subTest(staged=staged), self.assertRaisesRegex(ValueError, "line [0-9]+"):
                tag_dm(b"", staged)


if __name__ == "__main__":
    unittest.main()
