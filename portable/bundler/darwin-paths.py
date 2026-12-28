"""Skip build tools referenced only by CPython's excluded static library."""

import json
import sys

_, attrs, root, python = sys.argv
with open(attrs) as f:
    refs = {item["path"]: item["references"] for item in json.load(f)["closure"]}

# Only cut edges from Python. Keep dependencies needed by other tools.
refs[python] = [
    path for path in refs[python]
    if "-apple-sdk-" not in path and "-clang-wrapper-" not in path
]
pending = [root]
seen = set()
while pending:
    path = pending.pop()
    if path not in seen:
        seen.add(path)
        pending.extend(refs[path])
for path in sorted(seen):
    if "-apple-sdk-" in path:
        sys.exit(f"Unexpected SDK dependency in portable environment: {path}")
    print(path)
