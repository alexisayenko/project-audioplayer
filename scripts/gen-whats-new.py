#!/usr/bin/env python3
"""Write ios/Sources/whats-new.json, the app's What's New list, from the sources of the web Features page: the git history, docs/releases-map.json and server/app/features.py. docs/ios-builds.json says which commit each TestFlight build came from; later commits form the release with no build."""

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "server"))

from app import features  # noqa: E402

PLATFORM = "ios"
OUT = ROOT / "ios" / "Sources" / "whats-new.json"


def scopes(subject):
    m = features.SUBJECT.match(subject)
    return [s.strip() for s in (m.group(2) or "").split(",")] if m else []


def notes_of(commit, rmap, studio):
    """App notes of one commit: the hand-written entries of releases-map.json, else the feat subject; a note's platforms are its own `platforms`, else the commit scope."""
    table = rmap.get("items", {})
    key = next((k for k in table if commit["sha"].startswith(k)), None)
    default = scopes(commit["subject"])
    if key is not None:
        found = table[key]
    else:
        text = features.clean_subject(commit["subject"], rmap.get("exclude"))
        found = [{"text": text}] if text else []
    return [e["text"].strip() for e in found
            if PLATFORM in e.get("platforms", default) and not features.is_studio(e, studio)]


def releases(repo, builds, rmap):
    """Releases with app notes, newest first; a note appears once, in the first build that had it."""
    studio = features.studio_ids(features.read_tasks(repo / "docs" / "tasks"))
    seen = set()
    out = []
    prev = None
    for b in [*builds, {"build": None, "date": None, "commit": "HEAD"}]:
        rev = f"{prev}..{b['commit']}" if prev else b["commit"]
        if b["commit"] == "HEAD":
            rev = f"{prev}..{features.head(repo)}"
        prev = b["commit"]
        notes = []
        for c in sorted(features.read_log(repo, rev), key=lambda c: c["ts"], reverse=True):
            for text in notes_of(c, rmap, studio):
                if text not in seen:
                    seen.add(text)
                    notes.append(text)
        if notes:
            out.append({"build": b["build"], "date": b["date"], "notes": notes})
    return out[::-1]


def main():
    builds = json.loads((ROOT / "docs" / "ios-builds.json").read_text(encoding="utf-8"))
    rmap = json.loads((ROOT / "docs" / "releases-map.json").read_text(encoding="utf-8"))
    data = {"releases": releases(ROOT, builds, rmap)}
    OUT.write_text(json.dumps(data, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
