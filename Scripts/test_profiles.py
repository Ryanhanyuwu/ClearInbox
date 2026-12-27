import datetime
import unittest
from check_profile import validate

class Profiles(unittest.TestCase):
    def setUp(self):
        self.profile = dict(TeamIdentifier=["TEAM"], ApplicationIdentifierPrefix=["TEAM"],
            ExpirationDate=datetime.datetime(2099, 1, 1),
            UUID="12345678-1234-1234-1234-123456789012",
            Entitlements={"application-identifier": "TEAM.dev.sample",
                          "com.apple.security.application-groups": ["group.dev.sample"]})

    def check(self, target="dev.sample"):
        return validate(self.profile, "TEAM", "dev.sample", target)

    def test_separate_profiles(self):
        self.assertEqual(self.check(), self.profile["UUID"])
        self.assertRaises(ValueError, self.check, "dev.sample.Filter")
        self.profile["Entitlements"]["application-identifier"] += ".Filter"
        self.assertEqual(self.check("dev.sample.Filter"), self.profile["UUID"])

    def test_invalid(self):
        for key, value in [("ExpirationDate", datetime.datetime(2000,1,1)),
                           ("TeamIdentifier", ["OTHER"]), ("ProvisionedDevices", ["device"]),
                           ("ProvisionsAllDevices", True)]:
            with self.subTest(key=key):
                self.assertRaises(ValueError, validate, {**self.profile, key:value},
                                  "TEAM", "dev.sample", "dev.sample")
        self.profile["Entitlements"]["com.apple.security.application-groups"] = []
        self.assertRaises(ValueError, self.check)

if __name__ == "__main__":
    unittest.main()
