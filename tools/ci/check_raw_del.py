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
from dataclasses import dataclass
from pathlib import Path


PRODUCTION_ROOTS = ("code", "modular_nova", "modular_aphelion", "interface", "_maps")
PRODUCTION_FILES = ("__odlint.dm", "tgstation.dme", "tgstation.test.dme")
SOURCE_SUFFIXES = frozenset((".dm", ".dme"))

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
DEL_LINE_CONTINUATION_PATTERN = re.compile(
	r"(?<![A-Za-z0-9_])(?:d\\\r?\ne(?:\\\r?\n)?l|de\\\r?\nl|del[ \t]*\\\r?\n)",
)
PROTECTION_MACROS = ("GENERAL_PROTECT_DATUM", "TGS_PROTECT_DATUM")
DANGEROUS_PROC_NAMES = ("Del", "HardDelete")


@dataclass(frozen=True)
class StringLiteral:
	start: int
	end: int
	value: str | None
	kind: str


@dataclass(frozen=True)
class LexedSource:
	code: str
	literals: tuple[StringLiteral, ...]


@dataclass(frozen=True)
class DefineDirective:
	name: str
	parameters: tuple[str, ...] | None
	body: str
	start: int
	end: int


@dataclass(frozen=True)
class SourceUnit:
	path: Path
	relative_path: str
	source: str
	lexed_source: LexedSource
	directives: tuple[DefineDirective, ...]


def blank_character(output: list[str], source: str, index: int) -> None:
	output[index] = "\n" if source[index] == "\n" else " "


def lex_source(source: str) -> LexedSource:
	"""Mask non-code DM text while preserving executable string interpolation.

	DM has ordinary strings, document strings, and three raw-string spellings.
	The scanner keeps source length/newlines stable so diagnostics retain exact
	locations and records constant string values for dynamic-proc auditing.
	"""
	output = list(source)
	literals: list[StringLiteral] = []
	source_length = len(source)

	def blank_range(start: int, end: int) -> None:
		for index in range(start, min(end, source_length)):
			blank_character(output, source, index)

	def scan_line_comment(start: int) -> int:
		index = start
		while index < source_length:
			blank_character(output, source, index)
			index += 1
			if source[index - 1] == "\n":
				break
		return index

	def scan_block_comment(start: int) -> int:
		depth = 1
		index = start
		blank_range(index, index + 2)
		index += 2
		while index < source_length and depth:
			if source.startswith("/*", index):
				blank_range(index, index + 2)
				depth += 1
				index += 2
				continue
			if source.startswith("*/", index):
				blank_range(index, index + 2)
				depth -= 1
				index += 2
				continue
			blank_character(output, source, index)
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
	return LexedSource("".join(output), tuple(literals))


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


def define_directives(masked_source: str) -> list[DefineDirective]:
	"""Return preprocessor definitions with physical continuations collapsed."""
	lines = masked_source.splitlines(keepends=True)
	directives: list[DefineDirective] = []
	line_index = 0
	offset = 0
	while line_index < len(lines):
		line = lines[line_index]
		if not re.match(r"^\s*#\s*define\b", line, re.IGNORECASE):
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
			if match.group(2) is not None:
				parameters = tuple(
					parameter.strip()
					for parameter in match.group(2).split(",")
					if parameter.strip()
				)
			directives.append(
				DefineDirective(match.group(1), parameters, match.group(3).strip(), start, offset),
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


def macro_call_arguments(source: str, opening_paren: int) -> tuple[list[str] | None, int]:
	depth = 1
	argument_start = opening_paren + 1
	arguments: list[str] = []
	index = argument_start
	while index < len(source):
		character = source[index]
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


def substitute_macro(directive: DefineDirective, arguments: list[str]) -> str:
	expansion = directive.body
	if directive.parameters is None:
		return expansion
	for parameter, argument in zip(directive.parameters, arguments, strict=False):
		if not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", parameter):
			continue
		expansion = re.sub(
			rf"(?<![A-Za-z0-9_]){re.escape(parameter)}(?![A-Za-z0-9_])",
			lambda _match, replacement=argument: replacement,
			expansion,
		)
	return expansion


def expand_macros(
	source: str,
	definitions: dict[str, DefineDirective],
	max_depth: int = 4,
) -> str:
	"""Perform bounded expansion sufficient for aliases, wrappers, and ## joins."""
	expanded = source
	for _ in range(max_depth):
		output: list[str] = []
		cursor = 0
		changed = False
		for match in re.finditer(r"[A-Za-z_][A-Za-z0-9_]*", expanded):
			if match.start() < cursor:
				continue
			directive = definitions.get(match.group(0))
			if directive is None:
				continue
			output.append(expanded[cursor : match.start()])
			if directive.parameters is None:
				output.append(directive.body)
				cursor = match.end()
				changed = True
				continue

			opening_paren = match.end()
			while opening_paren < len(expanded) and expanded[opening_paren] in " \t":
				opening_paren += 1
			if opening_paren >= len(expanded) or expanded[opening_paren] != "(":
				output.append(expanded[match.start() : match.end()])
				cursor = match.end()
				continue
			arguments, closing_paren = macro_call_arguments(expanded, opening_paren)
			if arguments is None:
				output.append(expanded[match.start() : match.end()])
				cursor = match.end()
				continue
			output.append(substitute_macro(directive, arguments))
			cursor = closing_paren + 1
			changed = True

		if cursor:
			output.append(expanded[cursor:])
			expanded = "".join(output)
		pasted = re.sub(r"[ \t]*##[ \t]*", "", expanded)
		changed = changed or pasted != expanded
		expanded = pasted
		if not changed:
			break
	return expanded


def dangerous_identifier(source: str) -> str | None:
	if RAW_DEL_TOKEN_PATTERN.search(source):
		return "raw del"
	for proc_name in DANGEROUS_PROC_NAMES:
		if re.search(rf"(?<![A-Za-z0-9_]){proc_name}(?![A-Za-z0-9_])", source):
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


def include_directives(source: str, lexed_source: LexedSource) -> list[tuple[str, int]]:
	"""Return quoted #include paths without trusting comments or string contents."""
	includes: list[tuple[str, int]] = []
	for literal in lexed_source.literals:
		if source[literal.start : literal.start + 1] != '"':
			continue
		line_start = source.rfind("\n", 0, literal.start) + 1
		prefix = lexed_source.code[line_start:literal.start]
		if re.fullmatch(r"[ \t]*#[ \t]*include[ \t]*", prefix, flags=re.IGNORECASE) is None:
			continue
		line_end = source.find("\n", literal.end)
		if line_end < 0:
			line_end = len(source)
		if lexed_source.code[literal.end:line_end].strip(" \t\r"):
			continue
		includes.append((source[literal.start + 1 : literal.end - 1], line_start))
	return includes


def resolved_include_path(root: Path, including_path: Path, include_path: str) -> Path | None:
	"""Resolve both project-root and including-file-relative DM include forms."""
	normalized_path = include_path.replace("\\", "/")
	if normalized_path.startswith("/") or re.match(r"^[A-Za-z]:", normalized_path):
		return None
	relative_include = Path(normalized_path)
	candidates = (root / relative_include, including_path.parent / relative_include)
	for candidate in candidates:
		if candidate.is_file():
			return candidate.resolve()
	return None


def load_source_unit(root: Path, path: Path) -> SourceUnit:
	source = path.read_text(encoding="utf-8", errors="surrogateescape")
	lexed_source = lex_source(source)
	return SourceUnit(
		path=path,
		relative_path=relative_path(root, path),
		source=source,
		lexed_source=lexed_source,
		directives=tuple(define_directives(lexed_source.code)),
	)


def production_source_units(root: Path) -> tuple[list[SourceUnit], list[str]]:
	"""Load the compiled DM include closure, or isolated fixture sources.

	Real checkouts are rooted at the production and test DME plus the OpenDream
	lint entry point. Fixture directories intentionally omit those entry points
	unless they are testing include behavior, so they retain bounded root scans.
	"""
	entry_points = [
		(root / file_name).resolve()
		for file_name in PRODUCTION_FILES
		if (root / file_name).is_file()
	]
	if not entry_points:
		return (
			[load_source_unit(root, path.resolve()) for path in fallback_production_files(root)],
			[],
		)

	units: list[SourceUnit] = []
	errors: list[str] = []
	seen: set[Path] = set()
	pending = list(reversed(entry_points))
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

		unit = load_source_unit(root, path)
		units.append(unit)
		resolved_includes: list[Path] = []
		for include_path, include_start in include_directives(unit.source, unit.lexed_source):
			if Path(include_path.replace("\\", "/")).suffix.lower() not in SOURCE_SUFFIXES:
				continue
			resolved_path = resolved_include_path(root, path, include_path)
			if resolved_path is None:
				errors.append(
					f"{unit.relative_path}:{line_number(unit.source, include_start)}: "
					f"compiled source include {include_path!r} does not exist or escapes the repository root",
				)
				continue
			try:
				resolved_path.relative_to(root)
			except ValueError:
				errors.append(
					f"{unit.relative_path}:{line_number(unit.source, include_start)}: "
					f"compiled source include {include_path!r} escapes the repository root",
				)
				continue
			resolved_includes.append(resolved_path)
		pending.extend(reversed(resolved_includes))
	return units, errors


def line_start_at(source: str, index: int) -> int:
	return source.rfind("\n", 0, index) + 1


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
	path: str,
	source: str,
	masked_source: str,
	directives: list[DefineDirective],
	counts: Counter[tuple[str, str, str]],
) -> list[str]:
	errors: list[str] = []
	for match in RAW_DEL_TOKEN_PATTERN.finditer(masked_source):
		line = line_number(source, match.start())
		opening_paren = match.end()
		while opening_paren < len(masked_source) and masked_source[opening_paren].isspace():
			opening_paren += 1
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
	path: str,
	source: str,
	masked_source: str,
	directives: list[DefineDirective],
	counts: Counter[tuple[str, str, str, str]],
) -> list[str]:
	errors: list[str] = []
	for match in HARD_DELETE_CALL_PATTERN.finditer(masked_source):
		hard_delete_start = match.start("name")
		if is_proc_declaration(masked_source, hard_delete_start):
			continue
		line = line_number(source, match.start())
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


def audit_dangerous_dispatch(
	path: str,
	source: str,
	lexed_source: LexedSource,
) -> list[str]:
	errors: list[str] = []
	masked_source = lexed_source.code

	for match in DEL_CALL_PATTERN.finditer(masked_source):
		if is_proc_declaration(masked_source, match.start()):
			continue
		errors.append(
			f"{path}:{line_number(source, match.start())}: direct Del() dispatch is forbidden; use qdel()",
		)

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
			errors.append(
				f"{path}:{line_number(source, match.start())}: dynamic {dangerous_name} dispatch is forbidden",
			)

	for match in PROC_REFERENCE_PATTERN.finditer(masked_source):
		expression, _ = call_expression(masked_source, match.end() - 1)
		if expression is None:
			continue
		proc_name = expression.rsplit(",", maxsplit=1)[-1]
		for dangerous_name in DANGEROUS_PROC_NAMES:
			if proc_name == dangerous_name or proc_name.endswith(f"/proc/{dangerous_name}"):
				errors.append(
					f"{path}:{line_number(source, match.start())}: {dangerous_name} proc reference is forbidden",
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
			f"{path}:{line_number(source, match.start())}: {proc_name} proc path reference is forbidden",
		)
	return errors


def audit_preprocessor_obfuscation(
	path: str,
	source: str,
	masked_source: str,
	directives: list[DefineDirective],
	definitions: dict[str, DefineDirective],
) -> list[str]:
	errors: list[str] = []
	for directive in directives:
		upper_name = directive.name.upper()
		if upper_name not in PROTECTION_MACROS:
			for protection_macro in PROTECTION_MACROS:
				if re.search(
					rf"(?<![A-Za-z0-9_]){protection_macro}(?![A-Za-z0-9_])",
					directive.body,
					flags=re.IGNORECASE,
				):
					errors.append(
						f"{path}:{line_number(source, directive.start)}: macro {directive.name} aliases {protection_macro}",
				)
				break

		direct_raw_alias = False
		for raw_match in RAW_DEL_TOKEN_PATTERN.finditer(directive.body):
			following = raw_match.end()
			while following < len(directive.body) and directive.body[following].isspace():
				following += 1
			if following == len(directive.body) or directive.body[following] != "(":
				errors.append(
					f"{path}:{line_number(source, directive.start)}: macro {directive.name} aliases raw del",
				)
				direct_raw_alias = True
				break

		if upper_name not in PROTECTION_MACROS:
			dangerous_name = dangerous_identifier(expand_macros(directive.body, definitions))
			if dangerous_name is not None and not (dangerous_name == "raw del" and direct_raw_alias):
				errors.append(
					f"{path}:{line_number(source, directive.start)}: macro {directive.name} aliases or wraps {dangerous_name}",
				)

	macro_source = mask_define_directives(masked_source)
	for match in re.finditer(r"[A-Za-z_][A-Za-z0-9_]*", macro_source):
		directive = definitions.get(match.group(0))
		if directive is None or directive.name.upper() in PROTECTION_MACROS:
			continue
		invocation_end = match.end()
		opening_paren = invocation_end
		while opening_paren < len(macro_source) and macro_source[opening_paren] in " \t":
			opening_paren += 1
		if directive.parameters is not None:
			if opening_paren >= len(macro_source) or macro_source[opening_paren] != "(":
				continue
			_, closing_paren = macro_call_arguments(macro_source, opening_paren)
			if closing_paren >= len(macro_source):
				continue
			invocation_end = closing_paren + 1
		elif opening_paren < len(macro_source) and macro_source[opening_paren] == "(":
			_, closing_paren = macro_call_arguments(macro_source, opening_paren)
			if closing_paren < len(macro_source):
				invocation_end = closing_paren + 1

		expansion = expand_macros(macro_source[match.start() : invocation_end], definitions)
		dangerous_name = dangerous_identifier(expansion)
		if dangerous_name is not None:
			errors.append(
				f"{path}:{line_number(source, match.start())}: macro expansion constructs {dangerous_name}",
			)

	for match in DEL_TOKEN_PASTE_PATTERN.finditer(masked_source):
		errors.append(
			f"{path}:{line_number(source, match.start())}: preprocessor constructs raw del through token pasting",
		)
	for match in DEL_LINE_CONTINUATION_PATTERN.finditer(masked_source):
		errors.append(
			f"{path}:{line_number(source, match.start())}: preprocessor constructs raw del through line continuation",
		)
	return errors


def audit_protection_macros(
	path: str,
	source: str,
	masked_source: str,
	counts: Counter[tuple[str, str, str]],
) -> list[str]:
	errors: list[str] = []
	macro_source = mask_define_directives(masked_source)
	for match in PROTECTION_PATTERN.finditer(macro_source):
		macro = match.group(1).upper()
		expression, _ = call_expression(macro_source, match.end() - 1)
		line = line_number(source, match.start())
		if expression is None:
			errors.append(f"{path}:{line}: malformed {macro}() call has no closing parenthesis")
			continue
		if ATOM_ROOT_PATTERN.match(expression):
			errors.append(
				f"{path}:{line}: {macro}({expression}) must not protect atom or movable roots",
			)
			continue

		key = (path, macro, expression)
		allowance = PROTECTION_ALLOWANCES.get(key)
		if allowance is None:
			errors.append(f"{path}:{line}: {macro}({expression}) is not allowlisted")
			continue

		counts[key] += 1
		if counts[key] > allowance:
			errors.append(
				f"{path}:{line}: {macro}({expression}) exceeds its allowance of {allowance}",
			)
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
	source_units, errors = production_source_units(root)
	raw_del_counts: Counter[tuple[str, str, str]] = Counter()
	hard_delete_counts: Counter[tuple[str, str, str, str]] = Counter()
	protection_counts: Counter[tuple[str, str, str]] = Counter()
	definitions = {
		directive.name: directive
		for source_unit in source_units
		for directive in source_unit.directives
	}
	for source_unit in source_units:
		path = source_unit.relative_path
		source = source_unit.source
		lexed_source = source_unit.lexed_source
		masked_source = lexed_source.code
		directives = list(source_unit.directives)
		errors.extend(
			audit_preprocessor_obfuscation(path, source, masked_source, directives, definitions),
		)
		errors.extend(audit_raw_del(path, source, masked_source, directives, raw_del_counts))
		errors.extend(audit_hard_delete(path, source, masked_source, directives, hard_delete_counts))
		errors.extend(audit_dangerous_dispatch(path, source, lexed_source))
		errors.extend(audit_protection_macros(path, source, masked_source, protection_counts))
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
