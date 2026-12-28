# Arabic plan: Sakina and Boring Notch

The user asked for this on 2026-12-28: Arabic for Sakina, and Arabic for the
project it is forked from, [Boring Notch](https://github.com/TheBoredTeam/boring.notch),
as a separate PR. It starts after 0.1.5 is published. The two parts do not
depend on each other.

## Where it stands, 2026-12-28

| | Texts | In Arabic |
|---|---|---|
| Sakina, `main` | 734 | all that need it; `check_arabic.py` lists 0 |
| Boring Notch, `dev` at 4cf4ac86 | 407 | 20 |

Sakina already has Arabic for 214 of the texts that Boring Notch lacks. The
other 173 are not in Sakina's catalog. Some of them are symbols or names that
need no translation.

## Part A. Sakina

1. An Arabic README, `README.ar.md`, linked from the top of `README.md`, and
   the other way round.
2. Release notes in both languages from the next version on: the update window
   and the release page show the Arabic under the English. Check first how the
   release script turns the notes into the feed.
3. The Settings window goes right to left when Sakina is in Arabic and the Mac
   is not. Today it stays left to right.
4. Look at what was never seen in Arabic in the running app: the shelf menu and
   its dialogs, the permission questions, and the wide notch.
5. The user reads the wording in `docs/content-review/2026-12-interface.html`,
   after the texts added since then are put in it.

Religious text is not part of this plan. It stays under its own review.

## Part B. Boring Notch

Its rules decide the shape of this part:

- Translations are accepted only through
  [Crowdin](https://crowdin.com/project/boring-notch), which opens the PR
  itself. PRs that edited `Localizable.xcstrings` by hand were closed for this
  reason (#1775 and #1809, both Ukrainian).
- Code PRs start from `dev`, not `main`.

So there are two deliveries:

1. **The texts, through Crowdin.** Check that the project offers Arabic. Reuse
   Sakina's 214 where the meaning is the same there, translate the rest, and
   keep the 20 that others wrote unless one is wrong. For example, "Close" is
   now "قُفْل", which means a lock. Nothing about Sakina or worship goes in.
   Signing in and submitting need the user's own account. File upload was
   disabled for one contributor, so the texts may have to be entered one by one.
2. **The code, as a PR to `dev`.** Only what makes Arabic work: layouts that
   break right to left, and texts that skip the catalog, so Crowdin can see
   them. It does not touch Arabic values in the catalog. The branch starts from
   `upstream/dev`, and carries over only the fixes that Sakina already made and
   that apply there. Test in Arabic and in English, with pictures of both for
   the PR.

Before writing code, run Boring Notch from `dev` in Arabic and list what is
really broken. If nothing is, there is no code PR, only the Crowdin texts.

## What needs the user

- A Crowdin account, and their word before the texts are submitted.
- Their word before the PR to Boring Notch is opened. It is public and under
  their name.
- Reading the Arabic wording of both parts.

## Order

B's texts are a file for the user to read first, so they can start at once with
A1 and A2. Then A3 and A4, then B's code.
