# 1.0.0 security and validation record

## Scope and evidence

The preflight reviewed the Swift host, shared Core, IdentityLookup extension, XcodeGen project, signing scripts, workflows, tracked file names and reachable Git patches. Run `python Scripts/test_release.py` and `python Scripts/test_profiles.py` at the repository root. Pattern tests cover selected regressions and cannot prove the absence of secrets or personal information.

| Area | Finding and remaining risk |
|---|---|
| Extension | One IdentityLookup query yields an action. No network, deferral, shared writes, logging, inbox requests, deletion or extension analytics were found. The host owns persistence. Verify the signed extension with carrier events. |
| App Group | Both targets use the same entitlement and release ID substitution. The host writes atomically with file protection until first unlock and marks new snapshots excluded from backup. Existing backups may persist. Unreadable policy falls back to defaults, so test locked and restarted devices. |
| Retention | Analyze uses memory and optional background clearing. Local SwiftData totals count manual checks only. Defaults hold toggles. Rules, normalized sender identifiers, email domains and bounded vote totals survive until removed. Shared installations share preferences. No private feedback reaches training. |
| URL checks | URLComponents, authority checks and host label boundaries support offline detection. Token scans stop after 16 KiB, 32 candidates or 2048 bytes per URL. Lookalikes are heuristic and malformed links can be missed. No URL in a message is visited. |
| Classification | High phishing risk precedes learned preferences. Explicit rules including trusted senders can override it. Model failures retain deterministic checks. Oversized incoming bodies above 64 KiB or sender IDs above 512 bytes now follow normal delivery. The model sees only the initial 2048 bytes. |
| Repository | Reachable text patch scans found only reserved .invalid email domains and no matches for selected private key, GitHub token or AWS key patterns. No raw training archive, signing credentials or device database appeared in tracked filenames. Git authorship, binary metadata and external services are outside this text scan. |
| Dependencies | Apple runtime frameworks only. The offline training project pins direct Python dependencies. CI uses read-only contents, SHA-pinned GitHub actions and summary-only artifacts. Runner images and Homebrew XcodeGen float. Review tool versions and action updates before every release. |
| Delivery | Manual dispatch only, repository and protected main guard, environment-scoped secrets, separate profiles, ephemeral keychain and API key cleanup. Export verification checks both signed bundles before upload. The repository reported main unprotected and no configured environment at inspection. Do not add signing secrets until protections are verified. |

## ML reproduction

Ran the four pipeline tests and retrained from the checksum-pinned [public corpus](../MLTraining/DATASETS.md) in a separate Python 3.12 environment. The Core ML file matched the shipped model byte for byte, SHA-256 `6251a197a1857d9d205e20e049543bf92c7c0d2fb3ed337e993c5efde8b0bb29`.

Balanced logistic regression at 0.80 on 733 held-out items produced 642 true negatives, 79 true positives, 1 false positive and 11 false negatives. Accuracy was 98.36%, precision 98.75%, recall 87.78% and false-positive rate 0.156%. Linux feature extraction and inference had median 107.629 μs and p95 266.428 μs. See the [original benchmark](../MLTraining/reports/README.md) for model comparisons. The small historical English sample does not establish live accuracy, personalized outcomes or device speed.

## Verification boundaries

CI compiles unsigned Release for iOS and runs Debug tests on a simulator. ReleaseTests covers the manifest, version, input limits, appearance smoke checks and a 100-message warm classification batch using clock and memory metrics. ReleaseJourney verifies SwiftUI receives light and dark appearances on Home, audits accessible descriptions in each and exercises tab navigation. Rendering alone cannot certify visual contrast or VoiceOver usability. The [physical matrix](iPhoneTesting.md) and [release checklist](Release.md) remain mandatory before launch.

The [first ARM simulator run](https://github.com/Ryanhanyuwu/ClearInbox/actions/runs/52185673338) averaged 76 ms per 100 warm checks (about 0.76 ms each) with mean peak host process memory of 63,645 kB over five batches. This includes the test host and is not an extension memory measurement. Its UI screenshot comparison failed and SwiftUI warned it could not flatten a navigation controller. The revised tests use a UIKit window for pixel comparison and check the actual SwiftUI appearance on Home.

The [second run](https://github.com/Ryanhanyuwu/ClearInbox/actions/runs/52187294665) confirmed different onboarding renders, but a simulator-wide dark mode request did not produce the expected Home appearance. The UI test now selects the app’s explicit Light and Dark settings through launch defaults. Verify automatic System changes separately on device.
