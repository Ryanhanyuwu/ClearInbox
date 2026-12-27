# ClearInbox 1.0.0 release gates

**Hold for signed device validation and publisher approval.** A successful simulator job cannot establish extension activation or App Store acceptance. No review submission is automated.

## Policy review

Reviewed Apple's [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) and [submission requirements](https://developer.apple.com/app-store/submitting/). Recheck both on upload day.

- 2.1 and 2.3 require a complete product, working links, accurate marketing and screenshots of actual use. Release hides planned email providers. Debug builds retain development previews of availability.
- 2.5.1, 2.5.12 and 4.4 cover public APIs, filtering and extensions. Explain spam criteria and user-managed lists in marketing. No automatic number blocking, profiling from extension events or reuse for tracking. The containing app provides setup, analysis and rule controls. Follow [IdentityLookup](https://developer.apple.com/documentation/identitylookup/creating-a-message-filter-app-extension).
- 5.1.1 and 5.1.2 require transparent collection, use and retention practices. Review [Privacy](Privacy.md), [Support](Support.md) and [store copy](StoreListing.md) with the publisher. Publish a monitored support contact and ensure any regional business details are accurate. Verify both pages load without login.
- Apple lists an iOS 27 SDK minimum starting April 2027. Check the selected Xcode and SDK on the runner against the current deadline. Deployment minimum and build SDK are separate.

## App privacy checklist

- [ ] Verify the signed app and extension contain no unexpected SDKs, analytics, trackers, remote inference or server deferral. Inspect the Xcode privacy report, including required-reason API declarations. The app declares CA92.1 for its own UserDefaults settings.
- [ ] Proposed Connect answers are **Data Not Collected** and no tracking, conditional on final review. Local processing alone does not transmit data. Reassess user support, external links, crash reporting and any publisher-operated systems under [Apple’s privacy definitions](https://developer.apple.com/app-store/app-privacy-details/). No advertising ID or tracking permission is needed by this code.
- [ ] Test manual clear, background clear, reset, rule removal and disable controls. Verify the privacy URL in Settings and Connect. Reassess disclosures before adding accounts or email.
- [ ] Confirm publisher identity, rights to name, icon, model and data attribution, age questionnaire, export classification, applicable encryption documentation, EU trader declarations and territories. No exemption is assumed.

## TestFlight checklist

- [ ] Enroll in Apple Developer, accept agreements, create the app record and verify the two explicit identifiers, group and distribution profiles per [Windows delivery](Delivery.md).
- [ ] Protect main and require reviews for code, workflows and signing scripts. Configure the testflight environment for main only and required reviewers. Confirm reviewer and bypass settings before storing any secret. Use only the documented environment secrets and variables.
- [ ] Review the exact source SHA, Xcode version, passing CI and release audit. Select iOS TestFlight → Run workflow → main manually. Inspect the environment approval request and approve only the reviewed SHA. Never dispatch from a fork or PR.
- [ ] Confirm the exported IPA checks pass and App Store Connect processes the expected 1.0.0 build. Review any ITMS notices and compliance prompts. Use internal testers first. External testing may require separate beta review.
- [ ] Install via TestFlight and execute the [device matrix](iPhoneTesting.md) with controlled senders. Record each result privately. Stop rollout for lost important texts, crashes, unexpected disclosure, unsaved rules or misleading status.

## Public release checklist

- [ ] Resolve all blocking findings. Test clean install, upgrade, offline use, first unlock, low storage, VoiceOver, larger text, contrast, Reduce Motion, dark and light modes. Profile the signed extension on the oldest supported device.
- [ ] Verify actual screenshots, support and privacy URLs, contact details, version, pricing and availability. Complete privacy answers and reviewer instructions. Match the processed build to the tested one.
- [ ] Obtain explicit owner approval before submitting for public review. Choose manual release. If problems emerge, pause distribution, inform testers how to deselect the extension and ship a corrected higher build. Do not assume an App Store downgrade is available.
