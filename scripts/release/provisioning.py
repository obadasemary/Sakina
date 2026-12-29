#!/usr/bin/env python3
from __future__ import annotations

import plistlib
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

FOCUS = "com.apple.developer.usernotifications.communication"
APP_ID = "com.apple.application-identifier"
TEAM = "com.apple.developer.team-identifier"


def read_profile(path: Path) -> dict:
    result = subprocess.run(
        ["security", "cms", "-D", "-i", str(path)], check=True, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL
    )
    return plistlib.loads(result.stdout)


def with_focus(signed: dict, profile: dict) -> dict:
    allowed = profile["Entitlements"]
    return {**signed, FOCUS: True, APP_ID: allowed[APP_ID], TEAM: allowed[TEAM]}


def profile_problems(profile: dict, certificate: bytes, team: str, bundle: str, now: datetime) -> list[str]:
    app_id = f"{team}.{bundle}"
    allowed = profile.get("Entitlements", {})
    found = []
    if allowed.get(APP_ID) != app_id:
        found.append(f"The profile is for '{allowed.get(APP_ID)}', expected '{app_id}'")
    if profile.get("TeamIdentifier") != [team]:
        found.append(f"The profile belongs to {profile.get('TeamIdentifier')}, expected team {team}")
    if allowed.get(FOCUS) is not True:
        found.append("The profile does not allow the Focus entitlement")
    if profile.get("ProvisionsAllDevices") is not True:
        found.append("The profile is not for apps shared outside the App Store")
    if certificate not in profile.get("DeveloperCertificates", []):
        found.append("The profile does not list the certificate that signs the app")
    expires = profile.get("ExpirationDate")
    if expires is None or expires.replace(tzinfo=timezone.utc) <= now:
        found.append(f"The profile expired on {expires}")
    return found


def problems(
    entitlements: dict,
    profile: dict | None,
    certificate: bytes,
    team: str,
    bundle: str,
    now: datetime,
    needs_focus: bool,
) -> list[str]:
    has_focus = entitlements.get(FOCUS) is True
    if not needs_focus:
        found = []
        if FOCUS in entitlements:
            found.append("The app asks for the Focus entitlement, but this build has no profile for it")
        if profile is not None:
            found.append("The app has a provisioning profile, but this build should have none")
        return found

    app_id = f"{team}.{bundle}"
    found = []
    if not has_focus:
        found.append("The Focus entitlement is missing")
    if entitlements.get(APP_ID) != app_id:
        found.append(f"The signed app identifier is '{entitlements.get(APP_ID)}', expected '{app_id}'")
    if entitlements.get(TEAM) != team:
        found.append(f"The signed team is '{entitlements.get(TEAM)}', expected '{team}'")
    if profile is None:
        found.append("The provisioning profile is missing")
        return found
    return found + profile_problems(profile, certificate, team, bundle, now)


def report(found: list[str]) -> int:
    for problem in found:
        print(f"error: {problem}", file=sys.stderr)
    return 1 if found else 0


def main() -> int:
    if len(sys.argv) == 4 and sys.argv[1] == "entitlements":
        signed = plistlib.loads(Path(sys.argv[2]).read_bytes())
        sys.stdout.buffer.write(plistlib.dumps(with_focus(signed, read_profile(Path(sys.argv[3])))))
        return 0
    if len(sys.argv) == 6 and sys.argv[1] == "profile":
        try:
            profile = read_profile(Path(sys.argv[2]))
        except (subprocess.CalledProcessError, plistlib.InvalidFileException, ValueError):
            return report(["The file is not a provisioning profile"])
        certificate = Path(sys.argv[3]).read_bytes()
        return report(profile_problems(profile, certificate, sys.argv[4], sys.argv[5], datetime.now(timezone.utc)))
    if len(sys.argv) != 7 or sys.argv[1] != "check":
        print(
            "Usage: provisioning.py entitlements <signed entitlements> <profile>\n"
            "       provisioning.py profile <profile> <certificate> <team> <bundle identifier>\n"
            "       provisioning.py check <Sakina.app> <entitlements> <certificate> <team> yes|no",
            file=sys.stderr,
        )
        return 2
    app = Path(sys.argv[2])
    signed = Path(sys.argv[3]).read_bytes()
    embedded = app / "Contents" / "embedded.provisionprofile"
    info = plistlib.loads((app / "Contents" / "Info.plist").read_bytes())
    return report(problems(
        entitlements=plistlib.loads(signed) if signed else {},
        profile=read_profile(embedded) if embedded.exists() else None,
        certificate=Path(sys.argv[4]).read_bytes(),
        team=sys.argv[5],
        bundle=info["CFBundleIdentifier"],
        now=datetime.now(timezone.utc),
        needs_focus=sys.argv[6] == "yes",
    ))


if __name__ == "__main__":
    sys.exit(main())
