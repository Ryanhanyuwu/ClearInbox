set -euo pipefail
umask 077
work=$(mktemp -d "$RUNNER_TEMP/signing.XXXXXX")
chain="$work/build.keychain-db"
profiles="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
mkdir -p "$profiles"
cleanup() {
  security delete-keychain "$chain" 2>/dev/null || true
  for uuid in "${app_uuid:-}" "${filter_uuid:-}"; do
    if [[ -n "$uuid" ]]; then rm -f "$profiles/$uuid.mobileprovision"; fi
  done
  rm -rf "$work"
}
trap cleanup EXIT
password=$(openssl rand -hex 32)
security create-keychain -p "$password" "$chain"
security set-keychain-settings -lut 3600 "$chain"
security unlock-keychain -p "$password" "$chain"
printf %s "${P12_BASE64:?}" | base64 -D > "$work/dist.p12"
security import "$work/dist.p12" -k "$chain" -P "${P12_PASSWORD:?}" -T /usr/bin/codesign -T /usr/bin/security
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$password" "$chain" >/dev/null
security list-keychains -d user -s "$chain" "$HOME/Library/Keychains/login.keychain-db"
unset P12_BASE64 P12_PASSWORD password

install_profile() {
  local file="$work/$1.mobileprovision" uuid
  base64 -D > "$file"
  security cms -D -i "$file" > "$file.plist"
  uuid=$(python3 Scripts/check_profile.py "$file.plist" "$2")
  cp "$file" "$profiles/$uuid.mobileprovision"
  printf %s "$uuid"
}
app_uuid=$(printf %s "${APP_PROFILE_BASE64:?}" | install_profile app "$APP_ID")
filter_uuid=$(printf %s "${FILTER_PROFILE_BASE64:?}" | install_profile filter "$APP_ID.Filter")
unset APP_PROFILE_BASE64 FILTER_PROFILE_BASE64
python3 - "$work/options.plist" "$app_uuid" "$filter_uuid" <<'PY'
import os, plistlib, sys
app = os.environ["APP_ID"]
with open(sys.argv[1], "wb") as output:
    plistlib.dump(dict(method="app-store-connect", destination="export",
                        teamID=os.environ["TEAM_ID"], signingStyle="manual",
                        signingCertificate="Apple Distribution",
                        manageAppVersionAndBuildNumber=False,
                        provisioningProfiles={app: sys.argv[2], app+".Filter": sys.argv[3]}), output)
PY
archive="$RUNNER_TEMP/ClearInbox.xcarchive"
xcodebuild -quiet -project ClearInbox.xcodeproj -scheme ClearInbox -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$archive" \
  DEVELOPMENT_TEAM="$TEAM_ID" CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="Apple Distribution" \
  APP_PROFILE_UUID="$app_uuid" FILTER_PROFILE_UUID="$filter_uuid" \
  CURRENT_PROJECT_VERSION="$GITHUB_RUN_NUMBER.$GITHUB_RUN_ATTEMPT" archive
xcodebuild -exportArchive -archivePath "$archive" -exportPath "$RUNNER_TEMP/export" \
  -exportOptionsPlist "$work/options.plist"
test -s "$RUNNER_TEMP/export/ClearInbox.ipa"

# Check the exported product before any upload credential becomes available.
unzip -q "$RUNNER_TEMP/export/ClearInbox.ipa" -d "$work/inspect"
app="$work/inspect/Payload/ClearInbox.app"
plutil -lint "$app/PrivacyInfo.xcprivacy"
for suffix in "" ".Filter"; do
  bundle="$app"
  if [[ -n "$suffix" ]]; then bundle="$app/PlugIns/MessageFilterExtension.appex"; fi
  codesign --verify --strict "$bundle"
  codesign -d --entitlements :- "$bundle" > "$work/entitlements.plist" 2>/dev/null
  python3 - "$bundle" "$work/entitlements.plist" "$APP_ID$suffix" <<'PY'
import os, pathlib, plistlib, sys
path = pathlib.Path(sys.argv[1])
info = plistlib.loads((path / "Info.plist").read_bytes())
ent = plistlib.loads(pathlib.Path(sys.argv[2]).read_bytes())
if (info["CFBundleIdentifier"] != sys.argv[3] or info["CFBundleShortVersionString"] != "1.0.0"
    or ent.get("get-task-allow", False) or ent.get("com.apple.developer.team-identifier") != os.environ["TEAM_ID"]
    or ent.get("com.apple.security.application-groups") != ["group." + os.environ["APP_ID"]]
    or not (path / "Risk.mlmodelc").is_dir()):
    sys.exit("Exported bundle failed release validation")
PY
done
