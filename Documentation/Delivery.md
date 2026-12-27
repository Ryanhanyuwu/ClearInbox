# Windows development and delivery

## Start with free CI

[ClearInbox](https://github.com/Ryanhanyuwu/ClearInbox) is public. For a fresh public repository use the README bootstrap commands. Enable GitHub Actions and allow the pinned GitHub-owned checkout and upload-artifact actions. Standard hosted macOS runners are free for public repositories. No Apple account, private runner, signing asset or third-party build service is used in CI.

Install Git for Windows and GitHub CLI. In PowerShell, use the existing repository as follows.

```powershell
gh auth login
gh auth setup-git
gh repo clone Ryanhanyuwu/ClearInbox
cd ClearInbox
git switch -c feature/my-change
# Edit locally. Select intended changes, review and commit.
git add -p
git diff --cached
git commit -m "Update ClearInbox"
git push -u origin HEAD
gh pr create --fill
gh run list --workflow ios-ci.yml
```

Every push and pull request runs CI. To repeat on demand use `gh workflow run ios-ci.yml --ref main`. From Actions → iOS CI select a run or use `gh run view RUN_ID --log-failed`. Check the first failed step and search for the first compiler error or XCTest assertion. The summary and seven-day simulator-diagnostics artifact report tool versions and available test counts. A compilation failure may leave no test counts. Raw result bundles and logs are excluded from artifacts. Treat console output as public.

CI checks synthetic profile fixtures, sizes the icon, runs XcodeGen, builds the iPhone Debug scheme including the embedded filter and runs hosted XCTest on an installed iPhone simulator. No unsigned IPA can be installed on an iPhone. A simulator cannot validate carrier delivery.

## Secure GitHub before adding credentials

The release branch is main in Ryanhanyuwu/ClearInbox. Forks have no release access. For another owner, explicitly audit and change the repository guard. A repository administrator must complete these settings.

1. Under Settings → Rules → Rulesets protect main with an active branch ruleset. Require a pull request, a successful simulator check, review by trusted maintainers where available, and block force pushes and deletions. Restrict bypass. Review changes to workflows, scripts, signing settings and build phases as executable code.
2. Under Settings → Environments create **testflight**. Select **Selected branches and tags** and add only the **branch** main. Do not permit tags. Add a required trusted reviewer, prevent self-review if another maintainer can approve, and disable admin bypass where available. Verify protections before saving any secrets. The workflow checks the full ref and GitHub's protected-ref flag. A flag alone cannot enforce the quality of the ruleset.
3. Use only environment secrets and environment variables below. Never use repository-wide secrets, commit credentials or paste them into issues, chat, CLI arguments or logs. Do not enable debug tracing. A new environment created automatically by GitHub has no protections. Configure it explicitly.

## Apple setup from Windows

The account holder must enroll in the paid Apple Developer Program, complete identity checks, accept applicable agreements and enable App Store Connect access. These account actions and approval of releases stay with the owner.

1. In [Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources/identifiers/list) register two explicit App IDs under the same team. Choose a unique bundle ID such as com.yourcompany.ClearInbox and append .Filter for the extension. Register the App Group group.com.yourcompany.ClearInbox and enable that exact group on **both** identifiers. The release script substitutes the base ID in the temporary checkout including the entitlement and Swift policy reader. Keep the checked-in placeholders unchanged.
2. In [App Store Connect](https://appstoreconnect.apple.com/) create an iOS app record using the main bundle ID, a unique SKU, name and primary language. The embedded extension needs no separate store listing.
3. Use a secure directory outside Git. With OpenSSL on Windows, create an encrypted private key and CSR. Enter passphrases interactively. Upload only the CSR under Certificates → Apple Distribution. Download the issued certificate as distribution.cer and run the last two commands. Use a strong nonempty export password.

```powershell
openssl genrsa -aes256 -out distribution.key 2048
openssl req -new -key distribution.key -out distribution.csr
# After Apple's certificate download
openssl x509 -inform DER -in distribution.cer -out distribution.pem
openssl pkcs12 -export -inkey distribution.key -in distribution.pem -out distribution.p12
```

4. In Profiles create two **App Store Connect** distribution profiles, one per identifier, using that same certificate. Save as app.mobileprovision and filter.mobileprovision. Reissue both after changing entitlements or certificates. The workflow checks IDs, team, expiry, group and profile type, then Xcode validates the signature and certificate match.
5. In App Store Connect → Users and Access → Integrations request API access if necessary. Create a team API key with the Developer role for uploads. Download the .p8 once and store it safely as upload.p8. Record its key ID and issuer ID. The issuer ID differs from the Apple Developer membership Team ID.

## Configure the protected environment

In testflight add variables APP_BUNDLE_ID (base ID only), APPLE_TEAM_ID (10 characters), ASC_KEY_ID and ASC_ISSUER_ID. Set P12_PASSWORD interactively to the export password. The other four secrets contain base64 of the **file bytes**. Base64 provides no encryption. From the secure directory use GitHub CLI after confirming environment protections.

```powershell
$repo = 'Ryanhanyuwu/ClearInbox'
gh secret set P12_PASSWORD --env testflight --repo $repo
$files = @{
  P12_BASE64 = 'distribution.p12'
  APP_PROFILE_BASE64 = 'app.mobileprovision'
  FILTER_PROFILE_BASE64 = 'filter.mobileprovision'
  ASC_KEY_BASE64 = 'upload.p8'
}
foreach ($item in $files.GetEnumerator()) {
  [Convert]::ToBase64String([IO.File]::ReadAllBytes((Resolve-Path $item.Value).Path)) |
    gh secret set $item.Key --env testflight --repo $repo
  if ($LASTEXITCODE -ne 0) { throw 'Secret upload failed' }
}
```

Keep encrypted backups. Revoke compromised keys, replace secrets and renew profiles before expiration. The ephemeral runner removes the signing keychain and profiles after export and the API key after upload. No IPA or signing directory is published as an artifact.

## Release, test and submit separately

1. Review the provisional icon, version in project.yml, privacy disclosures and passing CI for the exact main commit. Actions → iOS TestFlight → Run workflow → main, or run `gh workflow run ios-testflight.yml --ref main`. Approve the environment only after checking the commit. A skipped job means a dispatch guard failed. No secrets are needed to run regular CI.
2. The workflow archives Release, exports a manually signed IPA and uploads via Apple's altool. Build numbers use run number and attempt. Avoid rerunning an older run after a newer upload. For signing failures check profile expiration, App Group, certificate and team. For upload errors check the app record, API role and unique version/build combination.
3. Wait for Apple processing and resolve any compliance prompts. In TestFlight assign the build to internal testers or complete Apple's separate beta review for external testers. On a physical iPhone install TestFlight, accept the invitation, install ClearInbox and follow the [device test plan](TestPlan.md). A real phone, carrier messages and tester acceptance cannot be supplied by GitHub CI.
4. For a public release manually create the store version in App Store Connect, attach the processed build, supply screenshots, support and privacy URLs, privacy answers, age rating, pricing, availability, export compliance and reviewer notes explaining Messages setup. Choose a release option, add for review and submit only when authorized. The workflow never performs these steps.

If a queued CI run expires before starting, use `gh workflow run ios-ci.yml --ref main -f intel=true` to try the standard macOS 26 Intel pool. This changes only unsigned manual CI.
