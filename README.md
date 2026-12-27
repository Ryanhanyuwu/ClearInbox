# ClearInbox

[1.0.0 release gates](Documentation/Release.md) · [Security and model audit](Documentation/ReleaseAudit.md) · [Store listing and release notes](Documentation/StoreListing.md) · [Support](Documentation/Support.md) · [Privacy](Documentation/Privacy.md)

See the [Windows CI and TestFlight guide](Documentation/Delivery.md) for the existing public repository, signing and manual distribution.
An iPhone release candidate for iOS 17 and later. SwiftData sets the minimum version. Analyze a pasted message offline, adjust sensitivity, and override decisions with sender and phrase rules. The embedded IdentityLookup extension handles eligible unknown-sender SMS/MMS after activation. No iMessage scanning, message history access or email integration.

## Windows to GitHub Actions

From an extracted copy with Git and GitHub CLI installed, run these PowerShell commands once if the public repository does not exist. Use your intended GitHub account and a configured Git author.

```powershell
gh auth login
gh auth setup-git
git init -b main
git add .
git commit -m "Add ClearInbox iOS prototype"
gh repo create ClearInbox --public --source=. --remote=origin --push
gh run list --workflow ios-ci.yml
```

For an existing empty repository, replace the creation command with `git remote add origin https://github.com/OWNER/ClearInbox.git` then `git push -u origin main`. Check Actions → iOS CI for logs and the simulator-diagnostics summary. Subsequent pushes and pull requests trigger the same job. The standard macOS runner installs XcodeGen and runs simulator tests. This produces no installable phone build.

## Try it

In Analyze enter “Verify your password https://example.invalid” and check for a phishing warning. Add a sender to test a trust override. Remove it by swiping in Rules. Aggressive flags recognized promotions by default. Override this in Rules → Categories. These English heuristics and SMS model can miss scams or flag legitimate messages. Never rely on a negative result as proof of safety.

For manual local Xcode signing only, replace org.example.ClearInbox throughout project.yml, Shared.entitlements and Core/Filter.swift with your unique identifier stem. Register both bundle IDs and the matching App Group in Apple Developer, enable the group for both targets and provision both under one team. Generate with `bash Scripts/generate.sh` on macOS and sign using Xcode. For Windows TestFlight builds keep the placeholders and follow the delivery guide. Select ClearInbox in Messages filtering settings. Settings paths vary by iOS version. Review Junk in Messages directly.

## Model

The checked-in model builds without Python. To regenerate on Linux with Python 3.12, install MLTraining/requirements.txt in a virtual environment and run `python MLTraining/train.py`. See [training and attribution](MLTraining/README.md) and [measured results](MLTraining/reports/README.md). The iOS tests compare Swift features and Core ML probabilities with Python fixtures.

[Architecture](Documentation/Architecture.md) · [Capabilities](Documentation/Capabilities.md) · [Roadmap](Documentation/Roadmap.md) · [Test plan](Documentation/TestPlan.md) · [Contributor instructions](AGENTS.md)

## Finding your way around

Home links to setup, rules and analysis. Setup confirmation is a personal reminder, not a live reading of iOS settings. Activity shows optional manual counts and how to recover texts in Messages. Rules manages sender lists, phrases and promotion preferences. Analyze checks only what you enter. Settings includes service availability, count controls, automatic draft clearing when backgrounded and help.

See the [physical iPhone filtering guide](Documentation/iPhoneTesting.md) for activation, synthetic examples and recovery. [Apple’s IdentityLookup documentation](https://developer.apple.com/documentation/identitylookup/sms-and-mms-message-filtering) describes eligibility.

[Custom rule editor, priority and preview](Documentation/Rules.md)

[On-device phishing indicators, risk levels and limitations](Documentation/Phishing.md)

[How to read an assessment and its technical details](Documentation/Explanations.md)

## Local personalization

Open Rules → Personalization to opt in. Choose Keep, Filter or Automatic for each of eight topics. Analyze accepts manual feedback after a check. [How personalization works](Documentation/Personalization.md)

## Integrations and presets

Open Settings → Integrations for setup, privacy and limitations. Apple Messages filtering requires selection in iPhone Settings. Recording that step is optional and cannot verify activation. Gmail and Outlook are coming soon. Rules → Sensitivity selects Conservative, Balanced or Aggressive. The default base thresholds are 95%, 80% and 50%. Aggressive flags recognized offers by default. Custom thresholds and promotion overrides survive preset changes.
