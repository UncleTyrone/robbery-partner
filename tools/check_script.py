"""Fail the build when a local function is called before it exists."""

import re
import sys
from pathlib import Path

path = Path(__file__).resolve().parents[1] / "robbery_partner.luau"
lines = path.read_text(encoding="utf-8").splitlines()
defined_at: dict[str, int] = {}
for index, line in enumerate(lines, 1):
    match = re.match(r"local function ([A-Za-z_][A-Za-z0-9_]*)", line)
    if match:
        defined_at[match.group(1)] = index

problems = []
for name, start in defined_at.items():
    call = re.compile(r"(?<![A-Za-z0-9_])" + name + r"\s*\(")
    for index, line in enumerate(lines, 1):
        if index >= start:
            break
        stripped = line.strip()
        if stripped.startswith("--"):
            continue
        if call.search(line):
            problems.append(f"{path.name}:{index} calls {name} before its definition on line {start}")

if problems:
    print("\n".join(problems))
    sys.exit(1)
print(f"forward locals ok ({len(defined_at)} functions)")
