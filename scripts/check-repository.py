#!/usr/bin/env python3
"""Repository policy compliance checker for CatNest."""

from __future__ import annotations

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent

EMOJI_RE = re.compile(r"[\U0001F300-\U0001FAFF\u2600-\u27BF]")
BINARY_LINK_RE = re.compile(r"https?://\S+\.(zip|dmg|pkg|exe|tar\.gz|app)\b", re.IGNORECASE)
MARKDOWN_DOCS = ["readme.md", "readme.zh-cn.md", "changelog.md", "security.md"]


def check_markdown() -> list[str]:
    errors: list[str] = []
    for rel in MARKDOWN_DOCS:
        path = ROOT / rel
        if not path.exists():
            continue
        text = path.read_text(encoding="utf-8")
        if EMOJI_RE.search(text):
            errors.append(f"{rel}: contains prohibited emoji character")
        if BINARY_LINK_RE.search(text):
            errors.append(f"{rel}: contains direct binary download link")
        if not text.endswith("\n"):
            errors.append(f"{rel}: missing trailing newline")
    return errors


def check_lowercase_new_paths() -> list[str]:
    errors: list[str] = []
    for rel_dir in ["sources/catnestmain", "tests", "scripts"]:
        base = ROOT / rel_dir
        if not base.exists():
            continue
        for p in base.rglob("*"):
            if p.name != p.name.lower():
                errors.append(f"{p.relative_to(ROOT)}: path must be lowercase")
    return errors


def main() -> int:
    errors = check_markdown() + check_lowercase_new_paths()
    if errors:
        for err in errors:
            print(f"ERROR: {err}", file=sys.stderr)
        return 1
    print("Compliance checks passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
