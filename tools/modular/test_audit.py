import unittest

from tools.modular.audit import audit, missing_targets


class ModularAuditTest(unittest.TestCase):
    def test_exact_mirror_including_case(self):
        paths = {
            "code/thing.dm", "modular/overrides/code/thing.dm",
            "icons/A.dmi", "modular/overrides/icons/a.dmi",
            "modular/resources/icons/spare.dmi", "modular/features/test/code/demo.dm",
        }
        self.assertEqual(missing_targets(paths), ["modular/overrides/icons/a.dmi"])

    def test_same_type_and_member_in_compiler_order(self):
        lines = [
            "loading tgstation.dme", "<dm>", "\t<obj>obj", "\t\t<object>radio",
            '\t\t\t<proc file="code\\radio.dm:9">Initialize</proc>',
            '\t\t\t<proc file="modular/features/a/radio.dm:6">Initialize</proc>',
            '\t\t\t<proc file="modular/overrides/code/obsolete.dm:1">Initialize</proc>',
            '\t\t\t<var file="modular/features/a/radio.dm:8">name</var>',
            '\t\t\t<var file="modular/features/a/radio.dm:20">name</var>',
            "\t\t<object>other",
            '\t\t\t<proc file="modular/features/b/other.dm:2">Initialize</proc>',
            "</dm>",
        ]
        result = audit(lines)
        group = {"/obj/radio/Initialize": [
            "code/radio.dm:9", "modular/features/a/radio.dm:6", "modular/overrides/code/obsolete.dm:1",
        ]}
        self.assertEqual(result["repeated"]["proc"], group)
        self.assertEqual(result["check_mirror_location"], group)
        self.assertEqual(result["feature_hooks"], group)
        self.assertEqual(len(result["repeated"]["var"]["/obj/radio/name"]), 2)

    def test_generated_initializer_separate_from_user_procs(self):
        lines = [
            "<dm>", "\t<object>datum", "\t\t<object>controller", "\t\t\t<object>global_vars",
            '\t\t\t\t<proc file="modular/features/example/a.dm:1">InitGlobalexample</proc>',
            '\t\t\t\t<proc file="modular/features/example/a.dm:2">InitGlobalexample</proc>',
            "</dm>",
        ]
        result = audit(lines)
        self.assertFalse(result["repeated"]["proc"])
        self.assertIn("/datum/controller/global_vars/InitGlobalexample", result["generated_initializers"])

    def test_list_values_are_not_declarations(self):
        lines = [
            "<dm>", "\t<object>foo",
            '\t\t<var file="modular/features/a/data.dm:5">data',
            "\t\t\t<val>",
            '\t\t\t\t<var file="modular/features/a/data.dm:5">1</var>',
            '\t\t\t\t<var file="modular/features/a/data.dm:5">1</var>',
            "\t\t\t</val>", "\t\t</var>", "</dm>",
        ]
        self.assertFalse(audit(lines)["repeated"]["var"])

    def test_single_feature_hook_is_visible_without_an_overlap(self):
        rows = [
            "<dm>", "\t<object>world",
            '\t\t<proc file="code/game/world.dm:392">Del</proc>',
            '\t\t<proc file="modular/features/gallery/store.dm:70">Del</proc>',
            "</dm>",
        ]
        result = audit(rows)
        self.assertIn("/world/Del", result["feature_hooks"])
        self.assertFalse(result["repeated"]["proc"])
        self.assertFalse(result["check_mirror_location"])

    def test_moved_variable_is_checked_against_its_upstream_assignment(self):
        rows = [
            "<dm>", "\t<obj>obj", "\t\t<object>light",
            '\t\t\t<var file="code/light.dm:1">brightness</var>',
            '\t\t\t<var file="modular/overrides/code/old.dm:2">brightness</var>',
            '\t\t\t<var file="modular/features/a/light.dm:3">brightness</var>',
            "</dm>",
        ]
        result = audit(rows)
        self.assertIn("/obj/light/brightness", result["check_mirror_location"])
        self.assertFalse(result["feature_hooks"])

    def test_one_complete_export_required(self):
        declaration = '\t<proc file="modular/features/a.dm:1">tick</proc>'
        tree = ["<dm>", declaration, "</dm>"]
        for lines in (tree[1:], tree + tree, tree + [declaration], tree + ["</dm>"]):
            with self.assertRaises(ValueError):
                audit(lines)

    def test_unusable_input_is_not_a_clean_report(self):
        for lines in (["<dm>"], ["<dm>", "</dm>"], ["\t\t<object>bad", "</dm>"]):
            with self.assertRaises(ValueError):
                audit(lines)
