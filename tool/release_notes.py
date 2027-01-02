#!/usr/bin/env python3
"""Generate release notes from commits between the previous tag and the current tag."""

from __future__ import annotations

import argparse
import os
import subprocess
import sys
from pathlib import Path


def git(*args: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["git", *args],
        text=True,
        encoding="utf-8",
        errors="replace",
        capture_output=True,
    )


def tag_exists(tag: str) -> bool:
    return git("rev-parse", "--verify", "refs/tags/" + tag).returncode == 0


def find_previous_tag(tag: str) -> str | None:
    result = git("describe", "--tags", "--abbrev=0", tag + "^")
    if result.returncode != 0:
        return None
    previous = result.stdout.strip()
    if not previous or previous == tag:
        return None
    return previous


def collect_commits(tag: str, previous: str | None) -> list[tuple[str, str]]:
    args = [
        "log",
        "--no-merges",
        "--pretty=format:%h%x1f%s",
        "--max-count=200",
    ]
    args.append(f"{previous}..{tag}" if previous else tag)
    result = git(*args)
    if result.returncode != 0:
        raise RuntimeError(result.stderr.strip() or f"git log failed for {tag}")
    commits: list[tuple[str, str]] = []
    for line in result.stdout.splitlines():
        if not line.strip():
            continue
        parts = line.split("\x1f", 1)
        if len(parts) != 2:
            continue
        short_hash = parts[0].strip()
        subject = parts[1].strip()
        if subject:
            commits.append((short_hash, subject))
    return commits


def build_notes(
    tag: str,
    previous: str | None,
    commits: list[tuple[str, str]],
) -> str:
    version = tag[1:] if tag.lower().startswith("v") and len(tag) > 1 else tag
    lines = [f"## 烟理校园 {version} 更新内容", ""]
    if commits:
        for short_hash, subject in commits:
            lines.append(f"- {subject}（`{short_hash}`）")
    else:
        lines.append("- 本次发布无新增提交。")
    if previous:
        lines.extend(["", f"对比范围：`{previous}..{tag}`"])
    return "\n".join(lines) + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tag", default=os.environ.get("GITHUB_REF_NAME", ""))
    parser.add_argument("--previous-tag", default="")
    parser.add_argument("--output", default="")
    args = parser.parse_args()

    tag = args.tag.strip()
    if not tag:
        print("缺少 --tag 或 GITHUB_REF_NAME", file=sys.stderr)
        return 2
    if not tag_exists(tag):
        print(f"找不到标签 {tag}，请确保工作流拉取了完整的标签历史", file=sys.stderr)
        return 1

    previous = args.previous_tag.strip() or find_previous_tag(tag)
    if previous and not tag_exists(previous):
        print(f"找不到上一个标签 {previous}", file=sys.stderr)
        return 1

    try:
        commits = collect_commits(tag, previous)
    except RuntimeError as error:
        print(str(error), file=sys.stderr)
        return 1

    notes = build_notes(tag, previous, commits)
    if args.output:
        Path(args.output).write_text(notes, encoding="utf-8")
    else:
        sys.stdout.write(notes)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
