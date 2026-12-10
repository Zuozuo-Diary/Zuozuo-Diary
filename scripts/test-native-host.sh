#!/usr/bin/env bash
# Copyright 2026 1AliceLiu. SPDX-License-Identifier: GPL-2.0-or-later
set -euo pipefail
# Only the official workflow's disposable GitHub-hosted runners are supported here.
[[ "${GITHUB_ACTIONS:-}" == true && "${RUNNER_ENVIRONMENT:-}" == github-hosted && "$(uname)" == Darwin && -n "${RUNNER_TEMP:-}" ]]
project_root="$PWD"
test_root="$(mktemp -d "$RUNNER_TEMP/zuozuo-native-tests.XXXXXX")"
report_root="$project_root/build/day${DAY_FLAVOR:+/flavors/$DAY_FLAVOR}/reports/dayscript/native"
mkdir -p "$report_root"
preserve_results() {
  local result=$?
  for bundle in "$test_root"/*.xcresult; do
    [[ -d "$bundle" ]] || continue
    local name
    name="$(basename "$bundle" .xcresult)"
    if ! xcrun xcresulttool export attachments --path "$bundle" --output-path "$test_root/attachments/$name" > "$test_root/$name-attachments.log" 2>&1; then
      echo "::warning::Attachment export failed; the complete xcresult is retained."
    fi
    if ! xcrun xcresulttool get test-results summary --path "$bundle" > "$test_root/$name-summary.json" 2> "$test_root/$name-summary.log"; then
      echo "::warning::Summary export failed; inspect the retained test log and xcresult."
    fi
  done
  tar --exclude=DerivedData --exclude=SourcePackages -czf "$report_root/xctest-evidence.tar.gz" -C "$test_root" .
  return "$result"
}
trap preserve_results EXIT
unset SIMCTL_CHILD_ZUOZUO_CAPTURE_DEMO SIMCTL_CHILD_DAY_SCRIPT ZUOZUO_CAPTURE_DEMO DAY_SCRIPT

simulator="$(xcrun simctl list devices booted -j | python3 -c 'import json,sys; ds=[d["udid"] for group in json.load(sys.stdin)["devices"].values() for d in group if d["state"]=="Booted"]; assert len(ds)==1, ds; print(ds[0])')"
app_id="$(python3 -c 'import os,tomllib; from pathlib import Path; f=os.environ.get("DAY_FLAVOR"); p=Path("Day-"+f+".toml") if f else Path("Day.toml"); print(tomllib.loads(p.read_text())["app"]["id"])')"
# Install without a normal launch; XCTest supplies isolation flags on the first launch.
day build --target ios-uikit --profile debug 2>&1 | tee "$test_root/day-build.log"
app_bundle="$(python3 - "$app_id" <<'PY'
import os, plistlib, sys
from pathlib import Path
products = Path(os.environ.get("DAY_BUILD_DIR", "build/day")) / "ios-uikit/Debug-iphonesimulator"
matches = []
for bundle in products.glob("*.app"):
    with (bundle / "Info.plist").open("rb") as file:
        info = plistlib.load(file)
    if info.get("CFBundleIdentifier") == sys.argv[1] and "iPhoneSimulator" in info.get("CFBundleSupportedPlatforms", []):
        matches.append(bundle.resolve())
assert len(matches) == 1, matches
print(matches[0])
PY
)"
xcrun simctl install "$simulator" "$app_bundle"

python3 - "$project_root" "$test_root" "$app_id" <<'PY'
import json, sys
from pathlib import Path
root, output = Path(sys.argv[1]), Path(sys.argv[2])
spec = json.loads((root / "native-tests/project.json").read_text())
for package in spec["packages"].values():
    if "path" in package:
        package["path"] = str(root / package["path"])
for target in spec["targets"].values():
    for source in target["sources"]:
        source["path"] = str(root / source["path"])
spec["schemes"]["DayUI"]["test"]["environmentVariables"]["ZUOZUO_APP_ID"] = sys.argv[3]
(output / "project.json").write_text(json.dumps(spec, indent=2))
PY
xcodegen generate --spec "$test_root/project.json" --project "$test_root"
for scheme in NativeIntegration DayUI; do
  xcodebuild test -project "$test_root/NativeTests.xcodeproj" -scheme "$scheme" \
    -destination "platform=iOS Simulator,id=$simulator" -parallel-testing-enabled NO \
    -test-timeouts-enabled YES -maximum-test-execution-time-allowance 180 \
    -derivedDataPath "$test_root/DerivedData" -clonedSourcePackagesDirPath "$test_root/SourcePackages" \
    -resultBundlePath "$test_root/$scheme.xcresult" CODE_SIGNING_ALLOWED=NO \
    2>&1 | tee "$test_root/$scheme.log"
done
# Retain logs and results, not intermediate binaries/dependency caches.
python3 - "$test_root" <<'PY'
import shutil, sys
from pathlib import Path
root = Path(sys.argv[1]).resolve()
for name in ("DerivedData", "SourcePackages"):
    target = (root / name).resolve()
    assert target.parent == root
    if target.exists():
        shutil.rmtree(target)
PY
