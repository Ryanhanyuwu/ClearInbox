"""Check decoded App Store profiles without printing their contents."""
import datetime
import os
import plistlib
import sys
import uuid

def validate(profile, team, app, target):
    ent = profile["Entitlements"]
    if (team not in profile["TeamIdentifier"]
            or ent.get("application-identifier") != profile["ApplicationIdentifierPrefix"][0] + "." + target
            or "group." + app not in ent.get("com.apple.security.application-groups", [])
            or profile["ExpirationDate"] <= datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None)
            or ent.get("get-task-allow", False) or "ProvisionedDevices" in profile
            or profile.get("ProvisionsAllDevices", False)):
        raise ValueError("Check profile type, expiry, team, bundle ID and shared App Group")
    return str(uuid.UUID(profile["UUID"])).upper()

if __name__ == "__main__":
    with open(sys.argv[1], "rb") as source:
        print(validate(plistlib.load(source), os.environ["TEAM_ID"], os.environ["APP_ID"], sys.argv[2]))
