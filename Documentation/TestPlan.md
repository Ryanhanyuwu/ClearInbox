# Test plan

- Regenerate the model and verify parity assertions. Review model diffs. This checks serialization math only.
- Run the iOS CI workflow on a clean checkout. Require a successful extension build and hosted XCTest run covering model loading, thresholds, benign messages, phishing, rule conflicts, removal and policy decoding.
- In simulator, check empty fields, changing input after a result, clearing, counts across relaunch and reset, large text and VoiceOver. Check that failed App Group writes show an alert.
- On a signed iPhone enable filtering. Use controlled unknown numbers with synthetic SMS and MMS. Verify benign delivery, Junk for a flagged phrase, recovery in Messages, trust override and rule changes while the host is closed. Confirm a known sender and iMessage do not depend on the filter. Check locked-device behavior after first unlock.
- Inspect storage and logs for synthetic body markers. Expect no message history, extension writes or network traffic. Automatic decisions must leave manual counters unchanged. Record OS, device, commit and observed behavior without personal identifiers.
- Run `python Scripts/test_profiles.py` for positive app and filter fixtures plus rejected mismatches, expiry and device profiles. Use `actionlint` for workflow syntax. Confirm only iOS CI starts on push and the artifact contains tool versions and aggregate counts.
- Before enabling TestFlight, inspect branch rules, environment reviewer and deployment branch restrictions. Confirm no signing secrets exist at repository level. For an authorized beta inspect the processed build on App Store Connect and verify both targets on device.

## Interface acceptance

- On clean install, read and dismiss onboarding without an account. Reopen the guide from Settings. Confirm the Home status changes only with the manual toggle and survives relaunch.
- Check all five tabs in light and dark appearance, VoiceOver, Reduce Motion and accessibility text sizes. Check Home shortcuts and the service availability labels.
- Test sender replacement across lists, phrase deletion, promotion overrides and old policy decoding. Swipe and Edit must remove only selected items.
- Analyze starts empty without pasteboard access. Enter synthetic text, tap Check, then edit or clear before completion. A stale result must never replace a new request. Verify feedback and the clear-on-background switch.
- Pause counting, check a message and verify totals stay unchanged. Reset counts and confirm rules remain. Activity should show no SMS history or sample email activity.

- In Custom rules, preview an unsaved draft, save it, edit, reorder two conflicting actions, disable the first, restart and delete. Confirm preview matches Analyze without incrementing counts. Exercise a missing sender in the extension and signed-device policy sharing.

- See [phishing checks](Phishing.md). Compare Analyze with rule previews for synthetic credential requests, short links, ordinary security advice and misleading subdomains. Check that trusted overrides preserve the displayed risk. Test offline on a signed phone and measure peak memory and latency with long inputs.

- Run MLTraining/test_pipeline.py and reproduce the model using the [training instructions](../MLTraining/README.md). ModelTests validates active feature buckets, Core ML probabilities, missing inference, sensitivity cutoffs and manual overrides on synthetic fixtures.

- Run ExplanationTests for precedence, short-circuit evidence, fallback reasons, privacy projection and reconstructed feature effects. In Analyze and rule previews compare an overridden spam decision with a rule-driven one. Expand technical details, edit text, clear the view and check that no previous explanation remains.

## Personalization

Run PersonalizationTests for routing, topic detection, priority, protected alerts, vote limits, isolation, pause and reset. On a signed device opt in, analyze a synthetic store discount and choose Filter messages like this. Recheck after restart, change to Keep, pause and reset. Confirm explicit rules survive and an incoming eligible SMS never changes the policy file. Check high-risk warnings even for allowed senders.

## Integration checks

Run IntegrationTests for evidence, provider boundaries, authorization gates and preset persistence. On iPhone compare Home and Settings → Integrations before and after optional confirmation and after relaunch. Change filtering in iOS Settings and verify the app never claims activation. Confirm planned email providers expose information only. Test all tabs and onboarding with VoiceOver, largest Dynamic Type, light and dark appearances, Increase Contrast and Reduce Motion. Verify the setup guide scrolls past the bottom button, names and status remain readable, and manual counts never imply automatic activity.
