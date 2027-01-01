# Releasing Sakina

Pushing a tag such as `v0.1.0` runs [release.yml](../.github/workflows/release.yml). It builds Sakina, signs it with a Developer ID, has Apple notarize the app and the DMG, creates the GitHub release, and adds the version to the update feed. Installed copies then find it with "Check for Updates…".

The feed is `appcast.xml` on the `gh-pages` branch, served at <https://obadasemary.github.io/Sakina/appcast.xml>. `updater/appcast.xml` is only the empty feed it started from. Sakina 0.1.4 and earlier read it at an [old address](#the-old-feed-address).

## One-time setup

This was done on 2026-12-24. The certificate expires on 2028-01-23, so repeat steps 1, 2 and the first two secrets before then. Released versions keep working after it expires.

Only the Account Holder of team `KM569NM77P` can do this.

1. Create the certificate. In Xcode, open Settings > Accounts, choose the personal Apple Account and its team, then Manage Certificates > + > Developer ID Application. Apple limits how many can exist, so do not revoke one to make room.
2. Export it. In Keychain Access, open login > My Certificates, right-click "Developer ID Application: … (KM569NM77P)", choose Export, and save `~/Desktop/sakina.p12` with a new password.
3. Create an app-specific password named "Sakina release" at <https://account.apple.com> under Sign-In and Security.
4. Check the Sparkle key. It must already be in the login keychain under the account `sakina`. `generate_keys --account sakina -p` prints its public half, which must match `SUPublicEDKey` in `boringNotch/Info.plist`. On another Mac, restore the saved key first with `generate_keys --account sakina -f <file>`. Never generate a new one, because installed copies trust only this key.
5. Add the five secrets. Run these in Terminal, not in a chat. The ones without `<` ask for the value.

```bash
base64 -i ~/Desktop/sakina.p12 | gh secret set BUILD_CERTIFICATE_BASE64 --repo obadasemary/Sakina
gh secret set P12_PASSWORD --repo obadasemary/Sakina
gh secret set APPLE_ID --repo obadasemary/Sakina
gh secret set APPLE_APP_PASSWORD --repo obadasemary/Sakina
SPARKLE_BIN=build/dd/SourcePackages/artifacts/sparkle/Sparkle/bin
"$SPARKLE_BIN/generate_keys" --account sakina -x ~/Desktop/sparkle.key
gh secret set SPARKLE_PRIVATE_KEY --repo obadasemary/Sakina < ~/Desktop/sparkle.key
```

6. The sixth secret, `PROVISIONING_PROFILE_BASE64`, is for [the Focus setting](#the-focus-setting).
7. Move `sakina.p12`, its password and `sparkle.key` to a password manager, then delete both files from the Desktop. If the Sparkle key is lost, installed copies may no longer accept updates.

## Each release

1. Write `docs/releases/vX.Y.Z.md` and merge it to `main`. It becomes the release page and the text shown in the update window. Write the English first, then the heading `## العربية` and the same notes in Arabic, with the same number of points. Use Markdown only, and start every Arabic paragraph and point with an Arabic word, because the update window takes the direction from the first word. `python3 scripts/release/notes.py check docs/releases/vX.Y.Z.md` checks this, and the Release workflow stops without it. Versions up to 0.1.5 are in English only.
2. Run `python3 tools/quran/check_sizes.py`. It takes about a minute and compares all 2,850 recitations on the server with the bundled file sizes. If it fails, a recording was replaced or does not answer: until its times are rebuilt, the surah plays without verses.
3. Optional: run the Release workflow by hand with the version. It builds, signs and notarizes, and leaves the DMG on the run without publishing anything.
4. Tag the commit on `main` and push the tag.

```bash
git tag -a vX.Y.Z -m "Sakina X.Y.Z" origin/main
git push origin vX.Y.Z
```

4. When the build job is green, open the run on GitHub, choose "Review deployments", and approve `release`. Until then nothing is public. A trial never reaches this step.

`main` accepts changes only through a pull request and cannot be force-pushed. A `v*` tag cannot be moved or deleted. Both rules are in the repository's settings, under Rules.

Tags must be `vX.Y.Z`. Beta tags are refused, because the app has no beta channel and everyone would be offered the beta.

The build number is chosen automatically. It starts at the number in `.github/build-number` and then goes one past the highest build in the feed. A trial does not change the feed, so the next build would get the same number. If someone installed a trial, set the number in that file to one more than that trial's build before the next trial or release, or their copy will not see it as an update. The versions in the Xcode project are for local builds only.

If the build job fails, nothing has been published, so fix it and run it again. If the publish job fails, use "Re-run failed jobs", which continues with the same DMG and never removes a newer version from the feed. Do not re-run the build job after the release page exists, because the new DMG would not match the published one.

The publish job stops before it creates the release if the feed address does not answer. Pages addresses are case-sensitive, so renaming the repository changes the address.

## The old feed address

The repository was named `sakina` until 2026-12-27. Sakina 0.1.0 to 0.1.4 look for updates at <https://obadasemary.github.io/sakina/appcast.xml>, which is now a copy of the feed in the repository [obadasemary.github.io](https://github.com/obadasemary/obadasemary.github.io). Later versions use the new address.

The copy offers 0.1.5, so nothing is left to do at a release. The job "Check the old feed address" makes sure that it still does.

Do not delete that repository or the copy, because people who still have 0.1.4 or earlier would stop getting updates. Nothing else changes for them: Sparkle checks the signature of each download, not the address of the feed.

## Updating Sparkle

The workflow signs the feed with `generate_appcast` from the Sparkle release that the app uses, and that tool receives the private key. So `fetch_generate_appcast.sh` compares the download with the SHA-256 in `scripts/release/sparkle.sha256` and stops the run when they differ or when the file is for another version.

1. Read Sparkle's release notes and [advisories](https://github.com/sparkle-project/Sparkle/security/advisories). Sakina is sandboxed and uses the installer service.
2. Change the version in Xcode, so that `Package.resolved` changes too.
3. Download `Sparkle-X.Y.Z.tar.xz` and `Sparkle-for-Swift-Package-Manager.zip` from the release. The zip must have the checksum in Sparkle's `Package.swift` at the commit in `Package.resolved`, and `bin/generate_appcast` must be the same file in both.
4. Put the SHA-256 of the `.tar.xz` in `scripts/release/sparkle.sha256`. Until then the release script tests fail.
5. Run a trial build and update to it from an installed copy. The installer that runs is the one in the old copy, so also update once from the new version.

## The helper that opens Sakina again

`Contents/Helpers/SakinaReopener` opens Sakina again when it ends without saying goodbye. `Contents/Library/LaunchAgents` holds the file that tells macOS to run it. Xcode signs it with the app, and the app registers it when "Launch at login" is on. Debug builds never register it.

- `verify.sh` stops the run when the helper or its file is missing, when the file points to something else, or when the helper has any entitlement besides the sandbox.
- To close Sakina in a test, choose Quit. The helper opens it again after `kill` or Force Quit.

## The Focus setting

"During a macOS Focus" is in releases from 0.1.7. The adhan plays unless the user chooses "Show it without sound", and only that choice needs the Focus permission. macOS tells an app about Focus only when the app is signed with the Communication Notifications entitlement and carries a provisioning profile for it. Sakina shows the setting only when its own signature has that entitlement, so a build without it never shows the setting and always plays the adhan.

- A release tag always includes the entitlement and the profile. The profile comes from the secret `PROVISIONING_PROFILE_BASE64`, which was added on 2026-12-26. If it is missing, or does not fit the app, the team or the certificate, `read_profile.sh` stops the run before the build, and nothing is published.
- A trial includes them too, unless `adhan_focus` is turned off.
- Xcode builds and signs the app as usual, then `add_focus.sh` puts the profile in and signs the app again with the entitlement. Xcode cannot do this itself, because it made the profile and refuses its own profiles when the signing is manual.
- `verify.sh` checks the finished app again and stops the run when the two do not match. With the setting, the entitlement must be in the signature, and the profile must be for this app, this team and the certificate that signed it. Without the setting, neither may be there, and a release tag may not be built that way.

macOS refuses to open an app whose entitlement and profile do not match. So after any change to the certificate, the profile or this signing, open a trial build once on a Mac before you push the tag.

The profile lists the certificate that expires on 2028-01-23. When you renew the certificate, make a new Developer ID profile for `io.github.obadasemary.sakina` that lists it, then replace the secret:

```bash
base64 -i Sakina.provisionprofile | gh secret set PROVISIONING_PROFILE_BASE64 --repo obadasemary/Sakina
```

## Building a signed app on this Mac

The same script works without the certificate file. Xcode signs with the team's cloud-managed Developer ID, and `NOTARY_PROFILE` names a login saved with `notarytool store-credentials`.

```bash
python3 -m venv /tmp/sakina-dmg
/tmp/sakina-dmg/bin/pip install --require-hashes -r Configuration/dmg/requirements.txt
PATH="/tmp/sakina-dmg/bin:$PATH" NOTARY_PROFILE=nisab-notary scripts/release/build.sh 0.1.0 273 build/release
```

The app is fully signed and notarized. The DMG is notarized but not signed, because a cloud-managed certificate cannot sign it from the command line. Use it for testing and publish from the workflow.
