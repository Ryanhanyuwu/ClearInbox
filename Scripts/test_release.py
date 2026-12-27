"""Static release invariants. These supplement signed archive and iPhone checks."""
from pathlib import Path
import plistlib
import re
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[1]


class ReleaseChecks(unittest.TestCase):
    def test_extension_boundary(self):
        for folder in ("Core", "MessageFilterExtension"):
            for path in (ROOT / folder).rglob("*.swift"):
                source = path.read_text()
                self.assertNotRegex(source, r"\b(URLSession|URLRequest|UserDefaults|UIPasteboard|NSLog|Logger|print|deferQueryRequestToNetwork|removeItem|write|publish)\b\s*[.(]", path.name)
        group = plistlib.loads((ROOT / "Shared.entitlements").read_bytes())
        self.assertEqual(group["com.apple.security.application-groups"], ["group.org.example.ClearInbox"])
        self.assertIn('"group.org.example.ClearInbox"', (ROOT / "Core/Filter.swift").read_text())
        self.assertEqual((ROOT / "project.yml").read_text().count("CODE_SIGN_ENTITLEMENTS: Shared.entitlements"), 2)

    def test_manifest(self):
        manifest = plistlib.loads((ROOT / "App/PrivacyInfo.xcprivacy").read_bytes())
        self.assertFalse(manifest["NSPrivacyTracking"])
        self.assertEqual(manifest["NSPrivacyCollectedDataTypes"], [])
        self.assertEqual(manifest["NSPrivacyAccessedAPITypes"][0]["NSPrivacyAccessedAPITypeReasons"], ["CA92.1"])

    def test_workflows(self):
        for path in (ROOT / ".github/workflows").glob("*.yml"):
            source = path.read_text()
            for action in re.findall(r"uses:\s*(\S+)", source):
                self.assertRegex(action, r"^actions/[\w-]+@[a-f0-9]{40}$")
            self.assertNotIn("pull_request_target", source)
        ci = (ROOT / ".github/workflows/ios-ci.yml").read_text()
        self.assertNotIn("secrets.", ci)
        release = (ROOT / ".github/workflows/ios-testflight.yml").read_text()
        for guard in ("on: workflow_dispatch", "github.ref_protected", "refs/heads/main", "environment: testflight"):
            self.assertIn(guard, release)

    def test_no_signing_assets_or_raw_corpus(self):
        tracked = subprocess.check_output(["git", "ls-files", "-z"], cwd=ROOT).decode().split("\0")
        for name in tracked:
            self.assertNotRegex(name.lower(), r"(?:\.(?:p12|pfx|p8|key|pem|cer|mobileprovision|provisionprofile|sqlite|store|ipa)|smsspamcollection)$")


if __name__ == "__main__":
    unittest.main()
