# Test plan

- Regenerate the model and verify parity assertions. Review model diffs. This checks serialization math only.
- Run the iOS CI workflow on a clean checkout. Require a successful extension build and hosted XCTest run covering model loading, thresholds, benign messages, phishing, rule conflicts, removal and policy decoding.
- In simulator, check empty fields, changing input after a result, clearing, counts across relaunch and reset, large text and VoiceOver. Check that failed App Group writes show an alert.
- On a signed iPhone enable filtering. Use controlled unknown numbers with synthetic SMS and MMS. Verify benign delivery, Junk for a flagged phrase, recovery in Messages, trust override and rule changes while the host is closed. Confirm a known sender and iMessage do not depend on the filter. Check locked-device behavior after first unlock.
- Inspect storage and logs for synthetic body markers. Expect no message history, extension writes or network traffic. Automatic decisions must leave manual counters unchanged. Record OS, device, commit and observed behavior without personal identifiers.
- Run `python Scripts/test_profiles.py` for positive app and filter fixtures plus rejected mismatches, expiry and device profiles. Use `actionlint` for workflow syntax. Confirm only iOS CI starts on push and the artifact contains tool versions and aggregate counts.
- Before enabling TestFlight, inspect branch rules, environment reviewer and deployment branch restrictions. Confirm no signing secrets exist at repository level. For an authorized beta inspect the processed build on App Store Connect and verify both targets on device.
