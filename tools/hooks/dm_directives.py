"""Read active DM directives without treating saved originals as source."""

from .mod_tags import _scan


def directives(source, prefix, boundaries=()):
    """Yield physical line numbers and directives, keeping requested section delimiters."""
    if not boundaries:
        # Many files use one #define near the top and thousands of lines of code below it.
        last = source.rfind(prefix)
        if last == -1:
            return
        end = source.find('\n', last)
        if end != -1:
            source = source[:end]
    lines = source.splitlines()
    for number, (line, state) in enumerate(zip(lines, _scan(lines)), 1):
        comment, _, _, _, joined, inside, _ = state
        if joined or inside:
            continue
        if line.lstrip().startswith(prefix):
            yield number, line.removesuffix(comment).strip()
        elif boundaries and line.strip() in boundaries:
            yield number, line.strip()
