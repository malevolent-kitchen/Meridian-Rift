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
        self.check("a\n", "a\n\tb\n", "a\n\tb // @mod ADDITION\n")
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
            ("x = 2 // @mod ADDITION - x note\ny = 3 // @mod WAS - y note: y = 2\n", "y = 4\nx = 5\n"),
            ("#define A 2 // @mod WAS: #define A 1\n#define B 3 // @mod WAS: #define B 2\n",
             "#define B 4\n#define A 5\n"),
        ):
            with self.subTest(staged=staged), self.assertRaisesRegex(ValueError, "boundaries"):
                tag_dm(old.encode(), staged.encode())

    def test_scoped_reorders_keep_explanations_attached(self):
        old = 'x = 1 // @mod ADDITION - first\ny = 2 // @mod ADDITION - second\n'
        for extra in ('', 'z = 3 // @mod ADDITION - third\n'):
            other = '/datum/other\ny = 2\nx = 1\n'
            before = old + extra + other
            moved = 'y = 1 // @mod ADDITION - first\n'
            moved += 'z = 2 // @mod ADDITION - second\nx = 3 // @mod ADDITION - third\n' if extra else 'x = 2 // @mod ADDITION - second\n'
            with self.assertRaisesRegex(ValueError, "reordered settings"):
                tag_dm(before.encode(), (moved + other).encode())

    def test_partial_swap_keeps_notes_with_their_settings(self):
        old = "x = 2 // @mod ADDITION - x note\ny = 3 // @mod ADDITION - y note\n"
        moved = "y = 4 // @mod ADDITION - y note\nx = 5 // @mod ADDITION - x note\n"
        self.check(old, moved, moved)
        for incomplete in ("y = 4\nx = 5 // @mod ADDITION - x note\n",
                           "y = 4 // @mod ADDITION - x note\nx = 5\n"):
            with self.assertRaisesRegex(ValueError, "reordered settings"):
                tag_dm(old.encode(), incomplete.encode())

    def test_moving_a_setting_past_an_existing_tag_is_repeatable(self):
        tagged = "x = 2 // @mod WAS - x note: x = 1\n"
        self.check(tagged + "y = 2\n", "y = 2\n" + tagged,
                   "y = 2 // @mod ADDITION\n" + tagged +
                   "/* // @mod REMOVAL START\ny = 2\n*/ // @mod REMOVAL END\n")

    def test_opposite_order_in_another_type_is_not_a_swap(self):
        existing = "/datum/one\n\tx = 2 // @mod ADDITION - x\n\ty = 3 // @mod ADDITION - y\n\n/datum/two\n"
        self.check(existing, existing + "\ty = 4\n\tx = 5\n",
                   existing + "\t// @mod ADDITION START\n\ty = 4\n\tx = 5\n\t// @mod ADDITION END\n")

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
                self.assertIn(b"/* // @mod REMOVAL START", tagged)
                self.assertIn(b"// @mod ADDITION START", tagged)
                self.assertNotIn(b"@mod WAS", tagged)
                self.assertEqual(tag_dm(old.encode(), tagged), tagged)
        manual = "a() // @mod WAS: x()\nb() // @mod WAS: y()\n"
        self.check("x()\ny()\n", manual, manual)

    def test_blocks_keep_source_and_indentation(self):
        self.check("a\n", "a\n\tif(a)\n\t\tb\n", "a\n\t// @mod ADDITION START\n"
                   "\tif(a)\n\t\tb\n\t// @mod ADDITION END\n")
        self.check("a\n\tb\n", "a\n",
                   "a\n\t/* // @mod REMOVAL START\n\tb\n\t*/ // @mod REMOVAL END\n")
        self.check("\tx\n\t\ty // upstream\n", "\tz\n",
                   "\t/* // @mod REMOVAL START\n\tx\n\t\ty // upstream\n\t*/ // @mod REMOVAL END\n"
                   "\t// @mod ADDITION START\n\tz\n\t// @mod ADDITION END\n")
        self.check("\told\n", "\t\tnew\n",
                   "\t\t/* // @mod REMOVAL START\n\told\n\t\t*/ // @mod REMOVAL END\n"
                   "\t\t// @mod ADDITION START\n\t\tnew\n\t\t// @mod ADDITION END\n")

    def test_removal_preserves_type_scope(self):
        head = "/datum/demo\n\tvar/base\n"
        tail = "\tvar/trailer\n"
        for old, new in (("\tvar/a\n// saved\n\tvar/b\n", "\tvar/c\n\tvar/d\n"),
                         ("\tvar/a\n\tvar/b\n", "\tvar/c\n// staged\n\tvar/d\n"),
                         ("\tvar/a\n/datum/old_demo\n\tvar/b\n", "\tvar/c\n/datum/new_demo\n\tvar/d\n"),
                         ("// deleted\n", ""), ("\n", "")):
            remove = "\t/* // @mod REMOVAL START\n" + old + "\t*/ // @mod REMOVAL END\n"
            add = "\t// @mod ADDITION START\n" + new + "\t// @mod ADDITION END\n" if new else ""
            self.check(head + old + tail, head + new + tail, head + remove + add + tail)

    def test_repeated_edits_keep_first_original_and_note(self):
        for suffix in ("// @mod WAS: original // note", "// @mod WAS - why: original",
                       "// @mod - issue: color - WAS: original // @mod WAS: upstream",
                       "// @mod ADDITION - explanation"):
            with self.subTest(suffix=suffix):
                old = f"\tone {suffix}\n"
                expected = f"\ttwo {suffix}\n"
                self.check(old, "\ttwo\n", expected)
                self.check(old, expected, expected)
        self.check("one // @mod WAS: original\n", "original\n", "original\n")
        self.check("one // @mod ADDITION\n", "", "")

    def test_restore_with_or_without_the_suffix(self):
        old = "\ttwo // @mod WAS - why: one // original\nx\n"
        self.check(old, "\tone // original // @mod WAS - why: one // original\nx\n",
                   "\tone // original\nx\n")
        self.check(old, "\tone // original // @mod WAS - why: one // original\ny\n",
                   "\tone // original\ny // @mod WAS: x\n")
        historical = "a // @mod WAS: a\n"
        self.check(historical + "x\n", historical + "y\n", historical + "y // @mod WAS: x\n")

    def test_blank_lines_are_reversible(self):
        self.check("x\n", "x\n\n", "x\n// @mod ADDITION START\n\n// @mod ADDITION END\n")
        self.check("x\n\n", "x\n", "x\n/* // @mod REMOVAL START\n\n*/ // @mod REMOVAL END\n")

    def test_editor_trim_is_kept_without_tagging_unchanged_lines(self):
        self.check("x = 1 \ny = 1\n", "x = 1\ny = 1\n", "x = 1\ny = 1\n")
        self.check("q() \n\t\nr() \n", "q()\n\ns()\n", "q()\n\ns() // @mod WAS: r()\n")
        self.check("\n\t\nx = 1\n", "\n\nx = 2\n", "\n\nx = 2 // @mod WAS: x = 1\n")
        self.check("a\nx\t \n", "a\n", "a\n/* // @mod REMOVAL START\nx\n*/ // @mod REMOVAL END\n")
        self.check("x = 1\n", "x = 1 \n", "x = 1 \n")

    def test_editor_trim_in_an_existing_original(self):
        for saved in ("x // @mod WAS: y \n", "x // @mod WAS: x \n",
                      "/* // @mod REMOVAL START\n\t\n*/ // @mod REMOVAL END\n"):
            clean = saved.replace(" \n", "\n").replace("\t\n", "\n")
            for count in (1, 2):
                self.check(saved * count + "old()\n", clean * count + "new()\n",
                           clean * count + "new() // @mod WAS: old()\n")

    def test_trailing_spaces_inside_multiline_text_are_part_of_the_value(self):
        for old in ('x = {"one \n\ttwo"}\n', 'x = @{"\n\t \nend"}\n', 'x = @(STOP)a \nendSTOP\n'):
            with self.subTest(old=old):
                new = old.replace(" \n", "\n")
                saved = "/* // @mod REMOVAL START\n" + old + "*/ // @mod REMOVAL END\n"
                added = "// @mod ADDITION START\n" + new + "// @mod ADDITION END\n"
                self.check(old, new, saved + added)
                with self.assertRaisesRegex(ValueError, "saved original"):
                    tag_dm(saved.encode(), saved.replace(old, new).encode())

    def test_keep_local_notes_on_repeated_additions(self):
        old = "a // @mod ADDITION - color\nb // @mod ADDITION - color\n"
        self.check(old, "c\nb // @mod ADDITION - color\n", "c // @mod ADDITION - color\nb // @mod ADDITION - color\n")
        self.check("a // @mod ADDITION - color\n", "b // @mod ADDITION\n", "b // @mod ADDITION - color\n")
        self.check("a // @mod WAS - why: x\n", "b // @mod WAS: x\n", "b // @mod WAS - why: x\n")

    def test_adjacent_edits_preserve_notes_pairwise(self):
        for old, expected in (
            ("x // @mod ADDITION - color\ny // @mod ADDITION - color\n",
             "a // @mod ADDITION - color\nb // @mod ADDITION - color\n"),
            ("x // @mod WAS - why: first\ny // @mod WAS - why: second\n",
             "a // @mod WAS - why: first\nb // @mod WAS - why: second\n"),
        ):
            self.check(old, expected.replace(" - color", "").replace(" - why", ""), expected)
            self.check(old, "a\nb\n", expected)
        with self.assertRaisesRegex(ValueError, "explanation"):
            tag_dm(b"x // @mod ADDITION - one\ny // @mod ADDITION - two\n", b"z // @mod ADDITION\n")

    def test_expand_or_remove_an_edit(self):
        saved = "/* // @mod REMOVAL START - why\noriginal\n*/ // @mod REMOVAL END\n"
        added = "// @mod ADDITION START\nx\ny\n// @mod ADDITION END\n"
        self.check("a // @mod WAS - why: original\n", "x\ny\n", saved + added)
        self.check("a // @mod WAS - why: original\nb\n", "b\n", saved + "b\n")
        self.check("a // @mod ADDITION - why\n", "x\ny\n",
                   "// @mod ADDITION START - why\nx\ny\n// @mod ADDITION END\n")

    def test_one_change_between_identical_lines(self):
        prefix, suffix = "\tfoo()\n" * 5, "\tfoo()\n" * 9
        self.check(prefix + "\tfoo()\n" + suffix, prefix + "\tbar()\n" + suffix,
                   prefix + "\tbar() // @mod WAS: foo()\n" + suffix)

    def test_duplicate_removals_are_idempotent(self):
        removed = "/* // @mod REMOVAL START\nx\n*/ // @mod REMOVAL END\n"
        self.check("x\n" + removed, removed, removed + removed)
        self.check("x\n" + removed, "z\nq\n" + removed,
                   removed + "// @mod ADDITION START\nz\nq\n// @mod ADDITION END\n" + removed)

    def test_manual_single_line_removal_must_match(self):
        for old, removed in (
            ("var/old = TRUE\n", "// var/old = TRUE // @mod REMOVAL\n"),
            ("\tfoo // note\n", "\t// foo // note // @mod REMOVAL - why\n"),
            ("\tfoo\n", "\t//foo // @mod REMOVAL\n"),
        ):
            self.check(old, removed, removed)
            self.check(removed, old, old)
        with self.assertRaisesRegex(ValueError, "line 1"):
            tag_dm(b"\tfoo\n", b"// foo // @mod REMOVAL\n")

    def test_repeated_markers_with_notes(self):
        removed = "/* // @mod REMOVAL START\ny\n*/ // @mod REMOVAL END\n"
        extra = "x // @mod ADDITION - color\n"
        self.check("y\n" + removed, removed + extra, removed + removed + extra)
        with self.assertRaisesRegex(ValueError, "ambiguously"):
            tag_dm(b"x // @mod ADDITION\nx // @mod ADDITION - color\n", b"x\nx // @mod ADDITION\n")

    def test_documented_proc_is_tagged_as_one_addition(self):
        old = "/proc/existing()\n\treturn\n"
        proc = "/**\n * Return a value.\n */\n/proc/example()\n\treturn 1\n"
        tagged = old + "// @mod ADDITION START\n\n" + proc + "// @mod ADDITION END\n"
        self.check(old, old + "\n" + proc, tagged)
        changed = tagged.replace("a value", "one")
        self.check(tagged, changed, changed)
        self.check(tagged, old, old)

    def test_edit_or_remove_a_whole_doc_comment(self):
        tail = "\tvar/example\n"
        for doc in ("/**\n * Old docs\n */\n", "/*\nOld docs*/\n", "/* /* inner */\nOld docs*/\n",
                    "/**\n * Old docs /*\n * nested // @mod ADDITION END\n */\n */\n"):
            with self.subTest(doc=doc):
                old = "\t" + doc.replace("\n", "\n\t").removesuffix("\t")
                new = old.replace("Old", "New")
                removed = "\t/* // @mod REMOVAL START\n" + old + "\t*/ // @mod REMOVAL END\n"
                added = "\t// @mod ADDITION START\n" + new + "\t// @mod ADDITION END\n"
                self.check(old + tail, new + tail, removed + added + tail)
                self.check(old + tail, tail, removed + tail)
                self.check(removed + added + tail, old + tail, old + tail)

    def test_single_line_block_comments(self):
        self.check("", "/** About this proc */\n", "/** About this proc */ // @mod ADDITION\n")
        for line in ("/** Old docs */", "var/x = 1 /* Old /* inner */ docs */", "foo(Old, /* silent = */ TRUE)"):
            old, new = line + "\n", line.replace("Old", "New")
            self.check(old, new + "\n", new + " // @mod WAS: " + old)

    def test_comment_closing_beside_live_code(self):
        for last in ("*/ // Original code", "*/ exposed() /* note */"):
            old = "/*\nold\n" + last + "\n"
            new = old.replace("old", "new")
            self.check(old, new,
                       "/* // @mod REMOVAL START\n" + old + "*/ // @mod REMOVAL END\n"
                       "// @mod ADDITION START\n" + new + "// @mod ADDITION END\n")

    def test_manual_addition_includes_only_new_blank_lines(self):
        head = "/proc/existing()\n\treturn\n"
        start = "// @mod ADDITION START - docs\n"
        body = "/** New proc */\n/proc/example()\n\treturn 1\n// @mod ADDITION END\n"
        for existing in ("", "\n"):
            before = head + existing
            self.check(before, before + "\n\t\n" + start + body, before + start + "\n\t\n" + body)
            self.check(before, before + start + body, before + start + body)
            self.check(before, before + "\n" + start + body + "\n",
                       before + start + "\n" + body.replace("// @mod ADDITION END", "\n// @mod ADDITION END"))
        with self.assertRaisesRegex(ValueError, "line 3: new code outside the @mod tag"):
            tag_dm(head.encode(), (head + "other()\n" + start + body).encode())

    def test_errors_say_what_to_fix(self):
        for old, staged, message in (
            ("a\nb\n", "a\nx // @mod ADDITION\n\nb\n", "line 3: new blank line outside the @mod tag. Delete it"),
            ("a\nb\n", "a\nx // @mod WAS: y\n", "line 2: the saved original in this @mod tag isn't what upstream has"),
            ("a\nb\nc\n", "a\nx // @mod ADDITION\nc\n", "line 2: upstream code was changed or removed here"),
        ):
            with self.subTest(staged=staged), self.assertRaisesRegex(ValueError, message):
                tag_dm(old.encode(), staged.encode())

    def test_removal_allows_nested_comments_but_never_exposes_code(self):
        def remove(text):
            return "/* // @mod REMOVAL START\n" + text + "*/ // @mod REMOVAL END\n"

        old = "/**\n * Documentation /* nested */\n */\ncall()\n"
        self.check(old, remove(old), remove(old))
        for unsafe in ("// */\nexposed()\n// /*\n", "// */ exposed() /*\n", "// /*\n"):
            with self.subTest(unsafe=unsafe):
                for staged in (b"", remove(unsafe).encode()):
                    with self.assertRaisesRegex(ValueError, "line 1"):
                        tag_dm(unsafe.encode(), staged)

    def test_added_arguments_keep_the_call_optimizable(self):
        start = "\tbuilding_icon = get_bodyshape_icon(\n"
        end = "\t\tbase_icon = building_icon,\n\t)\n"
        args = "\t\tworn_state = t_state,\n\t\tsource_file = file2use,\n"
        self.check(start + end, start + args + end,
                   start + args.replace(",\n", ", // @mod ADDITION\n") + end)
        with self.assertRaisesRegex(ValueError, "line 2"):
            tag_dm((start + end).encode(), (start + "\n" + args + end).encode())

    def test_existing_add_block_and_adjacent_edit(self):
        added = "// @mod ADDITION START - color\none\ntwo\n// @mod ADDITION END\n"
        changed = added.replace("two", "three\nfour")
        self.check(added + "old\n", changed + "new\n", changed + "new // @mod WAS: old\n")
        self.check(added, changed, changed)
        self.check(added, changed.replace(" - color", ""), changed)
        self.check("zero\n", "zero\n" + added, "zero\n" + added)

    def test_unrelated_historical_comments(self):
        legacy = ("// @mod CHANGE START\nx\n// @mod CHANGE END\n"
                  "x // @mod CHANGE - original unavailable\n"
                  "// @mod REMOVAL - code\n//foo // @mod REMOVAL - reason\n"
                  "#define A \\\n\tx /* @mod ADDITION START */ \\\n\ty /* @mod ADDITION END */\n")
        legacy += "/* // @mod REMOVAL START\n/* nested */\nx\n*/ // @mod REMOVAL END\n"
        self.check(legacy + "old\n", legacy + "new\n", legacy + "new // @mod WAS: old\n")

    def test_comment_like_strings_are_not_tags(self):
        for line in ('x = "https://example.test/a"', 'x = "// @mod ADDITION"',
                     'x = "quoted \\" // @mod ADDITION"', "x = 'icons/a.dmi'"):
            with self.subTest(line=line):
                self.check("a\n", line + "\n", line + " // @mod WAS: a\n")

    def test_wrapped_description_is_one_edit(self):
        old = '\tdesc = "Old name. \\\n\t\tOld description."\n'
        new = '\tdesc = "New name. \\\n\t\t\tNew description."\n'
        saved = ' /* @mod WAS: desc = "Old name. \\\n\t\tOld description." */\n'
        tagged = new[:-1] + saved
        self.check(old, new, tagged)
        self.check(old, new.replace("New name", "Old name"), tagged.replace("New name", "Old name"))
        self.check(tagged, new.replace("New", "Next"), tagged.replace("New", "Next"))
        self.check(tagged, old[:-1] + saved, old)
        self.check(old, '\tdesc = "Short."\n', '\tdesc = "Short."' + saved)
        self.check(old, new + '\tname = "item"\n',
                   '\t/* // @mod REMOVAL START\n' + old + '\t*/ // @mod REMOVAL END\n'
                   '\t// @mod ADDITION START\n' + new + '\tname = "item"\n\t// @mod ADDITION END\n')

    def test_wrapped_description_beside_an_independent_assignment(self):
        old = 'desc = "old \\\n\ttext"\n'
        new = 'desc = "new \\\n\ttext"\n'
        desc = new[:-1] + " /* @mod WAS: " + old[:-1] + " */\n"
        note = ' // @mod WAS - Role: name = "a"\n'
        self.check('name = "x"' + note + old, 'name = "y"\n' + new, 'name = "y"' + note + desc)
        self.check('name = "a"\n' + old, 'name = "b"\n' + new,
                   'name = "b" // @mod WAS: name = "a"\n' + desc)

        self.check('name = "a"\n' + old, 'name = "b"\n' + desc,
                   'name = "b" // @mod WAS: name = "a"\n' + desc)

    def test_semicolon_inside_a_wrapped_description(self):
        old = 'desc = "first; \\\n\tsecond"'
        new = old.replace('second', 'last')
        self.check(old, new, new + ' /* @mod WAS: ' + old + ' */')

    def test_incomplete_wrapped_call_is_not_one_statement(self):
        for head in ('call( \\\n', 'call(1) \\\n'):
            old, new = head + '    nested(1)\n', head + '    nested(2)\n'
            self.check(old, new, head + '    nested(2) /* @mod WAS: nested(1) */\n')

    def test_wrapped_calls_and_legacy_final_fragment(self):
        old = 'call("old \\\n\ttext")'
        new = 'call("new \\\n\ttext")'
        self.check(old, new, new + " /* @mod WAS: " + old + " */")
        self.check('call(1) // upstream', 'call(2, \\\n\t3)',
                   'call(2, \\\n\t3) // @mod WAS: call(1) // upstream')
        before = 'desc = "a \\\n\tone"'
        tagged = 'desc = "a \\\n\ttwo" // @mod WAS: one"'
        self.check(before, tagged, tagged)
        self.check(tagged, 'desc = "b \\\n\ttwo"', 'desc = "b \\\n\ttwo" /* @mod WAS: ' + before + ' */')

    def test_continued_define_and_list_body(self):
        for head in ("#define F(x) list( \\\n", "\tvar/list/items = list( \\\n"):
            end = "\t)\n"
            old, new = "\tfirst, \\\n", "\tsecond, \\\n"
            with self.subTest(head=head):
                self.check(head + end, head + new + end, head + "\tsecond, /* @mod ADDITION */ \\\n" + end)
                self.check(head + old + end, head + new + end,
                           head + "\tsecond, /* @mod WAS: first, \\ */ \\\n" + end)
                removed = head + "\t/* @mod REMOVAL: first, \\ */ \\\n" + end
                self.check(head + old + end, head + end, removed)
                self.check(removed, head + old + end, head + old + end)

    def test_continued_header_final_line_and_spacing(self):
        self.check("#define F \\\n\t1", "#define F \\\n\t2", "#define F \\\n\t2 /* @mod WAS: 1 */")
        self.check("#define F \\\n\t1 + \\\n\t2\n", "#define G \\\n\t3 + \\\n\t2\n",
                   "#define G /* @mod WAS: #define F \\ */ \\\n\t3 + /* @mod WAS: 1 + \\ */ \\\n\t2\n")
        self.check("\ufeff#define X list(\\\r\n\ta,\\\r\n)\r\n", "\ufeff#define X list(\\\r\n\tb,\\\r\n)\r\n",
                   "\ufeff#define X list(\\\r\n\tb, /* @mod WAS: a,\\ */\\\r\n)\r\n")

    def test_continued_original_and_notes_survive_edits(self):
        head, end = "#define F \\\n", "\t0\n"
        for label in ("ADDITION - color", "WAS - color: 1 + \\", "WAS - color: 1 +"):
            previous = head + f"\t2 + /* @mod {label} */ \\\n" + end
            expected = previous.replace("2 +", "3 +")
            self.check(previous, head + "\t3 + \\\n" + end, expected)
            self.check(previous, expected.replace(" - color", ""), expected)
            if label.startswith("WAS"):
                self.check(previous, previous.replace("2 +", "1 +"), head + "\t1 + \\\n" + end)
                self.check(previous, head + end, head + "\t/* @mod REMOVAL - color: 1 + \\ */ \\\n" + end)
            else:
                self.check(previous, head + end, head + end)

    def test_continued_multiline_replacement_and_existing_block(self):
        head, end = "#define F \\\n", "\t0\n"
        old = "\t1 + \\\n\t2 + \\\n"
        new = "\t3 + \\\n\t4 + \\\n\t5 + \\\n"
        removed = "\t/* @mod REMOVAL: 1 + \\ */ \\\n\t/* @mod REMOVAL: 2 + \\ */ \\\n"
        added = "\t3 + /* @mod ADDITION START */ \\\n\t4 + \\\n\t5 + /* @mod ADDITION END */ \\\n"
        self.check(head + end, head + new + end, head + added + end)
        self.check(head + old + end, head + end, head + removed + end)
        self.check(head + old + end, head + new + end, head + removed + added + end)
        explained = head + added.replace("START", "START - why") + end
        edited = explained.replace("4 +", "6 +")
        self.check(explained, edited, edited)
        self.check(explained, edited.replace(" - why", ""), edited)

    def test_whole_continued_definition_uses_outer_blocks(self):
        old = "#define F \\\n\t1\n"
        new = "#define G \\\n\t2\n"
        removed = "/* // @mod REMOVAL START\n" + old + "*/ // @mod REMOVAL END\n"
        added = "// @mod ADDITION START\n" + new + "// @mod ADDITION END\n"
        self.check("", new, added)
        self.check(old + "next\n", "next\n", removed + "next\n")
        self.check(old, new, removed + added)
        self.check(added, added.replace("2", "3"), added.replace("2", "3"))

    def test_continued_final_line_can_expand(self):
        head = "#define F \\\n"
        self.check(head + "\t1\n", head + "\t2 + \\\n\t3\n",
                   head + "\t/* @mod REMOVAL: 1 */ \\\n"
                   "\t2 + /* @mod ADDITION START */ \\\n\t3 /* @mod ADDITION END */\n")

    def test_existing_final_line_comment_keeps_its_original(self):
        head = "#define F \\\n"
        old = head + "2 // @mod WAS: 1\n"
        self.check(old, head + "3\n", head + "3 // @mod WAS: 1\n")

        noted = head + "2 // @mod - Foo: Bar - WAS: 1\n"
        self.check(noted, head + "3\n", noted.replace("2 //", "3 //"))

    def test_macro_comment_cannot_hide_a_block_terminator(self):
        head = "#define F \\\n"
        for note in ("// @mod WAS: 1 // upstream", "// @mod WAS - why // detail: 1"):
            old = head + "2 " + note
            self.check(old, head + "3", head + "3 " + note)
            with self.assertRaisesRegex(ValueError, "comment inside"):
                tag_dm(old.encode(), (head + "3 + \\\n4").encode())

    def test_manual_tags_must_preserve_continuation_boundaries(self):
        head = b"#define F \\\n"
        for before, after in (
            (b"1 + \\\n2\n", b"3 + /* @mod WAS: 1 + \\ */\n2\n"),
            (b"2\n", b"3 + /* @mod ADDITION */\n2\n"),
            (b"2\n", b"3 + /* @mod ADDITION START */ \\\n4 + /* @mod ADDITION END */\n2\n"),
            (b"1\nnext\n", b"/* @mod REMOVAL: 1 */ \\\nnext\n"),
        ):
            with self.subTest(after=after), self.assertRaisesRegex(ValueError, "continuation boundary"):
                tag_dm(head + before, head + after)

    def test_reject_unsafe_continuations(self):
        head, end = b"#define F \\\n", b"\t0\n"
        for bad in (
            b"x \\ // @mod ADDITION\n", b"x // @mod ADDITION \\\n", b"x \\ /* @mod ADDITION */\n",
            b"x /* @mod ADD */ \\\n", b"x /* @mod ADDITION START */ \\\n", b"x /* @mod ADDITION END */ \\\n",
            b"x /* @mod ADDITION START */ \\\ny\nz /* @mod ADDITION END */ \\\n",
            b"x /* @mod ADDITION */ /* @mod ADDITION */ \\\n", b"x /* @mod REMOVAL: x \\ */ \\\n",
            b"x /* @mod WAS: 1 */ exposed() /* */ \\\n", b"x /* unrelated */ \\\n",
        ):
            with self.subTest(bad=bad), self.assertRaisesRegex(ValueError, "line [0-9]+"):
                tag_dm(head + end, head + bad + end)
        for before, after in (
            (b"", head), (head + end, head + b"\t1 \\\n"),
            (head + b'\t"*/" \\\n' + end, head + end),
            (head + b"\t1 + \\\n" + end, head + b"\t/* @mod REMOVAL: 2 + \\ */ \\\n" + end),
        ):
            with self.subTest(after=after), self.assertRaisesRegex(ValueError, "line [0-9]+"):
                tag_dm(before, after)

    def test_manually_tagged_whole_macro_and_unrelated_quoted_text(self):
        old = "#define F \\\n\t1\n"
        new = ("/* // @mod REMOVAL START\n" + old + "*/ // @mod REMOVAL END\n"
               "// @mod ADDITION START\n#define F \\\n\t2\n// @mod ADDITION END\n")
        self.check(old, new, new)
        context = ('x = {"\n*\\"}\n// @mod ADDITION START\n"}\n'
                   'x = "[pick("a // @mod ADDITION", "b")]"\n')
        context += "x = @(END)literal (text)\n// @mod ADDITION START\nEND\n"
        self.check(context + "a\n", context + "b\n", context + "b // @mod WAS: a\n")

    def test_multiline_strings_keep_tags_out_of_the_value(self):
        for old in ('x = @(STOP) (text)\noldSTOP\n', 'x = {"\nold"}\n', 'x = @{"\nold"}\n',
                    'x = {"\n\\"}\n[pick("a", "b")]\nold"}\n',
                    'x = {"\n/**\n * old\n */\n// @mod ADDITION END\n/* @mod WAS: text */"}\n'):
            with self.subTest(old=old):
                new = old.replace("old", "new")
                saved = "/* // @mod REMOVAL START\n" + old + "*/ // @mod REMOVAL END\n"
                added = "// @mod ADDITION START\n" + new + "// @mod ADDITION END\n"
                self.check("", new, added)
                self.check(old, new, saved + added)
                self.check(saved + added, old, old)
        self.check('x = {"old"}\n', 'x = {"new"}\n', 'x = {"new"} // @mod WAS: x = {"old"}\n')

    def test_diagnostic_apostrophes_do_not_hide_code(self):
        for prefix in ("#warn Hey brother, you're running in LAG MODE.\n", "\t#error Can't build\n"):
            self.check(prefix + "#define PRELOAD_RSC 1\n", prefix + "#define PRELOAD_RSC 0\n",
                       prefix + "#define PRELOAD_RSC 0 // @mod WAS: #define PRELOAD_RSC 1\n")

    def test_unbalanced_delimiters_in_a_saved_string(self):
        with self.assertRaisesRegex(ValueError, "line 1"):
            tag_dm(b'x = "*/"\ny\n', b'z\n')

    def test_mixed_or_unfinished_comments_stay_unsafe(self):
        for text in ("/**\n * old\n", "/* /*\n * old\n */\n", "/*\nold\n*/ // @mod ADDITION\n",
                     'x = {"first\nsecond\n', 'x = @(STOP)first\nsecond\n',
                     'x = {"first\nsecond"} // @mod WAS: other\n',
                     "/* @mod ADDITION */\n", "/* // @mod REMOVE START\nold\n*/\n",
                     "#define X \\\n/*\nold\n*/\n", "call(\n/**\n * old\n */\narg)\n"):
            before = b"call(\narg)\n" if text.startswith("call(") else b""
            with self.subTest(text=text), self.assertRaisesRegex(ValueError, "line [0-9]+"):
                tag_dm(before, text.encode())

    def test_short_truncated_and_mismatched_tags_are_invalid(self):
        for addition, removal in (("ADD", "REMOVE"), ("ADDITIO", "REMOVA")):
            for old, staged in (
                ("", f"x // @mod {addition}\n"),
                ("x\n", f"// x // @mod {removal}\n"),
                ("", f"// @mod {addition} START\nx\n// @mod ADDITION END\n"),
                ("", f"// @mod ADDITION START\nx\n// @mod {addition} END\n"),
                ("x\n", f"/* // @mod {removal} START\nx\n*/ // @mod REMOVAL END\n"),
                ("x\n", f"/* // @mod REMOVAL START\nx\n*/ // @mod {removal} END\n"),
            ):
                with self.subTest(staged=staged), self.assertRaisesRegex(ValueError, "line [0-9]+"):
                    tag_dm(old.encode(), staged.encode())

    def test_reject_damaged_or_ambiguous_markers(self):
        saved = b"/* // @mod REMOVAL START\nold\n*/ // @mod REMOVAL END\n"
        for before, staged in (
            (b"a // @mod WAS: old\n", b"b // @mod WAS: newer\n"),
            (saved, saved.replace(b"old", b"new")),
            (b"a // @mod WAS - why */: old\n", b"b\nc\n"),
            (b"old\n", saved.replace(b"START", b"START - why */")),
            (b"old\n", b"new // @mod ADDITION\n"),
            (b"", b"// @mod ADDITION START\nx\n"),
            (b"", b"// @mod ADDITION END\n"),
            (b"", b"// @mod ADDITION START\nx\n// @mod REMOVAL END\n"),
            (b"", b"x // @mod ADDITION START\ny\nz // @mod ADDITION END\n"),
            (b"// x // @mod REMOVAL - why\n", b"// y // @mod REMOVAL - why\n"),
            (b"// @mod ADDITION START\nx // @mod ADDITION - why\n// @mod ADDITION END\n",
             b"// @mod ADDITION START\ny\n// @mod ADDITION END\n"),
            (b"", b"x // @mod WAS:\n"),
            (b"", b"x // @mod AD\n"),
            (b"", b"x // @mod ADDITION - why // @mod REMOVAL\n"),
            (b"", b"// @mod ADDITION START - why // @mod REMOVAL\nx\n// @mod ADDITION END\n"),
            (b"", b"// @mod ADDITION START\nx\n// @mod ADDITION END - why // @mod ADDITION\n"),
            (b"", b"x // NOVA EDIT ADDITION\n"),
            (b"", b"// @mod ADDITION START\nx // @mod ADDITION\n// @mod ADDITION END\n"),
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
