#!/usr/bin/env python3
# Copyright 2026 1AliceLiu. SPDX-License-Identifier: GPL-2.0-or-later
"""Input: cargo metadata --locked --features uikit,dom --format-version 1."""
import json
import hashlib
from pathlib import Path
import sys

root = Path(__file__).resolve().parents[1]
metadata = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8-sig"))
root_node = next(node for node in metadata["resolve"]["nodes"] if node["id"] == metadata["resolve"]["root"])
assert {"uikit", "dom"}.issubset(root_node["features"]), "Include both shipping toolkit features in cargo metadata"
parts = ["Zuozuo Diary — dependency notices\n\nOriginal diary code: GPL-2.0-or-later.\nThese dependencies retain their own licenses. Cargo.lock pins versions and checksums.\nThe list includes platform and build dependencies, some of which are not linked on iOS.\n"]
missing = []
upstream_root = root / "docs/licenses/upstream"
upstream = json.loads((upstream_root / "index.json").read_text(encoding="utf-8"))
seen = {}
for package in sorted(metadata["packages"], key=lambda p: (p["name"], p["version"])):
    if not package.get("source"):
        continue
    directory = Path(package["manifest_path"]).parent.resolve()
    candidates = [p for p in directory.iterdir() if p.is_file() and p.name.upper().startswith(("LICENSE", "LICENCE", "COPYING", "NOTICE", "UNLICENSE"))]
    if package.get("license_file"):
        explicit = (directory / package["license_file"]).resolve()
        if explicit.is_file() and explicit.is_relative_to(directory):
            candidates.append(explicit)
    candidates = sorted(set(candidates))
    extra = upstream.get(package["name"] + "@" + package["version"], [])
    if not candidates:
        candidates = [upstream_root / item["file"] for item in extra]
    parts.append("\n" + "=" * 72 + "\n" + package["name"] + " " + package["version"] + "\nLicense: " + (package.get("license") or "See license file") + "\nSource: https://crates.io/crates/" + package["name"] + "/" + package["version"] + "\n")
    if not candidates:
        missing.append(package["name"] + " " + package["version"])
    for path in candidates:
        assert path.stat().st_size < 2_000_000, path.name
        text = "\n".join(line.rstrip() for line in path.read_text(encoding="utf-8").splitlines()).strip()
        digest = hashlib.sha256(text.encode("utf-8")).hexdigest()
        if digest in seen:
            parts.append("Identical license text reproduced above under " + seen[digest] + ".\n")
        else:
            seen[digest] = package["name"] + " " + package["version"] + " / " + path.name
            parts.append("\n--- " + path.name + " ---\n" + text + "\n")
    for item in extra:
        parts.append("Upstream license source: " + item["source"] + "\n")
parts.append("\n" + "=" * 72 + "\nZIPFoundation 0.9.21\nSource: https://github.com/weichsel/ZIPFoundation/tree/0.9.21\n\n" + (root / "native-ui/Sources/ZuozuoViews/Resources/ZIPFoundation-LICENSE.txt").read_text(encoding="utf-8"))
output = root / "native-ui/Sources/ZuozuoViews/Resources/THIRD-PARTY-NOTICES.txt"
output.write_bytes("\n".join(parts).encode("utf-8"))
print(f"Bundled notices: {output.stat().st_size} bytes")
print("Packages without an included license file:", missing)
if missing:
    sys.exit(1)
