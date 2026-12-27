# Yellow Island Style Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add "Yellow" as a fifth style for the open notch.

**Architecture:** One new case of `IslandStyle` with its theme in `LookPalette`. Views read colors from the palette, so they need no change; Settings lists `IslandStyle.allCases`.

**Tech Stack:** Swift 6, SwiftUI, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-27-yellow-style-design.md`

**Status:** approved by the user on 2026-12-27, to be carried out with an agent per task and a review after each. Code waits for the coordinator's turn. One small PR from its own branch off `main`, independent of the wide notch.

## Global Constraints

- The closed notch, the camera area and the lock screen stay black. Night stays the default.
- Every new string has `en` and `ar` in `boringNotch/Localizable.xcstrings`, in simple standard Arabic.
- No explanatory comments. Commit subjects under 72 characters, a blank line, then what and why.
- App build: `xcodebuild -project boringNotch.xcodeproj -scheme boringNotch -configuration Debug -destination 'platform=macOS' -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO build`, expecting `** BUILD SUCCEEDED **`. One build at a time across sessions, with at least 20 GiB free first.
- "Render" means drawing the real view off screen. The harness is never committed, opens no visible window, and never touches the user's Sakina or its settings.
- Open the PR with `gh pr create --repo obadasemary/sakina`. The coordinator merges.

## Review Focus

1. **A saved "yellow" opened by an older Sakina.** It falls back to Night and does not crash. Checked in Step 6.
2. **Fixed marks on yellow:** habit yellow F5D750 and focus orange stay visible. Pinned by `fixedColorsAreReadableAllDay`, which runs for every style.
3. **Five previews in a narrow Settings window.** Names are not cut. Checked in Step 6.
4. **Someone changes Color while Yellow is chosen.** The setting is dimmed and says why; the choice is kept for the other styles. Pinned in Steps 1 and 5.
5. **System parts that follow light or dark:** the task entry field, menus and the selected tab are readable on yellow. `isLight` drives them; checked in Step 6.

### Task 1: The yellow style

**Files:**
- Modify: `Packages/SakinaKit/Sources/SakinaKit/Look/LookPalette.swift` (`IslandStyle`, `theme(_:accent:sky:)`)
- Modify: `boringNotch/Sakina/Look/LookSettingsView.swift:87-96`, `boringNotch/Localizable.xcstrings`, `README.md:218`
- Test: `Packages/SakinaKit/Tests/SakinaKitTests/LookPaletteTests.swift`

**Interfaces:**
- Produces: `IslandStyle.yellow`, raw value `"yellow"`, last in the enum.

- [ ] **Step 1: Write the failing tests.** Add this row to `expected`:

```swift
Expected(
    style: .yellow, background: [0xFFD43B], ink: 0x231A00, secondary: 0x5C4700, line: (0x231A00, 0.22),
    card: (0xFFE27A, 1), control: (0xF2BD1D, 1), selected: (0x6B3F00, 0.25), current: (0xD3E08A, 1)
),
```

Rename `morningIsTheOnlyLightStyle` to `morningAndYellowAreTheLightStyles` and expect `isLight == [.morning, .yellow].contains(style)`. Add:

```swift
@Test(arguments: LookColor.allCases) func yellowKeepsItsOwnAccent(color: LookColor) {
    #expect(LookPalette(style: .yellow, color: color, sky: nil).accent == RGB(hex: 0x6B3F00))
}
```

- [ ] **Step 2: Run** `/usr/bin/xcrun --toolchain XcodeDefault swift test --package-path Packages/SakinaKit --filter LookPaletteTests`. Expected: FAIL, `IslandStyle` has no member `yellow`.
- [ ] **Step 3: Add the case and its theme** with the spec's values and `isLight: true`.
- [ ] **Step 4: Run the whole package suite.** Expected: PASS.
- [ ] **Step 5: Add the name:** `String(localized: "islandStyle.yellow", defaultValue: "Yellow")`, Arabic "أصفر". While Yellow is chosen, the Color picker is disabled and shows "Yellow has its own color" / "للأصفر لونه الخاص". README: "five island styles". Run `python3 scripts/localization/check_arabic.py --strict`. Expected: no problem reported.
- [ ] **Step 6: Build and render** the Look settings page and every page of the open notch in yellow, in Arabic and English plus the task entry window. Read `IslandStyle` from a `Defaults` suite that holds an unknown style name. Expected: as in the mockup, no pale text, no cut name, and Night for the unknown name.
- [ ] **Step 7: Commit** "Add the yellow island style".
