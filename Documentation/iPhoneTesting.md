# Test the Messages filter on a physical iPhone

Use a signed build from the [delivery guide](Delivery.md). Provision the app and extension with the same App Group. A simulator can test response construction but cannot reproduce carrier delivery or confirm that iOS invokes the filter.

## Prepare

1. Use a spare iPhone and controlled sending numbers. Keep them out of Contacts and avoid numbers you have replied to or marked known. Use fresh numbers if iOS starts treating a thread as known. Use synthetic text only. Avoid personal messages, genuine account codes and live links.
2. Start with Balanced, Follow sensitivity and no personal rules. Before enabling, confirm installation alone does not select ClearInbox. Home → Check SMS filtering shows instructions.
3. In Settings → Apps → Messages (Settings → Messages on iOS 17), enable Screen Unknown Senders or Filter Unknown Senders. Find Text Message Filter or Unknown & Spam and select ClearInbox. Accept any system prompt. Labels and folder availability vary. If missing, check the installed signed extension and provisioning. Only one third-party filter can be selected.
4. Verify selection in Settings. The optional in-app confirmation records your own observation and can become stale. Changing it cannot turn filtering on or off.
5. Use carrier SMS, then repeat with an MMS containing a text caption. Confirm the sending protocol on the sender device. A green bubble alone does not distinguish SMS from RCS. Avoid group chats. Do not reply during testing.

## Expected requests to iOS

| Synthetic text or condition | Action |
|---|---|
| Congratulations! You won! Claim your prize now. | Junk |
| See you at dinner tonight | Allow |
| Your verification code is 123456 | Transaction |
| Appointment reminder for Tuesday at noon | Transaction |
| Save 20% off today. Shop now https://example.invalid | Promotion |
| Verify your password https://example.invalid | Junk |
| Reference 123 | Allow as uncertain |
| Attachment with no text, if delivered without a body | Allow |
| Missing sender or failed classification | Allow, tested by injection in XCTest |

Messages decides eligibility, placement and notifications. Allow may still land in Unknown Senders. Inspect Filters → Junk or Spam, Promotions, Transactions and Unknown Senders where available. A missing category folder alone does not prove failure. Never open test links.

## Controls and recovery

- Set an exact trusted sender and repeat the prize test. Expect Allow. Replace with a block and send a nonempty ordinary text. Expect Junk. Remove the rule, add a unique phrase and check matching and unrelated texts with the app closed. Check for save errors. Repeat after the first unlock following a reboot.
- Switch to Aggressive and repeat the promotion. Expect Junk unless the promotion preference overrides it. Reset rules after testing.
- Compare a known contact, iMessage and a new unknown number with ClearInbox deselected. Do not attribute system filtering to ClearInbox. RCS is outside this test plan.
- Open a misclassified thread in Junk or Spam and use Not Junk or Not Spam where available. Mark known if appropriate. Future rule changes cannot move existing messages.
- Verify automatic checks do not change manual counts or create a history. Record only OS version, build, case ID, expected action and observed folder. Never capture real senders, bodies or codes.
