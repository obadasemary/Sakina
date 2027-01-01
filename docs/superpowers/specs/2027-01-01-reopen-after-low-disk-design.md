# Reopen Sakina after macOS ends it

## The problem

When the disk is low, macOS can end a sandboxed app to empty its caches. On 31 December 2026 at 09:33 it ended Sakina this way (`CacheDeleteAppContainerCaches`, code `0xbaddd15c`, a SIGKILL). There was no crash report and nothing opened Sakina again, so about 19 hours passed without an adhan.

How macOS chooses the apps is not documented. The other pull request (`fix/no-disk-caches`) leaves it less to clean. This one covers the case where it happens anyway.

## What it does

A small helper inside Sakina opens it again after an end that Sakina did not announce. It uses public APIs only, and both stay in the sandbox.

| What ended Sakina | What the helper does |
|---|---|
| macOS freed disk space, a crash, Force Quit | Opens it again |
| Quit, "Restart Sakina", an update | Nothing |
| Log out, restart, shut down | Nothing, also after the next login |
| The same end again, soon after | Waits longer each time, then stops |

It follows "Launch at login": on, the helper is registered; off, it is removed. There is no new setting. The text under the setting says what it now also does.

## How the helper knows an end was clean

Sakina says goodbye. In `applicationWillTerminate` it posts a distributed notification that carries its process number. Quit, "Restart Sakina", Sparkle's installer and a log out all pass through there. A SIGKILL and a crash do not.

The helper keeps the process numbers it is watching. A goodbye removes one and cancels an opening that was planned. A process that ends while it is still watched ended without a goodbye.

- **The goodbye can arrive after the end.** The helper waits three seconds before it opens anything, and a late goodbye cancels that.
- **The helper can be ended in the same pass.** What it watches is saved in its own container, in Application Support, never in Caches. launchd starts the helper again (`KeepAlive`). If a saved process is no longer running, it ended without a goodbye while the helper was away.
- **Logging in must not open Sakina.** `KeepAlive` implies `RunAtLoad`, so the helper runs at every login. The saved record carries the start of the Mac (`kern.bootsessionuuid`) and the number of the login session. From another session it is thrown away. With no record the helper only watches.
- **Two copies.** The helper opens Sakina only when no copy is running, and asks for the existing app, not a new instance. "Restart Sakina" starts the new copy before the old one ends, which is why the record holds process numbers and not one flag.

- **The helper can be turned off.** macOS stops it with SIGTERM when Sakina removes or renews it, and when the user turns it off in System Settings. It then forgets what it was watching, so a Quit while it is off is not undone when it comes back.
- **Launches that end at once.** A launch that macOS reports as done counts as an opening, even when the process ended before the helper saw it.
- **A log out that is cancelled.** While a session is ending nothing is opened for 10 minutes. After that the helper does what it had planned.

Not covered: a Quit in the seconds after the helper itself was killed and before launchd starts it again. Sakina then comes back once.

A shared file in an app group was the other choice. It needs a new entitlement on Sakina, and a copy that is not signed by the team would make macOS ask the user about it. The notification needs neither. Any app of the user could post it, and all it could do is keep Sakina closed.

## When it opens Sakina, and when it stops

Two different things can fail, and they are counted apart.

- **The launch is refused.** macOS can block launches while it cleans. The helper tries after 3 seconds, then after 15 seconds, 1, 2 and 5 minutes, then every 10 minutes, for 24 hours. It never shows a dialog. If the Mac slept longer than that, it tries once more after waking, so that the adhan is back.
- **Sakina opens and ends again.** An end within 10 minutes of the start counts. The waits are 3 seconds, 1, 5, 15 and 60 minutes, and after the fifth the helper stops until Sakina is opened by hand. A run of 10 minutes clears the count. Others have seen macOS end an app every 60 to 90 seconds while the disk stays low, so stopping at the second end would leave the adhan off.

## Parts

- `ReopenKit`, a target in the SakinaKit package with no dependencies: `ReopenPolicy` (the rules above, with no clock and no system calls), `ReopenRecord` (what is saved), `HelperInstaller` (registers the helper and checks that it started) and the two notifications. The tests are here.
- `SakinaReopener`, a command line tool in `Contents/Helpers`, sandboxed, with no other entitlement. It feeds the policy and opens the app that contains it.
- `Contents/Library/LaunchAgents/io.github.obadasemary.sakina.reopener.plist`.
- `LoginLaunch` in the app: one switch for both registrations. It runs at launch, so a user who updates with the setting on gets the helper. After an update it registers the helper again, so the old program does not keep running. If the user turns the helper off in System Settings, it stays off. Debug builds never register it, and neither does a copy on a read-only disk, such as the one in the downloaded disk image.

## "Enabled" does not mean it runs

In the tests with a small app, macOS refused to start the helper after its program had changed. The first registration after the change left it blocked ("needs LWCR update"), while `SMAppService` still said "enabled". The second registration worked. Those copies had no team signature, so macOS tied the registration to one exact program. A Developer ID signature may avoid this, but that is not proven.

So Sakina does not trust the status. At every launch, and when the setting is shown, it asks the helper to answer with its build number and the place of the app it watches. With no answer in 10 seconds, or an answer for another build or another copy, it registers the helper again, up to three times, also when the registration itself fails. After that it tries again after 10 minutes and after an hour, then at the next launch or when the setting is shown. While the helper is off, the setting says so and has a button that opens Login Items in System Settings.

## Release

The tool is signed inside the archive like the XPC helper. `add_focus.sh` signs only the outer app again, so the tool keeps its own signature and never gets the Focus entitlement. `verify.sh` already checks every executable for the Developer ID, the hardened runtime, the timestamp and both architectures. It now also checks that the tool is there, has exactly the sandbox entitlement, and that the agent file points to it.

## What only a real trial can show

`kill -9` proves that the helper reopens an app. It does not prove what happens in a real cleanup: how long macOS refuses launches, and whether it ends the helper too. Nobody can start that cleanup on purpose, so after the trial we wait for the next one and read the log.

Idea seen in Noodle (pdparchitect/noodle, issue 755 and PR 757). No code was taken: its license, FSL-1.1-ALv2, is not compatible with the GPL.
