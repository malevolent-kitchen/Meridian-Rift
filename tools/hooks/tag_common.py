"""Shared source projections, diff alignment and verification for edit tags."""

from collections import Counter
from dataclasses import dataclass
from difflib import SequenceMatcher
from itertools import chain
import re


_LEGACY = re.compile(r"\b(?:APHELION|NOVA)\s+EDIT\b", re.I)
_BOUNDARY = re.compile(r"(ADDITION|REMOVAL|CHANGE) (START|END)(?: - (.+))?$")
_REMOVAL_LINE = re.compile(r"([ \t]*)// ?(.+) // @mod REMOVAL(?: - (.+))?$")
_WAS = re.compile(r"(?:WAS(?: - (.*?))?|- (.*?) - WAS): (.+)$")


def _indent(line):
    return line[:len(line) - len(line.lstrip(" \t"))]


@dataclass(slots=True)
class _Part:
    """An atomic edit or one plain line, with its projection back to upstream."""
    line: int
    text: tuple[str, ...]
    original: tuple[str, ...]
    kind: str = ""
    reason: str = ""
    suffix: str = ""
    error: str = ""
    joined: bool = False  # follows a backslash on the preceding physical line

    def key(self):
        # Edits to local code should not merge with adjacent untagged changes.
        if self.kind == "ADDITION" and len(self.text) > 1 and not self.suffix:
            return self.text[0], self.text[-1]
        if self.kind in ("ADDITION", "WAS"):
            # A formatter can put the same marker on an adjacent line.
            return self.suffix.strip(" \t\n"), self.original
        # Compare plain lines and saved removals by their source projection.
        # Only the language parser knows where trailing spaces are significant.
        if self.kind == "REMOVAL":
            return self.kind, self.reason, self.original
        return self.original


def _original(parts):
    return tuple(line for part in parts for line in part.original)


def tag_mismatch(old, new, number):
    """Say what to fix when an edit's tags don't cover all of it."""
    originals = _original(old)
    untagged = [part for part in new if not part.kind]
    if untagged and _original(part for part in new if part.kind) == originals:
        code = [part for part in untagged if "".join(part.text).strip()]
        lines = ", ".join(str(part.line) for part in code or untagged)
        if code:
            return ValueError(f"line {lines}: new code outside the @mod tag. "
                              "Move it inside the tag next to it, or give it a tag of its own")
        return ValueError(f"line {lines}: new blank line outside the @mod tag. Delete it")
    for part in new:
        if part.kind and not set(part.original) <= set(originals):
            return ValueError(f"line {part.line}: the saved original in this @mod tag isn't what upstream has. "
                              "Put the upstream code back in the tag exactly as it was")
    return ValueError(f"line {number}: upstream code was changed or removed here, but no @mod tag saves it. "
                      "Keep the upstream code in a WAS comment or a REMOVAL block")


def _split(data):
    if b"\x00" in data:
        raise ValueError("line 1: binary input, expected UTF-8 source")
    try:
        text = data.decode("utf-8-sig")
    except UnicodeDecodeError as error:
        line = data[:error.start].count(b"\n") + 1
        raise ValueError(f"line {line}: expected UTF-8 source") from error
    newline = "\r\n" if "\r\n" in text else "\n"
    remaining = text.replace(newline, "")
    if "\r" in remaining or "\n" in remaining:
        raise ValueError("line 1: inconsistent line endings")
    lines = tuple(text.removesuffix(newline).split(newline)) if text else ()
    return lines, newline, text.endswith(newline)


def edit_ranges(old, new):
    """Yield changed (old_start, old_end, new_start, new_end) slices, bottom up."""
    a_keys = [p.key() for p in old]
    b_keys = [p.key() for p in new]
    # Repeated annotations (e.g. adjacent additions with the same note) do not
    # identify a particular edit. Anchor these to their full text instead.
    repeated = {k for keys in (a_keys, b_keys) for k, n in Counter(keys).items() if n > 1}
    for parts, keys in ((old, a_keys), (new, b_keys)):
        for i, key in enumerate(keys):
            if key in repeated and parts[i].kind in ("WAS", "ADDITION"):
                keys[i] = key, "\n".join(parts[i].text).rstrip(" \t")
    # Match the unchanged edges first. Otherwise one replacement in repeated
    # lines can look like a large insertion at one end and a deletion at the other.
    start, end_old, end_new = 0, len(old), len(new)
    while start < min(end_old, end_new) and a_keys[start] == b_keys[start]:
        start += 1
    while min(end_old, end_new) > start and a_keys[end_old - 1] == b_keys[end_new - 1]:
        end_old -= 1
        end_new -= 1
    diff = SequenceMatcher(None, a_keys[start:end_old], b_keys[start:end_new], autojunk=False)
    for op, i, j, a, b in reversed(diff.get_opcodes()):
        if op != "equal":
            yield start + i, start + j, start + a, start + b


def _settings_runs(parts, pattern):
    """Match adjacent settings by their names, keeping repeated groups separate."""
    occurrences = Counter()
    run = {}
    indent = None
    for part in chain(parts, (None,)):
        match = pattern.match(part.text[0]) if part else None
        name = match.groups() if match else None
        level = _indent(part.text[0]) if name else None
        if not name or name in run or level != indent:
            if len(run) > 1:
                group = frozenset(run)
                occurrences[group] += 1
                yield (group, occurrences[group]), run
            run = {}
        if name:
            indent = level
            run[name] = part


def _check_setting_swaps(old, new, pattern):
    # A retained suffix can otherwise anchor the diff to the wrong setting.
    if not any(p.suffix for p in old):
        return
    original = dict(_settings_runs(old, pattern))
    for group, current in _settings_runs(new, pattern):
        prior = original.get(group)
        if not prior or list(current) == list(prior):
            continue
        for was, key in zip(prior, current):
            if was != key and prior[key].suffix and prior[key].suffix != current[key].suffix:
                number = next(iter(current.values())).line
                raise ValueError(f"line {number}: reordered settings crossed @mod boundaries, "
                                 "keep each original and explanation with its setting")


def _annotate(old, new, lines, context, render, settings):
    _check_setting_swaps(old, new, settings)
    # A complete projection takes priority over local matches between identical edits.
    if (_original(old) == _original(new)
            and [p.text for p in old if p.error] == [p.text for p in new if p.error]
            and Counter(p.reason for p in old if p.reason) <= Counter(p.reason for p in new if p.reason)):
        return lines, 0
    at = 0
    output = list(lines)
    offsets = [part.line - 1 for part in new] + [len(lines)]
    for i, j, a, b in edit_ranges(old, new):
        at = offsets[a]
        previous, current = old[i:j], new[a:b]
        # Multiple stripped explanations can look like a single already-tagged block.
        # Pair them only if each new marker identifies the same saved original.
        if (len(previous) == len(current) > 1
                and any(p.reason and not q.reason for p, q in zip(previous, current))
                and all(left.kind == right.kind and left.kind in ("WAS", "ADDITION")
                        and left.original == right.original
                        for left, right in zip(previous, current))):
            replacement = [line for p, q in zip(previous, current)
                           for line in render([p], [q], lines, context, q.line - 1)]
        else:
            replacement = render(previous, current, lines, context, at)
        output[at:offsets[b]] = replacement
    return tuple(output), at


def _restore(old, tagged, lines):
    # Reverting an edit can leave its old WAS comment behind. Preserve unrelated
    # historical tags, including those whose current value matches upstream.
    existing = {"\n".join(p.text).rstrip(" \t") for p in old if p.kind == "WAS"}
    restored = {}
    for part in tagged:
        if part.kind != "WAS":
            continue
        text = "\n".join(part.text)
        if text.rstrip(" \t") in existing or part.suffix not in text:
            continue
        left, _, right = text.rpartition(part.suffix)
        # Strip only the marker separator. Trimming both sides here would
        # silently revert an edit that changed trailing whitespace alone.
        if left.removesuffix(" ") + right == "\n".join(part.original):
            restored[part.line - 1] = part
    if not restored:
        return lines
    output = list(lines)
    for start, part in reversed(restored.items()):
        output[start:start + len(part.text)] = part.original
    return tuple(output)


def tag_source(before, staged, *, parse, render, settings, verify=None, skip=None):
    """Parse saved source and staged edits once. Reparse only when we changed text."""
    if before == staged:
        return staged
    previous, _, old_final = _split(before)
    if skip and skip(previous):
        return staged
    lines, newline, final = _split(staged)
    if skip and skip(lines, previous):
        return staged
    old, _ = parse(previous, old_final)
    new, context = parse(lines, final)
    output, at = _annotate(old, new, lines, context, render, settings)
    parts, result = (new, context) if output == lines else parse(output, final)
    restored = _restore(old, parts, output)
    if restored != output:
        output = restored
        parts, result = parse(output, final)
    if _original(parts) != _original(old):
        raise ValueError(f"line {at + 1}: cannot reconstruct original source, tag this change manually")
    if output == lines:
        return staged
    if verify:
        verify(context, result, at)
    if _annotate(old, parts, output, result, render, settings)[0] != output:
        raise ValueError(f"line {at + 1}: repeated @mod notes align ambiguously, tag this change manually")
    text = newline.join(output) + (newline if final else "")
    return text.encode("utf-8-sig" if staged.startswith(b"\xef\xbb\xbf") else "utf-8")
