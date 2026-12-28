"""Tag staged workflow YAML without adding comments inside scalar values."""

from itertools import zip_longest
import re

import yaml

if __package__:
    from .tag_common import _BOUNDARY, _LEGACY, _Part, _WAS, _indent, _original, tag_source
else:
    from tag_common import _BOUNDARY, _LEGACY, _Part, _WAS, _indent, _original, tag_source

_MARK = re.compile(r"(?<!\S)#\s*@mod\b", re.I)
_LOADER = getattr(yaml, "CSafeLoader", yaml.SafeLoader)
_REMOVED = re.compile(r"( *)# ?(.+) # @mod REMOVAL(?: - (.+))?")
_KEY = re.compile(r"( *[\w-]+):(?=\s|$)")


def _parse(lines, final):
    # Parser events preserve duplicate keys, aliases, scalar styles and tags.
    # Loading as a Python dict would, for example, coerce the 'on' key to True.
    for number, line in enumerate(lines, 1):
        if any(c in line for c in "\x85\u2028\u2029"):
            raise ValueError(f"line {number}: unsupported YAML line break")
    events = []
    columns = [0] * len(lines)
    joined = set()
    source = "\n".join(lines) + ("\n" if final else "")
    scalar_starts = None
    try:
        for event in yaml.parse(source, Loader=_LOADER):
            start, end = event.start_mark, event.end_mark
            fields = {k: v for k, v in vars(event).items() if k not in ("start_mark", "end_mark")}
            events.append((start.line + 1, type(event), fields))
            if isinstance(event, yaml.events.ScalarEvent) and start.index < end.index:
                # A literal, folded, quoted or plain continuation is indivisible.
                # A block scalar usually ends at column zero of the *next* line.
                joined.update(range(start.line + 1, end.line + bool(end.column)))

                # An anchor or explicit type may start before the scalar itself.
                # Only scan tokens separately for these unusual multiline fields.
                if (event.anchor or event.tag) and start.line != end.line:
                    if scalar_starts is None:
                        scalar_starts = {t.end_mark.index: t.start_mark for t in yaml.scan(source, Loader=_LOADER)
                                         if isinstance(t, yaml.tokens.ScalarToken)}
                    start = scalar_starts.get(end.index, start)
                for row in range(start.line, end.line + bool(end.column)):
                    columns[row] = len(lines[row])
                if event.style in ("|", ">"):
                    # Block headers and the ends of quoted/plain values can have comments.
                    columns[start.line] = start.column + 1
                elif end.column:
                    columns[end.line] = end.column
    except yaml.YAMLError as error:
        mark = getattr(error, "problem_mark", None)
        raise ValueError(f"line {mark.line + 1 if mark else 1}: invalid workflow YAML") from error
    return list(_parts(lines, columns, joined)), events


def _parts(lines, columns, joined):
    block = None
    i = 0
    while i < len(lines):
        start = i
        i += 1
        while i in joined:
            i += 1
        text = lines[start:i]

        marker_row = start
        mark = None
        for row in range(start, i):
            candidate = _MARK.search(lines[row], columns[row])
            if candidate:
                if mark or (row != start and not columns[row] and lines[row].lstrip().startswith("#")):
                    raise ValueError(f"line {row + 1}: ambiguous @mod comment, mark the whole field")
                mark, marker_row = candidate, row
            elif not block:
                comment = lines[row].find("#", columns[row])
                if comment >= 0 and _LEGACY.search(lines[row][comment:]):
                    raise ValueError(f"line {row + 1}: legacy edit tag, convert to @mod first")
        line = lines[marker_row]
        suffix = line[mark.start():] if mark else ""
        label = suffix.removeprefix("# @mod ")
        boundary = _BOUNDARY.fullmatch(label) if suffix == line.lstrip() else None
        if boundary and _MARK.search(label):
            raise ValueError(f"line {start + 1}: malformed @mod block marker")

        if block:
            first, kind, reason = block
            prefix = _indent(lines[first]) + "#"
            if boundary and (boundary[1], boundary[2]) == (kind, "END") and line.startswith(prefix + " @mod "):
                yield _Part(first + 1, lines[first:i], tuple(saved), kind, reason)
                block = None
            elif kind == "REMOVAL":
                if len(text) != 1:
                    raise ValueError(f"line {start + 1}: active field in @mod REMOVAL")
                if line == prefix:
                    saved.append("")
                elif line.startswith(prefix + " ") and not line.startswith(prefix + " @mod "):
                    saved.append(_indent(lines[first]) + line[len(prefix) + 1:])
                else:
                    raise ValueError(f"line {start + 1}: expected commented original in @mod REMOVAL")
            elif mark:
                raise ValueError(f"line {start + 1}: nested or mismatched @mod block")
        elif boundary and boundary[2] == "START" and boundary[1] != "CHANGE":
            block = start, boundary[1], boundary[3] or ""
            saved = []
        elif mark and len(text) == 1 and (removed := _REMOVED.fullmatch(line)):
            if _MARK.search(removed[3] or ""):
                raise ValueError(f"line {start + 1}: duplicate @mod marker")
            yield _Part(start + 1, text, (removed[1] + removed[2],), "REMOVAL", removed[3] or "")
        elif mark:
            was = _WAS.fullmatch(label)
            add = re.fullmatch(r"ADDITION(?: - (.+))?", label)
            if not line.removesuffix(suffix).strip() or not (was or add) or (add and _MARK.search(label)):
                raise ValueError(f"line {marker_row + 1}: malformed @mod comment")
            if was:
                if marker_row != start or _MARK.search(was[1] or was[2] or ""):
                    raise ValueError(f"line {marker_row + 1}: ambiguous @mod WAS, mark the whole field")
                original = was[3] if _indent(was[3]) else _indent(line) + was[3]
                yield _Part(start + 1, text, (original,), "WAS", was[1] or was[2] or "", suffix)
            else:
                yield _Part(start + 1, text, (), "ADDITION", add[1] or "", suffix)
        else:
            yield _Part(start + 1, text, text)
    if block:
        raise ValueError(f"line {block[0] + 1}: unclosed @mod {block[1]} block")


def _separate_keys(old, new):
    seen = set()
    for before, after in zip(old, new):
        if len(before.text) != 1 or len(after.text) != 1:
            return False
        key = _KEY.match(before.text[0])
        updated = _KEY.match(after.text[0])
        if not key or not updated or key[1] != updated[1] or key[1] in seen:
            return False
        seen.add(key[1])
    return True


def _tag(old, new, number):
    if len(old) == len(new) > 1 and _separate_keys(old, new):
        return [line for a, b in zip(old, new) for line in _tag([a], [b], b.line)]
    original = _original(old)
    active = tuple(line for part in new for line in part.text)
    prior = old[0] if len(old) == 1 else None
    if original == _original(new):
        if prior and prior.reason and len(new) == 1 and prior.kind == new[0].kind and not new[0].reason:
            if prior.kind == "WAS":
                return [active[0].removesuffix(new[0].suffix) + prior.suffix, *active[1:]]
            if len(active) > 1 and new[0].suffix:
                rows = [i for i, line in enumerate(active) if line.endswith(new[0].suffix)]
                if len(rows) != 1:
                    raise ValueError(f"line {number}: preserve the existing @mod explanation")
                lines = list(active)
                lines[rows[0]] += " - " + prior.reason
                return lines
            return [active[0] + " - " + prior.reason, *active[1:]]
        if not original and new and any(p.reason for p in old) and not any(p.reason for p in new):
            raise ValueError(f"line {number}: preserve the existing @mod explanation")
        return active
    if any(p.kind for p in new) or (len(old) > 1 and any(p.kind for p in old)):
        raise ValueError(f"line {number}: changed a saved original or crossed @mod boundaries, tag manually")

    if len(active) == 1 and active[0].strip() and not (prior and (len(prior.text) > 1 or prior.kind == "REMOVAL")):
        if not original:
            return [active[0] + " " + (prior.suffix if prior else "# @mod ADDITION")]
        if len(original) == 1 and original[0].strip() and _indent(active[0]) == _indent(original[0]):
            return [active[0] + " " + (prior.suffix or "# @mod WAS: " + original[0].lstrip())]

    indent = min((_indent(line) for line in original + active if line), key=len, default="")
    reason = " - " + prior.reason if prior and prior.reason else ""
    output = []
    if original:
        output.append(f"{indent}# @mod REMOVAL START{reason}")
        output.extend(indent + "#" + (" " + line[len(indent):] if line else "") for line in original)
        output.append(f"{indent}# @mod REMOVAL END")
    if active:
        output.extend((f"{indent}# @mod ADDITION START{reason}", *active, f"{indent}# @mod ADDITION END"))
    return output


def _verify(events, check, at):
    for prior, after in zip_longest(events, check):
        if not prior or not after or prior[1:] != after[1:]:
            number = (prior or after)[0]
            raise ValueError(f"line {number}: @mod comments would change workflow YAML, tag this change manually")


def tag_workflow(before: bytes, staged: bytes) -> bytes:
    """Preserve the exact scalar values and structure of the edited workflow."""
    return tag_source(before, staged, parse=_parse, settings=_KEY, verify=_verify,
                      render=lambda old, new, lines, context, at: _tag(old, new, at + 1))
