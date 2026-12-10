# LocalAuthentication isolation probe

Diagnostic branch only; not part of the diary or its release gate. Dispatch
`test-evidence.yml` on this branch with `probe=true` and any `run-id` (ignored in probe mode).

Each disposable runner creates a new iOS 27.2 simulator matching the failed device model.
A single ordinary SwiftUI scene calls the same `.deviceOwnerAuthentication` policy with a
fresh LAContext. There is no Day host, privacy window, injected evaluator or service warmup.

XCTest explicitly requests authentication twice. The first error remains a failure even if the
second request works. The JSONL journal records each attempt, scene/application state and exact
NSError. System logs, screenshots, accessibility trees and the xcresult are retained.

A probe pass means the system Cancel control was observable and interactive, or the API returned
success. The simulator probe does not prove biometric/passcode success on physical hardware.
An unavailable system accessibility tree is a diagnostic failure requiring inspection, not proof
that no system UI exists. Never use a successful retry to waive the diary's cold-launch failure.
