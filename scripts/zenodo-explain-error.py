#!/usr/bin/env python3
"""Turn a Zenodo API error body into something actionable.

Zenodo returns 400 with a JSON body naming the offending field, but `curl
-f` discards the body, so the upload script re-requests without -f and pipes
the result here. Without this the only signal is "error: 400", which is what
made an invalid `related_identifiers.relation` value take a round trip to
diagnose.
"""

import json
import sys


def main() -> int:
    raw = sys.stdin.read()
    try:
        d = json.loads(raw)
    except ValueError:
        print(f"      (unparseable response) {raw[:300]}")
        return 0
    if msg := d.get("message"):
        print(f"      {msg}")
    for e in d.get("errors", []):
        field = e.get("field", "?")
        message = e.get("message") or e.get("messages") or "?"
        print(f"      field {field}: {message}")
    if not d.get("message") and not d.get("errors"):
        print(f"      {json.dumps(d)[:300]}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
