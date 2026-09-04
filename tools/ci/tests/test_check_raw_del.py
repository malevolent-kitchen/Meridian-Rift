#!/usr/bin/env python3

import subprocess
import sys
import unittest
from pathlib import Path
from unittest import mock

from tools.ci import check_raw_del


REPOSITORY_ROOT = Path(__file__).resolve().parents[3]
CHECKER = REPOSITORY_ROOT / "tools" / "ci" / "check_raw_del.py"
FIXTURES = Path(__file__).resolve().parent / "raw_del_fixtures"


def run_checker(
	root: Path,
	*,
	enforce_inventory: bool = False,
	timeout: float | None = None,
) -> subprocess.CompletedProcess[str]:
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
		timeout=timeout,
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

	def test_deep_concat_wrapper_chain_constructing_raw_del_is_rejected(self) -> None:
		self.assert_rejected("deep_concat_wrapper", "macro expansion constructs raw del")

	def test_macro_argument_backslashes_are_treated_as_literal_source(self) -> None:
		self.assert_accepted("macro_backslash_argument")

	def test_nested_harmless_macro_fanout_finishes_with_bounded_work(self) -> None:
		result = run_checker(FIXTURES / "macro_fanout", timeout=5)
		self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

	def test_macro_expansion_budget_exhaustion_fails_closed(self) -> None:
		with mock.patch.object(check_raw_del, "MACRO_EXPANSION_WORK_BUDGET", 100_000):
			errors = check_raw_del.audit(
				FIXTURES / "macro_work_budget",
				enforce_exact_inventory=False,
			)
		self.assertTrue(
			any("macro expansion analysis exceeded its work budget" in error for error in errors),
			errors,
		)

	def test_raw_del_line_continuation_is_rejected(self) -> None:
		self.assert_rejected("raw_del_line_continuation", "raw del token is not a direct allowlisted del() call")

	def test_split_raw_del_token_line_continuation_is_rejected(self) -> None:
		self.assert_rejected("raw_del_split_continuation", "constructs raw del through line continuation")

	def test_case_distinct_names_are_not_the_lowercase_del_instruction(self) -> None:
		self.assert_accepted("case_distinct_names")

	def test_recursive_include_outside_fixed_roots_is_scanned(self) -> None:
		self.assert_rejected("included_outside_root", "outside/unsafe.dm:2: del(src) is not allowlisted")

	def test_missing_conditional_generated_include_is_left_to_the_compiler(self) -> None:
		self.assert_accepted("missing_conditional_include")

	def test_missing_unconditional_include_is_rejected(self) -> None:
		self.assert_rejected(
			"missing_unconditional_include",
			"tgstation.dme:4: compiled source include 'missing.dm' does not exist",
		)

	def test_included_macro_definition_applies_to_another_included_file(self) -> None:
		self.assert_rejected("included_macro_alias", "macro expansion constructs raw del")

	def test_same_file_macro_redefinition_cannot_hide_earlier_raw_del_construction(self) -> None:
		self.assert_rejected("macro_redefinition_same_file", "macro expansion constructs raw del")

	def test_cross_include_macro_redefinition_cannot_hide_earlier_raw_del_construction(self) -> None:
		self.assert_rejected("macro_redefinition_cross_include", "macro expansion constructs raw del")

	def test_macro_definitions_do_not_bleed_between_entry_points(self) -> None:
		self.assert_accepted("macro_entrypoint_isolation")

	def test_named_variadic_parameter_is_normalized_and_substituted(self) -> None:
		self.assert_rejected("variadic_concat_raw_del", "macro expansion constructs raw del")

	def test_anonymous_variadic_macro_accepts_and_packs_arguments(self) -> None:
		self.assert_rejected("anonymous_variadic_raw_del", "dynamic Del dispatch is forbidden")

	def test_two_stage_concat_prescans_arguments_before_token_paste(self) -> None:
		self.assert_rejected("two_stage_concat_raw_del", "macro expansion constructs raw del")

	def test_compile_time_string_macro_cannot_hide_dynamic_del(self) -> None:
		self.assert_rejected("dynamic_string_macro", "dynamic Del dispatch is forbidden")

	def test_two_stage_cat_and_stringify_cannot_hide_dynamic_hard_delete(self) -> None:
		self.assert_rejected(
			"dynamic_cat_stringify_hard_delete",
			"dynamic HardDelete dispatch is forbidden",
		)

	def test_direct_stringification_uses_the_prescanned_replacement(self) -> None:
		self.assert_rejected(
			"direct_stringify_prescans",
			"dynamic HardDelete dispatch is forbidden",
		)

	def test_repeat_operator_is_not_misread_as_token_pasting(self) -> None:
		self.assert_accepted("repeat_operator_safe")

	def test_dangerous_string_macro_definition_is_not_itself_an_executable_call(self) -> None:
		self.assert_accepted("string_macro_definition_safe")

	def test_constructed_general_protection_macro_rejects_atom_roots(self) -> None:
		self.assert_rejected(
			"constructed_general_protect_atom",
			"GENERAL_PROTECT_DATUM(/atom) must not protect atom or movable roots",
		)

	def test_constructed_tgs_protection_macro_rejects_unknown_uses(self) -> None:
		self.assert_rejected(
			"constructed_tgs_protect_unknown",
			"TGS_PROTECT_DATUM(/datum/unreviewed) is not allowlisted",
		)

	def test_constructed_protection_nested_in_harmless_wrapper_is_rejected(self) -> None:
		self.assert_rejected(
			"wrapped_constructed_protection",
			"GENERAL_PROTECT_DATUM(/atom) must not protect atom or movable roots",
		)

	def test_generic_concat_can_construct_dynamic_call_syntax(self) -> None:
		self.assert_rejected("constructed_dynamic_call", "dynamic Del dispatch is forbidden")

	def test_split_general_protection_name_is_fully_expanded(self) -> None:
		self.assert_rejected(
			"split_general_protection",
			"GENERAL_PROTECT_DATUM(/atom) must not protect atom or movable roots",
		)

	def test_split_tgs_protection_name_is_fully_expanded(self) -> None:
		self.assert_rejected(
			"split_tgs_protection",
			"TGS_PROTECT_DATUM(/datum/unreviewed) is not allowlisted",
		)

	def test_unknown_outer_call_does_not_hide_known_inner_macro(self) -> None:
		self.assert_rejected("unknown_outer_known_inner", "macro expansion constructs Del")

	def test_nested_stringification_is_not_a_false_positive(self) -> None:
		self.assert_accepted("nested_stringification_safe")

	def test_sibling_macro_expansions_form_one_dynamic_del_call(self) -> None:
		self.assert_rejected("composed_sibling_dynamic_del", "dynamic Del dispatch is forbidden")

	def test_concat_and_sibling_name_form_one_dynamic_hard_delete_call(self) -> None:
		self.assert_rejected(
			"composed_concat_name_hard_delete",
			"dynamic HardDelete dispatch is forbidden",
		)

	def test_repeated_sibling_macro_expansions_form_one_dynamic_del_call(self) -> None:
		self.assert_rejected("composed_repeated_macro_dynamic_del", "dynamic Del dispatch is forbidden")

	def test_punctuation_free_sibling_expansions_form_one_dynamic_del_call(self) -> None:
		self.assert_rejected("composed_split_dynamic_del", "dynamic Del dispatch is forbidden")

	def test_multiline_sibling_expansions_form_one_dynamic_del_call(self) -> None:
		self.assert_rejected("composed_multiline_dynamic_del", "dynamic Del dispatch is forbidden")

	def test_multiline_sibling_expansion_includes_trailing_literal_syntax(self) -> None:
		self.assert_rejected(
			"composed_multiline_trailing_dynamic_del",
			"dynamic Del dispatch is forbidden",
		)

	def test_single_macro_expansion_includes_trailing_literal_syntax(self) -> None:
		self.assert_rejected("single_macro_trailing_dynamic_del", "dynamic Del dispatch is forbidden")

	def test_single_macro_expansion_includes_leading_literal_syntax(self) -> None:
		self.assert_rejected("single_macro_leading_dynamic_del", "dynamic Del dispatch is forbidden")

	def test_single_macro_expansion_crosses_blank_literal_context_lines(self) -> None:
		self.assert_rejected(
			"single_macro_blank_line_trailing_dynamic_del",
			"dynamic Del dispatch is forbidden",
		)

	def test_long_blank_literal_context_is_still_audited(self) -> None:
		self.assert_rejected(
			"macro_literal_context_budget",
			"dynamic Del dispatch is forbidden",
		)

	def test_literal_context_size_limit_fails_closed(self) -> None:
		fixture = (FIXTURES / "macro_literal_context_budget").resolve()
		with mock.patch.object(check_raw_del, "MACRO_LITERAL_CONTEXT_MAX_LENGTH", 20):
			errors = check_raw_del.audit(fixture, enforce_exact_inventory=False)
		self.assertTrue(
			any("macro expansion output exceeds its size budget" in error for error in errors),
			errors,
		)

	def test_distant_unrelated_statement_does_not_exhaust_literal_context(self) -> None:
		self.assert_accepted("distant_unrelated_macro_context_safe")

	def test_self_referential_diagnostic_macro_does_not_expand_itself(self) -> None:
		fixture = (FIXTURES / "distant_unrelated_macro_context_safe").resolve()
		source_unit = check_raw_del.load_source_unit(
			fixture,
			fixture / "self_reference.dm",
		)
		definitions = check_raw_del.macro_definition_candidates([source_unit])
		errors = check_raw_del.audit_preprocessor_obfuscation(
			source_unit,
			definitions,
			check_raw_del.MacroExpansionAnalysis(
				remaining_work=1_000,
				remaining_output=100,
			),
			check_raw_del.macros_unsafe_for_nested_suppression([source_unit], definitions),
		)
		self.assertEqual(errors, [])

	def test_protection_invocation_does_not_suppress_sibling_composition(self) -> None:
		self.assert_rejected("protection_sibling_composition", "dynamic Del dispatch is forbidden")

	def test_protection_macro_body_cannot_hide_composed_dynamic_dispatch(self) -> None:
		self.assert_rejected(
			"protection_body_composition",
			"macro GENERAL_PROTECT_DATUM aliases or wraps dynamic Del dispatch",
		)

	def test_fake_defines_inside_strings_are_not_macro_definitions(self) -> None:
		fixture_root = (FIXTURES / "literal_fake_define_safe").resolve()
		source_unit = check_raw_del.load_source_unit(
			fixture_root,
			fixture_root / "code" / "safe.dm",
		)
		self.assertEqual(source_unit.directives, ())
		self.assert_accepted("literal_fake_define_safe")

	def test_inactive_stringifier_does_not_hide_nested_del_proc_reference(self) -> None:
		self.assert_rejected(
			"inactive_stringifier_nested_dynamic",
			"macro expansion constructs Del",
		)

	def test_undefined_stringifier_does_not_hide_nested_del_proc_reference(self) -> None:
		self.assert_rejected(
			"undefined_stringifier_nested_dynamic",
			"macro expansion constructs Del",
		)

	def test_future_stringifier_does_not_hide_earlier_nested_del_same_file(self) -> None:
		self.assert_rejected("future_stringifier_same_file", "macro expansion constructs Del")

	def test_future_stringifier_does_not_hide_earlier_nested_del_cross_include(self) -> None:
		self.assert_rejected("future_stringifier_cross_include", "macro expansion constructs Del")

	def test_parent_definition_after_include_does_not_hide_nested_del(self) -> None:
		self.assert_rejected("future_stringifier_parent_after_include", "macro expansion constructs Del")

	def test_chained_token_paste_handles_an_empty_middle_argument(self) -> None:
		self.assert_rejected("chained_paste_empty", "macro expansion constructs raw del")

	def test_chained_token_paste_handles_a_prescanned_empty_macro(self) -> None:
		self.assert_rejected("chained_paste_empty_macro", "macro expansion constructs raw del")

	def test_escaped_newline_inside_macro_name_is_spliced_before_use(self) -> None:
		self.assert_rejected("spliced_macro_name", "macro expansion constructs raw del")

	def test_escaped_newline_inside_macro_arguments_is_spliced_before_use(self) -> None:
		self.assert_rejected("spliced_macro_arguments", "macro expansion constructs raw del")

	def test_spliced_direct_raw_del_uses_original_source_line(self) -> None:
		self.assert_rejected("spliced_direct_raw_del", "code/untrusted.dm:2: del(src) is not allowlisted")

	def test_spliced_direct_hard_delete_uses_original_source_line(self) -> None:
		self.assert_rejected(
			"spliced_direct_hard_delete",
			"code/untrusted.dm:2: SSgarbage.HardDelete(target) is not allowlisted",
		)

	def test_spliced_dangerous_proc_path_uses_original_source_line(self) -> None:
		self.assert_rejected(
			"spliced_dangerous_proc_path",
			"code/untrusted.dm:2: Del proc path reference is forbidden",
		)

	def test_spliced_protection_call_uses_original_source_line(self) -> None:
		self.assert_rejected(
			"spliced_protection_call",
			"code/untrusted.dm:2: GENERAL_PROTECT_DATUM(/atom) must not protect atom or movable roots",
		)

	def test_line_splicing_keeps_continued_comments_and_literals_masked(self) -> None:
		self.assert_accepted("spliced_comment_and_literal_safe")

	def test_conditional_text_inside_continued_define_does_not_hide_missing_include(self) -> None:
		self.assert_rejected(
			"define_conditional_text",
			"tgstation.dme:3: compiled source include 'missing.dm' does not exist",
		)

	def test_macro_output_limit_fails_before_oversized_substitution(self) -> None:
		result = run_checker(FIXTURES / "macro_output_budget", timeout=5)
		self.assertNotEqual(result.returncode, 0, result.stdout + result.stderr)
		self.assertIn("macro expansion output exceeds its size budget", result.stdout + result.stderr)

	def test_spaced_chained_token_paste_cannot_replenish_output_budget(self) -> None:
		analysis = check_raw_del.MacroExpansionAnalysis(
			remaining_work=100,
			remaining_output=100,
		)
		result = check_raw_del.paste_macro_tokens("d ##          ## el", analysis)
		self.assertEqual(result, "del")
		self.assertLessEqual(analysis.remaining_output, 100 - len(result))

	def test_outermost_invocation_budget_exhaustion_fails_closed(self) -> None:
		fixture_root = (FIXTURES / "outermost_budget_diagnostic").resolve()
		source_group = check_raw_del.production_source_groups(fixture_root)[0][0]
		definitions = check_raw_del.macro_definition_candidates(source_group)
		non_suppressing_names = check_raw_del.macros_unsafe_for_nested_suppression(
			source_group,
			definitions,
		)
		source_unit = next(
			unit for unit in source_group if unit.relative_path == "code/untrusted.dm"
		)
		try:
			errors = check_raw_del.audit_preprocessor_obfuscation(
				source_unit,
				definitions,
				check_raw_del.MacroExpansionAnalysis(
					remaining_work=1_000,
					remaining_output=1,
				),
				non_suppressing_names,
			)
		except check_raw_del.MacroExpansionOutputExceeded as error:
			self.fail(f"outermost invocation leaked output exhaustion: {error}")
		self.assertTrue(
			any("macro expansion output exceeds its size budget" in error for error in errors),
			errors,
		)

	def test_quoted_include_prefers_unsafe_including_file_local_shadow(self) -> None:
		self.assert_rejected("include_local_shadow", "sub/shadow.dm:2: del(src) is not allowlisted")

	def test_fixture_entry_points_are_both_discovered(self) -> None:
		fixture = (FIXTURES / "macro_entrypoint_isolation").resolve()
		groups, errors = check_raw_del.production_source_groups(fixture)
		self.assertEqual(errors, [])
		self.assertEqual(
			{group[0].path.name for group in groups},
			{"tgstation.dme", "test_entry.dme"},
		)

	def test_shared_source_is_parsed_once_but_audited_in_each_macro_context(self) -> None:
		fixture = (FIXTURES / "shared_source_cache_contexts").resolve()
		shared_path = (fixture / "code" / "shared.dm").resolve()
		with (
			mock.patch.object(
				check_raw_del,
				"load_source_unit",
				wraps=check_raw_del.load_source_unit,
			) as source_loader,
			mock.patch.object(
				check_raw_del,
				"include_directives",
				wraps=check_raw_del.include_directives,
			) as include_parser,
		):
			groups, errors = check_raw_del.production_source_groups(fixture)

		self.assertEqual(errors, [])
		self.assertEqual(
			sum(call.args[1] == shared_path for call in source_loader.call_args_list),
			1,
		)
		unique_units = {unit.path for group in groups for unit in group}
		self.assertEqual(include_parser.call_count, len(unique_units))

		context_errors: list[list[str]] = []
		for group in groups:
			definitions = check_raw_del.macro_definition_candidates(group)
			shared_unit = next(unit for unit in group if unit.path == shared_path)
			context_errors.append(
				check_raw_del.audit_preprocessor_obfuscation(
					shared_unit,
					definitions,
					check_raw_del.MacroExpansionAnalysis(),
					check_raw_del.macros_unsafe_for_nested_suppression(group, definitions),
				),
			)
		self.assertEqual(sum(not errors for errors in context_errors), 1, context_errors)
		self.assertEqual(
			sum(
				any("dynamic Del dispatch is forbidden" in error for error in errors)
				for errors in context_errors
			),
			1,
			context_errors,
		)

	def test_one_macro_analysis_is_shared_by_a_source_closure(self) -> None:
		fixture = (FIXTURES / "shared_analysis_context").resolve()
		with mock.patch.object(
			check_raw_del,
			"MacroExpansionAnalysis",
			wraps=check_raw_del.MacroExpansionAnalysis,
		) as analysis_factory:
			errors = check_raw_del.audit(fixture, enforce_exact_inventory=False)
		self.assertEqual(errors, [])
		self.assertEqual(analysis_factory.call_count, 1)

	def test_macro_budgets_are_scoped_per_source_in_one_shared_closure(self) -> None:
		fixture = (FIXTURES / "shared_analysis_context").resolve()
		with (
			mock.patch.object(check_raw_del, "MACRO_EXPANSION_WORK_BUDGET", 30),
			mock.patch.object(check_raw_del, "MACRO_EXPANSION_OUTPUT_BUDGET", 30),
		):
			errors = check_raw_del.audit(fixture, enforce_exact_inventory=False)
		self.assertEqual(errors, [])

	def test_deep_macro_chain_never_leaks_python_recursion_errors(self) -> None:
		chain_length = 1_200
		definitions = {
			f"STEP_{index}": (
				check_raw_del.DefineDirective(
					name=f"STEP_{index}",
					parameters=None,
					variadic_parameter=None,
					body=f"STEP_{index + 1}",
					start=0,
					end=0,
				),
			)
			for index in range(chain_length)
		}
		definitions[f"STEP_{chain_length}"] = (
			check_raw_del.DefineDirective(
				name=f"STEP_{chain_length}",
				parameters=None,
				variadic_parameter=None,
				body="del",
				start=0,
				end=0,
			),
		)
		try:
			result = check_raw_del.dangerous_macro_expansion(
				"STEP_0(src)",
				definitions,
				check_raw_del.MacroExpansionAnalysis(),
			)
		except RecursionError as error:
			self.fail(f"macro analysis leaked RecursionError: {error}")
		self.assertEqual(result, "raw del")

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
