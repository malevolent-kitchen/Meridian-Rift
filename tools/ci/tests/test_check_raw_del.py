#!/usr/bin/env python3

import subprocess
import sys
import unittest
from pathlib import Path


REPOSITORY_ROOT = Path(__file__).resolve().parents[3]
CHECKER = REPOSITORY_ROOT / "tools" / "ci" / "check_raw_del.py"
FIXTURES = Path(__file__).resolve().parent / "raw_del_fixtures"


def run_checker(root: Path, *, enforce_inventory: bool = False) -> subprocess.CompletedProcess[str]:
	command = [sys.executable, str(CHECKER)]
	if not enforce_inventory:
		command.append("--allow-partial-inventory")
	command.append(str(root))
	return subprocess.run(
		command,
		cwd=REPOSITORY_ROOT,
		capture_output=True,
		text=True,
		check=False,
	)


class RawDelPolicyTest(unittest.TestCase):
	def assert_rejected(self, fixture: str, diagnostic: str) -> None:
		result = run_checker(FIXTURES / fixture)
		self.assertNotEqual(result.returncode, 0, result.stdout + result.stderr)
		self.assertIn(diagnostic, result.stdout + result.stderr)

	def assert_accepted(self, fixture: str) -> None:
		result = run_checker(FIXTURES / fixture)
		self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

	def test_untrusted_raw_del_is_rejected(self) -> None:
		self.assert_rejected("untrusted_raw_del", "del(src) is not allowlisted")

	def test_extra_allowed_expression_in_trusted_file_is_rejected(self) -> None:
		self.assert_rejected("trusted_count_exceeded", "del(D) exceeds its allowance of 1")

	def test_movable_protection_macro_is_rejected(self) -> None:
		self.assert_rejected("movable_protection", "must not protect atom or movable roots")

	def test_unreviewed_datum_protection_macro_is_rejected(self) -> None:
		self.assert_rejected("unreviewed_protection", "is not allowlisted")

	def test_comments_and_strings_do_not_consume_raw_del_allowances(self) -> None:
		self.assert_accepted("comments_and_strings")

	def test_statement_form_raw_del_is_rejected(self) -> None:
		self.assert_rejected("statement_form", "statement-form del is forbidden")

	def test_direct_member_del_call_is_rejected(self) -> None:
		self.assert_rejected("direct_del_call", "direct Del() dispatch is forbidden")

	def test_bare_del_call_is_rejected(self) -> None:
		self.assert_rejected("bare_del_call", "direct Del() dispatch is forbidden")

	def test_dynamic_del_call_is_rejected(self) -> None:
		self.assert_rejected("dynamic_del_call", "dynamic Del dispatch is forbidden")

	def test_del_proc_reference_is_rejected(self) -> None:
		self.assert_rejected("proc_ref_del", "Del proc reference is forbidden")

	def test_direct_del_proc_path_reference_is_rejected(self) -> None:
		self.assert_rejected("proc_path_del", "Del proc path reference is forbidden")

	def test_external_hard_delete_call_is_rejected(self) -> None:
		self.assert_rejected("external_hard_delete", "SSgarbage.HardDelete(target) is not allowlisted")

	def test_hard_delete_macro_alias_is_rejected(self) -> None:
		self.assert_rejected("hard_delete_alias", "aliases or wraps HardDelete")

	def test_extra_hard_delete_in_trusted_file_is_rejected(self) -> None:
		self.assert_rejected("hard_delete_count_exceeded", "HardDelete(D) exceeds its allowance of 1")

	def test_prefixed_hard_delete_receiver_cannot_impersonate_allowlisted_receiver(self) -> None:
		self.assert_rejected("hard_delete_receiver_prefix", "GLOB.SSgarbage.HardDelete(to_delete) is not allowlisted")

	def test_dynamic_hard_delete_call_is_rejected(self) -> None:
		self.assert_rejected("dynamic_hard_delete", "dynamic HardDelete dispatch is forbidden")

	def test_hard_delete_proc_reference_is_rejected(self) -> None:
		self.assert_rejected("proc_ref_hard_delete", "HardDelete proc reference is forbidden")

	def test_direct_hard_delete_proc_path_reference_is_rejected(self) -> None:
		self.assert_rejected("proc_path_hard_delete", "HardDelete proc path reference is forbidden")

	def test_del_override_declaration_is_not_a_call(self) -> None:
		self.assert_accepted("del_declaration")

	def test_hard_delete_definition_is_not_a_call(self) -> None:
		self.assert_accepted("hard_delete_declaration")

	def test_spaced_hard_delete_definition_is_not_a_call(self) -> None:
		self.assert_accepted("hard_delete_spaced_declaration")

	def test_nested_del_and_hard_delete_declarations_are_not_calls(self) -> None:
		self.assert_accepted("nested_delete_declarations")

	def test_document_and_raw_string_forms_are_masked(self) -> None:
		self.assert_accepted("document_and_raw_strings")

	def test_document_string_interpolation_is_still_code(self) -> None:
		self.assert_rejected("document_interpolation", "del(src) is not allowlisted")

	def test_simple_raw_string_cannot_mask_following_code(self) -> None:
		self.assert_rejected("raw_string_followed_by_del", "del(src) is not allowlisted")

	def test_document_string_cannot_mask_following_code(self) -> None:
		self.assert_rejected("document_string_followed_by_del", "del(src) is not allowlisted")

	def test_dme_source_is_scanned(self) -> None:
		self.assert_rejected("untrusted_dme", "del(src) is not allowlisted")

	def test_protection_macro_alias_is_rejected(self) -> None:
		self.assert_rejected("protection_alias", "aliases GENERAL_PROTECT_DATUM")

	def test_raw_del_macro_alias_is_rejected(self) -> None:
		self.assert_rejected("raw_del_alias", "aliases raw del")

	def test_raw_del_token_pasting_is_rejected(self) -> None:
		self.assert_rejected("raw_del_token_paste", "constructs raw del through token pasting")

	def test_generic_token_concat_constructing_raw_del_is_rejected(self) -> None:
		self.assert_rejected("generic_concat_del", "macro expansion constructs raw del")

	def test_generic_token_concat_constructing_hard_delete_is_rejected(self) -> None:
		self.assert_rejected("generic_concat_hard_delete", "macro expansion constructs HardDelete")

	def test_one_level_concat_wrapper_constructing_raw_del_is_rejected(self) -> None:
		self.assert_rejected("generic_concat_wrapper", "aliases or wraps raw del")

	def test_macro_argument_backslashes_are_treated_as_literal_source(self) -> None:
		self.assert_accepted("macro_backslash_argument")

	def test_raw_del_line_continuation_is_rejected(self) -> None:
		self.assert_rejected("raw_del_line_continuation", "raw del token is not a direct allowlisted del() call")

	def test_split_raw_del_token_line_continuation_is_rejected(self) -> None:
		self.assert_rejected("raw_del_split_continuation", "constructs raw del through line continuation")

	def test_case_distinct_names_are_not_the_lowercase_del_instruction(self) -> None:
		self.assert_accepted("case_distinct_names")

	def test_recursive_include_outside_fixed_roots_is_scanned(self) -> None:
		self.assert_rejected("included_outside_root", "outside/unsafe.dm:2: del(src) is not allowlisted")

	def test_included_macro_definition_applies_to_another_included_file(self) -> None:
		self.assert_rejected("included_macro_alias", "macro expansion constructs raw del")

	def test_raw_del_allowance_cannot_move_to_another_proc(self) -> None:
		self.assert_rejected("raw_del_anchor_substitution", "source anchor /datum/controller/subsystem/garbage/proc/Queue")

	def test_hard_delete_allowance_cannot_move_to_another_proc(self) -> None:
		self.assert_rejected("hard_delete_anchor_substitution", "source anchor /datum/controller/subsystem/garbage/proc/HardDelete")

	def test_missing_production_inventory_is_rejected(self) -> None:
		result = run_checker(FIXTURES / "missing_inventory", enforce_inventory=True)
		self.assertNotEqual(result.returncode, 0, result.stdout + result.stderr)
		self.assertIn("missing required raw-del allowance", result.stdout + result.stderr)
		self.assertIn("missing required HardDelete allowance", result.stdout + result.stderr)
		self.assertIn("missing required protected-datum allowance", result.stdout + result.stderr)

	def test_all_violations_are_reported_before_the_summary(self) -> None:
		result = run_checker(FIXTURES / "multiple_diagnostics")
		self.assertNotEqual(result.returncode, 0, result.stdout + result.stderr)
		self.assertIn("code/untrusted.dm:2: del(first) is not allowlisted", result.stdout)
		self.assertIn("code/untrusted.dm:3: del(second) is not allowlisted", result.stdout)
		self.assertIn("Raw del policy failed with 2 violation(s).", result.stdout)

if __name__ == "__main__":
	unittest.main()
