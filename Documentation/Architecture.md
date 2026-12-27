# Architecture

Home shows user-confirmed setup and links to Rules and Analyze. Activity displays optional manual counts. Settings controls counting, reset and background clearing. Analyze keeps input in view state until cleared or discarded. SwiftData stores two aggregate counters. Rules writes a protected JSON snapshot containing sensitivity, an optional promotion override and user-entered sender or phrase rules into the App Group atomically. If writing fails, edits stay in memory and an alert appears. The extension sees the last readable snapshot or balanced defaults.

Both targets compile Core and package Risk.mlmodel. The extension reads policy per request and returns allow, junk, promotion or transaction to Messages. No extension data flows back to the host. Messages owns delivery, review and recovery.

See [rule precedence and normalization](Rules.md). The engine computes the balanced category as immutable input to custom conditions. A separate synthetic logistic estimate supports spam probability thresholds. The original Core ML model still handles mixed risk signals.

No credentials, backend or provider SDKs are required. Future providers must isolate OAuth tokens in Keychain and never receive SMS content.
