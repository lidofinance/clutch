#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Check that the invariants name tests that exist (specification policy; ADR 012).

Run:
  uv run python scripts/check_invariants.py

Each row of docs/specs/invariants.md names its state and its kit tests. A test name is
a backticked `test_...` word. The check fails when:

- a named test is not a function in a test/*.t.sol file, so a renamed or deleted test
  cannot leave an invariant pointing at nothing;
- a test of Easy Track's treasury factory, named as a permalink into the Easy Track
  repository, is not at the commit of the lib/easy-track submodule, or that file at
  that commit has no such function on the linked line; or
- an invariant in state "Draft" names no test.

An Easy Track test reference has the form
[`test_name`](https://github.com/lidofinance/easy-track/blob/<commit>/<path>#L<line>).

"Pending" and "Retired" invariants may name no test. The specification policy also asks
CI to fail when an invariant has no test at all; that stricter rule waits for the end of
phase 2, when every pending invariant is built (ROADMAP).
"""

from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TABLE = ROOT / "docs" / "specs" / "invariants.md"
ROW = re.compile(r"^\|\s*(INV-\d{3})\s*\|(.*)\|\s*$")
TEST_NAME = re.compile(r"`(test_\w+)`")
TEST_FUNCTION = re.compile(r"function\s+(test_\w+)\s*\(")
EASY_TRACK = ROOT / "lib" / "easy-track"
EASY_TRACK_TEST = re.compile(
    r"\[`(test\w*)`\]\(https://github\.com/lidofinance/easy-track/blob/([0-9a-f]{40})/([^)#\s]+)#L(\d+)\)"
)


def tests() -> set[str]:
    names: set[str] = set()
    for path in (ROOT / "test").rglob("*.t.sol"):
        names.update(TEST_FUNCTION.findall(path.read_text(encoding="utf-8")))
    return names


def easy_track_commit() -> str | None:
    done = subprocess.run(["git", "-C", str(EASY_TRACK), "rev-parse", "HEAD"], capture_output=True, text=True)
    return done.stdout.strip() if done.returncode == 0 and (EASY_TRACK / ".git").exists() else None


def easy_track_problems(ident: str, refs: list[tuple[str, str, str, str]]) -> list[str]:
    """The Easy Track test references of one row that do not resolve in the submodule."""
    out = []
    commit = easy_track_commit() if refs else None
    for name, sha, path, line in refs:
        if commit is None:
            out.append(f"{ident}: names Easy Track's `{name}`, but lib/easy-track is not checked out")
            continue
        if sha != commit:
            out.append(f"{ident}: names `{name}` at Easy Track commit {sha}; the submodule is at {commit}")
            continue
        source = EASY_TRACK / path
        lines = source.read_text(encoding="utf-8").splitlines() if source.is_file() else []
        number = int(line)
        if not 0 < number <= len(lines) or not re.search(rf"function\s+{re.escape(name)}\s*\(", lines[number - 1]):
            out.append(f"{ident}: `{name}` is not defined at line {line} of Easy Track's {path}")
    return out


def problems() -> list[str]:
    known = tests()
    out = []
    for line in TABLE.read_text(encoding="utf-8").splitlines():
        match = ROW.match(line)
        if not match:
            continue
        ident = match.group(1)
        cells = [c.strip() for c in match.group(2).split("|")]
        if len(cells) < 4:
            out.append(f"{ident}: the row needs the invariant, its ADR, its state and its tests")
            continue
        state, tests_cell = cells[-2], cells[-1]
        linked = EASY_TRACK_TEST.findall(tests_cell)
        out.extend(easy_track_problems(ident, linked))
        named = TEST_NAME.findall(EASY_TRACK_TEST.sub("", tests_cell))
        for name in named:
            if name not in known:
                out.append(f"{ident}: names `{name}`, which no test/*.t.sol file defines")
        if state.startswith("Draft") and not named and not linked:
            out.append(f"{ident}: a Draft invariant names no test")
    return out


def main() -> int:
    found = problems()
    for problem in found:
        print(problem)
    if found:
        return 1
    print("Every invariant names only tests that exist, and every Draft invariant names one.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
