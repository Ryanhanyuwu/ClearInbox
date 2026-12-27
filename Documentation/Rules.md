# Personal rules

Open Rules → Custom rules → New rule. Give the rule a short name and choose All (AND) or Any (OR). Add up to 12 conditions, choose an action and preview a fictional message. The draft uses its eventual priority and enabled state. Save, tap a name to edit, toggle to pause, or use Edit to move or delete. The first enabled match wins. Up to 100 custom rules are supported. The preview shows all matching custom rules, including ones overridden by a sender list. It never saves the sample or changes manual counts.

## Priority

1. iOS decides eligibility. Missing sender or body on an incoming query and thrown classification errors request normal delivery. Analyze can omit a sender.
2. Trusted senders bypass filtering. Trust wins if an older file contains both entries.
3. Blocked senders request junk. Then custom rules run in displayed order, followed by the original saved phrase list.
4. The promotion preference can flag offers as junk.
5. Personal sensitivity adjusts the mixed-signal threshold. Strict also flags offers by default.
6. The shared baseline handles remaining messages. No clear match means normal delivery.

Allow and Protect stop later filters and use the same iOS allow action. Junk, Promotion and Transaction request their respective Messages categories. No rule deletes a message or changes a previous delivery. Explicit allow rules can bypass scam checks. Only protect senders you have verified independently.

## Matching

- Numbers keep a leading plus and every digit including country code. ASCII spaces, parentheses, dots and hyphens are ignored. No region guessing or suffix matching. Use 3–15 digits.
- Address conditions apply only when the sender is an address, including manual input. No mailbox integration is active. Use a simple unquoted local part with letters, digits or ._%+-. Case and plus tags are preserved. Supply an exact ASCII or punycode domain. Domain case and a final DNS dot are ignored. Subdomains require their own condition.
- Text uses Unicode canonical composition, lowercasing and collapsed whitespace. Keywords match whole letter, number or underscore tokens. Phrases are literal substrings. No user regular expressions run.
- Suspicious URL checks use local parsing for whitespace-delimited HTTP, user information in URLs, IP hosts, punycode labels and selected shorteners. These indicators can include legitimate sites and miss disguised links. URLs are never opened.
- Category means the balanced classification before rules, personal thresholds or promotions settings. This avoids circular dependencies.
- Spam probability uses a logistic regression fit to the same 32 synthetic feature combinations as the baseline. The rounded estimate is uncalibrated on real messages. Phishing risk assigns 50 points for a suspicious URL or 20 for another link, 35 for credential or payment language, 25 for both a link and that language and 15 for urgency. Scores cap at 100. Thresholds are inclusive whole numbers from 1 to 100.

## Warnings and storage

The editor warns about short or common text, low thresholds, broad categories, incompatible exact constraints and possible overlapping actions. Overlap analysis is conservative. Different keywords can coexist. Use Preview to confirm a specific collision. Invalid conditions invalidate the entire rule even under Any.

The host stores only rules and preferences in the protected App Group policy file. Older snapshots without custom rules still load. The extension reads the snapshot and has no policy writer. Invalid custom entries, unknown condition types and duplicate identifiers are skipped as whole rules, preserving other entries. Unreadable files fall back to default policy. A failed write leaves changes in memory and shows an alert. On a signed iPhone, repeat preview cases with controlled unknown senders using the [physical test guide](iPhoneTesting.md).
