"""Add reversible @mod comments to a staged DM blob. No Git or filesystem access."""

import re

if __package__:
    from .tag_common import _BOUNDARY, _LEGACY, _Part, _REMOVAL_LINE, _WAS, _indent, _original, tag_source
else:
    from tag_common import _BOUNDARY, _LEGACY, _Part, _REMOVAL_LINE, _WAS, _indent, _original, tag_source


_MARK = re.compile(r"//\s*@mod\b", re.I)
_BLOCK_TAG = re.compile(rf"/\*\s*(?://\s*)?(?:@mod\b|{_LEGACY.pattern})", re.I)
_DIAGNOSTIC = re.compile(r"[ \t]*#(?:warn|error)\b")
_SPECIAL = re.compile(r'''["'@]|\{"|/[/*]''')
_INLINE = re.compile(r"/\* @mod (.+) \*/(?:[ \t]*\\)?[ \t]*$")
_INLINE_REMOVAL = re.compile(r"(?:REMOVAL(?: - (.*?))?|- (.*?) - REMOVAL): (.+)$")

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


def _continuation(line):
    """Split off a terminal backslash and the spacing that belongs to it."""
    stripped = line.rstrip(" \t")
    code = stripped[:-1].rstrip(" \t") if stripped.endswith("\\") else line
    return code, line[len(code):]


def _scan(lines):
    """Locate tags only in code. Keep unsafe physical lines out of edits."""
    stack = []  # (closing delimiter, raw), including nested comments and interpolation
    continued = False
    for number, line in enumerate(lines, 1):
        inside = bool(stack)
        joined = continued
        continued = line.rstrip().endswith("\\")
        unsafe = continued and (number == len(lines) or line.rstrip().endswith("\\\\"))
        inline = False
        comment = ""
        closed_outer_comment = False
        pos = 0
        while pos < len(line):
            if not stack:
                special = _SPECIAL.search(line, pos)
                if not special:
                    break
                pos = special.start()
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
                    # Existing final-line WAS comments do not interrupt the splice.
                    unsafe |= joined and not _WAS.fullmatch(comment.removeprefix("// @mod "))
                    unsafe |= continued or line[:pos].rstrip().endswith("\\")
                break
            elif line.startswith("/*", pos):
                # Match only a final, top-level comment in a continued expression.
                # A lookalike inside a DM string or nested comment is ordinary data.
                if ((joined or continued) and not inside and not unsafe and not stack
                        and (note := _INLINE.fullmatch(line, pos))):
                    label = note[1]
                    if not any(token in label for token in ("/*", "*/", "//")):
                        inline = True
                        comment = "// @mod " + label
                        unsafe = line[:pos].rstrip().endswith("\\") or bool(_MARK.search(label))
                        break
                if not unsafe and not joined and not line[:pos].strip() and line.startswith("/* // @mod REMOVAL START", pos):
                    comment = line[pos + 3:]
                # Balanced same-line comments leave room for a trailing // tag.
                unsafe |= joined or continued or bool(_BLOCK_TAG.match(line, pos))
                stack.append(("*/", False))
                pos += 2
            elif line.startswith(('{"', '@{"'), pos):
                stack.append(('"}', line[pos] == "@"))
                pos += 2 + (line[pos] == "@")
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
                # Diagnostic text can contain apostrophes, e.g. #warn you're running ...
                if line[pos] == '"' or (line[pos] == "'" and not _DIAGNOSTIC.match(line)):
                    stack.append((line[pos], False))
                elif line[pos] == "[" and end == "]":
                    stack.append(("]", False))
                pos += 1
        yield comment, unsafe, closed_outer_comment, inline, joined, inside, stack[0] if stack else None


# A backslash can wrap one description or call. Keep the whole statement
# together even when the edit changes just the first word on a middle line.
_STATEMENT = re.compile(r'([ \t]*)(?:((?:var/)?\w+)\s*=\s*(?=")|(\w+)\s*\()')
_QUOTED = re.compile(r'"(?:[^"\\\[\n]|\\.)*"', re.S)
_CALL_TOKEN = re.compile(r'''\\.|"(?:[^"\\\[\n]|\\.)*"|'(?:[^'\\\n]|\\.)*'|[()'"]''', re.S)


def _statement(source):
    """Recognize ordinary quoted assignments and explicit calls, never macro bodies."""
    match = _STATEMENT.match(source)
    if not match or any(token in source for token in ("/*", "*/", "//", '{"')):
        return None
    if match[3] == "list" or (match[3] and ";" in source) or any(not row.endswith("\\") or row.endswith("\\\\")
                                 for row in source.split("\n")[:-1]):
        return None
    source = source.rstrip(" \t")
    if match[2]:
        return match.groups() if _QUOTED.fullmatch(source, match.end()) else None
    # The outer call must close on the last line, after any nested calls.
    depth = 1
    for token in _CALL_TOKEN.finditer(source, match.end()):
        if token[0] in ('"', "'"):
            return None
        if token[0] == "(":
            depth += 1
        elif token[0] == ")":
            depth -= 1
            if not depth:
                return match.groups() if token.end() == len(source) else None
    return None


def _wrapped(lines, start):
    end = start
    while end < len(lines) - 1 and lines[end].endswith("\\"):
        end += 1
    text = lines[start:end + 1]
    source = "\n".join(text)
    # A one-line original can contain its own // comment. It must not be
    # placed before a same-line */ since BYOND would miss the closing token.
    active, marker, saved = source.partition(" // @mod ")
    if marker and (was := _WAS.fullmatch(saved)) and (target := _statement(active)):
        original = (target[0] + was[3],)
        if _statement(original[0].split(" //", 1)[0]) != target:
            # Older notes saved only the last fragment of a wrapped string.
            if not target[1]:
                return None
            original = (*text[:-1], _indent(text[-1]) + was[3])
            if _statement("\n".join(original)) != target:
                return None
        return _Part(start + 1, text, original, "WAS", was[1] or was[2] or "", marker[1:] + saved)
    active, marker, saved = source.partition(" /* @mod ")
    target = _statement(active)
    if not target:
        return None
    if not marker:
        return _Part(start + 1, text, text)
    if not saved.endswith(" */") or any(token in saved[:-3] for token in ("/*", "*/", "//", "@mod")):
        return None
    first, *rest = saved[:-3].split("\n")
    if rest and (was := _WAS.fullmatch(first)):
        original = (target[0] + was[3], *rest)
        if _statement("\n".join(original)) == target:
            return _Part(start + 1, text, original, "WAS", was[1] or was[2] or "", marker[1:] + saved)
    return None


def _parse_parts(lines):
    # Collapse whole blocks so repeated lines in a saved original or addition
    # cannot get matched to a live, unmodified line by the differ.
    block = None
    literal = None
    depth = 0
    skip = 0
    for i, (comment, unsafe, closed_outer_comment, inline, joined, inside, outer) in enumerate(_scan(lines)):
        line = lines[i]
        if i < skip:
            continue
        unclosed = bool(outer)
        top_level = not joined and not inside
        if not depth and top_level and line.endswith("\\") and _STATEMENT.match(line):
            wrapped = _wrapped(lines, i)
            if wrapped:
                yield wrapped
                skip = i + len(wrapped.text)
                continue
        # A multiline comment or string is one edit. Wait until the scanner
        # has closed every nested delimiter before placing any tags around it.
        mark = _MARK.search(comment)
        if not depth and top_level and unclosed and not unsafe:
            literal = i
            invalid = False
        if literal is not None:
            invalid |= bool(unsafe or mark or _LEGACY.search(comment))
            if unclosed and i < len(lines) - 1:
                continue
            chunk = lines[literal:i + 1]
            invalid |= unclosed or line.rstrip().endswith("\\")
            yield _Part(literal + 1, chunk, chunk, error=_UNSAFE if invalid else "")
            literal = None
            continue
        unsafe |= inside or unclosed
        suffix = comment[mark.start():] if mark else ""
        label = suffix.removeprefix("// @mod ")
        boundary = _BOUNDARY.fullmatch(label)
        if inline:
            suffix = f"/* @mod {label} */"
            if boundary and (boundary[1] != "ADDITION" or not line.rpartition(suffix)[0].strip()):
                unsafe = True
        if boundary and boundary[1] != "REMOVAL" and unsafe:
            boundary = None
        if boundary and boundary[2] == "START":
            if not depth:
                block = i, boundary[1], boundary[3] or ""
                started_inline, first_joined = inline, joined
                invalid = False
            else:
                invalid = True
            depth += 1
            continue
        if depth:
            # Inline START/END must stay inside the same continued expression.
            if started_inline and (not joined or unsafe):
                invalid = True
            if not boundary:
                # The outer removal must remain open throughout the saved text,
                # even if a stray */ is followed by a fresh /* on the same line.
                if mark or (block[1] == "REMOVAL" and closed_outer_comment):
                    invalid = True
                continue
            start, kind, reason = block
            invalid |= inline != started_inline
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
                if not inline:
                    invalid |= not (chunk[0].lstrip().startswith("// @mod ADDITION START")
                                    and line.lstrip().startswith("// @mod ADDITION END"))
            if invalid or boundary[1] != kind or kind == "CHANGE":
                yield _Part(start + 1, chunk, chunk, error=_INVALID)
            else:
                original = chunk[1:-1] if kind == "REMOVAL" else ()
                yield _Part(start + 1, chunk, original, kind, reason, joined=first_joined)
            continue
        part = _Part(i + 1, (line,), (line,), joined=joined)
        if unsafe:
            part.error = _UNSAFE
        elif inline and (removed := _INLINE_REMOVAL.fullmatch(label)):
            body, tail = _continuation(line.lstrip())
            if not joined or not tail or body != suffix:
                part.error = _INVALID
            else:
                part.kind = "REMOVAL"
                part.original = (_indent(line) + removed[3],)
                part.reason = removed[1] or removed[2] or ""
        elif mark and (removed := _REMOVAL_LINE.fullmatch(line)) and not _MARK.search(removed[2]):
            part.kind = "REMOVAL"
            part.original = (removed[1] + removed[2],)
            part.reason = removed[3] or ""
        elif mark:
            was = _WAS.fullmatch(label)
            add = re.fullmatch(r"ADDITION(?: - (.+))?", label)
            if not line.rpartition(suffix)[0].strip() or boundary or not (was or add) or (add and _MARK.search(label)):
                part.error = _INVALID
            else:
                part.suffix = suffix
                part.kind = "WAS" if was else "ADDITION"
                part.reason = (was[1] or was[2] if was else add[1]) or ""
                part.original = ()
                if was:
                    original = was[3] if _indent(was[3]) else _indent(line) + was[3]
                    # Older inline notes sometimes omit the implied backslash.
                    if inline and not original.rstrip().endswith("\\"):
                        original += _continuation(line)[1]
                    part.original = (original,)
        elif _LEGACY.search(comment):
            part.error = "legacy edit tag"
        yield part
    if depth:
        start, kind, _ = block
        yield _Part(start + 1, lines[start:], lines[start:], error=f"unclosed @mod {kind} block")


def _trim_original(lines):
    # Editors trim line endings on save. A saved removal may itself contain a
    # multiline string, so check the original's delimiters outside the wrapper.
    try:
        return tuple(
            line.rstrip(" \t") if outer in (None, ("*/", False)) and not line.rstrip().endswith("\\") else line
            for line, (*_, outer) in zip(lines, _scan(lines))
        )
    except ValueError:
        return lines  # Preserve opaque historical fragments verbatim.


def _parts(lines):
    # A missing live backslash can leave the saved source intact while silently
    # ending a macro early. Both versions must join the same following line.
    parts = list(_parse_parts(lines))
    continued = False
    for i, part in enumerate(parts):
        if not part.error and any(row.endswith((" ", "\t")) for row in part.original):
            part.original = _trim_original(part.original)
        if part.original:
            continued = part.original[-1].rstrip().endswith("\\")
        if not part.kind or part.text[-1].rstrip().endswith("\\") == continued:
            continue
        # A saved final line can continue solely to its replacement.
        if (part.kind == "REMOVAL" and part.joined and not continued
                and i + 1 < len(parts) and parts[i + 1].kind == "ADDITION"):
            continue
        parts[i] = _Part(part.line, part.text, part.text, error="changed a continuation boundary")
    return parts


def _statement_indent(lines, start=0):
    for i in range(start, len(lines)):
        code = lines[i].lstrip(" \t")
        if (code and not code.startswith(("//", "#"))) or (code.startswith("#define ") and code.endswith("\\")):
            return _indent(lines[i])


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
        if ((before.kind and before.kind == after.kind) or (before.suffix and not after.kind)
                or (after.kind == "WAS" and before.original == after.original)):
            continue
        if not left:
            return False
        leading, macro, target = left.groups()
        if leading != indent or (macro, target) in seen:
            return False
        seen.add((macro, target))
        if len(before.text) > 1 or len(after.text) > 1:
            statement = _statement("\n".join(before.text))
            if not statement or statement != _statement("\n".join(after.text)):
                return False
        elif not macro:
            a = _SCALAR.fullmatch(left.string, left.end())
            b = _SCALAR.fullmatch(right.string, right.end())
            if not a or not b or a[1] != b[1] or (a[1] and not target.startswith('"')):
                return False
    return True


def _tag_continued(old, new, number):
    """Mark a partial expression without inserting a line comment or breaking a splice."""
    def add_note(line, note):
        code, tail = _continuation(line)
        if not code.strip():
            raise ValueError(f"line {number}: empty continuation, tag the whole expression manually")
        return f"{code} {note}{tail}"

    for parts in (old, new):
        if any(not p.joined for p in parts[1:]):
            raise ValueError(f"line {number}: edit spans continued expressions, tag each separately")
    prior = old[0] if old else None
    original = _original(old)
    active = [p.text[0] for p in new]
    # Keep the header first, even when the start of the body also changed.
    if prior and not prior.joined and (len(old) > 1 or len(new) > 1):
        return (_tag_continued(old[:1], new[:1], number)
                + _tag_continued(old[1:], new[1:], number + 1))
    single = (len(active) == len(original) == 1 and prior.kind != "REMOVAL"
              and _indent(active[0]) == _indent(original[0]))
    if single and prior.suffix.startswith("//"):
        return [add_note(active[0], prior.suffix)]
    reason = prior.reason if prior else ""
    if any(token in line for line in (*original, reason) for token in ("/*", "*/", "//")):
        raise ValueError(f"line {number}: comment inside a continued original, tag manually")
    if single:
        suffix = prior.suffix or "/* @mod WAS: " + original[0].lstrip(" \t") + " */"
        return [add_note(active[0], suffix)]

    if original and not prior.joined:
        raise ValueError(f"line {number}: tag the entire changed continuation header manually")

    # A comment-only removal still needs a backslash to join the next line.
    output = []
    for line in original:
        label = "REMOVAL"
        if reason:
            label = f"- {reason} - REMOVAL" if ":" in reason else f"REMOVAL - {reason}"
            reason = ""
        output.append(f"{_indent(line)}/* @mod {label}: {line.lstrip()} */ \\")
    if active:
        note = f" - {reason}" if reason else ""
        if len(active) == 1:
            active[0] = add_note(active[0], f"/* @mod ADDITION{note} */")
        else:
            active[0] = add_note(active[0], f"/* @mod ADDITION START{note} */")
            active[-1] = add_note(active[-1], "/* @mod ADDITION END */")
    return output + active


def _tag(old, new, number, *, staged, after_open=False):
    if len(old) == len(new) > 1 and _independent_edits(old, new):
        return [line for a, b in zip(old, new) for line in _tag([a], [b], b.line, staged=staged)]
    original = _original(old)
    # Include newly inserted separator lines in a hand-tagged addition. Blanks
    # already in the original are outside this edit and remain in place.
    if not old and len(new) > 1 and not after_open:
        blocks = [p for p in new if p.kind or p.error or p.joined or p.text[0].strip()]
        if (len(blocks) == 1 and blocks[0].kind == "ADDITION"
                and blocks[0].text[0].lstrip().startswith("// @mod ADDITION START")):
            start, *body, end = blocks[0].text
            blanks = [p.text[0] for p in new if p is not blocks[0]]
            split = blocks[0].line - number
            return [start, *blanks[:split], *body, *blanks[split:], end]
    if original == _original(new) and not any(part.error for part in new):
        # Keep a note when an editor replaced an entire line or block with a bare tag.
        if (len(old) == len(new) == 1 and old[0].kind == new[0].kind
                and old[0].reason and not new[0].reason):
            first, *rest = new[0].text
            if new[0].kind == "REMOVAL":
                return list(old[0].text)
            if new[0].kind == "WAS":
                left, _, right = "\n".join(new[0].text).rpartition(new[0].suffix)
                return (left + old[0].suffix + right).split("\n")
            marker = new[0].suffix or "/* @mod ADDITION START */"
            if marker.startswith("/*") and marker in first:
                left, _, right = first.rpartition(marker)
                label = marker.removesuffix(" */")
                return [f"{left}{label} - {old[0].reason} */{right}", *rest]
            return [first + " - " + old[0].reason, *rest]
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

    # Keep whole macros in ordinary outside blocks. A partial edit must preserve
    # both splice boundaries. A pure insertion/deletion sits between two lines.
    def edges(parts):
        return parts[0].joined, parts[-1].text[-1].rstrip().endswith("\\")

    if any(parts and any(edges(parts)) for parts in (old, new)):
        if (edges(old) if old else (True, True)) != (edges(new) if new else (True, True)):
            raise ValueError(f"line {number}: changed a continuation boundary, tag the whole expression manually")
        return _tag_continued(old, new, number)

    active = tuple(line for part in new for line in part.text)
    if len(new) == len(old) == 1 and (len(active) > 1 or len(original) > 1):
        # A continued statement gets one WAS comment after the live expression.
        # Save physical newlines and continuation indentation verbatim.
        source = "\n".join(original)
        target = _statement("\n".join(active))
        saved = source.split(" //", 1)[0] if len(original) == 1 else source
        if (target and target == _statement(saved)
                and not any(token in source for token in ("/*", "*/", "@mod"))):
            if active == original:
                return active
            reason = old[0].reason
            label = f"- {reason} - WAS" if ":" in reason else "WAS" + (f" - {reason}" if reason else "")
            if len(original) == 1:
                return [*active[:-1], f"{active[-1]} // @mod {label}: {source.lstrip()}"]
            if "//" in source or any(token in label for token in ("//", "/*", "*/")):
                raise ValueError(f"line {number}: comment inside a wrapped original, tag manually")
            suffix = f" /* @mod {label}: {source.lstrip()} */"
            return [*active[:-1], *(active[-1] + suffix).split("\n")]
    if not old and after_open:
        # A standalone comment before the first argument prevents proc optimization.
        if any(len(p.text) > 1 or p.text[0].rstrip().endswith("\\") for p in new):
            raise ValueError(f"line {number}: tag the entire call with multiline arguments manually")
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
            suffix = prior.suffix.rstrip(" \t") or "// @mod WAS: " + original[0].lstrip(" \t")
            return [f"{line} {suffix}"]

    # BYOND counts a block comment's indentation. Align the removal with the
    # next live statement, even if a saved comment or blank starts at column 0.
    indent = _statement_indent(staged, number - 1)
    if indent is None:
        indent = _statement_indent(original) or ""
    reason = f" - {prior.reason}" if prior and prior.reason else ""
    output = []
    if original:
        # DM comments nest. Reparsing the result checks that the outer
        # removal stays open until its END marker, even across saved docs.
        output.extend((f"{indent}/* // @mod REMOVAL START{reason}", *original,
                       f"{indent}*/ // @mod REMOVAL END"))
    if active:
        output.extend((f"{indent}// @mod ADDITION START{'' if original else reason}", *active,
                       f"{indent}// @mod ADDITION END"))
    return output


def _render(old, new, lines, context, at):
    after_open = at > 0 and lines[at - 1].rstrip().endswith("(")
    return _tag(old, new, at + 1, staged=lines, after_open=after_open)


def tag_dm(before: bytes, staged: bytes) -> bytes:
    """Return staged DM with @mod edits, or fail before writing an ambiguous change."""
    return tag_source(before, staged, parse=lambda lines, final: (_parts(lines), None),
                      render=_render, settings=_SETTING)
