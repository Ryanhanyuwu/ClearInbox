# Architecture

Home shows user-confirmed setup and links to Rules and Analyze. Activity displays optional manual counts. Settings controls counting, reset and background clearing. Analyze keeps input in view state until cleared or discarded. SwiftData stores two aggregate counters. Rules writes a protected JSON snapshot containing sensitivity, an optional promotion override and user-entered sender or phrase rules into the App Group atomically. If writing fails, edits stay in memory and an alert appears. The extension sees the last readable snapshot or balanced defaults.

Both targets compile Core and package Risk.mlmodel. The extension reads policy per request and returns allow, junk, promotion or transaction to Messages. No extension data flows back to the host. Messages owns delivery, review and recovery.

1. Match a trimmed, lowercased sender exactly. The latest trust or block action replaces the previous rule. Trust bypasses phishing checks too. Sender IDs can be spoofed.
2. Match case-insensitive phrase substrings.
3. Detect five binary English signals. A link with account access language always triggers a phishing flag here. Strict also flags promotions by default. An absent promotion preference preserves this behavior for older policies. Always flag and Use risk score override that default.
4. Compare the Ridge regression output with 0.85, 0.60 or 0.45 for gentle, balanced or strict. Scores are uncalibrated. The model runs only on mixed risk signals after deterministic checks. A prediction failure returns uncertain. Clear code and reminder patterns map to transactions, ordinary offers to promotions. Missing inputs, errors and uncertain results request allow. Manual results list matched signals or the deciding rule.

No credentials, backend or provider SDKs are required. Future providers must isolate OAuth tokens in Keychain and never receive SMS content.
