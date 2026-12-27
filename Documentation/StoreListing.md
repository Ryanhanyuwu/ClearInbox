# ClearInbox · App Store Connect copy

## Product page

**Name** ClearInbox

**Subtitle** SMS spam and scam checks

**Primary category** Utilities

**Description**

Review suspicious texts and choose which offers you want to see. ClearInbox checks messages on your iPhone without an account.

Turn on the ClearInbox message filter extension in iPhone Settings to automatically sort eligible SMS and MMS from unknown senders. iOS decides which messages qualify and where they appear. ClearInbox checks text only. It can’t search your inbox or inspect attachments.

The filter looks for spam patterns, misleading web addresses and combinations of scam warning signs. Choose Conservative, Balanced or Aggressive sensitivity. Your trusted list allows matching senders through. Your blocked list contains only senders you add and routes their eligible messages to Junk. ClearInbox doesn’t block phone numbers or delete conversations.

Create rules for phrases and senders, or opt in to category preferences for retail offers, newsletters and more. Your feedback can adjust future checks on this device.

Paste a message into Analyze to see the reasons behind a decision. Automated filtering has no in-app history. Review Junk and other filtered folders in Messages. Detection works best in English and can make mistakes. Verify unexpected requests independently.

**Keywords** text,phishing,filter,unknown sender,junk,promotion,privacy,fraud,verification

**Privacy URL** https://github.com/Ryanhanyuwu/ClearInbox/blob/main/Documentation/Privacy.md

**Support URL** https://github.com/Ryanhanyuwu/ClearInbox/blob/main/Documentation/Support.md

Verify anonymous access, contact information and publisher approval before using either URL. Confirm name availability, artwork rights and any localized copy.

## Screenshot sequence

Use the actual Release build in portrait on a supported 6.9-inch iPhone simulator or device. Verify the current [screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/screenshot-specifications/) in Connect. Capture native PNGs at the accepted resolution, for example 1320 × 2868. Avoid scaling, simulated OS badges, real messages, people, identifiers, incoming notifications and unverified protection claims. Check each localized set on a small display.

1. Home with the actual setup reminder and Balanced sensitivity. Caption “Choose how to filter unknown texts.”
2. Analyze after manually entering “Your appointment is pending. Verify your password https://example.invalid”. Show the real reason and risk. Caption “See why a text looks suspicious.”
3. Rules with the preset selector. Caption “Set your spam threshold.”
4. Personalization with a chosen newsletter preference in dark mode. Caption “Decide which offers to keep.”
5. Setup and recovery guidance. Caption “Review filtered texts in Messages.”

## App Review notes

No login, demo server, purchase or account is required. Open Analyze for a local test with the synthetic example above. Check Rules for exact sender lists and ordered rules. Personalization is optional. Trust takes priority over automatic checks. The blocked list is user-entered only. Sorting recommendations do not block numbers.

For the extension, open Settings → Integrations → Apple Messages → Setup and recovery. In iPhone Settings → Apps → Messages (Settings → Messages on iOS 17), enable unknown sender screening and select ClearInbox under text filtering or Unknown & Spam. Labels vary by OS. Send an eligible carrier SMS from a fresh number outside Contacts. Test “See you at dinner tonight” and “Verify your password https://example.invalid” from separate unknown numbers. Inspect Messages filters. Do not open links. Uncertain messages follow normal delivery. iOS controls eligibility and folders.

The extension operates locally without network deferral, database access, query logging or shared writes. It reads app-authored preferences. Confirmation in the app is a reminder only. Manual counts exclude extension events. Use a real reviewer contact in the private App Review fields.

## Release notes · 1.0.0

ClearInbox introduces on-device spam and phishing checks for eligible SMS and MMS, a manual message analyzer, three sensitivity levels, custom rules and optional personal preferences. Enable text filtering in iPhone Settings to get started.
