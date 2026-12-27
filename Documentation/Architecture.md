# Architecture

Home shows user-confirmed setup and links to Rules and Analyze. Activity displays optional manual counts. Settings controls counting, reset and background clearing. Analyze keeps input in view state until cleared or discarded. SwiftData stores two aggregate counters. Rules writes a protected JSON snapshot containing sensitivity, an optional promotion override and user-entered sender or phrase rules into the App Group atomically. If writing fails, edits stay in memory and an alert appears. The extension sees the last readable snapshot or balanced defaults.

Both targets compile Core and package Risk.mlmodel. The extension reads policy per request and returns allow, junk, promotion or transaction to Messages. No extension data flows back to the host. Messages owns delivery, review and recovery.

See [rule precedence and normalization](Rules.md). The engine computes the balanced category as immutable input to custom conditions. The shared [ClassificationEngine](../MLTraining/README.md) runs the calibrated Core ML model once per check and shares its probability with the rule engine and manual analysis. The extension reads the same validated thresholds.

No credentials, backend or provider SDKs are required. Future providers must isolate OAuth tokens in Keychain and never receive SMS content.

See [decision evidence and provider record boundaries](Explanations.md).

## Integrations

Home and Settings render the same explicit ProviderRegistry. No app discovery or notification APIs are involved. The extension receives an IdentityLookup event and calls AppleMessagesAdapter once per eligible query. It has no mailbox interface, account connection, history or write path. Setup required means setup guidance is pending. User confirmation changes the reminder to Activation unverified. Neither state proves the system setting.

Future account adapters live in App/Providers, outside the extension. Register new providers as planned with no capabilities until an implementation is ready. For each account obtain a fresh authorization check before displaying status or acting. Discard stale results on account changes and foreground transitions. Only a matching authorized check can display Connected. A missing account, expired authorization and a failed check have distinct outcomes. Credentials belong in Keychain.

Intersect declared capabilities with the authenticated adapter's conformances. Eligible listing uses opaque cursors. Quarantine must support restoration using a receipt. Unsubscribe information is read-only and any future action requires separate user consent. No real email adapter ships yet.
