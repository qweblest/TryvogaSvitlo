"""Bind both packages to their public GitHub Releases repository at build time."""
import json
from pathlib import Path
import re
import sys

path = Path(__file__).resolve().parents[1] / "kde/metadata.json"
if __name__ == "__main__":
    repo = sys.argv[1]
    if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9-]{0,38}/[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,99}", repo):
        raise SystemExit("Expected owner/repository")
    meta = json.loads(path.read_text(encoding="utf-8"))
    meta["X-Tryvoha-Repository"] = repo
    if len(sys.argv) > 2:
        tag = sys.argv[2]
        if not re.fullmatch(r"v(?:0|[1-9][0-9]{0,6})(?:\.(?:0|[1-9][0-9]{0,6})){2}", tag):
            raise SystemExit("Use a stable tag, for example v1.8.1")
        meta["KPlugin"]["Version"] = tag[1:]
    path.write_text(json.dumps(meta, ensure_ascii=False, indent=4) + "\n", encoding="utf-8")
