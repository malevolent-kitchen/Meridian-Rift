"""Add reversible @mod comments to a staged DM blob. No Git or filesystem access."""

from collections import Counter
from dataclasses import dataclass
from difflib import SequenceMatcher
import re


_MARK = re.compile(r"//\s*@mod\b", re.I)
_LEGACY = re.compile(r"\b(?:APHELION|NOVA)\s+EDIT\b", re.I)
_BOUNDARY = re.compile(r"(ADDITION|REMOVAL|CHANGE) (START|END)(?: - (.+))?$")
_REMOVAL_LINE = re.compile(r"([ \t]*)// ?(.+) // @mod REMOVAL(?: - (.+))?$")
_WAS = re.compile(r"(?:WAS(?: - (.*?))?|- (.*?) - WAS): (.+)$")

# An object-like define has its own line unless it continues with a backslash,
# which the scanner already protects. For assignments, limit pairing to scalar
# values. Only quoted list keys can end in a comma, to exclude named arguments.
_NAME = r"[A-Za-z_]\w*"
_FIELD = rf"{_NAME}(?:\.{_NAME})*"
_STRING = r'"[^"\\\[\]]*"'
_SETTING = re.compile(
    rf"([ \t]*)(?:#define\s+({_NAME})\s+"
    rf"|(var(?:/{_NAME})+|{_FIELD}(?:\[{_STRING}\])?|{_STRING})\s*=(?!=)\s*)(?=\S)"
)
_SCALAR = re.compile(
    rf"(?:[-+]?\d+(?:\.\d+)?(?:\s+{_NAME})?|{_FIELD}|(?:/{_NAME})+|{_STRING}|'[^'\\]*')"
    r"(,)?[ \t]*(?://.*)?"
)

_UNSAFE = "inside a continuation, block comment or multiline string"
_INVALID = "ambiguous or malformed @mod comment"


def _indent(line):
    return line[:len(line) - len(line.lstrip(" \t"))]


def _scan(lines):
    """Locate line comments only in code. Keep unsafe physical lines out of edits."""
    stack = []  # (closing delimiter, raw), including nested comments and interpolation
    continued = False
    for number, line in enumerate(lines, 1):
        unsafe = continued or bool(stack)
        continued = line.rstrip().endswith("\\")
        comment = ""
        closed_outer_comment = False
        pos = 0
        while pos < len(line):
            end, raw = stack[-1] if stack else ("", False)
            if end and line.startswith(end, pos):
                stack.pop()
                if end == "*/" and not raw and not stack:
                    closed_outer_comment = True
                pos += len(end)
            elif end == "*/" and not raw:
                if line.startswith("/*", pos):
                    stack.append(("*/", False))
                    pos += 2
                else:
                    pos += 1
            elif end and (raw or end != "]"):
                if not raw and line[pos] == "[" and end != "'":
                    stack.append(("]", False))
                pos += 2 if not raw and line[pos] == "\\" else 1
            elif line.startswith("//", pos):
                if not stack:
                    comment = line[pos:]
                break
            elif line.startswith("/*", pos):
                if not unsafe and not line[:pos].strip() and line.startswith("/* // @mod REMOVAL START", pos):
                    comment = line[pos + 3:]
                stack.append(("*/", False))
                pos += 2
                unsafe = True
            elif line.startswith(('{"', '@{"'), pos):
                stack.append(('"}', line[pos] == "@"))
                pos += 2 + (line[pos] == "@")
                unsafe = True
            elif line.startswith("@(", pos):
                stop = line.find(")", pos + 2)
                if stop <= pos + 2:
                    raise ValueError(f"line {number}: missing DM raw string delimiter")
                stack.append((line[pos + 2:stop], True))
                pos = stop + 1
            elif line[pos] == "@" and pos + 1 < len(line):
                # DM raw strings can choose their own delimiter, e.g. @@...@.
                stack.append((line[pos + 1], True))
                pos += 2
            else:
                if line[pos] in "\"'":
                    stack.append((line[pos], False))
                elif line[pos] == "[" and end == "]":
                    stack.append(("]", False))
                pos += 1
        yield comment, unsafe or continued or bool(stack), closed_outer_comment


@dataclass
class _Part:
    """An atomic edit or one plain line, with its projection back to upstream."""
    line: int
    text: tuple[str, ...]
    original: tuple[str, ...]
    kind: str = ""
    reason: str = ""
    suffix: str = ""
    error: str = ""

    def key(self):
        # Edits to local code should not merge with adjacent untagged changes.
        if self.kind == "ADDITION" and len(self.text) > 1:
            return self.text[0], self.text[-1]
        if self.kind in ("ADDITION", "WAS"):
            return self.suffix, self.original
        return self.text


def _parts(lines):
    # Collapse whole blocks so repeated lines in a saved original or addition
    # cannot get matched to a live, unmodified line by the differ.
    block = None
    depth = 0
    for i, (comment, unsafe, closed_outer_comment) in enumerate(_scan(lines)):
        line = lines[i]
        mark = _MARK.search(comment)
        suffix = comment[mark.start():] if mark else ""
        label = suffix.removeprefix("// @mod ")
        boundary = _BOUNDARY.fullmatch(label)
        if boundary and boundary[1] != "REMOVAL" and unsafe:
            boundary = None
        if boundary and boundary[2] == "START":
            if not depth:
                block = i, boundary[1], boundary[3] or ""
                invalid = False
            else:
                invalid = True
            depth += 1
            continue
        if depth:
            if not boundary:
                # The outer removal must remain open throughout the saved text,
                # even if a stray */ is followed by a fresh /* on the same line.
                if mark or (block[1] == "REMOVAL" and closed_outer_comment):
                    invalid = True
                continue
            start, kind, reason = block
            depth -= 1
            if depth:
                continue
            chunk = lines[start:i + 1]
            if kind == "REMOVAL":
                # A delimiter in a reason could close the comment before the saved code.
                invalid |= "/*" in reason or "*/" in reason
                invalid |= not closed_outer_comment
                invalid |= not (chunk[0].lstrip().startswith("/* // @mod ")
                                and line.lstrip().startswith("*/ // @mod "))
            elif kind == "ADDITION":
                invalid |= bool(_MARK.search(reason) or _MARK.search(boundary[3] or ""))
                invalid |= not (chunk[0].lstrip().startswith("// @mod ADDITION START")
                                and line.lstrip().startswith("// @mod ADDITION END"))
            if invalid or boundary[1] != kind or kind == "CHANGE":
                yield _Part(start + 1, chunk, chunk, error=_INVALID)
            else:
                original = chunk[1:-1] if kind == "REMOVAL" else ()
                yield _Part(start + 1, chunk, original, kind, reason)
            continue
        part = _Part(i + 1, (line,), (line,))
        if unsafe:
            part.error = _UNSAFE
        elif mark and (removed := _REMOVAL_LINE.fullmatch(line)) and not _MARK.search(removed[2]):
            part.kind = "REMOVAL"
            part.original = (removed[1] + removed[2],)
            part.reason = removed[3] or ""
        elif mark:
            was = _WAS.fullmatch(label)
            add = re.fullmatch(r"ADDITION(?: - (.+))?", label)
            if not line.removesuffix(suffix).strip() or boundary or not (was or add) or (add and _MARK.search(label)):
                part.error = _INVALID
            else:
                part.suffix = suffix
                part.kind = "WAS" if was else "ADDITION"
                part.reason = (was[1] or was[2] if was else add[1]) or ""
                part.original = ()
                if was:
                    original = was[3] if _indent(was[3]) else _indent(line) + was[3]
                    part.original = (original,)
        elif _LEGACY.search(comment):
            part.error = "legacy edit tag"
        yield part
    if depth:
        start, kind, _ = block
        yield _Part(start + 1, lines[start:], lines[start:], error=f"unclosed @mod {kind} block")


def _original(parts):
    return tuple(line for part in parts for line in part.original)


def _statement_indent(lines, start=0):
    for i in range(start, len(lines)):
        code = lines[i].lstrip(" \t")
        if code and not code.startswith(("//", "#")):
            return _indent(lines[i])


def _adjacent_settings(parts):
    previous = last = None
    for part in parts:
        match = _SETTING.match(part.text[0])
        key = match.groups() if match else None
        if key and previous and key != previous:
            yield (previous, key), (last.suffix, part.suffix), last.line
        previous, last = key, part


def _check_setting_swaps(old, new):
    # A retained suffix can anchor the diff, splitting a swap into an insertion
    # and a deletion before the two lines reach _independent_edits together.
    if not any(p.suffix for p in old):
        return
    original = {keys: notes for keys, notes, _ in _adjacent_settings(old)}
    current = {keys: (notes, line) for keys, notes, line in _adjacent_settings(new)}
    for keys, (notes, number) in current.items():
        if keys in original or keys[::-1] in current:
            continue
        prior = original.get(keys[::-1])
        # A previously untagged neighbor can gain its own marker during the move.
        if prior and any(saved and saved != now for saved, now in zip(prior, reversed(notes))):
            raise ValueError(f"line {number}: reordered settings crossed @mod boundaries, "
                             "keep each original and explanation with its setting")


def _independent_edits(old, new):
    seen = set()
    indent = _indent(old[0].text[0])
    for before, after in zip(old, new):
        if before.error or after.error:
            return False
        left = _SETTING.match(before.text[0])
        right = _SETTING.match(after.text[0])
        # Never move a saved original or explanation onto a different setting.
        if (left or right) and (not left or not right or left.groups() != right.groups()):
            return False
        if (before.kind and before.kind == after.kind) or (before.suffix and not after.kind):
            continue
        if not left:
            return False
        leading, macro, target = left.groups()
        if leading != indent or (macro, target) in seen:
            return False
        seen.add((macro, target))
        if not macro:
            a = _SCALAR.fullmatch(left.string, left.end())
            b = _SCALAR.fullmatch(right.string, right.end())
            if not a or not b or a[1] != b[1] or (a[1] and not target.startswith('"')):
                return False
    return True


def _tag(old, new, number, *, staged, after_open=False):
    if len(old) == len(new) > 1 and _independent_edits(old, new):
        return [line for a, b in zip(old, new) for line in _tag([a], [b], b.line, staged=staged)]
    original = _original(old)
    if original == _original(new) and not any(part.error for part in new):
        # Keep a note when an editor replaced an entire line or block with a bare tag.
        if (len(old) == len(new) == 1 and old[0].kind == new[0].kind
                and old[0].reason and not new[0].reason):
            if new[0].kind == "WAS":
                return [new[0].text[0].removesuffix(new[0].suffix) + old[0].suffix]
            return [new[0].text[0] + " - " + old[0].reason, *new[0].text[1:]]
        if not original and new and any(p.reason for p in old) and not any(p.reason for p in new):
            raise ValueError(f"line {number}: preserve the existing @mod explanation")
        # Already covered, including a hand-tagged edit and deletion of local code.
        return [line for part in new for line in part.text]
    for part in old + new:
        if part.error:
            raise ValueError(f"line {part.line}: {part.error}, tag this edit manually")
    if any(part.kind for part in new) or (len(old) > 1 and any(part.kind for part in old)):
        raise ValueError(f"line {number}: changed a saved original or crossed @mod boundaries, "
                         "preserve the original and tag the edit manually")

    active = tuple(part.text[0] for part in new)
    if not old and after_open:
        # A standalone comment before the first argument prevents proc optimization.
        if any(not line.strip() for line in active):
            raise ValueError(f"line {number}: tag arguments after '(' individually, without blank lines")
        return [f"{line} // @mod ADDITION" for line in active]
    prior = old[0] if old else None
    if len(active) == 1 and active[0].strip():
        line = active[0]
        if not original and not (prior and len(prior.text) > 1):
            suffix = prior.suffix if prior else "// @mod ADDITION"
            return [f"{line} {suffix}"]
        if (len(original) == 1 and original[0].strip()
                and _indent(original[0]) == _indent(line) and not (prior and prior.kind == "REMOVAL")):
            suffix = prior.suffix or "// @mod WAS: " + original[0].lstrip(" \t")
            return [f"{line} {suffix}"]

    # BYOND counts a block comment's indentation. Align the removal with the
    # next live statement, even if a saved comment or blank starts at column 0.
    indent = _statement_indent(staged, number - 1)
    if indent is None:
        indent = _statement_indent(original) or ""
    reason = f" - {prior.reason}" if prior and prior.reason else ""
    output = []
    if original:
        if any("*/" in line or "/*" in line for line in (*original, reason)):
            raise ValueError(f"line {number}: block comment delimiter in original, tag manually")
        output.extend((f"{indent}/* // @mod REMOVAL START{reason}", *original,
                       f"{indent}*/ // @mod REMOVAL END"))
    if active:
        output.extend((f"{indent}// @mod ADDITION START{'' if original else reason}", *active,
                       f"{indent}// @mod ADDITION END"))
    return output


def _split(data):
    if b"\x00" in data:
        raise ValueError("line 1: binary input, expected UTF-8 DM source")
    try:
        text = data.decode("utf-8-sig")
    except UnicodeDecodeError as error:
        line = data[:error.start].count(b"\n") + 1
        raise ValueError(f"line {line}: expected UTF-8 DM source") from error
    newline = "\r\n" if "\r\n" in text else "\n"
    remaining = text.replace(newline, "")
    if "\r" in remaining or "\n" in remaining:
        raise ValueError("line 1: inconsistent line endings")
    lines = tuple(text.removesuffix(newline).split(newline)) if text else ()
    return lines, newline, text.endswith(newline)


def _annotate(old, new, lines):
    _check_setting_swaps(old, new)
    # A second pass may see two identical removal blocks. The full projection
    # takes precedence over a local alignment of those indistinguishable edits.
    if (_original(old) == _original(new)
            and [p.text for p in old if p.error] == [p.text for p in new if p.error]
            and Counter(p.reason for p in old if p.reason) <= Counter(p.reason for p in new if p.reason)):
        return list(lines)
    a_keys = [p.key() for p in old]
    b_keys = [p.key() for p in new]
    # Repeated annotations (e.g. adjacent ADDs with the same note) do not
    # identify a particular edit. Anchor these to their full text instead.
    repeated = {k for keys in (a_keys, b_keys) for k, n in Counter(keys).items() if n > 1}
    for parts, keys in ((old, a_keys), (new, b_keys)):
        for i, key in enumerate(keys):
            if key in repeated:
                keys[i] = parts[i].text
    # Match the unchanged edges first. Otherwise one replacement in repeated
    # lines can look like a large insertion at one end and a deletion at the other.
    start, end_old, end_new = 0, len(old), len(new)
    while start < min(end_old, end_new) and a_keys[start] == b_keys[start]:
        start += 1
    while min(end_old, end_new) > start and a_keys[end_old - 1] == b_keys[end_new - 1]:
        end_old -= 1
        end_new -= 1
    diff = SequenceMatcher(None, a_keys[start:end_old], b_keys[start:end_new], autojunk=False)
    # Apply from the bottom so earlier line numbers stay valid.
    offsets = [part.line - 1 for part in new] + [len(lines)]
    output = list(lines)
    for op, i, j, a, b in reversed(diff.get_opcodes()):
        if op != "equal":
            a, b = start + a, start + b
            at = offsets[a]
            after_open = at > 0 and lines[at - 1].rstrip().endswith("(")
            output[at:offsets[b]] = _tag(old[start + i:start + j], new[a:b], at + 1, staged=lines, after_open=after_open)
    return output


def tag_dm(before: bytes, staged: bytes) -> bytes:
    """Return staged DM with @mod edits, or fail before writing an ambiguous change."""
    if before == staged:
        return staged
    old = list(_parts(_split(before)[0]))
    lines, newline, final = _split(staged)
    new = list(_parts(lines))
    output = _annotate(old, new, lines)
    tagged = list(_parts(tuple(output)))
    # Reverting the active code may leave the old suffix in place. Drop only
    # newly redundant WAS tags, without cleaning unrelated historical lines.
    existing = {p.text for p in old if p.kind == "WAS"}
    restored = False
    for part in tagged:
        if part.kind == "WAS" and part.text not in existing:
            active = part.text[0].removesuffix(part.suffix).rstrip(" \t")
            if active == part.original[0].rstrip(" \t"):
                output[part.line - 1] = part.original[0]
                restored = True

    if restored:
        tagged = list(_parts(tuple(output)))
    if _original(tagged) != _original(old):
        raise ValueError("line 1: cannot reconstruct original source, tag this change manually")
    if tuple(output) != lines and _annotate(old, tagged, output) != output:
        raise ValueError("line 1: repeated @mod notes align ambiguously, tag this change manually")
    result = newline.join(output) + (newline if final else "")
    return result.encode("utf-8-sig" if staged.startswith(b"\xef\xbb\xbf") else "utf-8")
