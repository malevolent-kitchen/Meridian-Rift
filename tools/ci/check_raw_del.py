#!/usr/bin/env python3
"""Reject unaudited BYOND deletion and protected-datum bypasses.

This is a source-only CI boundary. It deliberately adds no DreamMaker/runtime
hook. Production allowances are scoped to a repository-relative path, exact
call expression, and exact occurrence count; a trusted file is not exempt.
It is not a compiler or a proof about deliberately constructed runtime names.
"""

from __future__ import annotations

import argparse
import re
import sys
from collections import Counter
from dataclasses import dataclass, field
from itertools import product
from pathlib import Path


PRODUCTION_ROOTS = ("code", "modular_nova", "modular_aphelion", "interface", "_maps")
PRODUCTION_FILES = ("__odlint.dm", "tgstation.dme", "tgstation.test.dme")
SOURCE_SUFFIXES = frozenset((".dm", ".dme"))
MACRO_EXPANSION_WORK_BUDGET = 10_000_000
MACRO_EXPANSION_OUTPUT_BUDGET = 256_000_000
MACRO_EXPANSION_MAX_OUTPUT_LENGTH = 262_144
MACRO_LITERAL_CONTEXT_MAX_LENGTH = MACRO_EXPANSION_MAX_OUTPUT_LENGTH

RAW_DEL_ALLOWANCES = {
	("code/__DEFINES/_protect.dm", "#define GENERAL_PROTECT_DATUM", "src"): 1,
	("code/controllers/subsystem/garbage.dm", "/datum/controller/subsystem/garbage/proc/HardDelete", "D"): 1,
	("code/controllers/subsystem/garbage.dm", "/proc/qdel", "to_delete"): 1,
	("code/controllers/failsafe.dm", "/datum/controller/failsafe/proc/emergency_loop", "Master"): 1,
	("code/controllers/failsafe.dm", "/proc/recover_all_SS_and_recreate_master", "Master"): 1,
	("code/controllers/failsafe.dm", "/proc/delete_all_SS_and_recreate_master", "Master"): 1,
	(
		"code/controllers/failsafe.dm",
		"/proc/delete_all_SS_and_recreate_master",
		"global.vars[global_var]",
	): 1,
	("code/modules/admin/verbs/debug.dm", "/client/proc/poll_type_to_del", "O"): 2,
	("code/modules/tgs/core/datum.dm", "/datum/tgs_api/proc/TerminateWorld", "world"): 1,
}

HARD_DELETE_ALLOWANCES = {
	(
		"code/controllers/subsystem/garbage.dm",
		"/datum/controller/subsystem/garbage/proc/HandleQueue",
		"HardDelete",
		"D",
	): 1,
	(
		"code/controllers/subsystem/garbage.dm",
		"/datum/controller/subsystem/garbage/proc/Queue",
		"HardDelete",
		"D",
	): 1,
	("code/controllers/subsystem/garbage.dm", "/proc/qdel", "SSgarbage.HardDelete", "to_delete"): 1,
	(
		"code/modules/unit_tests/~nova/apartment_anti_grief.dm",
		"/datum/unit_test/apartment_lifecycle/proc/dispose_retained_content_escrow",
		"SSgarbage.HardDelete",
		"ephemeral_atom",
	): 1,
	(
		"code/modules/unit_tests/~nova/apartment_anti_grief.dm",
		"/datum/unit_test/apartment_lifecycle/proc/dispose_retained_content_escrow",
		"SSgarbage.HardDelete",
		"captured_atom",
	): 1,
}

PROTECTION_ALLOWANCES = {
	("code/controllers/subsystem/admin_verbs.dm", "GENERAL_PROTECT_DATUM", "/datum/controller/subsystem/admin_verbs"): 1,
	("code/datums/json_savefile.dm", "GENERAL_PROTECT_DATUM", "/datum/json_savefile"): 1,
	("code/modules/admin/verb_datums/_admin_verb_datum.dm", "GENERAL_PROTECT_DATUM", "/datum/admin_verb"): 1,
	("code/modules/admin/verbs/player_ticket_history.dm", "GENERAL_PROTECT_DATUM", "/datum/ticket_history"): 1,
	("code/modules/admin/verbs/player_ticket_history.dm", "GENERAL_PROTECT_DATUM", "/datum/ticket_log_entry"): 1,
	("code/modules/logging/log_category.dm", "GENERAL_PROTECT_DATUM", "/datum/log_category"): 1,
	("code/modules/logging/log_entry.dm", "GENERAL_PROTECT_DATUM", "/datum/log_entry"): 1,
	("code/modules/logging/log_holder.dm", "GENERAL_PROTECT_DATUM", "/datum/log_holder"): 1,
	("code/modules/tgs/core/datum.dm", "TGS_PROTECT_DATUM", "/datum/tgs_api"): 1,
}

RAW_DEL_TOKEN_PATTERN = re.compile(r"(?<![A-Za-z0-9_])del(?![A-Za-z0-9_])")
DEL_CALL_PATTERN = re.compile(r"(?<![A-Za-z0-9_])Del\s*\(")
HARD_DELETE_CALL_PATTERN = re.compile(r"(?<![A-Za-z0-9_])(?P<name>HardDelete)\s*\(")
DYNAMIC_CALL_PATTERN = re.compile(r"(?<![A-Za-z0-9_])call\s*\(")
PROC_REFERENCE_PATTERN = re.compile(
	r"(?<![A-Za-z0-9_])(PROC_REF|TYPE_PROC_REF|GLOBAL_PROC_REF)\s*\(",
)
PROC_PATH_PATTERN = re.compile(r"[./]proc/(?P<name>Del|HardDelete)(?![A-Za-z0-9_])")
PROTECTION_PATTERN = re.compile(
	r"(?<![A-Za-z0-9_])(GENERAL_PROTECT_DATUM|TGS_PROTECT_DATUM)\s*\(",
	re.IGNORECASE,
)
ATOM_ROOT_PATTERN = re.compile(r"^/(?:atom(?:/|$)|area(?:/|$)|mob(?:/|$)|obj(?:/|$)|turf(?:/|$))", re.IGNORECASE)
PROC_DECLARATION_PREFIX_PATTERN = re.compile(r"^\s*/(?:[A-Za-z0-9_]+/)+$")
ABSOLUTE_DECLARATION_PATTERN = re.compile(
	r"^(/[A-Za-z_][A-Za-z0-9_/]*)(?=[ \t]*(?:\(|\r?$))",
	re.MULTILINE,
)
DEL_TOKEN_PASTE_PATTERN = re.compile(
	r"(?<![A-Za-z0-9_])(?:d\s*##\s*el|de\s*##\s*l|d\s*##\s*e\s*##\s*l)(?![A-Za-z0-9_])",
)
PROTECTION_MACROS = ("GENERAL_PROTECT_DATUM", "TGS_PROTECT_DATUM")
DANGEROUS_PROC_NAMES = ("Del", "HardDelete")
DANGEROUS_PROC_TOKEN_PATTERNS = tuple(
	re.compile(rf"(?<![A-Za-z0-9_]){proc_name}(?![A-Za-z0-9_])")
	for proc_name in DANGEROUS_PROC_NAMES
)
PREPROCESSOR_CONDITIONAL_PATTERN = re.compile(
	r"^[ \t]*#[ \t]*(?P<directive>ifdef|ifndef|if|endif)(?![A-Za-z0-9_])",
	re.IGNORECASE | re.MULTILINE,
)


@dataclass(frozen=True)
class StringLiteral:
	start: int
	end: int
	value: str | None
	kind: str


@dataclass(frozen=True)
class LexedSource:
	code: str
	preprocessor_code: str
	literals: tuple[StringLiteral, ...]


@dataclass(frozen=True)
class SplicedSource:
	text: str
	original_offsets: tuple[int, ...]
	original_length: int

	def original_offset(self, index: int) -> int:
		if index >= len(self.original_offsets):
			return self.original_length
		return self.original_offsets[max(0, index)]

	def crosses_splice(self, start: int, end: int) -> bool:
		"""Whether a spliced range skips bytes in the original source."""
		if end <= start or start >= len(self.original_offsets):
			return False
		last = min(end - 1, len(self.original_offsets) - 1)
		return self.original_offsets[last] - self.original_offsets[start] != last - start


@dataclass(frozen=True)
class IncludeDirective:
	path: str
	start: int
	conditional_depth: int


@dataclass(frozen=True)
class MacroStateEvent:
	action: str
	name: str
	start: int
	conditional_depth: int


class MacroExpansionBudgetExceeded(RuntimeError):
	pass


class MacroExpansionOutputExceeded(RuntimeError):
	pass


@dataclass
class MacroExpansionAnalysis:
	remaining_work: int = MACRO_EXPANSION_WORK_BUDGET
	remaining_output: int = MACRO_EXPANSION_OUTPUT_BUDGET
	variant_memo: dict[tuple[str, frozenset[str]], tuple[str, ...]] = field(default_factory=dict)
	finding_memo: dict[tuple[str, frozenset[str]], MacroExpansionFinding | None] = field(default_factory=dict)
	_source_work_budget: int = field(init=False, repr=False)
	_source_output_budget: int = field(init=False, repr=False)

	def __post_init__(self) -> None:
		self._source_work_budget = self.remaining_work
		self._source_output_budget = self.remaining_output

	def begin_source(self) -> None:
		"""Renew per-source limits while retaining closure-wide expansion memos."""
		self.remaining_work = self._source_work_budget
		self.remaining_output = self._source_output_budget

	def consume_work(self, amount: int = 1) -> None:
		if amount > self.remaining_work:
			raise MacroExpansionBudgetExceeded
		self.remaining_work -= amount

	def reserve_output(self, length: int) -> None:
		if length < 0 or length > MACRO_EXPANSION_MAX_OUTPUT_LENGTH or length > self.remaining_output:
			raise MacroExpansionOutputExceeded
		self.remaining_output -= length


@dataclass(frozen=True)
class DefineDirective:
	name: str
	parameters: tuple[str, ...] | None
	variadic_parameter: str | None
	body: str
	start: int
	end: int
	conditional_depth: int = 0


@dataclass(frozen=True)
class MacroExpansionFinding:
	kind: str
	name: str
	expression: str | None = None


@dataclass(frozen=True)
class SourceUnit:
	path: Path
	relative_path: str
	source: str
	lexed_source: LexedSource
	spliced_code: SplicedSource
	preprocessor_source: SplicedSource
	includes: tuple[IncludeDirective, ...]
	directives: tuple[DefineDirective, ...]
	macro_state_events: tuple[MacroStateEvent, ...]

	def original_line(self, spliced_offset: int) -> int:
		return line_number(self.source, self.spliced_code.original_offset(spliced_offset))


def blank_character(output: list[str], source: str, index: int) -> None:
	output[index] = "\n" if source[index] == "\n" else " "


def lex_source(source: str) -> LexedSource:
	"""Mask non-code DM text while preserving executable string interpolation.

	DM has ordinary strings, document strings, and three raw-string spellings.
	The scanner keeps source length/newlines stable so diagnostics retain exact
	locations and records constant string values for dynamic-proc auditing.
	"""
	output = list(source)
	preprocessor_output = list(source)
	literals: list[StringLiteral] = []
	source_length = len(source)

	def blank_range(start: int, end: int) -> None:
		for index in range(start, min(end, source_length)):
			blank_character(output, source, index)

	def blank_comment_character(index: int) -> None:
		blank_character(output, source, index)
		blank_character(preprocessor_output, source, index)

	def blank_comment_range(start: int, end: int) -> None:
		for index in range(start, min(end, source_length)):
			blank_comment_character(index)

	def scan_line_comment(start: int) -> int:
		index = start
		while index < source_length:
			blank_comment_character(index)
			index += 1
			if source[index - 1] == "\n":
				break
		return index

	def scan_block_comment(start: int) -> int:
		depth = 1
		index = start
		blank_comment_range(index, index + 2)
		index += 2
		while index < source_length and depth:
			if source.startswith("/*", index):
				blank_comment_range(index, index + 2)
				depth += 1
				index += 2
				continue
			if source.startswith("*/", index):
				blank_comment_range(index, index + 2)
				depth -= 1
				index += 2
				continue
			blank_comment_character(index)
			index += 1
		return index

	def scan_quoted_string(start: int, quote: str, allow_interpolation: bool) -> int:
		index = start + 1
		content_start = index
		constant = True
		blank_character(output, source, start)
		while index < source_length:
			character = source[index]
			next_character = source[index + 1] if index + 1 < source_length else ""
			if character == "\\" and next_character:
				constant = False
				blank_range(index, index + 2)
				index += 2
				continue
			if allow_interpolation and character == "[":
				constant = False
				blank_character(output, source, index)
				index = scan_code(index + 1, interpolation_depth=1)
				continue
			blank_character(output, source, index)
			index += 1
			if character == quote:
				value = source[content_start : index - 1] if constant else None
				kind = "text" if quote == '"' else "resource"
				literals.append(StringLiteral(start, index, value, kind))
				return index
		literals.append(StringLiteral(start, source_length, None, "text" if quote == '"' else "resource"))
		return source_length

	def scan_document_string(start: int, raw: bool) -> int:
		opening_length = 3 if raw else 2
		index = start + opening_length
		content_start = index
		constant = True
		blank_range(start, index)
		while index < source_length:
			if source.startswith('"}', index):
				value = source[content_start:index] if constant else None
				blank_range(index, index + 2)
				index += 2
				literals.append(StringLiteral(start, index, value, "raw" if raw else "text"))
				return index
			character = source[index]
			next_character = source[index + 1] if index + 1 < source_length else ""
			if not raw and character == "\\" and next_character:
				constant = False
				blank_range(index, index + 2)
				index += 2
				continue
			if not raw and character == "[":
				constant = False
				blank_character(output, source, index)
				index = scan_code(index + 1, interpolation_depth=1)
				continue
			blank_character(output, source, index)
			index += 1
		literals.append(StringLiteral(start, source_length, None, "raw" if raw else "text"))
		return source_length

	def scan_simple_raw_string(start: int) -> int:
		delimiter = source[start + 1]
		index = start + 2
		content_start = index
		blank_range(start, index)
		while index < source_length:
			character = source[index]
			if character == delimiter:
				value = source[content_start:index]
				blank_character(output, source, index)
				index += 1
				literals.append(StringLiteral(start, index, value, "raw"))
				return index
			blank_character(output, source, index)
			index += 1
			if character == "\n":
				literals.append(StringLiteral(start, index, None, "raw"))
				return index
		literals.append(StringLiteral(start, source_length, None, "raw"))
		return source_length

	def scan_delimited_raw_string(start: int) -> int | None:
		delimiter_end = source.find(")", start + 2)
		if delimiter_end < 0 or delimiter_end == start + 2:
			return None
		if "\n" in source[start + 2 : delimiter_end] or "\r" in source[start + 2 : delimiter_end]:
			return None
		delimiter = source[start + 2 : delimiter_end]
		content_start = delimiter_end + 1
		content_end = source.find(delimiter, content_start)
		if content_end < 0:
			blank_range(start, source_length)
			literals.append(StringLiteral(start, source_length, None, "raw"))
			return source_length
		end = content_end + len(delimiter)
		blank_range(start, end)
		literals.append(StringLiteral(start, end, source[content_start:content_end], "raw"))
		return end

	def scan_code(start: int, interpolation_depth: int = 0) -> int:
		index = start
		while index < source_length:
			character = source[index]
			next_character = source[index + 1] if index + 1 < source_length else ""

			if character == "/" and next_character == "/":
				index = scan_line_comment(index)
				continue
			if character == "/" and next_character == "*":
				index = scan_block_comment(index)
				continue
			if source.startswith('@{"', index):
				index = scan_document_string(index, raw=True)
				continue
			if source.startswith("@(", index):
				raw_end = scan_delimited_raw_string(index)
				if raw_end is not None:
					index = raw_end
					continue
			if character == "@" and next_character and next_character not in "\r\n":
				index = scan_simple_raw_string(index)
				continue
			if source.startswith('{"', index):
				index = scan_document_string(index, raw=False)
				continue
			if character == '"':
				index = scan_quoted_string(index, '"', allow_interpolation=True)
				continue
			if character == "'":
				index = scan_quoted_string(index, "'", allow_interpolation=False)
				continue

			if interpolation_depth:
				if character == "[":
					interpolation_depth += 1
				elif character == "]":
					interpolation_depth -= 1
					if interpolation_depth == 0:
						blank_character(output, source, index)
						return index + 1
			index += 1
		return index

	scan_code(0)
	return LexedSource("".join(output), "".join(preprocessor_output), tuple(literals))


def splice_escaped_newlines(source: str) -> SplicedSource:
	"""Apply DM preprocessor line splicing while retaining diagnostic offsets."""
	output: list[str] = []
	original_offsets: list[int] = []
	index = 0
	while index < len(source):
		if source[index] == "\\":
			if source.startswith("\r\n", index + 1):
				index += 3
				continue
			if source.startswith("\n", index + 1):
				index += 2
				continue
		output.append(source[index])
		original_offsets.append(index)
		index += 1
	return SplicedSource("".join(output), tuple(original_offsets), len(source))


def mask_define_directives(source: str) -> str:
	"""Blank logical #define directives so definitions are not macro uses."""
	output: list[str] = []
	continuing_define = False
	for line in source.splitlines(keepends=True):
		is_define = continuing_define or bool(re.match(r"^\s*#\s*define\b", line, re.IGNORECASE))
		if is_define:
			output.append("".join("\n" if character == "\n" else " " for character in line))
		else:
			output.append(line)
		continuing_define = is_define and line.rstrip("\r\n").rstrip().endswith("\\")
	return "".join(output)


def preprocessor_macro_state_events(spliced_code: SplicedSource) -> list[MacroStateEvent]:
	"""Return literal-safe macro state changes with syntactic conditional depth."""
	events: list[MacroStateEvent] = []
	conditional_depth = 0
	pattern = re.compile(
		r"^[ \t]*#[ \t]*(?P<action>ifdef|ifndef|if|endif|define|undef)(?![A-Za-z0-9_])"
		r"(?:[ \t]+(?P<name>[A-Za-z_][A-Za-z0-9_]*))?",
		re.IGNORECASE | re.MULTILINE,
	)
	for match in pattern.finditer(spliced_code.text):
		action = match.group("action").lower()
		if action == "endif":
			conditional_depth = max(0, conditional_depth - 1)
			continue
		if action in ("if", "ifdef", "ifndef"):
			conditional_depth += 1
			continue
		name = match.group("name")
		if name is not None:
			events.append(MacroStateEvent(action, name, match.start(), conditional_depth))
	return events


def define_directives(
	preprocessor_source: SplicedSource,
	spliced_code: SplicedSource,
) -> list[DefineDirective]:
	"""Return literal-safe definitions while retaining their original body text."""
	lines = preprocessor_source.text.splitlines(keepends=True)
	code_lines = spliced_code.text.splitlines(keepends=True)
	conditional_depth_by_start = {
		event.start: event.conditional_depth
		for event in preprocessor_macro_state_events(spliced_code)
		if event.action == "define"
	}
	directives: list[DefineDirective] = []
	line_index = 0
	offset = 0
	while line_index < len(lines):
		line = lines[line_index]
		code_line = code_lines[line_index]
		if not re.match(r"^\s*#\s*define\b", code_line, re.IGNORECASE):
			offset += len(line)
			line_index += 1
			continue

		start = offset
		logical_lines = [line]
		offset += len(line)
		line_index += 1
		while logical_lines[-1].rstrip("\r\n").rstrip().endswith("\\") and line_index < len(lines):
			logical_lines.append(lines[line_index])
			offset += len(lines[line_index])
			line_index += 1
		logical = re.sub(r"\\\r?\n", "", "".join(logical_lines))
		match = re.match(
			r"^\s*#\s*define\s+([A-Za-z_][A-Za-z0-9_]*)(?:\(([^)]*)\))?[ \t]*(.*)$",
			logical,
			flags=re.IGNORECASE | re.DOTALL,
		)
		if match:
			parameters = None
			variadic_parameter = None
			if match.group(2) is not None:
				parameter_parts = [parameter.strip() for parameter in match.group(2).split(",")]
				parameter_parts = [parameter for parameter in parameter_parts if parameter]
				if parameter_parts:
					if parameter_parts[-1] == "...":
						variadic_parameter = ""
						parameter_parts.pop()
					else:
						variadic_match = re.fullmatch(
							r"([A-Za-z_][A-Za-z0-9_]*)\s*\.\.\.",
							parameter_parts[-1],
						)
						if variadic_match is not None:
							variadic_parameter = variadic_match.group(1)
							parameter_parts[-1] = variadic_parameter
				parameters = tuple(parameter_parts)
			directives.append(
				DefineDirective(
					match.group(1),
					parameters,
					variadic_parameter,
					match.group(3).strip(),
					start,
					offset,
					conditional_depth_by_start.get(start, 0),
				),
			)
	return directives


def normalize_expression(expression: str) -> str:
	return re.sub(r"\s+", "", expression)


def call_expression(masked_source: str, opening_paren: int) -> tuple[str | None, int]:
	depth = 1
	index = opening_paren + 1
	while index < len(masked_source):
		if masked_source[index] == "(":
			depth += 1
		elif masked_source[index] == ")":
			depth -= 1
			if depth == 0:
				return normalize_expression(masked_source[opening_paren + 1 : index]), index
		index += 1
	return None, len(masked_source)


def macro_call_arguments(
	source: str,
	opening_paren: int,
	masked_source: str | None = None,
) -> tuple[list[str] | None, int]:
	if masked_source is None:
		masked_source = lex_source(source).code
	depth = 1
	argument_start = opening_paren + 1
	arguments: list[str] = []
	index = argument_start
	while index < len(source):
		character = masked_source[index]
		if character == "(":
			depth += 1
		elif character == ")":
			depth -= 1
			if depth == 0:
				arguments.append(source[argument_start:index].strip())
				if len(arguments) == 1 and not arguments[0]:
					arguments.clear()
				return arguments, index
		elif character == "," and depth == 1:
			arguments.append(source[argument_start:index].strip())
			argument_start = index + 1
		index += 1
	return None, len(source)


def packed_macro_arguments(
	directive: DefineDirective,
	arguments: list[str],
	analysis: MacroExpansionAnalysis,
) -> list[str] | None:
	if directive.parameters is None:
		return []
	if directive.variadic_parameter is None:
		return arguments if len(arguments) == len(directive.parameters) else None

	if directive.variadic_parameter == "":
		fixed_count = len(directive.parameters)
		return arguments[:fixed_count] if len(arguments) >= fixed_count else None

	fixed_count = len(directive.parameters) - 1
	if len(arguments) < fixed_count:
		return None
	variadic_arguments = arguments[fixed_count:]
	packed_length = sum(map(len, variadic_arguments)) + max(0, len(variadic_arguments) - 1) * 2
	analysis.reserve_output(packed_length)
	return arguments[:fixed_count] + [", ".join(variadic_arguments)]


def macro_parameters_requiring_prescan(directive: DefineDirective) -> frozenset[str]:
	"""Return parameters whose substituted spelling is expanded before replacement."""
	if not directive.parameters:
		return frozenset()
	body_code = lex_source(directive.body).code
	parameter_pattern = re.compile(
		r"(?<![A-Za-z0-9_])(?:"
		+ "|".join(re.escape(parameter) for parameter in sorted(directive.parameters, key=len, reverse=True))
		+ r")(?![A-Za-z0-9_])",
	)
	required: set[str] = set()
	for match in parameter_pattern.finditer(body_code):
		left = match.start() - 1
		while left >= 0 and directive.body[left] in " \t":
			left -= 1
		hash_end = left + 1
		while left >= 0 and directive.body[left] == "#":
			left -= 1
		hash_count = hash_end - (left + 1)
		right = match.end()
		while right < len(directive.body) and directive.body[right] in " \t":
			right += 1
		pasted = hash_count == 2 or (
			directive.body.startswith("##", right)
			and not directive.body.startswith("###", right)
		)
		if hash_count in (1, 3) or not pasted:
			required.add(match.group(0))
	return frozenset(required)


def stringify_macro_argument(argument: str, analysis: MacroExpansionAnalysis) -> str:
	start = 0
	while start < len(argument) and argument[start].isspace():
		start += 1
	end = len(argument)
	while end > start and argument[end - 1].isspace():
		end -= 1

	output_length = 2
	inside_whitespace = False
	for character in argument[start:end]:
		if character.isspace():
			if not inside_whitespace:
				output_length += 1
			inside_whitespace = True
			continue
		inside_whitespace = False
		output_length += 2 if character in ('\\', '"') else 1
	analysis.reserve_output(output_length)

	output = ['"']
	inside_whitespace = False
	for character in argument[start:end]:
		if character.isspace():
			if not inside_whitespace:
				output.append(" ")
			inside_whitespace = True
			continue
		inside_whitespace = False
		if character in ('\\', '"'):
			output.append("\\")
		output.append(character)
	output.append('"')
	return "".join(output)


def paste_macro_tokens(source: str, analysis: MacroExpansionAnalysis) -> str:
	masked_source = lex_source(source).code
	operator_ranges: list[tuple[int, int]] = []
	for match in re.finditer(r"(?<!#)(?:##)+(?!#)", masked_source):
		analysis.consume_work()
		start = match.start()
		while start > 0 and masked_source[start - 1] in " \t":
			start -= 1
		end = match.end()
		while end < len(masked_source) and masked_source[end] in " \t":
			end += 1
		operator_ranges.append((start, end))
	if not operator_ranges:
		return source
	merged_ranges: list[tuple[int, int]] = []
	for start, end in operator_ranges:
		if merged_ranges and start <= merged_ranges[-1][1]:
			previous_start, previous_end = merged_ranges[-1]
			merged_ranges[-1] = (previous_start, max(previous_end, end))
		else:
			merged_ranges.append((start, end))
	removed_length = sum(end - start for start, end in merged_ranges)
	analysis.reserve_output(len(source) - removed_length)
	output: list[str] = []
	cursor = 0
	for start, end in merged_ranges:
		output.append(source[cursor:start])
		cursor = end
	output.append(source[cursor:])
	return "".join(output)


def substitute_macro(
	directive: DefineDirective,
	arguments: list[str],
	expanded_arguments: list[str],
	analysis: MacroExpansionAnalysis,
) -> str:
	if not directive.parameters:
		analysis.reserve_output(len(directive.body))
		return directive.body

	argument_by_name = dict(zip(directive.parameters, arguments, strict=True))
	expanded_by_name = dict(zip(directive.parameters, expanded_arguments, strict=True))
	analysis.consume_work(max(1, len(directive.body) // 64))
	body_code = lex_source(directive.body).code
	parameter_pattern = re.compile(
		r"(?<![A-Za-z0-9_])(?:"
		+ "|".join(re.escape(parameter) for parameter in sorted(directive.parameters, key=len, reverse=True))
		+ r")(?![A-Za-z0-9_])",
	)
	replacements: list[tuple[int, int, str]] = []
	for match in parameter_pattern.finditer(body_code):
		analysis.consume_work()
		parameter = match.group(0)
		left = match.start() - 1
		while left >= 0 and directive.body[left] in " \t":
			left -= 1
		hash_end = left + 1
		while left >= 0 and directive.body[left] == "#":
			left -= 1
		hash_start = left + 1
		hash_count = hash_end - hash_start

		right = match.end()
		while right < len(directive.body) and directive.body[right] in " \t":
			right += 1
		repeat_count: int | None = None
		repeat_start = hash_start
		if hash_count == 3:
			number_end = hash_start
			while number_end > 0 and directive.body[number_end - 1] in " \t":
				number_end -= 1
			number_start = number_end
			while number_start > 0 and directive.body[number_start - 1].isdigit():
				number_start -= 1
			if number_start < number_end:
				repeat_text = directive.body[number_start:number_end]
				if len(repeat_text) > 9:
					raise MacroExpansionOutputExceeded
				repeat_count = int(repeat_text)
				repeat_start = number_start
		pasted = hash_count == 2 or (
			directive.body.startswith("##", right)
			and not directive.body.startswith("###", right)
		)
		stringified = hash_count == 1
		replacement_start = hash_start if stringified else match.start()
		if stringified:
			replacement = stringify_macro_argument(expanded_by_name[parameter], analysis)
		elif repeat_count is not None:
			repeated_value = expanded_by_name[parameter]
			repeated_length = len(repeated_value) * repeat_count
			analysis.reserve_output(repeated_length)
			analysis.consume_work(max(1, repeated_length // 64))
			replacement_start = repeat_start
			replacement = repeated_value * repeat_count
		elif pasted:
			replacement = argument_by_name[parameter]
		else:
			replacement = expanded_by_name[parameter]

		if pasted and not replacement and parameter == directive.variadic_parameter and hash_count >= 2:
			replacement_start = hash_start
			comma = hash_start - 1
			while comma >= 0 and directive.body[comma] in " \t":
				comma -= 1
			if comma >= 0 and directive.body[comma] == ",":
				replacement_start = comma
		replacements.append((replacement_start, match.end(), replacement))

	output_length = len(directive.body) + sum(
		len(replacement) - (end - start)
		for start, end, replacement in replacements
	)
	analysis.reserve_output(output_length)
	output: list[str] = []
	cursor = 0
	for start, end, replacement in replacements:
		if start < cursor:
			continue
		output.append(directive.body[cursor:start])
		output.append(replacement)
		cursor = end
	output.append(directive.body[cursor:])
	return paste_macro_tokens("".join(output), analysis)


def macro_invocation_candidates(
	source: str,
	masked_source: str,
	match: re.Match[str],
	definitions: dict[str, tuple[DefineDirective, ...]],
	analysis: MacroExpansionAnalysis,
) -> list[tuple[DefineDirective, list[str], int]]:
	"""Return every reachable definition applicable at one macro token."""
	candidates: list[tuple[DefineDirective, list[str], int]] = []
	for directive in definitions.get(match.group(0), ()):
		if directive.parameters is None:
			candidates.append((directive, [], match.end()))
			continue
		opening_paren = match.end()
		while opening_paren < len(source) and masked_source[opening_paren] in " \t":
			opening_paren += 1
		if opening_paren >= len(source) or masked_source[opening_paren] != "(":
			continue
		arguments, closing_paren = macro_call_arguments(source, opening_paren, masked_source)
		if arguments is None:
			continue
		packed_arguments = packed_macro_arguments(directive, arguments, analysis)
		if packed_arguments is not None:
			candidates.append((directive, packed_arguments, closing_paren + 1))
	return candidates


def macro_expansion_variants(
	source: str,
	definitions: dict[str, tuple[DefineDirective, ...]],
	analysis: MacroExpansionAnalysis,
	active_sources: frozenset[str] = frozenset(),
) -> tuple[str, ...]:
	"""Expand a bounded macro expression without using the Python call stack."""
	root_key = (source, active_sources)
	if root_key in analysis.variant_memo:
		return analysis.variant_memo[root_key]

	results: list[tuple[str, ...]] = []
	tasks: list[tuple[object, ...]] = [("expand", source, active_sources)]
	while tasks:
		task = tasks.pop()
		kind = task[0]
		if kind == "expand":
			current_source = task[1]
			current_active = task[2]
			memo_key = (current_source, current_active)
			if memo_key in analysis.variant_memo:
				results.append(analysis.variant_memo[memo_key])
				continue
			if current_source in current_active:
				results.append((current_source,))
				continue

			analysis.consume_work(max(1, len(current_source) // 64))
			masked_source = lex_source(current_source).code
			matched_candidates = None
			matched_start = 0
			for match in re.finditer(r"[A-Za-z_][A-Za-z0-9_]*", masked_source):
				candidates = macro_invocation_candidates(
					current_source,
					masked_source,
					match,
					definitions,
					analysis,
				)
				if candidates:
					matched_candidates = candidates
					matched_start = match.start()
					break
			if matched_candidates is None:
				terminal = (current_source,)
				analysis.variant_memo[memo_key] = terminal
				results.append(terminal)
				continue

			next_active = current_active | frozenset((current_source,))
			tasks.append(("finish_source", memo_key, len(matched_candidates)))
			for directive, arguments, invocation_end in reversed(matched_candidates):
				tasks.append(
					(
						"prepare_candidate",
						current_source,
						next_active,
						matched_start,
						directive,
						arguments,
						invocation_end,
					),
				)
			continue

		if kind == "prepare_candidate":
			_, current_source, next_active, matched_start, directive, arguments, invocation_end = task
			prescan_parameters = macro_parameters_requiring_prescan(directive)
			tasks.append(
				(
					"finish_arguments",
					current_source,
					next_active,
					matched_start,
					directive,
					arguments,
					invocation_end,
					len(arguments),
				),
			)
			for parameter, argument in reversed(list(zip(directive.parameters or (), arguments, strict=True))):
				tasks.append(
					("expand", argument, next_active)
					if parameter in prescan_parameters
					else ("literal", argument)
				)
			continue

		if kind == "literal":
			results.append((task[1],))
			continue

		if kind == "finish_arguments":
			_, current_source, next_active, matched_start, directive, arguments, invocation_end, count = task
			expanded_options = results[-count:] if count else []
			if count:
				del results[-count:]
			expanded_sources: list[str] = []
			argument_products = product(*expanded_options) if expanded_options else ((),)
			for expanded_arguments in argument_products:
				analysis.consume_work()
				expansion = substitute_macro(
					directive,
					arguments,
					list(expanded_arguments),
					analysis,
				)
				output_length = matched_start + len(expansion) + len(current_source) - invocation_end
				analysis.reserve_output(output_length)
				expanded_sources.append(
					current_source[:matched_start] + expansion + current_source[invocation_end:],
				)
			tasks.append(("finish_expansions", len(expanded_sources)))
			for expanded_source in reversed(expanded_sources):
				tasks.append(("expand", expanded_source, next_active))
			continue

		if kind == "finish_expansions":
			count = task[1]
			expanded_results = results[-count:] if count else []
			if count:
				del results[-count:]
			variants: list[str] = []
			seen_variants: set[str] = set()
			for expansion_results in expanded_results:
				for variant in expansion_results:
					if variant in seen_variants:
						continue
					seen_variants.add(variant)
					variants.append(variant)
			results.append(tuple(variants))
			continue

		if kind == "finish_source":
			_, memo_key, count = task
			candidate_results = results[-count:]
			del results[-count:]
			variants: list[str] = []
			seen_variants: set[str] = set()
			for expansion_results in candidate_results:
				for variant in expansion_results:
					if variant in seen_variants:
						continue
					seen_variants.add(variant)
					variants.append(variant)
			result = tuple(variants)
			analysis.variant_memo[memo_key] = result
			results.append(result)
			continue

		raise RuntimeError(f"unknown macro expansion task {kind!r}")

	if len(results) != 1:
		raise RuntimeError("macro expansion task stack produced an invalid result")
	return results[0]


def expanded_source_finding(source: str) -> MacroExpansionFinding | None:
	"""Classify dangerous syntax after all applicable macros were composed."""
	lexed_source = lex_source(source)
	dangerous_name = dangerous_identifier(source, lexed_source.code)
	if dangerous_name is not None:
		return MacroExpansionFinding("identifier", dangerous_name)
	for match in PROTECTION_PATTERN.finditer(lexed_source.code):
		expression, _ = call_expression(lexed_source.code, match.end() - 1)
		if expression is not None:
			return MacroExpansionFinding("protection", match.group(1).upper(), expression)
	for _, dynamic_name in dynamic_dispatches(source, lexed_source):
		return MacroExpansionFinding("dynamic", dynamic_name)
	return None


def macro_expansion_finding(
	source: str,
	definitions: dict[str, tuple[DefineDirective, ...]],
	analysis: MacroExpansionAnalysis,
	blocked_identifiers: frozenset[str] = frozenset(),
) -> MacroExpansionFinding | None:
	"""Find a dangerous construct while visiting every reachable macro definition.

	Expansion is kept local to each outer invocation, which lets repeated safe
	fanout share one visited state instead of allocating its exponentially large
	flattened spelling. The complete outer invocation is retained, including an
	immediately invoked result, so constructed call and protection syntax remains
	visible to the semantic checks.
	"""
	root_key = (source, blocked_identifiers)
	if root_key in analysis.finding_memo:
		return analysis.finding_memo[root_key]

	pending: list[tuple[str, frozenset[str]]] = [(source, blocked_identifiers)]
	seen: set[tuple[str, frozenset[str]]] = set()
	while pending:
		current_source, current_blocked = pending.pop()
		pasted_source = paste_macro_tokens(current_source, analysis) if "##" in current_source else current_source
		state = (pasted_source, current_blocked)
		if state in seen:
			continue
		seen.add(state)
		analysis.consume_work(max(1, len(pasted_source) // 64))
		masked_source = lex_source(pasted_source).code
		invocations: list[tuple[int, int, list[tuple[DefineDirective, list[str], int]]]] = []
		consumed_until = 0
		for match in re.finditer(r"[A-Za-z_][A-Za-z0-9_]*", masked_source):
			if match.start() < consumed_until or match.group(0) in current_blocked:
				continue
			analysis.consume_work()
			if match.group(0).upper() in PROTECTION_MACROS:
				opening_paren = match.end()
				while opening_paren < len(masked_source) and masked_source[opening_paren] in " \t":
					opening_paren += 1
				if opening_paren < len(masked_source) and masked_source[opening_paren] == "(":
					expression, _ = call_expression(masked_source, opening_paren)
					if expression is not None:
						finding = MacroExpansionFinding(
							"protection",
							match.group(0).upper(),
							expression,
						)
						analysis.finding_memo[root_key] = finding
						return finding
			candidates = macro_invocation_candidates(
				pasted_source,
				masked_source,
				match,
				definitions,
				analysis,
			)
			if not candidates:
				continue
			consumed_until = macro_call_chain_end(masked_source, match.end())
			invocations.append((match.start(), consumed_until, candidates))

		classification_characters = list(pasted_source)
		for invocation_start, invocation_end, _ in invocations:
			for index in range(invocation_start, invocation_end):
				classification_characters[index] = "\n" if pasted_source[index] == "\n" else " "
		if current_blocked:
			for match in re.finditer(r"[A-Za-z_][A-Za-z0-9_]*", masked_source):
				if match.group(0) not in current_blocked:
					continue
				for index in range(match.start(), match.end()):
					classification_characters[index] = " "
		classification_source = "".join(classification_characters)

		known_macro_names = [
			match.group(0)
			for match in re.finditer(r"[A-Za-z_][A-Za-z0-9_]*", masked_source)
			if match.group(0) in definitions and match.group(0) not in current_blocked
		]
		if invocations and (
			bool(classification_source.strip())
			or (
				len(known_macro_names) >= 2
				and (
					len(set(known_macro_names)) >= 2
					or any(character in masked_source for character in "()/#.")
				)
			)
		):
			for expansion in macro_expansion_variants(pasted_source, definitions, analysis):
				finding = expanded_source_finding(expansion)
				if finding is not None:
					analysis.finding_memo[root_key] = finding
					return finding

		finding = expanded_source_finding(classification_source)
		if finding is not None:
			analysis.finding_memo[root_key] = finding
			return finding

		for invocation_start, invocation_end, candidates in reversed(invocations):
			local_source = pasted_source[invocation_start:invocation_end]
			for directive, arguments, candidate_end in reversed(candidates):
				prescan_parameters = macro_parameters_requiring_prescan(directive)
				expanded_options = [
					(
						macro_expansion_variants(argument, definitions, analysis)
						if parameter in prescan_parameters
						else (argument,)
					)
					for parameter, argument in zip(directive.parameters or (), arguments, strict=True)
				]
				argument_products = product(*expanded_options) if expanded_options else ((),)
				for expanded_arguments in argument_products:
					analysis.consume_work()
					expansion = substitute_macro(
						directive,
						arguments,
						list(expanded_arguments),
						analysis,
					)
					local_invocation_end = max(0, candidate_end - invocation_start)
					analysis.reserve_output(len(expansion) + len(local_source) - local_invocation_end)
					pending.append(
						(
							expansion + local_source[local_invocation_end:],
							frozenset(),
						),
					)

	analysis.finding_memo[root_key] = None
	return None


def dangerous_macro_expansion(
	source: str,
	definitions: dict[str, tuple[DefineDirective, ...]],
	analysis: MacroExpansionAnalysis,
	blocked_identifiers: frozenset[str] = frozenset(),
	visited: frozenset[str] = frozenset(),
) -> str | None:
	"""Compatibility wrapper returning the first dangerous expansion label."""
	if source in visited:
		return None
	finding = macro_expansion_finding(source, definitions, analysis, blocked_identifiers)
	if finding is None:
		return None
	if finding.kind == "dynamic":
		return f"dynamic {finding.name} dispatch"
	if finding.kind == "protection":
		return finding.name
	return finding.name


def dangerous_identifier(source: str, masked_source: str | None = None) -> str | None:
	if masked_source is None:
		masked_source = lex_source(source).code
	if RAW_DEL_TOKEN_PATTERN.search(masked_source):
		return "raw del"
	for proc_name in DANGEROUS_PROC_NAMES:
		if re.search(rf"(?<![A-Za-z0-9_]){proc_name}(?![A-Za-z0-9_])", masked_source):
			return proc_name
	return None


def line_number(source: str, index: int) -> int:
	return source.count("\n", 0, index) + 1


def fallback_production_files(root: Path) -> list[Path]:
	"""Find isolated-fixture sources when no production entry point exists."""
	files: set[Path] = set()
	files.update(path for path in root.glob("*.dme") if path.is_file())
	for directory_name in PRODUCTION_ROOTS:
		directory = root / directory_name
		if not directory.is_dir():
			continue
		files.update(
			path
			for path in directory.rglob("*")
			if path.is_file() and path.suffix.lower() in SOURCE_SUFFIXES
		)
	return sorted(files)


def relative_path(root: Path, path: Path) -> str:
	return path.relative_to(root).as_posix()


def include_directives(
	spliced_code: SplicedSource,
	preprocessor_source: SplicedSource,
) -> list[IncludeDirective]:
	"""Return quoted #includes and their syntactic conditional nesting depth."""
	spliced_lexed_source = lex_source(preprocessor_source.text)
	raw_includes: list[tuple[str, int, int]] = []
	for literal in spliced_lexed_source.literals:
		if preprocessor_source.text[literal.start : literal.start + 1] != '"':
			continue
		line_start = preprocessor_source.text.rfind("\n", 0, literal.start) + 1
		prefix = spliced_code.text[line_start:literal.start]
		if re.fullmatch(r"[ \t]*#[ \t]*include[ \t]*", prefix, flags=re.IGNORECASE) is None:
			continue
		line_end = preprocessor_source.text.find("\n", literal.end)
		if line_end < 0:
			line_end = len(preprocessor_source.text)
		if spliced_code.text[literal.end:line_end].strip(" \t\r"):
			continue
		raw_includes.append(
			(
				preprocessor_source.text[literal.start + 1 : literal.end - 1],
				line_start,
				preprocessor_source.original_offset(line_start),
			),
		)

	includes: list[IncludeDirective] = []
	conditional_depth = 0
	logical_directives = mask_define_directives(spliced_code.text)
	conditional_events = iter(PREPROCESSOR_CONDITIONAL_PATTERN.finditer(logical_directives))
	conditional_event = next(conditional_events, None)
	for include_path, spliced_include_start, original_include_start in raw_includes:
		while (
			conditional_event is not None
			and conditional_event.start() < spliced_include_start
		):
			if conditional_event.group("directive").lower() == "endif":
				conditional_depth = max(0, conditional_depth - 1)
			else:
				conditional_depth += 1
			conditional_event = next(conditional_events, None)
		includes.append(IncludeDirective(include_path, original_include_start, conditional_depth))
	return includes


def resolved_include_path(root: Path, including_path: Path, include_path: str) -> Path | None:
	"""Resolve both project-root and including-file-relative DM include forms."""
	normalized_path = include_path.replace("\\", "/")
	if normalized_path.startswith("/") or re.match(r"^[A-Za-z]:", normalized_path):
		return None
	relative_include = Path(normalized_path)
	candidates = (including_path.parent / relative_include, root / relative_include)
	for candidate in candidates:
		if candidate.is_file():
			return candidate.resolve()
	return None


def load_source_unit(root: Path, path: Path) -> SourceUnit:
	source = path.read_text(encoding="utf-8", errors="surrogateescape")
	spliced_source = splice_escaped_newlines(source)
	spliced_lexed_source = lex_source(spliced_source.text)
	spliced_code = SplicedSource(
		spliced_lexed_source.code,
		spliced_source.original_offsets,
		spliced_source.original_length,
	)
	preprocessor_source = SplicedSource(
		spliced_lexed_source.preprocessor_code,
		spliced_source.original_offsets,
		spliced_source.original_length,
	)
	return SourceUnit(
		path=path,
		relative_path=relative_path(root, path),
		source=source,
		lexed_source=spliced_lexed_source,
		spliced_code=spliced_code,
		preprocessor_source=preprocessor_source,
		includes=tuple(include_directives(spliced_code, preprocessor_source)),
		directives=tuple(define_directives(preprocessor_source, spliced_code)),
		macro_state_events=tuple(preprocessor_macro_state_events(spliced_code)),
	)


def source_unit_closure(
	root: Path,
	entry_point: Path,
	unit_cache: dict[Path, SourceUnit],
) -> tuple[list[SourceUnit], list[str]]:
	units: list[SourceUnit] = []
	errors: list[str] = []
	seen: set[Path] = set()
	pending = [entry_point]
	while pending:
		path = pending.pop()
		if path in seen:
			continue
		seen.add(path)
		try:
			path.relative_to(root)
		except ValueError:
			errors.append(f"{path}: compiled source include escapes the repository root")
			continue
		if not path.is_file():
			errors.append(f"{relative_path(root, path)}: compiled source include does not exist")
			continue

		unit = unit_cache.get(path)
		if unit is None:
			unit = unit_cache[path] = load_source_unit(root, path)
		units.append(unit)
		resolved_includes: list[Path] = []
		for include in unit.includes:
			include_path = include.path
			normalized_include = include_path.replace("\\", "/")
			if Path(normalized_include).suffix.lower() not in SOURCE_SUFFIXES:
				continue
			if normalized_include.startswith("/") or re.match(r"^[A-Za-z]:", normalized_include):
				errors.append(
					f"{unit.relative_path}:{line_number(unit.source, include.start)}: "
					f"compiled source include {include_path!r} escapes the repository root",
				)
				continue
			resolved_path = resolved_include_path(root, path, include_path)
			if resolved_path is None:
				if not include.conditional_depth:
					errors.append(
						f"{unit.relative_path}:{line_number(unit.source, include.start)}: "
						f"compiled source include {include_path!r} does not exist",
					)
				# DreamMaker owns evaluation and validation of syntactically
				# conditional generated includes that are absent from the checkout.
				continue
			try:
				resolved_path.relative_to(root)
			except ValueError:
				errors.append(
					f"{unit.relative_path}:{line_number(unit.source, include.start)}: "
					f"compiled source include {include_path!r} escapes the repository root",
				)
				continue
			resolved_includes.append(resolved_path)
		pending.extend(reversed(resolved_includes))
	return units, errors


def production_source_groups(root: Path) -> tuple[list[list[SourceUnit]], list[str]]:
	"""Load one isolated compiled-source closure per production entry point.

	Keeping the groups separate prevents a macro defined only for the test DME
	from changing how a production-DME source is audited. Fixture directories
	without an entry point retain the bounded root scan as one synthetic group.
	"""
	entry_points = [
		(root / file_name).resolve()
		for file_name in PRODUCTION_FILES
		if (root / file_name).is_file()
	]
	known_entry_points = set(entry_points)
	for fixture_entry_point in sorted(root.glob("*_entry.dme")):
		resolved_entry_point = fixture_entry_point.resolve()
		if resolved_entry_point not in known_entry_points:
			entry_points.append(resolved_entry_point)
			known_entry_points.add(resolved_entry_point)
	if not entry_points:
		return (
			[[load_source_unit(root, path.resolve()) for path in fallback_production_files(root)]],
			[],
		)

	unit_cache: dict[Path, SourceUnit] = {}
	source_groups: list[list[SourceUnit]] = []
	errors: list[str] = []
	for entry_point in entry_points:
		group, group_errors = source_unit_closure(root, entry_point, unit_cache)
		source_groups.append(group)
		errors.extend(group_errors)
	return source_groups, errors


def macro_definition_candidates(
	source_units: list[SourceUnit],
) -> dict[str, tuple[DefineDirective, ...]]:
	definitions: dict[str, list[DefineDirective]] = {}
	for source_unit in source_units:
		for directive in source_unit.directives:
			definitions.setdefault(directive.name, []).append(directive)
	return {name: tuple(candidates) for name, candidates in definitions.items()}


def macros_unsafe_for_nested_suppression(
	source_units: list[SourceUnit],
	definitions: dict[str, tuple[DefineDirective, ...]],
) -> frozenset[str]:
	"""Find names not definitely active before every source-order use."""
	definition_names = frozenset(definitions)
	definitely_active: set[str] = set()
	unsafe_names: set[str] = set()
	for source_unit in source_units:
		earliest_include = min((include.start for include in source_unit.includes), default=None)
		masked_source = mask_define_directives(source_unit.spliced_code.text)
		uses = iter(
			match
			for match in re.finditer(r"[A-Za-z_][A-Za-z0-9_]*", masked_source)
			if match.group(0) in definition_names
		)
		events = iter(source_unit.macro_state_events)
		use = next(uses, None)
		event = next(events, None)
		while use is not None or event is not None:
			if event is not None and (use is None or event.start <= use.start()):
				if event.action == "define":
					if (
						earliest_include is not None
						and earliest_include < source_unit.spliced_code.original_offset(event.start)
					):
						unsafe_names.add(event.name)
					if event.conditional_depth:
						unsafe_names.add(event.name)
					else:
						definitely_active.add(event.name)
				else:
					unsafe_names.add(event.name)
					definitely_active.discard(event.name)
				event = next(events, None)
				continue
			if use.group(0) not in definitely_active:
				unsafe_names.add(use.group(0))
			use = next(uses, None)
	return frozenset(unsafe_names)


def line_start_at(source: str, index: int) -> int:
	return source.rfind("\n", 0, index) + 1


def line_end_after(source: str, index: int) -> int:
	line_end = source.find("\n", max(0, index))
	return len(source) if line_end < 0 else line_end + 1


def bounded_macro_context_span(source: str, start: int, end: int) -> tuple[int, int]:
	"""Include nearby literal syntax without admitting an unbounded source region."""
	context_start = line_start_at(source, start)
	context_end = line_end_after(source, max(start, end - 1))
	if context_end - context_start > MACRO_LITERAL_CONTEXT_MAX_LENGTH:
		raise MacroExpansionOutputExceeded

	while context_start > 0:
		previous_end = context_start
		previous_start = line_start_at(source, previous_end - 1)
		previous_line = source[previous_start:previous_end].rstrip()
		while not previous_line and previous_start > 0:
			previous_end = previous_start
			previous_start = line_start_at(source, previous_end - 1)
			previous_line = source[previous_start:previous_end].rstrip()
		if not previous_line:
			break
		current_line = source[context_start:line_end_after(source, context_start)].lstrip()
		if not (
			previous_line.endswith(("(", "[", "{", ",", "."))
			or current_line.startswith((")", "]", "}", ",", "."))
		):
			break
		if context_end - previous_start > MACRO_LITERAL_CONTEXT_MAX_LENGTH:
			raise MacroExpansionOutputExceeded
		context_start = previous_start

	base_line_end = line_end_after(source, context_start)
	base_indent = indentation_width(source[context_start:base_line_end])
	used_indented_continuation = False
	while context_end < len(source):
		next_start = context_end
		next_end = line_end_after(source, next_start)
		next_line = source[next_start:next_end]
		stripped_next = next_line.lstrip()
		while not stripped_next and next_end < len(source):
			next_start = next_end
			next_end = line_end_after(source, next_start)
			next_line = source[next_start:next_end]
			stripped_next = next_line.lstrip()
		if not stripped_next:
			break
		current_line = source[line_start_at(source, context_end - 1):context_end].rstrip()
		indented_continuation = (
			not used_indented_continuation
			and indentation_width(next_line) > base_indent
		)
		if not (
			indented_continuation
			or current_line.endswith(("(", "[", "{", ",", "."))
			or stripped_next.startswith((")", "]", "}", ",", "."))
		):
			break
		if next_end - context_start > MACRO_LITERAL_CONTEXT_MAX_LENGTH:
			raise MacroExpansionOutputExceeded
		context_end = next_end
		used_indented_continuation = used_indented_continuation or indented_continuation

	return context_start, context_end


def indentation_width(line: str) -> int:
	return len(line) - len(line.lstrip(" \t"))


def absolute_declaration(line: str) -> tuple[str, str] | None:
	match = ABSOLUTE_DECLARATION_PATTERN.match(line)
	if match is None:
		return None
	path = match.group(1)
	following = line[match.end() :]
	kind = "proc" if following.lstrip(" \t").startswith("(") or "/proc/" in path else "type"
	if path.endswith("/proc"):
		kind = "namespace"
	return path, kind


def relative_declaration_kind(line: str, parent_kind: str | None) -> str | None:
	if parent_kind not in ("type", "namespace"):
		return None
	stripped = line.strip()
	if stripped == "proc":
		return "namespace"
	if not re.match(r"^(?:proc/)?[A-Za-z_][A-Za-z0-9_/]*(?:[ \t]*\(|[ \t]*$)", stripped):
		return None
	return "proc" if "(" in stripped or stripped.startswith("proc/") else "type"


def enclosing_declaration_kind(masked_source: str, target_index: int) -> str | None:
	"""Return the indentation parent kind for a relative declaration candidate."""
	stack: list[tuple[int, str]] = []
	target_line_start = line_start_at(masked_source, target_index)
	for line in masked_source[:target_line_start].splitlines():
		if not line.strip() or line.lstrip().startswith("#"):
			continue
		indent = indentation_width(line)
		while stack and stack[-1][0] >= indent:
			stack.pop()

		absolute = absolute_declaration(line)
		if absolute is not None:
			stack.append((indent, absolute[1]))
			continue

		parent_kind = stack[-1][1] if stack else None
		relative_kind = relative_declaration_kind(line, parent_kind)
		if relative_kind is not None:
			stack.append((indent, relative_kind))

	target_line = masked_source[target_line_start : masked_source.find("\n", target_line_start)]
	target_indent = indentation_width(target_line)
	while stack and stack[-1][0] >= target_indent:
		stack.pop()
	return stack[-1][1] if stack else None


def is_proc_declaration(masked_source: str, token_start: int) -> bool:
	line_start = masked_source.rfind("\n", 0, token_start) + 1
	prefix = masked_source[line_start:token_start]
	if PROC_DECLARATION_PREFIX_PATTERN.fullmatch(prefix):
		return True
	if prefix.strip() not in ("", "proc/"):
		return False
	return enclosing_declaration_kind(masked_source, token_start) in ("type", "namespace")


def source_anchor(
	masked_source: str,
	token_start: int,
	directives: list[DefineDirective],
) -> str:
	for directive in directives:
		if directive.start <= token_start < directive.end:
			return f"#define {directive.name}"

	line_start = line_start_at(masked_source, token_start)
	if indentation_width(masked_source[line_start:token_start]) == 0:
		return "<top-level>"
	anchor = "<indented-without-declaration>"
	for match in ABSOLUTE_DECLARATION_PATTERN.finditer(masked_source, 0, token_start):
		anchor = match.group(1)
	return anchor


def member_call_name(masked_source: str, token_start: int, proc_name: str) -> str:
	"""Return a normalized trailing member chain for an exact call allowance."""
	parts = [proc_name]
	cursor = token_start
	while cursor:
		operator = cursor - 1
		while operator >= 0 and masked_source[operator] in " \t":
			operator -= 1
		if operator < 0 or masked_source[operator] not in ".:":
			break

		identifier_end = operator
		identifier_start = identifier_end - 1
		while identifier_start >= 0 and masked_source[identifier_start] in " \t":
			identifier_start -= 1
		identifier_end = identifier_start + 1
		while identifier_start >= 0 and (
			masked_source[identifier_start].isalnum() or masked_source[identifier_start] == "_"
		):
			identifier_start -= 1
		identifier_start += 1
		if identifier_start == identifier_end:
			parts.insert(0, "<expression>")
			break
		parts.insert(0, masked_source[identifier_start:identifier_end])
		cursor = identifier_start
	return ".".join(parts)


def audit_raw_del(
	source_unit: SourceUnit,
	counts: Counter[tuple[str, str, str]],
) -> list[str]:
	path = source_unit.relative_path
	masked_source = source_unit.lexed_source.code
	directives = list(source_unit.directives)
	errors: list[str] = []
	for match in RAW_DEL_TOKEN_PATTERN.finditer(masked_source):
		line = source_unit.original_line(match.start())
		if source_unit.spliced_code.crosses_splice(match.start(), match.end()):
			errors.append(f"{path}:{line}: preprocessor constructs raw del through line continuation")
		opening_paren = match.end()
		while opening_paren < len(masked_source) and masked_source[opening_paren].isspace():
			opening_paren += 1
		if source_unit.spliced_code.crosses_splice(max(match.end() - 1, 0), opening_paren + 1):
			errors.append(f"{path}:{line}: raw del token is not a direct allowlisted del() call")
		if opening_paren >= len(masked_source) or masked_source[opening_paren] != "(":
			if opening_paren < len(masked_source) and masked_source[opening_paren] != "\\":
				errors.append(f"{path}:{line}: statement-form del is forbidden; use qdel()")
			else:
				errors.append(
					f"{path}:{line}: raw del token is not a direct allowlisted del() call",
				)
			continue

		expression, _ = call_expression(masked_source, opening_paren)
		if expression is None:
			errors.append(f"{path}:{line}: malformed raw del() call has no closing parenthesis")
			continue

		anchor = source_anchor(masked_source, match.start(), directives)
		key = (path, anchor, expression)
		allowance = RAW_DEL_ALLOWANCES.get(key)
		if allowance is None:
			errors.append(
				f"{path}:{line}: del({expression}) is not allowlisted under source anchor {anchor}",
			)
			continue

		counts[key] += 1
		if counts[key] > allowance:
			errors.append(f"{path}:{line}: del({expression}) exceeds its allowance of {allowance}")
	return errors


def audit_hard_delete(
	source_unit: SourceUnit,
	counts: Counter[tuple[str, str, str, str]],
) -> list[str]:
	path = source_unit.relative_path
	masked_source = source_unit.lexed_source.code
	directives = list(source_unit.directives)
	errors: list[str] = []
	for match in HARD_DELETE_CALL_PATTERN.finditer(masked_source):
		hard_delete_start = match.start("name")
		if is_proc_declaration(masked_source, hard_delete_start):
			continue
		line = source_unit.original_line(match.start())
		expression, _ = call_expression(masked_source, match.end() - 1)
		if expression is None:
			errors.append(f"{path}:{line}: malformed HardDelete() call has no closing parenthesis")
			continue
		callee = member_call_name(masked_source, hard_delete_start, "HardDelete")
		anchor = source_anchor(masked_source, hard_delete_start, directives)
		key = (path, anchor, callee, expression)
		allowance = HARD_DELETE_ALLOWANCES.get(key)
		if allowance is None:
			errors.append(
				f"{path}:{line}: {callee}({expression}) is not allowlisted under source anchor {anchor}",
			)
			continue
		counts[key] += 1
		if counts[key] > allowance:
			errors.append(
				f"{path}:{line}: {callee}({expression}) exceeds its allowance of {allowance}",
			)
	return errors


def dynamic_dispatches(source: str, lexed_source: LexedSource) -> list[tuple[int, str]]:
	"""Return constant dangerous proc names used by dynamic call()."""
	dispatches: list[tuple[int, str]] = []
	masked_source = lexed_source.code
	for match in DYNAMIC_CALL_PATTERN.finditer(masked_source):
		_, closing_paren = call_expression(masked_source, match.end() - 1)
		if closing_paren >= len(masked_source):
			continue
		arguments = masked_source[match.end() : closing_paren]
		dangerous_name = next(
			(
				name
				for name in DANGEROUS_PROC_NAMES
				if re.search(rf"(?<![A-Za-z0-9_]){re.escape(name)}(?![A-Za-z0-9_])", arguments)
			),
			None,
		)
		if dangerous_name is None:
			for literal in lexed_source.literals:
				if not (match.end() <= literal.start and literal.end <= closing_paren + 1):
					continue
				if literal.value in DANGEROUS_PROC_NAMES:
					dangerous_name = literal.value
					break
				for name in DANGEROUS_PROC_NAMES:
					if literal.value and literal.value.endswith(f"/proc/{name}"):
						dangerous_name = name
						break
				if dangerous_name is not None:
					break
		if dangerous_name is not None:
			dispatches.append((match.start(), dangerous_name))
	return dispatches


def audit_dangerous_dispatch(
	source_unit: SourceUnit,
) -> list[str]:
	path = source_unit.relative_path
	lexed_source = source_unit.lexed_source
	errors: list[str] = []
	masked_source = lexed_source.code

	for match in DEL_CALL_PATTERN.finditer(masked_source):
		if is_proc_declaration(masked_source, match.start()):
			continue
		errors.append(
			f"{path}:{source_unit.original_line(match.start())}: direct Del() dispatch is forbidden; use qdel()",
		)

	for dispatch_start, dangerous_name in dynamic_dispatches(source_unit.source, lexed_source):
		errors.append(
			f"{path}:{source_unit.original_line(dispatch_start)}: dynamic {dangerous_name} dispatch is forbidden",
		)

	for match in PROC_REFERENCE_PATTERN.finditer(masked_source):
		expression, _ = call_expression(masked_source, match.end() - 1)
		if expression is None:
			continue
		proc_name = expression.rsplit(",", maxsplit=1)[-1]
		for dangerous_name in DANGEROUS_PROC_NAMES:
			if proc_name == dangerous_name or proc_name.endswith(f"/proc/{dangerous_name}"):
				errors.append(
					f"{path}:{source_unit.original_line(match.start())}: {dangerous_name} proc reference is forbidden",
				)
				break

	for match in PROC_PATH_PATTERN.finditer(masked_source):
		proc_name = match.group("name")
		proc_name_start = match.start("name")
		following = match.end("name")
		while following < len(masked_source) and masked_source[following].isspace():
			following += 1
		if (
			following < len(masked_source)
			and masked_source[following] == "("
			and is_proc_declaration(masked_source, proc_name_start)
		):
			continue
		errors.append(
			f"{path}:{source_unit.original_line(match.start())}: {proc_name} proc path reference is forbidden",
		)
	return errors


def macro_call_chain_end(masked_source: str, identifier_end: int) -> int:
	"""Include a macro argument list and any immediately invoked result."""
	invocation_end = identifier_end
	cursor = identifier_end
	while True:
		while cursor < len(masked_source) and masked_source[cursor] in " \t":
			cursor += 1
		if cursor >= len(masked_source) or masked_source[cursor] != "(":
			return invocation_end
		arguments, closing_paren = macro_call_arguments(masked_source, cursor, masked_source)
		if arguments is None:
			return invocation_end
		invocation_end = closing_paren + 1
		cursor = invocation_end


def outermost_macro_invocations(
	source: str,
	masked_source: str,
	definitions: dict[str, tuple[DefineDirective, ...]],
	analysis: MacroExpansionAnalysis,
	non_suppressing_names: frozenset[str] = frozenset(),
) -> list[tuple[int, int, str]]:
	"""Locate known outer invocations without suppressing macros under unknown syntax."""
	invocations: list[tuple[int, int, str]] = []
	consumed_until = 0
	for match in re.finditer(r"[A-Za-z_][A-Za-z0-9_]*", masked_source):
		if match.start() < consumed_until:
			continue
		candidates = macro_invocation_candidates(
			source,
			masked_source,
			match,
			definitions,
			analysis,
		)
		if not candidates:
			continue
		invocation_end = macro_call_chain_end(masked_source, match.end())
		invocations.append((match.start(), invocation_end, match.group(0)))
		if match.group(0) not in non_suppressing_names:
			consumed_until = invocation_end
	return invocations


def protection_call_diagnostic(
	path: str,
	line: int,
	macro: str,
	expression: str,
	counts: Counter[tuple[str, str, str]] | None,
) -> str | None:
	"""Apply the same protection policy to direct and macro-expanded calls."""
	if ATOM_ROOT_PATTERN.match(expression):
		return f"{path}:{line}: {macro}({expression}) must not protect atom or movable roots"

	key = (path, macro, expression)
	allowance = PROTECTION_ALLOWANCES.get(key)
	if allowance is None:
		return f"{path}:{line}: {macro}({expression}) is not allowlisted"
	if counts is None:
		return f"{path}:{line}: macro-expanded {macro}({expression}) is not an exact source allowance"

	counts[key] += 1
	if counts[key] > allowance:
		return f"{path}:{line}: {macro}({expression}) exceeds its allowance of {allowance}"
	return None


def masked_protection_directive_body(path: str, directive: DefineDirective) -> str:
	"""Blank only direct protection calls and exact raw-del allowances in a protection body."""
	body = directive.body
	masked_body = lex_source(body).code
	ranges: list[tuple[int, int]] = []
	for match in PROTECTION_PATTERN.finditer(masked_body):
		_, closing_paren = call_expression(masked_body, match.end() - 1)
		if closing_paren < len(masked_body):
			ranges.append((match.start(), closing_paren + 1))

	anchor = f"#define {directive.name}"
	for match in RAW_DEL_TOKEN_PATTERN.finditer(masked_body):
		opening_paren = match.end()
		while opening_paren < len(masked_body) and masked_body[opening_paren].isspace():
			opening_paren += 1
		if opening_paren >= len(masked_body) or masked_body[opening_paren] != "(":
			continue
		expression, closing_paren = call_expression(masked_body, opening_paren)
		if expression is None or (path, anchor, expression) not in RAW_DEL_ALLOWANCES:
			continue
		ranges.append((match.start(), closing_paren + 1))

	if not ranges:
		return body
	characters = list(body)
	for start, end in ranges:
		for index in range(start, end):
			characters[index] = "\n" if body[index] == "\n" else " "
	return "".join(characters)


def audit_preprocessor_obfuscation(
	source_unit: SourceUnit,
	definitions: dict[str, tuple[DefineDirective, ...]],
	analysis: MacroExpansionAnalysis,
	non_suppressing_names: frozenset[str],
) -> list[str]:
	analysis.begin_source()
	path = source_unit.relative_path
	source = source_unit.source
	masked_source = source_unit.spliced_code.text
	directives = source_unit.directives
	errors: list[str] = []
	seen_errors: set[str] = set()

	def add_error(error: str) -> None:
		if error not in seen_errors:
			seen_errors.add(error)
			errors.append(error)

	def budget_error(line: int, error: Exception) -> list[str]:
		if isinstance(error, MacroExpansionOutputExceeded):
			add_error(
				f"{path}:{line}: macro expansion output exceeds its size budget; refusing unchecked source",
			)
		else:
			add_error(
				f"{path}:{line}: macro expansion analysis exceeded its work budget; refusing unchecked source",
			)
		return errors

	def record_finding(line: int, finding: MacroExpansionFinding | None) -> None:
		if finding is None:
			return
		if finding.kind == "identifier":
			add_error(f"{path}:{line}: macro expansion constructs {finding.name}")
		elif finding.kind == "dynamic":
			add_error(f"{path}:{line}: dynamic {finding.name} dispatch is forbidden")
		elif finding.kind == "protection" and finding.expression is not None:
			diagnostic = protection_call_diagnostic(
				path,
				line,
				finding.name,
				finding.expression,
				counts=None,
			)
			if diagnostic is not None:
				add_error(diagnostic)

	for directive in directives:
		upper_name = directive.name.upper()
		directive_code = lex_source(directive.body).code
		directive_line = source_unit.original_line(directive.start)
		if upper_name not in PROTECTION_MACROS:
			for protection_macro in PROTECTION_MACROS:
				if re.search(
					rf"(?<![A-Za-z0-9_]){protection_macro}(?![A-Za-z0-9_])",
					directive_code,
					flags=re.IGNORECASE,
				):
					add_error(
						f"{path}:{directive_line}: macro {directive.name} aliases {protection_macro}",
					)
					break

		direct_raw_alias = False
		for raw_match in RAW_DEL_TOKEN_PATTERN.finditer(directive_code):
			following = raw_match.end()
			while following < len(directive_code) and directive_code[following].isspace():
				following += 1
			if following == len(directive_code) or directive_code[following] != "(":
				add_error(
					f"{path}:{directive_line}: macro {directive.name} aliases raw del",
				)
				direct_raw_alias = True
				break

		try:
			expansion_source = directive.body
			if upper_name in PROTECTION_MACROS:
				analysis.consume_work(max(1, len(expansion_source) // 64))
				expansion_source = masked_protection_directive_body(path, directive)
			dangerous_name = dangerous_macro_expansion(
				expansion_source,
				definitions,
				analysis,
				blocked_identifiers=frozenset(
					(directive.parameters or ()) + (directive.name,),
				),
			)
		except (MacroExpansionBudgetExceeded, MacroExpansionOutputExceeded, RecursionError) as error:
			return budget_error(directive_line, error)
		if dangerous_name is not None and not (dangerous_name == "raw del" and direct_raw_alias):
			add_error(
				f"{path}:{directive_line}: macro {directive.name} aliases or wraps {dangerous_name}",
			)

	# Both streams are globally line-spliced and remain position-aligned. The
	# code stream locates executable macro tokens; the preprocessor stream keeps
	# literal arguments available for stringification and output-size accounting.
	macro_code = mask_define_directives(source_unit.spliced_code.text)
	macro_source = mask_define_directives(source_unit.preprocessor_source.text)
	try:
		macro_invocations = outermost_macro_invocations(
			macro_source,
			macro_code,
			definitions,
			analysis,
			non_suppressing_names,
		)
	except (MacroExpansionBudgetExceeded, MacroExpansionOutputExceeded, RecursionError) as error:
		return budget_error(source_unit.original_line(0), error)
	context_seeds: set[tuple[int, int]] = set()
	for invocation in macro_invocations:
		line_start = macro_code.rfind("\n", 0, invocation[0]) + 1
		line_end = macro_code.find("\n", invocation[1])
		if line_end < 0:
			line_end = len(macro_code)
		context_seeds.add((line_start, line_end))
	whitespace_run: list[tuple[int, int, str]] = []
	for invocation in macro_invocations:
		if (
			whitespace_run
			and whitespace_run[-1][1] <= invocation[0]
			and not macro_code[whitespace_run[-1][1] : invocation[0]].strip()
		):
			whitespace_run.append(invocation)
			continue
		if len(whitespace_run) >= 2:
			context_seeds.add((whitespace_run[0][0], whitespace_run[-1][1]))
		whitespace_run = [invocation]
	if len(whitespace_run) >= 2:
		context_seeds.add((whitespace_run[0][0], whitespace_run[-1][1]))
	context_spans: set[tuple[int, int]] = set()
	for seed_start, seed_end in context_seeds:
		try:
			context_spans.add(bounded_macro_context_span(macro_code, seed_start, seed_end))
		except (MacroExpansionBudgetExceeded, MacroExpansionOutputExceeded, RecursionError) as error:
			return budget_error(source_unit.original_line(seed_start), error)
	for span_start, span_end in sorted(context_spans):
		line = source_unit.original_line(span_start)
		try:
			analysis.consume_work(max(1, (span_end - span_start) // 64))
			context_characters = list(macro_source[span_start:span_end])
			for invocation_start, invocation_end, macro_name in macro_invocations:
				if (
					macro_name.upper() not in PROTECTION_MACROS
					or invocation_start < span_start
					or invocation_end > span_end
				):
					continue
				for index in range(invocation_start - span_start, invocation_end - span_start):
					context_characters[index] = (
						"\n" if macro_source[span_start + index] == "\n" else " "
					)
			context_source = "".join(context_characters)
			if not any(
				identifier.group(0) in definitions
				for identifier in re.finditer(
					r"[A-Za-z_][A-Za-z0-9_]*",
					lex_source(context_source).code,
				)
			):
				continue
			context_code = lex_source(context_source).code
			for pattern in (
				RAW_DEL_TOKEN_PATTERN,
				*DANGEROUS_PROC_TOKEN_PATTERNS,
			):
				for match in pattern.finditer(context_code):
					for index in range(match.start(), match.end()):
						context_characters[index] = " "
			context_source = "".join(context_characters)
			finding = macro_expansion_finding(
				context_source,
				definitions,
				analysis,
			)
		except (MacroExpansionBudgetExceeded, MacroExpansionOutputExceeded, RecursionError) as error:
			return budget_error(line, error)
		record_finding(line, finding)
	for invocation_start, invocation_end, macro_name in macro_invocations:
		if macro_name.upper() in PROTECTION_MACROS:
			continue
		invocation = macro_source[invocation_start:invocation_end]
		line = source_unit.original_line(invocation_start)
		try:
			finding = macro_expansion_finding(invocation, definitions, analysis)
		except (MacroExpansionBudgetExceeded, MacroExpansionOutputExceeded, RecursionError) as error:
			return budget_error(line, error)
		record_finding(line, finding)

	# A macro used as a call() argument is not syntactically part of the macro's
	# own invocation. Expand only call()'s proc-name argument as a second bounded
	# view; expanding an unrelated target or later invocation arguments would turn
	# large ordinary expressions into unnecessary preprocessor work.
	for match in DYNAMIC_CALL_PATTERN.finditer(macro_code):
		call_arguments, _ = macro_call_arguments(
			macro_source,
			match.end() - 1,
			macro_code,
		)
		if not call_arguments:
			continue
		proc_name_source = call_arguments[-1]
		proc_name_code = lex_source(proc_name_source).code
		if not any(
			identifier.group(0) in definitions
			for identifier in re.finditer(r"[A-Za-z_][A-Za-z0-9_]*", proc_name_code)
		):
			continue
		line = source_unit.original_line(match.start())
		try:
			expansions = macro_expansion_variants(proc_name_source, definitions, analysis)
		except (MacroExpansionBudgetExceeded, MacroExpansionOutputExceeded, RecursionError) as error:
			return budget_error(line, error)
		for expansion in expansions:
			expanded_call = f"call({expansion})"
			for _, dynamic_name in dynamic_dispatches(expanded_call, lex_source(expanded_call)):
				add_error(f"{path}:{line}: dynamic {dynamic_name} dispatch is forbidden")

	for match in DEL_TOKEN_PASTE_PATTERN.finditer(masked_source):
		add_error(
			f"{path}:{source_unit.original_line(match.start())}: preprocessor constructs raw del through token pasting",
		)
	return errors


def audit_protection_macros(
	source_unit: SourceUnit,
	counts: Counter[tuple[str, str, str]],
) -> list[str]:
	path = source_unit.relative_path
	masked_source = source_unit.lexed_source.code
	errors: list[str] = []
	macro_source = mask_define_directives(masked_source)
	for match in PROTECTION_PATTERN.finditer(macro_source):
		macro = match.group(1).upper()
		expression, _ = call_expression(macro_source, match.end() - 1)
		line = source_unit.original_line(match.start())
		if expression is None:
			errors.append(f"{path}:{line}: malformed {macro}() call has no closing parenthesis")
			continue
		diagnostic = protection_call_diagnostic(path, line, macro, expression, counts)
		if diagnostic is not None:
			errors.append(diagnostic)
	return errors


def audit_exact_inventory(
	raw_del_counts: Counter[tuple[str, str, str]],
	hard_delete_counts: Counter[tuple[str, str, str, str]],
	protection_counts: Counter[tuple[str, str, str]],
) -> list[str]:
	errors: list[str] = []
	for (path, anchor, expression), expected in RAW_DEL_ALLOWANCES.items():
		actual = raw_del_counts[(path, anchor, expression)]
		if actual < expected:
			errors.append(
				f"{path}: missing required raw-del allowance del({expression}) under {anchor}; expected exactly {expected}, found {actual}",
			)
	for (path, anchor, callee, expression), expected in HARD_DELETE_ALLOWANCES.items():
		actual = hard_delete_counts[(path, anchor, callee, expression)]
		if actual < expected:
			errors.append(
				f"{path}: missing required HardDelete allowance {callee}({expression}) under {anchor}; expected exactly {expected}, found {actual}",
			)
	for (path, macro, expression), expected in PROTECTION_ALLOWANCES.items():
		actual = protection_counts[(path, macro, expression)]
		if actual < expected:
			errors.append(
				f"{path}: missing required protected-datum allowance {macro}({expression}); expected exactly {expected}, found {actual}",
			)
	return errors


def audit(root: Path, enforce_exact_inventory: bool = True) -> list[str]:
	root = root.resolve()
	source_groups, discovery_errors = production_source_groups(root)
	errors = list(dict.fromkeys(discovery_errors))
	raw_del_counts: Counter[tuple[str, str, str]] = Counter()
	hard_delete_counts: Counter[tuple[str, str, str, str]] = Counter()
	protection_counts: Counter[tuple[str, str, str]] = Counter()
	unique_source_units: dict[Path, SourceUnit] = {}
	definition_contexts: dict[
		Path,
		list[
			tuple[
				dict[str, tuple[DefineDirective, ...]],
				MacroExpansionAnalysis,
				frozenset[str],
			]
		],
	] = {}
	for source_group in source_groups:
		definitions = macro_definition_candidates(source_group)
		non_suppressing_names = macros_unsafe_for_nested_suppression(source_group, definitions)
		analysis = MacroExpansionAnalysis(
			remaining_work=MACRO_EXPANSION_WORK_BUDGET,
			remaining_output=MACRO_EXPANSION_OUTPUT_BUDGET,
		)
		for source_unit in source_group:
			unique_source_units.setdefault(source_unit.path, source_unit)
			definition_contexts.setdefault(source_unit.path, []).append(
				(definitions, analysis, non_suppressing_names),
			)

	seen_macro_errors: set[str] = set()
	for source_unit in unique_source_units.values():
		for definitions, analysis, non_suppressing_names in definition_contexts[source_unit.path]:
			for error in audit_preprocessor_obfuscation(
				source_unit,
				definitions,
				analysis,
				non_suppressing_names,
			):
				if error in seen_macro_errors:
					continue
				seen_macro_errors.add(error)
				errors.append(error)
		errors.extend(audit_raw_del(source_unit, raw_del_counts))
		errors.extend(audit_hard_delete(source_unit, hard_delete_counts))
		errors.extend(audit_dangerous_dispatch(source_unit))
		errors.extend(audit_protection_macros(source_unit, protection_counts))
	if enforce_exact_inventory:
		errors.extend(audit_exact_inventory(raw_del_counts, hard_delete_counts, protection_counts))
	return errors


def main() -> int:
	parser = argparse.ArgumentParser(description=__doc__)
	parser.add_argument("root", nargs="?", default=".", type=Path, help="repository root to scan")
	parser.add_argument(
		"--allow-partial-inventory",
		action="store_true",
		help="skip missing-entry checks for isolated test fixtures; unknown and excess uses still fail",
	)
	args = parser.parse_args()
	root = args.root.resolve()
	if not root.is_dir():
		parser.error(f"repository root is not a directory: {root}")

	errors = audit(root, enforce_exact_inventory=not args.allow_partial_inventory)
	if errors:
		for error in errors:
			print(error)
		print(f"Raw del policy failed with {len(errors)} violation(s).")
		return 1

	print("Raw del policy passed.")
	return 0


if __name__ == "__main__":
	sys.exit(main())
