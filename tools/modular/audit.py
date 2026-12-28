"""Check modular paths and report overlapping declarations from DreamMaker -o."""

import argparse
from collections import defaultdict
import json
from pathlib import Path
import re
import subprocess
import sys


MIRROR = "modular/overrides/"
# Same indentation format as tools/build/lib/proc-optimizations/tree.ts.
ROW = re.compile(r'^(\t+)<(object|mob|obj|turf|area|proc|verb|var)(?: file="([^"]+)")?>([^<\r\n]+)')


def missing_targets(paths):
    """Use tracked names to detect case drift even on Windows."""
    return sorted(path for path in paths if path.startswith(MIRROR) and path[len(MIRROR):] not in paths)


def declarations(lines):
    """Keep distinct declarations in compiler order, including repeats within one file."""
    parents = [""]
    started = False
    complete = False
    member_depth = None
    for line in lines:
        marker = line.strip()
        if marker == "<dm>":
            if started:
                raise ValueError("Expected a single DreamMaker -o export")
            started = True
            continue
        if marker == "</dm>":
            if not started or complete:
                raise ValueError("Unexpected end of DreamMaker -o export")
            complete = True
            continue
        match = ROW.match(line)
        if not match:
            continue
        if not started or complete:
            raise ValueError("Declaration outside DreamMaker -o export")
        indent, kind, location, name = match.groups()
        depth = len(indent)
        # A list initializer can contain nested <var> values. Those are list entries.
        if member_depth is not None and depth > member_depth:
            continue
        member_depth = None
        if depth > len(parents):
            raise ValueError(f"Unexpected declaration depth at {location or name}")
        path = parents[depth - 1] + "/" + name
        if kind not in ("proc", "verb", "var"):
            parents[depth:] = [path]
        else:
            member_depth = depth
            if location:
                yield kind, path, location.replace("\\", "/")
    if not complete:
        raise ValueError("Incomplete DreamMaker -o output")


def audit(lines):
    members = defaultdict(list)
    for kind, path, location in declarations(lines):
        members[kind, path].append(location)

    duplicates = {"proc": {}, "verb": {}, "var": {}}
    generated = {}
    mismatches = {}
    feature_hooks = {}
    modular_count = 0
    for (kind, path), locations in members.items():
        local = [loc for loc in locations if loc.startswith("modular/")]
        if not local:
            continue
        modular_count += len(local)
        if len(local) > 1:
            # GLOBAL_PROTECT deliberately adds a second initializer to GLOBAL_MANAGED.
            if kind == "proc" and path.startswith("/datum/controller/global_vars/InitGlobal"):
                generated[path] = locations
            else:
                duplicates[kind][path] = locations
        upstream = {loc.rsplit(":", 1)[0] for loc in locations if loc.startswith("code/")}
        if kind != "var" and upstream and any(loc.startswith("modular/modules/") for loc in local):
            feature_hooks[path] = locations
        if upstream and any(loc.startswith(MIRROR) and loc[len(MIRROR):].rsplit(":", 1)[0] not in upstream
                            for loc in local):
            mismatches[path] = locations

    if not modular_count:
        raise ValueError("No modular declarations found. Use the plain compiler tree from this revision.")
    return {
        "repeated": duplicates,
        "generated_initializers": generated,
        "check_mirror_location": mismatches,
        "feature_hooks": feature_hooks,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tree", nargs="?", type=Path, help="Plain DreamMaker -o output. Omit for a path check.")
    parser.add_argument("--output", type=Path, help="Write the detailed JSON report here.")
    args = parser.parse_args()
    paths = set(subprocess.check_output(["git", "ls-files", "-z"], cwd=Path(__file__).resolve().parents[2])
                .decode("utf-8").split("\0"))
    missing = missing_targets(paths)
    legacy = sorted(path for path in paths if path.startswith(("modular_nova/", "modular_aphelion/")))
    report = {"missing_targets": missing, "legacy_paths": legacy}
    if args.tree:
        try:
            with args.tree.open(encoding="utf-8-sig") as source:
                report.update(audit(source))
        except (OSError, ValueError) as error:
            parser.error(str(error))
        for kind, groups in report["repeated"].items():
            print(f"{len(groups)} repeated modular {kind} paths", file=sys.stderr)
        print(f"{len(report['feature_hooks'])} feature hooks on upstream procs or verbs", file=sys.stderr)
        print(f"{len(report['check_mirror_location'])} mirror locations to check", file=sys.stderr)
    for path in missing:
        print(f"Missing upstream file for {path}", file=sys.stderr)
    for path in legacy:
        print(f"Move {path} into modular/ and update its references", file=sys.stderr)
    payload = json.dumps(report, indent=2, sort_keys=True) + "\n"
    if args.output:
        args.output.write_text(payload, encoding="utf-8")
    else:
        sys.stdout.write(payload)
    return int(bool(missing or legacy))


if __name__ == "__main__":
    sys.exit(main())
