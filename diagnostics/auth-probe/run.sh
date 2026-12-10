#!/usr/bin/env bash
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true && "${RUNNER_ENVIRONMENT:-}" == github-hosted && "$(uname)" == Darwin ]]
result="$PWD/auth-probe-results"
mkdir -p "$result"
work="$(mktemp -d "$RUNNER_TEMP/auth-probe.XXXXXX")"
xcodebuild -version > "$result/xcode.txt"
xcrun simctl list -j > "$result/simulators.json"
read -r device_type runtime < <(python3 - "$result/simulators.json" "$1" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
name = 'iPhone 18 Pro Max' if sys.argv[2] == 'iphone' else 'iPad Pro 13-inch (M5)'
types = [d['identifier'] for d in data['devicetypes'] if d['name'] == name]
# Xcode also contains a device-specific iPhone19-4 runtime with the same version.
# Match the general runtime used by the original Day jobs, not just its version label.
runtimes = [r['identifier'] for r in data['runtimes'] if r['identifier'] == 'com.apple.CoreSimulator.SimRuntime.iOS-27-2' and r['isAvailable']]
assert len(types) == len(runtimes) == 1, (types, runtimes)
print(types[0], runtimes[0])
PY
)
simulator="$(xcrun simctl create "Authentication diagnostic $1" "$device_type" "$runtime")"
preserve() {
  local status=$?
  set +e
  xcrun simctl spawn "$simulator" log show --last 20m --style compact --info --debug \
    --predicate 'process CONTAINS[c] "auth" OR subsystem BEGINSWITH "com.apple.LocalAuthentication" OR ((process == "runningboardd" OR process == "SpringBoard") AND (eventMessage CONTAINS[c] "LocalAuthenticationUIService" OR eventMessage CONTAINS[c] "CoreAuthentication"))' \
    > "$result/authentication-service.txt" 2> "$result/authentication-service.stderr"
  container="$(xcrun simctl get_app_container "$simulator" com.aliceliu.zuozuodiary.authprobe data)"
  [[ -f "$container/Documents/authentication.jsonl" ]] && cp "$container/Documents/authentication.jsonl" "$result/"
  if [[ -d "$result/probe.xcresult" ]]; then
    xcrun xcresulttool export attachments --path "$result/probe.xcresult" --output-path "$result/attachments"
    xcrun xcresulttool get test-results summary --path "$result/probe.xcresult" > "$result/summary.json"
  fi
  xcrun simctl shutdown "$simulator"
  exit "$status"
}
trap preserve EXIT
xcrun simctl boot "$simulator"
xcrun simctl bootstatus "$simulator" -b
python3 - "$PWD/diagnostics/auth-probe" "$work" <<'PY'
import json, sys
from pathlib import Path
src, work = map(Path, sys.argv[1:])
spec = {
 'name': 'AuthenticationProbe',
 'options': {'deploymentTarget': {'iOS': '17.0'}},
 'settings': {'base': {'SWIFT_VERSION':'5.0','CODE_SIGNING_ALLOWED':'NO','TARGETED_DEVICE_FAMILY':'1,2','GENERATE_INFOPLIST_FILE':'YES'}},
 'targets': {
  'AuthenticationProbe': {'type':'application','platform':'iOS','sources':[{'path':str(src/'Probe.swift')}],
   'settings':{'base':{'PRODUCT_BUNDLE_IDENTIFIER':'com.aliceliu.zuozuodiary.authprobe','INFOPLIST_KEY_NSFaceIDUsageDescription':'Test local authentication','INFOPLIST_KEY_UIApplicationSceneManifest_Generation':'YES','INFOPLIST_KEY_UILaunchScreen_Generation':'YES'}}},
  'AuthenticationProbeTests': {'type':'bundle.ui-testing','platform':'iOS','sources':[{'path':str(src/'ProbeTests.swift')}],
   'dependencies':[{'target':'AuthenticationProbe'}], 'settings':{'base':{'PRODUCT_BUNDLE_IDENTIFIER':'com.aliceliu.zuozuodiary.authprobe.tests'}}}
 },
 'schemes':{'AuthenticationProbe':{'build':{'targets':{'AuthenticationProbe':'all'}},'test':{'targets':['AuthenticationProbeTests'],'gatherCoverageData':False}}}
}
(work/'project.json').write_text(json.dumps(spec))
PY
xcodegen generate --spec "$work/project.json" --project "$work"
xcodebuild test -project "$work/AuthenticationProbe.xcodeproj" -scheme AuthenticationProbe \
  -destination "platform=iOS Simulator,id=$simulator" -parallel-testing-enabled NO \
  -test-timeouts-enabled YES -maximum-test-execution-time-allowance 180 \
  -derivedDataPath "$work/DerivedData" -resultBundlePath "$result/probe.xcresult" \
  CODE_SIGNING_ALLOWED=NO 2>&1 | tee "$result/test.log"
