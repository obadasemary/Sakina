# Sakina Wide Notch Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** An option that opens the notch at 55 to 85% of the screen's width, with each tab's pages side by side and columns the user chooses.

**Architecture:** Pure rules in `SakinaKit/Wide` decide the width, which columns fit and which become icons. `BoringViewModel` holds the open size and asks its window to grow and shrink. New views in `boringNotch/Sakina/Wide/` put the existing pages in columns; each page reads its column width from the environment and takes its narrow form below 480.

**Tech Stack:** Swift 6, SwiftUI, AppKit, Defaults, macOS 14+, Xcode 26.3, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-27-wide-notch-design.md`
**Mockup (approved):** `docs/superpowers/mockups/2026-12-27-wide-notch.html`
**Status:** approved by the user on 2026-12-27, to be carried out with an agent per task and a review after each. The yellow style (PR #33) is merged; this is next.

## Two pull requests

- **A, the wide size:** Tasks 1 to 6. The option exists but has no switch in Settings, so nobody sees a half-finished version. Checks turn it on in the test build only.
- **B, the columns:** Tasks 7 to 11. Home, History, the column editor and the switch.

## Order beside the Quran player fix

`fix/quran-position` changes `RecitationView`, `QuranPlayer`, `QuranPageView` and a little of `SurahPicker`, and merges before pull request A. Do the Quran rows of Task 4 (stations, surahs) last in that task. Before them, merge `origin/main` into the branch if the fix has landed; if it has not, go on with Task 5 and come back. Render a playing surah in a narrow column after that merge.

## Global Constraints

- With the option off, the open notch looks and measures as before: 640 x 190, no size button.
- Height is always 190. Widths: 55 to 85% in steps of 5, 70 by default, at least 822, never wider than the screen.
- Minimum column widths: page or music 340, clock 229, summary 220; 28 between columns; 42 for side icons. A page is narrow below 480.
- The closed notch, the alerts, the lock screen and the 640-point drag area do not change.
- Clipboard items never show without a click in the wide size.
- Existing page views are reused. No second copy of a page.
- Every new string has `en` and `ar` in `boringNotch/Localizable.xcstrings`, in simple standard Arabic. `python3 scripts/localization/check_arabic.py --strict` passes.
- Every tab, the size button and every side icon has an accessible name, says whether it is selected, and works with the keyboard and VoiceOver as well as the pointer.
- No religious text is added or changed.
- Files in `boringNotch/Sakina` join the target by themselves. No explanatory comments. Commit subjects under 72 characters, a blank line, then what and why.
- Package tests: `/usr/bin/xcrun --toolchain XcodeDefault swift test --package-path Packages/SakinaKit`.
- App build: `xcodebuild -project boringNotch.xcodeproj -scheme boringNotch -configuration Debug -destination 'platform=macOS' -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO build`, expecting `** BUILD SUCCEEDED **`. One build at a time across sessions, and at least 20 GiB free before each one (23 GiB on 2026-12-27, so check every time).
- "Render" means drawing the real view off screen, in Arabic and English, and comparing it with the mockup. Glass does not render off screen, so "every island style" means the others, and Glass goes on the user's trial. The harness is never committed and never opens a visible window. The user's Sakina, its settings and their music are never touched; the harness uses its own `Defaults` values.

## Review Focus

1. **Swiping up right after the pointer moves from one scrolling column to another.** The list scrolls; the notch does not close. Pinned in Task 2.
2. **Clicking the size button many times quickly.** The notch never closes and ends at the size last clicked, in a window of the right width. Pinned in Task 2.
3. **Someone looks at the screen while the clipboard column is there.** Opening Tools or Home, changing tab or size, or unlocking never shows items. Pinned in Tasks 5 and 9.
4. **A screen is unplugged, or a small screen at 55%.** The notch stays centred, on the screen, and shows two pages. Pinned in Tasks 1 and 2.
5. **Saved columns that no longer make sense:** unknown names, a page twice, a feature turned off, nothing left. Home always shows something. Pinned in Task 7.

---

# Pull request A: the wide size

### Task 1: Width and column rules

**Files:**
- Create: `Packages/SakinaKit/Sources/SakinaKit/Wide/{WideNotch,WideColumn,WideLayout}.swift`
- Test: `Packages/SakinaKit/Tests/SakinaKitTests/WideLayoutTests.swift`

**Interfaces (produces):**

```swift
public enum WideNotch {
    public static let shares: ClosedRange<Int>          // 55...85
    public static let shareStep: Int                    // 5
    public static let defaultShare: Int                 // 70
    public static let minimumWidth: Double              // 822
    public static let extraHoverDelay: Double           // 0.3
    public static let narrowPageLimit: Double           // 480
    public static func width(onScreen screen: Double, share: Int) -> Double
}
public enum WideColumn: String, CaseIterable, Codable, Sendable {
    case music, clock, upNext, habitsAndFocus, shelf
    case times, day, adhkar, tasbeeh, quran
    case tasks, focus, habits, history
    case clipboard, system, shortcuts
}
public enum WideTab: String, CaseIterable, Codable, Sendable {
    case home, prayer, today, tools
    public var defaultColumns: [WideColumn]
}
public struct WideLayout: Equatable, Sendable {
    public struct Slot: Equatable, Sendable { public let pages: [WideColumn]; public let width: Double }
    public static let spacing: Double                   // 28
    public static let railWidth: Double                 // 42
    public let slots: [Slot]
    public init(columns: [WideColumn], width: Double)
    public func lastPage(remembered: WideColumn?) -> WideColumn?
}
```

`width` is the space inside the notch's padding. `Slot.width` leaves out the side icons. Only the last slot can have several pages.

- [ ] **Step 1: Write the failing tests.**

```swift
@Test(arguments: [(1728.0, 70, 1210.0), (1920, 70, 1344), (1440, 55, 822), (1728, 72, 1210), (1728, 10, 950), (800, 70, 800)])
func widthFollowsTheScreen(screen: Double, share: Int, width: Double) {
    #expect(WideNotch.width(onScreen: screen, share: share) == width)
}

private func pages(_ tab: WideTab, _ width: Double) -> [[WideColumn]] {
    WideLayout(columns: tab.defaultColumns, width: width).slots.map(\.pages)
}

@Test func theMacBookAtSeventyPercentShowsTheApprovedColumns() {
    #expect(pages(.home, 1148) == [[.music], [.clock], [.upNext], [.habitsAndFocus]])
    #expect(pages(.prayer, 1148) == [[.times], [.day], [.adhkar, .tasbeeh, .quran]])
    #expect(pages(.today, 1148) == [[.tasks], [.focus], [.habits, .history]])
    #expect(pages(.tools, 1148) == [[.clipboard], [.system], [.shortcuts]])
}

@Test(arguments: [62.0, 72]) func theSmallestWidthFitsTwoPages(padding: Double) {
    #expect(pages(.prayer, 822 - padding).count == 2)
}

@Test func theLastColumnIsWideEnoughForEachOfItsPages() {
    let layout = WideLayout(columns: [.times, .upNext, .music], width: 700)
    #expect(layout.slots.map(\.pages) == [[.times, .upNext, .music]])
}

@Test(arguments: WideTab.allCases, [750.0, 888, 1148, 1282, 1570])
func columnsFillTheWidthAndKeepTheirMinimum(tab: WideTab, width: Double) {
    let slots = WideLayout(columns: tab.defaultColumns, width: width).slots
    let rail = (slots.last?.pages.count ?? 0) > 1 ? WideLayout.railWidth : 0
    let total = slots.map(\.width).reduce(rail + WideLayout.spacing * Double(slots.count - 1), +)
    #expect(abs(total - width) < 0.01)
    #expect(slots.allSatisfy { slot in slot.pages.allSatisfy { slot.width >= $0.minimumWidth } })
}

@Test func theClockKeepsItsWidthAndMusicTakesAThirdMore() {
    let slots = WideLayout(columns: WideTab.home.defaultColumns, width: 1570).slots
    #expect(slots[1].width == 229)
    #expect(abs(slots[0].width - slots[2].width * 4 / 3) < 0.01)
}

@Test func theLastColumnOpensOnTheRememberedPage() {
    let layout = WideLayout(columns: WideTab.prayer.defaultColumns, width: 1148)
    #expect(layout.lastPage(remembered: .quran) == .quran)
    #expect(layout.lastPage(remembered: .times) == .adhkar)
    #expect(layout.lastPage(remembered: nil) == .adhkar)
    #expect(WideLayout(columns: [], width: 1148).lastPage(remembered: .times) == nil)
}
```

- [ ] **Step 2: Run them.** Expected: FAIL, the types do not exist.
- [ ] **Step 3: Implement.** `width`: move the share to the nearest step inside `shares`, round to whole points, raise to 822, then cap at the screen. `WideColumn` gets an internal `minimumWidth` (tests use `@testable import`). Layout: if every column fits without icons, each gets a slot. Otherwise take the largest `n` for which the first `n - 1` minimums, the largest minimum among the rest, the gaps and 42 fit; use one slot when none does. Free width: the clock alone in a slot stays 229; music alone weighs 4/3, everything else 1; any slot that would fall under its minimum is set to it, and the rest is shared again.
- [ ] **Step 4: Run the package suite.** Expected: PASS.
- [ ] **Step 5: Commit** "Add the rules for the wide notch".

### Task 2: Open at either size

**Files:**
- Modify: `boringNotch/models/BoringViewModel.swift`, `boringNotch/sizing/matters.swift`, `boringNotch/boringNotchApp.swift` (`createBoringNotchWindow`), `boringNotch/ContentView.swift`, `boringNotch/Sakina/Quran/TrackTextView.swift:69`, `boringNotch/Sakina/Look/HomeColumnView.swift:49-52`, `boringNotch/Sakina/Settings/SakinaDefaults.swift`

**Interfaces:**
- Consumes: `WideNotch`.
- Produces:

```swift
extension Defaults.Keys {
    static let offersWideNotch = Key<Bool>("offersWideNotch", default: false)
    static let opensWide = Key<Bool>("opensWide", default: true)
    static let wideNotchShare = Key<Int>("wideNotchShare", default: WideNotch.defaultShare)
}
enum ScrollRegion: Hashable { case page, calendar, trackText, column(WideColumn) }
// BoringViewModel
var opensWide: Bool { get }                       // offersWideNotch && opensWide
@Published private(set) var isWide: Bool          // the last opening was wide; read it only while notchState == .open
func toggleWideSize()
func setScrollHover(_ isHovering: Bool, in region: ScrollRegion)
var isHoveringScroll: Bool { get }                // replaces isHoveringCalendar
var resizeWindow: ((CGFloat) -> Void)?            // set by createBoringNotchWindow
```

- [ ] **Step 1: Take the "before" pictures.** Copy the phase 2 harness (`/Users/obada/Developer/Sakina/.superpowers/sdd/2026-12-24-sakina-phase2-worship/pr-harness`) to a folder outside the repository, fix its paths, and give it a width. Render every page of the five tabs at 640 x 190, ar and en, in Night and Morning, with fixed data and a fixed clock. Expected: two runs give identical pictures; keep one set.
- [ ] **Step 2: Sizes.** `open()` and `toggleWideSize()` set `notchSize` to 640 or to `WideNotch.width` for the notch's own screen. `toggleWideSize()` saves `opensWide`, works only while open, and animates with the opening spring through `NotchMotion`, so Reduce Motion gives only a fade. `ContentView` gives the open notch `notchSize.width`, keeps it centred in the window, and no longer uses `windowSize.width` as its limit.
- [ ] **Step 3: Window.** `resizeWindow` changes the width around the same centre and top edge. The view model calls it with the wide width before `notchSize` grows, and with 640 half a second after a close or a narrowing. The closed notch's drop area (`dragDetector`) gets a fixed width of 640, centred, so it stays the same during that half second. A new opening or widening cancels a waiting shrink. Each view model has its own window, so it also works with "show on all displays".
- [ ] **Step 4: Closing and hovering.** For 0.6 s after any change of the window's width, opening included, a hover exit closes the notch only if `vm.isMouseHovering()` is false when the 100 ms wait ends; check once more when the 0.6 s are over. The hover delay is `minimumHoverDuration`, plus `extraHoverDelay` when `vm.opensWide`. Click, swipe and drop do not wait.
- [ ] **Step 5: Scrolling regions.** Replace `isHoveringCalendar` with a set of `ScrollRegion`, emptied on close. Writers: the three tabs in `ContentView` (`.page`), `TrackTextView` (`.trackText`), `HomeColumnView` (`.calendar`). `grep -rn isHoveringCalendar boringNotch` finds nothing afterwards.
- [ ] **Step 6: Check with a scripted harness** that prints states: 20 quick calls of `toggleWideSize()` leave the notch open, the size equal to the last call and the window equal to it after 0.6 s; close and reopen within 0.3 s keeps the wide window; entering column B before leaving column A keeps `isHoveringScroll` true; at 1440 and 55% the width is 822 and centred; right after closing, the drop area is 640 wide and centred in the wide window; a screen change while open leaves a centred 640 window.
- [ ] **Step 7: Build and render again** with the option off. Expected: identical to Step 1.
- [ ] **Step 8: Commit** "Let the notch open at a share of the screen".

### Task 3: Size button and tab names

**Files:**
- Create: `boringNotch/Sakina/Wide/WideSizeButton.swift`
- Modify: `boringNotch/components/Notch/BoringHeader.swift`, `boringNotch/components/Tabs/{TabSelectionView,TabButton}.swift`, `boringNotch/Localizable.xcstrings`

**Interfaces:** Consumes `vm.toggleWideSize()`, `vm.isWide`, `Defaults[.offersWideNotch]`. Produces `WideSizeButton()`.

- [ ] **Step 1: The button.** First item on the settings side, directly beside the camera, 30 x 30, before a flexible space. Only when `offersWideNotch` is on and no alert is in the header. Symbols: `arrow.left.and.right` to widen, `arrow.right.and.line.vertical.and.arrow.left` to narrow. Label and tooltip: "Wide size" / "المقاس العريض" and "Normal size" / "المقاس العادي".
- [ ] **Step 2: Tab names.** In the wide size `TabSelectionView` uses `ViewThatFits`: icons with names, otherwise icons. The normal size is unchanged.
- [ ] **Step 3: Render the header** at 640, 822, 1210 and 1632, ar and en, with mirror, settings and battery all on, with the shelf on and off, on a screen with and without a camera, and with an alert. Expected: nothing overlaps or is cut, and the button's distance from the camera is the same at every width.
- [ ] **Step 4: Commit** "Add the size button and tab names".

### Task 4: Narrow pages

**Files:**
- Create: `boringNotch/Sakina/Wide/PageWidth.swift`
- Modify: `boringNotch/Sakina/Quran/{StationGrid,SurahPicker}.swift`, `Day/FocusView.swift`, `Tools/{ClipboardPageView,SystemPageView,ShortcutsPageView}.swift`

**Interfaces:** Produces `EnvironmentValues.pageWidth: CGFloat?` (nil in the normal size) and `EnvironmentValues.isNarrowPage: Bool` (`pageWidth` below `WideNotch.narrowPageLimit`). The width comes from `WideLayout`, never from measuring, so a page does not change form halfway through the animation.

- [ ] **Step 1: Narrow forms.**

| Page | When narrow |
|---|---|
| Stations | 2 in a row |
| Surahs | Reciter above surah, play button beside both; the surah menu still opens under its box |
| Focus | Modes and buttons in one row above; under it the ring, with the length controls, goal and week beside it |
| Focus, Timer | The usual lengths become a menu labelled "Usual lengths" / "مدد معتادة", beside minus and plus |
| Clipboard | 1 in a row; in the introduction the button goes under the text |
| System | 2 by 2, number beside the title |
| Shortcuts | 3 in a row; the grid scrolls and reports it through `onScrollAreaHover`, which `ShortcutsPageView` gains |

- [ ] **Step 2: Render every page of Prayer, Today and Tools** at 340, 350 and 480 points wide, ar and en, in every island style, with long names, a running Pomodoro and timer, and each clipboard state. Expected: matches the mockup, no cut button or number, text at its present size.
- [ ] **Step 3: Render at 640.** Expected: identical to the "before" pictures.
- [ ] **Step 4: Commit** "Give the pages a narrow form".

### Task 5: Prayer, Today and Tools in columns

**Files:**
- Create: `boringNotch/Sakina/Wide/{WideTabView,WidePageView}.swift`
- Modify: `boringNotch/ContentView.swift` (tab switch), `boringNotch/Sakina/PageRail.swift`, `boringNotch/Sakina/Tools/{ToolsNotchState,ToolsTabView,ClipboardPageView}.swift`, `boringNotch/components/Tabs/TabSelectionView.swift`, `boringNotch/Sakina/Worship/WorshipNotchState.swift`

**Interfaces:**
- Consumes: Tasks 1, 2 and 4.
- Produces:

```swift
struct WideTabView: View { init(tab: WideTab, columns: [WideColumn]) }
struct WidePageView: View { init(column: WideColumn) }     // the only switch from column to page view
extension WideColumn { var title: String; var icon: String }   // from WorshipPage, DayPage and ToolsPage
struct PageRail<Page>: View { init(pages: [Page] = Array(Page.allCases), selection: Binding<Page>) }
// ToolsNotchState
func pageChosen(isWide: Bool)     // normal size: today's rule; wide: covers
func revealClipboard()            // the click on the cover, or "Turn on": shows unless the Mac is locked
```

- [ ] **Step 1: Columns.** `WideTabView` lays out `WideLayout` slots with 28 between them and a thin line in the middle, tops level, in reading direction. It sets `pageWidth` for each page and reports scrolling as `.column(...)`. The last slot shows `PageRail` when it has several pages. In this PR Today uses Tasks, Focus and Habits; History joins in Task 8. Home and Shelf keep today's views and stretch.
- [ ] **Step 2: Remembered page.** The last slot reads and writes `worshipPage`, `dayPage` or `toolsPage`. A remembered `.overview` counts as `.habits`. Clicking the next-prayer card still lands on Times.
- [ ] **Step 3: Clipboard.** Replace `showClipboard()` with the two functions above. In the wide size, opening Tools, changing tab or changing size covers it, and choosing another page in the side icons does not cover a clipboard that has its own column. Closing and locking cover it as today.
- [ ] **Step 4: Check the clipboard with a scripted harness**, size by size: tab click, side icon, cover click, tab change, size change, close, lock, and a click on the cover while locked. Expected: in the wide size only the cover click shows items, and never while locked; in the normal size the answers equal those of `main`.
- [ ] **Step 5: Render** the three tabs at 55, 70 and 85% of 1440, 1728 and 1920, ar and en, every island style. Expected: matches the mockup, with no cut text or overlap.
- [ ] **Step 6: Commit** "Spread Prayer, Today and Tools in columns".

### Task 6: Check and open pull request A

- [ ] **Step 1:** Package suite, Arabic check, script tests, build and the 640 comparison, all on the last commit.
- [ ] **Step 2: Measure** with `scripts/performance/measure.py` on a Release copy with its window off the screen, as in `docs/performance.md`: closed and idle; Prayer wide with the radio on (muted); Tools wide. Expected: closed as in the table there, open under 10% and 200 MB.
- [ ] **Step 3:** Review the whole branch, fix the findings, then `gh pr create --repo obadasemary/sakina`. The coordinator merges.

---

# Pull request B: the columns

### Task 7: The saved order

**Files:**
- Create: `Packages/SakinaKit/Sources/SakinaKit/Wide/WideColumns.swift`
- Test: `Packages/SakinaKit/Tests/SakinaKitTests/WideColumnsTests.swift`
- Modify: `boringNotch/Sakina/Settings/SakinaDefaults.swift`

**Interfaces (produces):**

```swift
public struct WideColumns: Codable, Equatable, Sendable {
    public init()                                                  // the default columns
    public func chosen(in tab: WideTab) -> [WideColumn]            // for the editor
    public func shown(in tab: WideTab, isAvailable: (WideColumn) -> Bool) -> [WideColumn]
    public var addable: [WideColumn]                               // for Home
    public mutating func move(_ column: WideColumn, by places: Int, in tab: WideTab)
    public mutating func move(_ column: WideColumn, before other: WideColumn?, in tab: WideTab)
    public mutating func add(_ column: WideColumn)                 // to Home
    public mutating func remove(_ column: WideColumn)              // from Home; the last one stays
}
static let wideColumns = Key<WideColumns>("wideColumns", default: WideColumns())
static let wideHomePage = Key<WideColumn?>("wideHomePage")
```

- [ ] **Step 1: Write the failing tests.** The stored form is `{"home":["music", ...], "prayer":[...]}`; decode it from JSON in the tests.

```swift
@Test func unknownAndRepeatedNamesAreSkippedButKept() throws {
    var columns = try decode(#"{"home":["music","weather","music","times"]}"#)
    #expect(columns.chosen(in: .home) == [.music, .times])
    columns.move(.times, by: -1, in: .home)
    #expect(columns.chosen(in: .home) == [.times, .music])
    #expect(try encode(columns).contains("weather"))
}
@Test func aNewPageJoinsTheEndOfItsTabButNotHome() throws {
    let columns = try decode(#"{"home":["music"],"today":["habits","tasks"]}"#)
    #expect(columns.chosen(in: .today) == [.habits, .tasks, .focus, .history])
    #expect(columns.chosen(in: .home) == [.music])
}
@Test func aPageOfAnotherTabIsOnlyAllowedOnHome() throws {
    #expect(try decode(#"{"tools":["quran","system"]}"#).chosen(in: .tools) == [.system, .clipboard, .shortcuts])
}
@Test func aFeatureThatIsOffKeepsItsPlace() throws {
    let columns = try decode(#"{"home":["shelf","music"]}"#)
    #expect(columns.shown(in: .home) { $0 != .shelf } == [.music])
    #expect(columns.chosen(in: .home) == [.shelf, .music])
}
@Test(arguments: [#"{"home":[]}"#, #"{"home":["weather"]}"#, "{}"])
func homeIsNeverEmpty(json: String) throws {
    #expect(try decode(json).chosen(in: .home) == WideTab.home.defaultColumns)
}
@Test func homeShowsItsDefaultsWhenAllItsColumnsAreOff() throws {
    #expect(try decode(#"{"home":["shelf"]}"#).shown(in: .home) { $0 != .shelf } == WideTab.home.defaultColumns)
}
@Test func theLastHomeColumnStays() throws {
    var columns = try decode(#"{"home":["music"]}"#)
    columns.remove(.music)
    #expect(columns.chosen(in: .home) == [.music])
}
@Test func movesStopAtTheEnds() {
    var columns = WideColumns()
    columns.move(.music, by: -3, in: .home)
    columns.move(.habitsAndFocus, by: 3, in: .home)
    #expect(columns.chosen(in: .home) == WideTab.home.defaultColumns)
    columns.move(.habitsAndFocus, before: .music, in: .home)
    #expect(columns.chosen(in: .home) == [.habitsAndFocus, .music, .clock, .upNext])
}
@Test func onlyColumnsThatAreNotOnHomeCanBeAdded() {
    var columns = WideColumns()
    columns.add(.quran)
    columns.add(.quran)
    #expect(columns.chosen(in: .home).filter { $0 == .quran }.count == 1)
    #expect(!columns.addable.contains(.quran))
    #expect(columns.addable.contains(.shelf))
}
```

- [ ] **Step 2: Run them.** Expected: FAIL. **Step 3: Implement,** storing names as strings so unknown ones survive a save. **Step 4: Run the suite.** Expected: PASS.
- [ ] **Step 5: Commit** "Save the columns the user chooses".

### Task 8: History as a page

**Files:**
- Create: `boringNotch/Sakina/Wide/WideHistoryView.swift`
- Modify: `boringNotch/Sakina/Day/{HistoryView,OverviewView,OverviewClock,DayNotchState}.swift`, `boringNotch/Sakina/Wide/{WidePageView,WideTabView}.swift`

**Interfaces:** Produces `WideHistoryView(services:dayState:onScrollAreaHover:)` and `DayNotchState.showsHistory: Bool` (set by the side icon, cleared by `returnToToday()`).

- [ ] **Step 1: The page.** It opens on yesterday. The arrows stop at the first recorded day and at yesterday; no clock and no "Today" button. When narrow, `HistoryView` is one scrolling list: worship, tasks, focus, habits. The code that finds the first day and loads a day moves out of `OverviewView` so both use it.
- [ ] **Step 2: Not remembered.** Choosing History leaves `dayPage` as it was. Closing the notch returns the column to the remembered page.
- [ ] **Step 3: Render** a full day, an empty day, no history at all, one unreadable part, and the day change at Fajr while it is open, ar and en, at 340 and 480. Then Overview and its history at 640: identical to before.
- [ ] **Step 4: Commit** "Show earlier days in their own column".

### Task 9: Home as a board

**Files:**
- Create: `boringNotch/Sakina/Wide/{WideHomeView,SummaryColumns}.swift`
- Modify: `boringNotch/ContentView.swift`, `boringNotch/components/Notch/NotchHomeView.swift`, `boringNotch/Sakina/Day/OverviewView.swift`, `boringNotch/Sakina/Look/HomeColumnView.swift`, `boringNotch/Sakina/Wide/{WidePageView,WideTabView}.swift`

**Interfaces:** Produces `WideHomeView(albumArtNamespace:)`, `UpNextColumn` and `HabitsAndFocusColumn`.

- [ ] **Step 1: Summaries.** The task, prayer, habit and focus cards of `OverviewView` become usable from both places, with their redraw timer. Up next: next prayer above current task. Habits and focus: circles above the goal. From Home a card changes the tab as well as the page.
- [ ] **Step 2: Home.** Columns from `Defaults[.wideColumns].shown(in: .home)`; the shelf is available when `boringShelf` is on, the clock when `showsClock` or `showCalendar` is. The clock column keeps its calendar button. The last slot remembers `wideHomePage`. The other tabs use the saved order too.
- [ ] **Step 3: Mirror.** While it is open the camera takes the last slot's place, side icons included, and gives it back when it closes.
- [ ] **Step 4: Clipboard on Home** follows Task 5: covered until clicked, covered again on leaving Home. Repeat Task 5's scripted check for Home.
- [ ] **Step 5: Render** Home at 55, 70 and 85% of 1440, 1728 and 1920, ar and en, every island style: nothing playing, a song with a long title, verses, lyrics, calendar, mirror, and the column sets `times,tasks`, `quran,clipboard,shelf` and all pages. Expected: matches the mockup. Then Home at 640: identical to before.
- [ ] **Step 6: Commit** "Let Home show the columns you choose".

### Task 10: Settings

**Files:**
- Create: `boringNotch/Sakina/Wide/{WideNotchSettingsSection,ColumnEditor}.swift`
- Modify: `boringNotch/Sakina/Look/LookSettingsView.swift`, `boringNotch/Localizable.xcstrings`, `README.md`

- [ ] **Step 1: The section** "Open notch" / "النوتش المفتوح", after the island style: switch "Wide size" / "المقاس العريض"; while it is on, slider "Width" / "العرض" (55 to 85, step 5, value in the app's digits) and the columns of each tab. Turning the switch on also sets `opensWide` to true. A new width applies at the next opening.
- [ ] **Step 2: The editor.** Rows can be dragged, and have "Move up" and "Move down" buttons like `ShortcutTilesSection`. Home rows also have "Remove", disabled for the only available row (a row that is off can always go), and an add menu with `addable`. A row in the last slot's side icons says "Shows as an icon at this width" / "تظهر كأيقونة بهذا العرض", computed with `WideLayout` for the screen the notch is on. A feature that is off says "Turned off" / "متوقفة". "Restore the default columns" / "استعادة الأعمدة الافتراضية" sets `WideColumns()`.
- [ ] **Step 3: Check** with VoiceOver labels printed by the harness, and render the page ar and en with the switch off and on. Expected: every action has a name, no text is cut.
- [ ] **Step 4: README:** what the wide size does and how to turn it on.
- [ ] **Step 5: Commit** "Add the wide notch to the Look settings".

### Task 11: Check and open pull request B

- [ ] **Step 1:** Everything in Task 6, Step 1.
- [ ] **Step 2: Measure** Home wide with a long scrolling title, a running focus session and the System column; closed and idle with the option on. Record both in `docs/performance.md`. If Home is over 10%, stop and tell the user before changing what it shows.
- [ ] **Step 3:** Review the whole branch, fix the findings, open the PR, the coordinator merges.
- [ ] **Step 4: The user's trial** on the real notch, both screens: opening and closing by hover, click and swipe; the size button many times; crossing the closed notch to a menu; clicks and a dragged file beside the closed notch, also right after closing; swiping up over a list; Reduce Motion; dragging rows in Settings; Glass over a white window.
