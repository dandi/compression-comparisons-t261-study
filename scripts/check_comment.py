#!/usr/bin/env python3
"""Pre-send checks on the Supplement 253 public comment.

Three failure modes have actually bitten this document, so each gets a
check: ragged tables (unreadable in a terminal diff, which is where this
file is reviewed), leftover drafting placeholders, and internal
cross-references to comment numbers that no longer exist after a renumber.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

PLACEHOLDER = re.compile(r"\bTBD\b|\bTODO\b|\bFIXME\b|\bXXX\b|<fill|\?\?\?")


def table_blocks(lines: list[str]) -> list[tuple[int, list[str]]]:
    blocks, i = [], 0
    while i < len(lines):
        if lines[i].lstrip().startswith("|"):
            start, blk = i, []
            while i < len(lines) and lines[i].lstrip().startswith("|"):
                blk.append(lines[i])
                i += 1
            blocks.append((start + 1, blk))
        else:
            i += 1
    return blocks


def check_email(path: str) -> list[str]:
    """The cover email is plain text, so it gets its own, simpler checks.

    The one that matters is the Zenodo placeholder: the DOI is minted after
    the report is final, so the email carries a marker until then, and
    sending it unfilled would point WG-32 at nothing.
    """
    p = Path(path)
    if not p.exists():
        return [f"{path}: missing"]
    problems = []
    for n, line in enumerate(p.read_text().splitlines(), 1):
        if "<<" in line and ">>" in line:
            problems.append(
                f"{path}:{n}: unfilled placeholder {line.strip()!r} -- "
                f"the email is not ready to send"
            )
        if n > 2 and len(line) > 72:
            problems.append(f"{path}:{n}: {len(line)} chars, wraps past 72")
    return problems


def main(path: str) -> int:
    text = Path(path).read_text()
    lines = text.splitlines()
    problems: list[str] = []

    for lineno, blk in table_blocks(lines):
        widths = {len(row) for row in blk}
        if len(widths) > 1:
            problems.append(
                f"{path}:{lineno}: table columns not space-padded to equal "
                f"width (row widths {sorted(widths)}); see CLAUDE.md"
            )

    for n, line in enumerate(lines, 1):
        if m := PLACEHOLDER.search(line):
            problems.append(f"{path}:{n}: unresolved placeholder {m.group(0)!r}")

    # A wrapped line that starts with "#17" is an ATX heading to
    # python-markdown (it does not require a space after the #), so an issue
    # number pushed to column 0 by rewrapping renders as a section title in
    # the PDF. This happened twice, to Comments 2 and 3.
    for n, line in enumerate(lines, 1):
        if re.match(r"^#+[^ #]", line):
            problems.append(
                f"{path}:{n}: line starts with {line[:6]!r} -- Markdown will "
                f"render this as a heading; rewrap so it is not in column 0"
            )

    # Every "(Comment N)" reference must point at a heading that exists.
    defined = {
        int(m.group(1))
        for m in re.finditer(r"^### Comment (\d+)", text, re.MULTILINE)
    }
    for n, line in enumerate(lines, 1):
        for m in re.finditer(r"Comment (\d+)", line):
            if (num := int(m.group(1))) not in defined:
                problems.append(
                    f"{path}:{n}: reference to Comment {num}, which has no heading"
                )

    problems += check_email(str(Path(path).parent / "dicom-sup253-cover-email.txt"))

    if problems:
        print("\n".join(problems), file=sys.stderr)
        print(f"\n{len(problems)} problem(s)", file=sys.stderr)
        return 1

    print(
        f"  {path}: OK -- {len(lines)} lines, "
        f"{len(table_blocks(lines))} tables, comments 1-{max(defined)}"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "docs/dicom-sup253-comments.md"))
