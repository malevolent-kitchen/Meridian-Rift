"""Add reversible @mod markers without changing executable JS, TS or rendered JSX."""

from collections import Counter
from itertools import zip_longest
import re
from typing import NamedTuple

from tree_sitter import Language, Parser
from tree_sitter_typescript import language_tsx, language_typescript

from .tag_common import _BOUNDARY, _Part, _REMOVAL_LINE, _WAS, _indent, _original, tag_source


_HEADER = re.compile(r"// THIS IS (?:AN APHELION|A NOVA SECTOR) UI FILE")
_MARK = re.compile(r"(?:\{[ \t]*)?(?:/\*[ \t]*)?(?://[ \t]*)?@mod\b", re.I)
_ADDITION = re.compile(r"ADDITION(?: - (.+))?")
_SETTING = re.compile(r"([ \t]*(?:(?:export )?(?:const|let|var) )?[\w$]+)\s*(?:\??:|=(?!=|>))")
_JSX_REMOVED = re.compile(r"([ \t]*)\{/\* (.+) // @mod REMOVAL(?: - (.*?))? \*/\}")
_INVALID = "ambiguous @mod comment, preserve its original and tag manually"


def _errors(node, lines):
    if node.is_error or node.is_missing:
        i = node.start_point.row
        yield i, lines[i:node.end_point.row + 1]
    elif node.has_error:
        for child in node.children:
            yield from _errors(child, lines)


def _parse(parser, lines, allowed=None):
    node = parser.parse("\n".join(lines).encode()).root_node
    # Some existing TypeScript signatures, e.g. (boolean) => void, cause
    # grammar errors. Do not block unrelated edits elsewhere in the file.
    if node.has_error and allowed is not None:
        remaining = allowed.copy()
        for i, bad in _errors(node, lines):
            remaining[bad] -= 1
            if remaining[bad] < 0:
                raise ValueError(f"line {i + 1}: cannot parse JS/TS, check the syntax")
    return node


def _jsx_comment(node):
    return node.type == "jsx_expression" and all(c.type == "comment" for c in node.named_children)


def _syntax(node):
    """Compare every token and parent boundary, ignoring only non-rendering comments."""
    # A stack visits each child once, even in deeply nested JSX. None ends a parent.
    stack = [node]
    while stack:
        node = stack.pop()
        if node is None:
            yield None
        elif node.type == "comment" or _jsx_comment(node):
            continue
        elif node.type == "jsx_text":
            # JSX folds indented source lines and ignores blanks at their edges.
            rows = node.text.split(b"\n")
            for i, row in enumerate(rows):
                if i:
                    row = row.lstrip(b" \t")
                if i + 1 < len(rows):
                    row = row.rstrip(b" \t")
                rows[i] = row
            yield node.type, b" ".join(filter(None, rows))
        elif not node.child_count and node.type != "program":
            yield node.type, node.text
        else:
            yield node.type
            stack.append(None)
            stack.extend(reversed(node.children))


def _marker(tree, i, line):
    """A marker must occur in a real comment, never in a string, regex or JSX text."""
    for match in _MARK.finditer(line):
        point = i, len(line[:match.end() - 4].encode())
        node = tree.descendant_for_point_range(point, point)
        if node.type != "comment" or (match[0].lower() == "@mod" and node.start_point.row == i):
            continue
        if node.start_point.row < i and node.end_point.row != i:
            continue
        end = len(line)
        if node.end_point.row == i and node.text.startswith(b"/*"):
            end = len(line.encode()[:node.end_point.column].decode()) - 2
            if line[end - 1:end] == " ":
                end -= 1
        label = line[match.end():end].removeprefix(" ")
        if not match[0].endswith("@mod"):
            label = ""
        elif not _WAS.fullmatch(label) and re.search(r"(?:/\*|//)\s*@mod\b", label, re.I):
            label = ""
        elif node.end_point.row == i and line.encode()[node.end_point.column:].strip(b" \t,;>}/)"):
            # A trailing statement or JSX prop is not part of this marker.
            label = ""
        # Only JSX comment containers own their opening brace. In "if (...) { //"
        # the brace is code, even when the marker moves during formatting.
        suffix = line[match.start():]
        if suffix.startswith("{") and (node.parent.type != "jsx_expression" or node.parent.named_child_count != 1):
            suffix = suffix[1:].lstrip(" \t")
        return label, suffix, node
    return "", "", None


def _standalone(node, i, line):
    """Only delimiters may share a boundary with the marker, never active code."""
    row = line.encode()
    left = row[:node.start_point.column].strip() if node.start_point.row == i else b""
    right = row[node.end_point.column:].strip() if node.end_point.row == i else b""
    if left in (b"", b"*/") and not right:
        return True
    return node.parent.type == "jsx_expression" and left in (b"", b"{") and right in (b"", b"}")


def _same_target(saved, current):
    # A formatter may put a tag immediately before the JSX element or property.
    target = r"\s*(<[\w$.]+(?=[\s/>]|$)|[\w$]+\s*=)"
    before, after = re.match(target, saved), re.match(target, current)
    return before and after and before[1] == after[1]


def _opens(tree, i, line):
    if not line.endswith(("{", "(", "[")):
        return False
    point = i, len(line.encode()) - 1
    return tree.descendant_for_point_range(point, point).type == line[-1]


def _moved_comment(tree, lines, markers, i):
    """Biome can move an inline tag to the line after its opening delimiter or JSX child."""
    label, suffix, node = markers[i]
    if not suffix or lines[i].removesuffix(suffix).strip() or not _standalone(node, i, lines[i]):
        return False
    was = _WAS.fullmatch(label)
    if not was and not _ADDITION.fullmatch(label):
        return False
    previous = lines[i - 1].rstrip()
    if node.parent.type == "jsx_expression" and _jsx(tree, lines, i):
        # A leading JSX tag still belongs to the following element.
        if (was and i + 1 < len(lines) and _indent(lines[i]) == _indent(lines[i + 1])
                and _same_target(was[3], lines[i + 1])
                and (lines[i + 1].strip() != was[3].strip() or not _same_target(was[3], previous))):
            return False
        return bool(previous.strip())
    return (_opens(tree, i - 1, previous)
            and len(_indent(lines[i])) > len(_indent(previous))
            and (not was or was[3].rstrip().endswith(previous[-1])))


class _JsxOwner(NamedTuple):
    line: int
    slot: int
    width: int
    text: bytes
    occurrence: int
    siblings: Counter

    def key(self):
        # If one of two equal children changes, its sibling can become the
        # first and only occurrence. That does not identify it as the owner.
        return self.text, self.occurrence, self.siblings[self.text]


def _jsx_owners(groups):
    """Scan each marked parent once and allow the parser to release its tree."""
    owners = {}
    for parent, markers in groups.items():
        gaps, children, counts = {}, [], Counter()
        for child in parent.named_children:
            if _jsx_comment(child):
                gaps[child] = len(children)
            elif child.type != "jsx_text" or child.text.strip():
                text = child.text
                children.append((text, counts[text]))
                counts[text] += 1
        for marker, label, part in markers:
            slot = gaps[marker] if part.suffix.endswith("\n") else gaps[marker] - 1
            if 0 <= slot < len(children):
                owner = _JsxOwner(part.line, slot, len(children), *children[slot], counts)
                owners.setdefault(label, []).append(owner)
    return owners


def _check_jsx_owners(old, new):
    # Biome prints trailing and leading markers identically between siblings.
    # A diff can otherwise compensate by generating a spurious removal and addition.
    def changed(rows, other):
        # Match unchanged owners first. A new ADDITION can precede many old ones.
        remaining = Counter(row.key() for row in other)
        for row in rows:
            key = row.key()
            remaining[key] -= 1
            if remaining[key] < 0:
                yield row

    for label, previous in old.items():
        current = new.get(label, ())
        for prior, active in zip(changed(previous, current), changed(current, previous)):
            # A bare addition can be edited while a new sibling is inserted.
            # Neither active line may have belonged to the opposite sibling list.
            if (label == "ADDITION" and prior.width != active.width
                    and prior.text not in active.siblings and active.text not in prior.siblings):
                continue
            swapped = (prior.text != active.text and prior.text in active.siblings
                       and active.text in prior.siblings)
            if prior.slot != active.slot or swapped:
                raise ValueError(f"line {active.line}: ambiguous JSX @mod owner, tag the element with a block")


def _parts(tree, lines, owners=None):
    """Collapse complete blocks so occurrences in saved code cannot anchor a diff."""
    markers = [_marker(tree, i, line) if "@" in line else ("", "", None)
               for i, line in enumerate(lines)]
    i = 0
    while i < len(lines):
        line = lines[i]
        label, suffix, node = markers[i]
        part = _Part(i + 1, (line,), (line,))
        i += 1
        if not suffix and i < len(lines) and _moved_comment(tree, lines, markers, i):
            label, _, node = markers[i]
            part.text = line, lines[i]
            suffix = "\n" + lines[i]
            i += 1
        if not suffix:
            yield part
            continue
        boundary = _BOUNDARY.fullmatch(label)
        if boundary and boundary[2] == "START" and boundary[1] != "CHANGE":
            kind = boundary[1]
            valid = _standalone(node, i - 1, line)
            depth = 1
            for stop in range(i, len(lines)):
                label_end, mark_end, closing = markers[stop]
                if not mark_end:
                    continue
                if close := _BOUNDARY.fullmatch(label_end):
                    depth += 1 if close[2] == "START" else -1
                    if not depth:
                        valid &= close[1] == kind and _standalone(closing, stop, lines[stop])
                        break
                # Keep nested or damaged blocks opaque, even when the edited
                # line itself has no marker. Otherwise the hook could tag it twice.
                valid = False
            else:
                stop, valid = len(lines), False
            original = lines[i:stop] if kind == "REMOVAL" else ()
            if valid and kind == "REMOVAL" and node.end_point.row != stop:
                # Removals containing */ can instead comment out every line.
                valid = node.end_point.row == i - 1 and all(row.lstrip().startswith("//") for row in original)
                original = tuple(re.sub(r"^([ \t]*)// ?", r"\1", row) for row in original)
            chunk = lines[i - 1:stop + 1]
            if valid:
                yield _Part(i, chunk, original, kind, boundary[3] or "")
            else:
                yield _Part(i, chunk, chunk, error=_INVALID)
            i = stop + 1
            continue
        was = _WAS.fullmatch(label)
        add = _ADDITION.fullmatch(label)
        if (was and not line.removesuffix(suffix).strip() and i < len(lines)
                and not markers[i][1] and _indent(lines[i]) == _indent(line) and _same_target(was[3], lines[i])):
            part.text = line, lines[i]
            suffix = line + "\n"
            i += 1
        if (was or add) and (len(part.text) == 2 or line.removesuffix(suffix).strip()):
            part.kind = "WAS" if was else "ADDITION"
            part.suffix = suffix
            part.reason = (was[1] or was[2] if was else add[1]) or ""
            if owners is not None and _jsx_comment(node.parent) and node.parent.parent.type == "jsx_element":
                owners.setdefault(node.parent.parent, []).append((node.parent, label, part))
            part.original = ()
            if was:
                part.original = (was[3] if _indent(was[3]) else _indent(line) + was[3],)
        elif removed := _REMOVAL_LINE.fullmatch(line) or _JSX_REMOVED.fullmatch(line):
            part.kind = "REMOVAL"
            part.original = (removed[1] + removed[2],)
            part.reason = removed[3] or ""
        else:
            part.error = _INVALID
        yield part


def _jsx(tree, lines, gap):
    """The end of the preceding line remains inside a JSX parent even at column zero."""
    if not gap:
        return False
    point = gap - 1, len(lines[gap - 1].encode())
    node = tree.descendant_for_point_range(point, point)
    return node.type in ("jsx_element", "jsx_text")


def _comment(label, jsx):
    return "{/* @mod " + label + " */}" if jsx else "// @mod " + label


def _settings(parts):
    for part in parts:
        if len(part.text) == 1 and (key := _SETTING.match(part.text[0])):
            yield key[1]


def _tag(old, new, lines, tree, at):
    if len(old) == len(new) > 1:
        keys = list(_settings(old))
        if len(set(keys)) == len(old) and keys == list(_settings(new)):
            return [row for a, b in zip(old, new)
                    for row in _tag([a], [b], lines, tree, b.line - 1)]
    original = _original(old)
    active = [line for part in new for line in part.text]
    for part in old + new:
        if part.error:
            raise ValueError(f"line {part.line}: {part.error}")
    prior = old[0] if len(old) == 1 else None
    if original == _original(new):
        if not active or tuple(active) == original or not any(p.reason for p in old) or any(p.reason for p in new):
            return active
        if not (prior and len(new) == 1 and prior.suffix and new[0].suffix):
            raise ValueError(f"line {at + 1}: preserve the existing @mod explanation")
        marker = new[0].suffix
        active = [active[-1] if marker.endswith("\n") else active[0].removesuffix(marker).rstrip(" \t")]
    elif any(p.kind for p in new) or (not prior and any(p.kind for p in old)):
        raise ValueError(f"line {at + 1}: changed a saved original or crossed @mod boundaries")

    after = _jsx(tree, lines, at + len(active))
    reason = f" - {prior.reason}" if prior and prior.reason else ""
    # Biome wraps long declarations and moves trailing JSX comments onto
    # separate lines. Between similar siblings a moved WAS has two owners.
    single = len(active) == 1 and active[0].strip() and len(active[0].expandtabs(2)) <= 80
    ambiguous = (single and after and len(original) == 1 and at + 1 < len(lines)
                 and _same_target(original[0], lines[at + 1]))
    if single and not ambiguous:
        line = active[0]
        if len(original) == 1 and original[0].strip() and _indent(original[0]) == _indent(line):
            prefix = f"- {prior.reason} - WAS" if ":" in reason else f"WAS{reason}"
            label = prefix + ": " + original[0].lstrip(" \t")
        elif not original:
            label = "ADDITION" + reason
        else:
            label = ""
        if label:
            if after and "*/" in label:
                raise ValueError(f"line {at + 1}: cannot put */ inside a JSX comment, tag manually")
            # Otherwise Biome can move a callback's tag inside its parameters.
            if (not after and _opens(tree, at, line)
                    and (not original or original[0].rstrip().endswith(line[-1]))):
                return [line, _indent(line) + "  " + _comment(label, False)]
            # Even one space before a JSX child comment would render as text.
            return [line + ("" if after else " ") + _comment(label, after)]

    before = _jsx(tree, lines, at)
    indent = _indent((active or original)[0])
    output = []
    if len(original) == 1 and not before and "*/" in original[0]:
        # A glob like "code/**/*.dm" would terminate a block comment early.
        line = original[0]
        output.append(_indent(line) + "// " + line.lstrip(" \t") + " // @mod REMOVAL" + reason)
    elif original:
        if any("*/" in line for line in original):
            raise ValueError(f"line {at + 1}: cannot put */ inside a saved block, tag manually")
        start = "{/* @mod REMOVAL START" if before else "/* // @mod REMOVAL START"
        end = "@mod REMOVAL END */}" if before else "*/ // @mod REMOVAL END"
        output.extend((indent + start + reason, *original, indent + end))
    if active:
        note = "" if original else reason
        output.extend((indent + _comment("ADDITION START" + note, before), *active,
                       indent + _comment("ADDITION END", after)))
    return output


def _modular(lines, previous=None):
    # A new module header can be added on its own, without hiding other edits.
    if previous is not None and len(lines) != len(previous) + 1:
        return False
    for i, line in enumerate(lines):
        text = line.strip()
        if text and (not text.startswith("//") or _MARK.match(text)):
            break
        if _HEADER.fullmatch(text):
            return previous is None or lines[:i] + lines[i + 1:] == previous
    return False


def _verify(tree, tagged, at):
    nodes = zip_longest(_syntax(tree), _syntax(tagged), fillvalue=object())
    if any(left != right for left, right in nodes):
        raise ValueError(f"line {at + 1}: generated comments would change code or JSX text, tag manually")


def tag_tsx(before: bytes, staged: bytes, path: str, *, check_parts=None) -> bytes:
    """Tag an upstream file without changing code, markup or rendered whitespace."""
    parser = Parser(Language(language_typescript() if path.endswith(".ts") else language_tsx()))
    allowed = previous = None

    def parse(lines, final):
        nonlocal allowed, previous
        tree = _parse(parser, lines, allowed)
        owners = {} if allowed is None or previous is not None else None
        parts = list(_parts(tree, lines, owners))
        if allowed is None:
            allowed = Counter(bad for _, bad in _errors(tree, lines))
            previous = parts, _jsx_owners(owners)
            return parts, None
        if previous is not None:
            old, prior_owners = previous
            previous = None
            _check_jsx_owners(prior_owners, _jsx_owners(owners))
            if check_parts is not None:
                check_parts(old, parts)
        return parts, tree

    return tag_source(before, staged, parse=parse, render=_tag, settings=_SETTING,
                      verify=_verify, skip=_modular)
