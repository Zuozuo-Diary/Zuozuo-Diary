# Validation of the Day-hosted diary

The earlier standalone SwiftUI build is a migration baseline, not proof that the new host works.
Every submitted source tag must have its own successful CI run and reviewed screenshots.

## Automated checks

- `appfair-lint`: official catalog rules for identity, GPL notices and the integrated App Fair module.
- `app / preflight`: formatting, Clippy and Rust tests against the committed Cargo.lock.
- `native-core`: Swift data, report, backup validation and atomic storage tests.
- iOS jobs: `scripts/test-native-host.sh` builds and installs the actual Day app, then runs native
  integration tests and XCTest UI tests on that bundle. The small `NativeTestHost` only supplies
  a UIWindowScene for unit tests; it is not the diary exercised by the UI tests.
- Dayscripts then capture the four native diary tabs on iPhone and iPad, in light/dark variants.
- Web dayscript verifies the project information page and the real App Fair settings entry.

Native test logs and `.xcresult` bundles are in `xctest-evidence.tar.gz` inside the iOS
`dayscript-reports-*` workflow artifacts. Store screenshots are in the separate screenshot artifacts.
An attempted run is not a passing result; inspect failed, skipped and cancelled jobs individually.

The archive also exports test summaries and attachments for inspection on Windows. For an older
run containing only `.xcresult`, dispatch **Export native test evidence** with that build's run ID.
It uses a macOS runner to export the original screenshots, recordings and accessibility hierarchies;
it does not rerun tests or change their outcome.

## Capture and user data

On an iOS simulator, `--env ZUOZUO_CAPTURE_DEMO=1` plus an explicit `--script` selects
synthetic capture data. Both conditions are required. Capture files and preferences are isolated,
and system notification effects are disabled. A device release ignores capture/testing flags.

XCTest uses `--ui-testing` with an isolated test repository and preference suite. Only
`--reset-ui-data` resets that test data; a relaunch without it verifies persistence.
`--demo-data` alone never populates the normal diary. These rules have regression tests.

The privacy cover offers an explicit Unlock action. Scene activation alone does not start another
system authentication request. The UI regression covers cold launch, the real authentication
request, continued privacy coverage and returning to an enabled Unlock action. It accepts either
the system prompt taking focus or the exact LocalAuthentication `authenticationFailed` error;
after the test deliberately presses Home, `userCancel` and `systemCancel` are also valid outcomes.
Other errors (including `appCancel`, `notInteractive` or `invalidContext`) fail the check. Retained accessibility
attachments identify the actual error domain/code. Integration tests inject cancellation, rejected
credentials and a later successful result to verify retry/interaction, plus stale backgrounded
request rejection. Simulator tests do not prove successful biometric/passcode entry on real hardware.

## Manual inspection before submission

Review actual iPhone/iPad captures, the published project and privacy pages, and the release assets.
Check readable Chinese labels, complete charts/timelines, usable sheets and App Fair back navigation.
Use synthetic data for backup/restore and device authentication checks. Never publish private records,
personal photo originals, exported backups, Apple signing material or credentials.
