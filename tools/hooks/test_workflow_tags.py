"""Workflow tagging preserves the lines consumed by GitHub Actions."""

from pathlib import Path
import unittest

import yaml

if __package__:
    from .workflow_tags import tag_workflow
else:
    from workflow_tags import tag_workflow


class WorkflowTests(unittest.TestCase):
    def check(self, before, staged, expected):
        before, staged, expected = (s.encode() for s in (before, staged, expected))
        tagged = tag_workflow(before, staged)
        self.assertEqual(tagged, expected)
        self.assertEqual(yaml.safe_load(tagged), yaml.safe_load(staged))
        self.assertEqual(tag_workflow(before, tagged), tagged)
        self.assertEqual(tag_workflow(tagged, tagged), tagged)

    def test_inline_changes(self):
        self.check("on: push\n", "on: push\nname: CI\n", "on: push\nname: CI # @mod ADDITION\n")
        self.check("jobs:\n  timeout: 1 # up\n", "jobs:\n  timeout: 2 # now\n",
                   "jobs:\n  timeout: 2 # now # @mod WAS: timeout: 1 # up\n")
        self.check("\ufeffon: push\r\nname: A", "\ufeffon: push\r\nname: Å",
                   "\ufeffon: push\r\nname: Å # @mod WAS: name: A")
        self.check("env:\n  A: 1\n  B: 2\n", "env:\n  A: 2\n  B: 3\n",
                   "env:\n  A: 2 # @mod WAS: A: 1\n  B: 3 # @mod WAS: B: 2\n")

    def test_saved_values_and_explanations_survive(self):
        for suffix in (" # @mod WAS - Deadline: timeout: 1 # upstream",
                       " # @mod - Deadline: CI - WAS: timeout: 1 # upstream",
                       " # @mod ADDITION - Deadline"):
            with self.subTest(suffix=suffix):
                old = "timeout: 2" + suffix
                new = "timeout: 3" + suffix
                self.check(old, new, new)
                self.check(old, "timeout: 3", new)
                bare = " # @mod WAS: timeout: 1 # upstream" if "WAS" in suffix else " # @mod ADDITION"
                self.check(old, "timeout: 3" + bare, new)
        self.check("timeout: 2 # @mod WAS - CI: timeout: 1", "timeout: 1", "timeout: 1")
        self.check("timeout: 2 # @mod WAS - CI: timeout: 1",
                   "timeout: 1 # @mod WAS - CI: timeout: 1", "timeout: 1")

    def test_reordered_keys_cannot_inherit_the_wrong_note(self):
        old = "a: 1 # @mod ADDITION - first\nb: 2 # @mod ADDITION - second\n"
        new = "b: 3 # @mod ADDITION - first\na: 4 # @mod ADDITION - second\n"
        with self.assertRaisesRegex(ValueError, r"^line 1: reordered"):
            tag_workflow(old.encode(), new.encode())

    def test_adjacent_steps_keep_individual_explanations(self):
        for first in ("ADDITION - sdk", "WAS - sdk: - run: up"):
            old = f"- run: foo # @mod {first}\n- run: bar # @mod ADDITION - clean\n"
            new = old.replace("foo", "new").replace("bar", "other").replace("clean", "build")
            self.check(old, new.replace(" - sdk", ""), new)

    def test_removal_preserves_source(self):
        self.check("name: A\non: push\n", "on: push\n",
                   "# @mod REMOVAL START\n# name: A\n# @mod REMOVAL END\non: push\n")
        self.check("name: Local # @mod ADDITION - CI\non: push\n", "on: push\n", "on: push\n")
        self.check("name: Local # @mod WAS - CI: name: Upstream\n", "",
                   "# @mod REMOVAL START - CI\n# name: Upstream\n# @mod REMOVAL END")
        self.check("name: A", "# name: A # @mod REMOVAL", "# name: A # @mod REMOVAL")

    def test_full_steps_and_continued_block_edits(self):
        before = "steps:\n  - name: Upstream\n    run: command\n"
        step = "  - name: Local\n    if: always()\n    run: different\n"
        tagged = ("steps:\n  # @mod REMOVAL START\n  # - name: Upstream\n  #   run: command\n"
                  "  # @mod REMOVAL END\n  # @mod ADDITION START\n" + step + "  # @mod ADDITION END\n")
        self.check(before, "steps:\n" + step, tagged)
        self.check(before, tagged, tagged)
        changed = tagged.replace("different", "again")
        self.check(tagged, changed, changed)
        explained = tagged.replace("ADDITION START", "ADDITION START - Local tests")
        self.check(explained, changed, changed.replace("ADDITION START", "ADDITION START - Local tests"))

    def test_scalar_bodies_are_never_annotated(self):
        for value in ("|\n    echo '# @mod ADDITION'\n    # @mod REMOVAL END\n    echo after\n",
                      ">-\n    first line\n    second # @mod WAS: text\n",
                      "|+\n    first line\n\n    second line\n\n",
                      '"first line\n    second # @mod ADDITION"\n',
                      "'first line\n    second # @mod ADDITION'\n",
                      "first line\n    second line\n"):
            with self.subTest(value=value):
                field = "  run: " + value
                start = "step:\n"
                end = "  shell: bash\n"
                add = "  # @mod ADDITION START\n" + field + "  # @mod ADDITION END\n"
                self.check(start + end, start + field + end, start + add + end)
                old = "  run: |\n    echo before\n\n    echo after\n"
                removal = ("  # @mod REMOVAL START\n  # run: |\n  #   echo before\n  #\n"
                           "  #   echo after\n  # @mod REMOVAL END\n")
                self.check(start + old + end, start + field + end, start + removal + add + end)

    def test_edit_inside_script_keeps_the_whole_field(self):
        before = "run: |\n  echo initial\n  # @mod ADDITION START\n"
        after = before.replace("initial", "changed")
        self.check(before, after, "# @mod REMOVAL START\n# run: |\n#   echo initial\n"
                   "#   # @mod ADDITION START\n# @mod REMOVAL END\n# @mod ADDITION START\n"
                   + after + "# @mod ADDITION END\n")
        labelled = before.replace("run: |", "run: | # @mod ADDITION - CI")
        changed = labelled.replace("initial", "changed")
        self.check(labelled, changed, changed)

    def test_eof_chomping_and_empty_scalar(self):
        self.check("name: A\n", "name: A\nrun: |\n", "name: A\nrun: | # @mod ADDITION\n")
        self.check("name: A\n", "name: A\nrun: |-\n  echo ok",
                   "name: A\n# @mod ADDITION START\nrun: |-\n  echo ok\n# @mod ADDITION END")
        with self.assertRaisesRegex(ValueError, r"^line 2: .*change workflow YAML"):
            tag_workflow(b"name: A\n", b"name: A\nrun: |\n  echo ok")

    def test_quoted_marker_text_and_yaml_syntax(self):
        old = 'name: "example # @mod WAS: x"'
        new = 'name: "example # @mod REMOVAL START"'
        self.check(old, new, new + " # @mod WAS: " + old)
        self.check("a: &branch main\nb: *branch\n", "a: &branch stable\nb: *branch\n",
                   "a: &branch stable # @mod WAS: a: &branch main\nb: *branch\n")
        self.check("needs: [\n  a,\n  c,\n]\n", "needs: [\n  a,\n  b,\n  c,\n]\n",
                   "needs: [\n  a,\n  b, # @mod ADDITION\n  c,\n]\n")

    def test_trailing_comments_are_outside_multiline_scalars(self):
        for value in ('"one\n  two # @mod ADD"', "'one\n  two'", "one\n  two", '["one\n  two", "end"]'):
            with self.subTest(value=value):
                field = "name: " + value
                labelled = field + " # @mod ADDITION - CI\n"
                self.check("", labelled, labelled)
                self.check(labelled, labelled.replace("two", "three"), labelled.replace("two", "three"))
                self.check(labelled, field + " # @mod ADDITION\n", labelled)
                for tag in ("# @mod ADD", "# @mod WAS: name: old", "# NOVA EDIT ADDITION"):
                    with self.assertRaisesRegex(ValueError, "line 2"):
                        tag_workflow(b"", (field + " " + tag + "\n").encode())
                block = "# @mod ADDITION START\n" + labelled + "# @mod ADDITION END\n"
                with self.assertRaisesRegex(ValueError, "nested"):
                    tag_workflow(b"", block.encode())

    def test_anchor_comments_and_literal_content_stay_distinct(self):
        for field in ('name: &label # @mod ADDITION\n  "one\n  two # @mod ADD"\n',
                      'name: &label "one # @mod ADD\n  two" # @mod ADDITION\n',
                      "run: &script\n  | # @mod ADDITION\n  echo hello # @mod ADD\n",
                      "run: !!str | # @mod ADDITION\n  echo hello # @mod ADD\n"):
            with self.subTest(field=field):
                self.check("", field, field)
        for field in ('name: &label # @mod ADDITION\n  "one\n  two" # @mod ADDITION\n',
                      "run: &script\n  | # @mod ADD\n  echo ok\n"):
            with self.assertRaisesRegex(ValueError, "line [23]"):
                tag_workflow(b"", field.encode())

    def test_duplicate_markers_in_explanations(self):
        for line in ("a: 2 # @mod WAS - why # @mod ADDITION: a: 1",
                     "# a: 1 # @mod REMOVAL - reason # @mod ADDITION"):
            with self.subTest(line=line), self.assertRaisesRegex(ValueError, "line 1"):
                tag_workflow(b"a: 1", line.encode())

    def test_joined_field_cannot_be_a_commented_removal(self):
        field = 'name: &label\n  # name: saved # @mod REMOVAL\n  "live"\n'
        for staged in (field, "  # @mod REMOVAL START\n" + field + "  # @mod REMOVAL END\n"):
            with self.subTest(staged=staged), self.assertRaisesRegex(ValueError, "line [23]"):
                tag_workflow(b"  name: saved\n", staged.encode())

    def test_refuse_unsafe_edits(self):
        for before, staged in (
            (b"a: 1", b"a: ["),
            (b"a: 1", b"key: \x00"),
            (b"a: 1", b"key: \xff"),
            (b"a: 1", b"a: 2\r\nb: 3\n"),
            (b"a: 1", "a: 2\u2028b: 3".encode()),
            (b"a: 1", b"a: 2 # @mod ADD"),
            (b"a: 1", b"a: 2 # NOVA EDIT ADDITION"),
            (b"a: 1", b"a: 2 # @mod WAS: a: 3"),
            (b"a: 1", b"# @mod REMOVAL START\na: 1\n# @mod REMOVAL END"),
            (b"", b"# @mod ADDITION START\na: 1\n# @mod REMOVAL END"),
            (b"", b"# @mod CHANGE START\na: 1\n# @mod CHANGE END"),
            (b"", b"# @mod ADDITION START\na: 1"),
            (b"", b"# @mod ADDITION START - CI # @mod ADDITION\na: 1\n# @mod ADDITION END"),
            (b"", b"# @mod ADDITION START\na: 1 # @mod ADDITION\n# @mod ADDITION END"),
        ):
            with self.subTest(staged=staged), self.assertRaisesRegex(ValueError, r"^line \d+:"):
                tag_workflow(before, staged)

    def test_repository_workflows(self):
        workflows = Path(__file__).resolve().parents[2] / ".github" / "workflows"
        paths = sorted(workflows.glob("*.y*ml"))
        self.assertTrue(paths)
        for path in paths:
            with self.subTest(path=path.name):
                old = path.read_text(encoding="utf-8-sig")
                self.check(old, "# A note\n" + old, "# A note # @mod ADDITION\n" + old)


if __name__ == "__main__":
    unittest.main()
