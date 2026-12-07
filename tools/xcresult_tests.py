#!/usr/bin/env python3
"""Turn `xcrun xcresulttool get test-results tests` JSON into a plain per-test list.

CI usage (never fails the job; prints what it could parse):
  xcrun xcresulttool get test-results tests --path build/Results.xcresult > ci-out/ios-tests.json
  python3 tools/xcresult_tests.py ci-out/ios-tests.json > ci-out/ios-tests.txt

Output, one line per test case, then a total line:
  passed   CoreLoopUITests/test01_homeShowsCookableRecipes()   12.3s
  failed   ScanUITests/test01_scanReviewAndConfirmAddsToPantry()   20.1s
  # total 14, passed 13, failed 1, skipped 0
The JSON tree (Xcode 16+) is testNodes -> children ... -> nodeType "Test Case" with
"result" and "duration"; unknown shapes are walked generically.
"""

from __future__ import annotations

import json
import sys
from collections import Counter
from typing import Iterator


def test_cases(node: object, parents: tuple[str, ...] = ()) -> Iterator[tuple[str, str, str]]:
    if isinstance(node, list):
        for child in node:
            yield from test_cases(child, parents)
        return
    if not isinstance(node, dict):
        return
    name = str(node.get("name", ""))
    if node.get("nodeType") == "Test Case":
        identifier = node.get("nodeIdentifier") or "/".join(parents[-1:] + (name,))
        result = str(node.get("result", "unknown")).lower()
        duration = str(node.get("duration", ""))
        yield result, str(identifier), duration
        return
    next_parents = parents + (name,) if name else parents
    for key in ("testNodes", "children"):
        if key in node:
            yield from test_cases(node[key], next_parents)


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print("usage: xcresult_tests.py <tests.json>", file=sys.stderr)
        return 0
    try:
        with open(argv[1], encoding="utf-8") as handle:
            data = json.load(handle)
    except (OSError, ValueError) as error:
        print(f"# could not read test results: {error}")
        return 0
    counts: Counter[str] = Counter()
    for result, identifier, duration in test_cases(data):
        counts[result] += 1
        print(f"{result:<8} {identifier}   {duration}".rstrip())
    total = sum(counts.values())
    print(f"# total {total}, passed {counts['passed']}, failed {counts['failed']}, "
          f"skipped {counts['skipped']}, other {total - counts['passed'] - counts['failed'] - counts['skipped']}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
