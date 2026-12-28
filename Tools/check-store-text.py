#!/usr/bin/env python3
"""Checks that each part of docs/STORE.md fits the App Store's limits."""
import pathlib
import re
import sys

STORE = pathlib.Path(__file__).resolve().parent.parent / "docs/STORE.md"
PARTS = {"Name", "Subtitle", "Promotional Text", "Keywords", "Description", "What's New"}


def main():
    found = re.findall(r"(?ms)^## ([^\n(]+) \((\d+)\)\n(.*?)(?=^## |\Z)", STORE.read_text(encoding="utf-8"))
    problems = [f"{name} is missing" for name in sorted(PARTS - {name for name, _, _ in found})]
    for name, limit, text in found:
        length = len(text.strip())
        print(f"{name}: {length} of {limit}")
        if not 0 < length <= int(limit):
            problems.append(f"{name} has {length} characters, and the limit is {limit}")
    for problem in problems:
        print(problem, file=sys.stderr)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
