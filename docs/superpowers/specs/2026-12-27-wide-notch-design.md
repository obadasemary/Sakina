# Sakina: the wide notch

Date: 2026-12-27. Status: approved by the user on 2026-12-27.
Parent design: `2026-12-22-sakina-design.md`. Mockup:
`../mockups/2026-12-27-wide-notch.html` (live: tab, width, screen, style, language and
columns can be changed). First sketch of the three directions:
`../mockups/2026-12-27-wide-notch-directions.html`.

## Intent and why

The open notch is 640 x 190 points on every screen, 37% of the width of the user's
MacBook. Each tab shows one page and keeps the others behind side icons. The user asked
for an option that opens the notch at most of the screen's width, about 70%, "so that
things are spread out in it".

## Goals

- See two to four pages of a tab at once, without clicking side icons.
- Home becomes a board the user puts together.
- The normal size stays, and looks and behaves as it does today.
- Going between the two sizes takes one click.

## Non-goals

- A taller notch, a different width for each screen, or free resizing by dragging.
- Any change to the closed notch, the alerts or the lock screen.
- Choosing columns for the normal size.
- New pages or new data. YouTube stays postponed.

## Anti-goals

- One row stretched across 1200 points with nothing in it.
- A wide notch that opens over a menu the user was heading to.
- Clipboard items shown by a hover.

## Decided by the user (2026-12-27)

- Tabs stay, and each tab spreads its pages side by side.
- A setting for the usual size, and a button in the open notch that changes it.
- The width is a slider from 55% to 85% that starts at 70%, one value for all screens.
- The height stays 190.
- The user chooses the columns. Home takes any column from any tab; the other tabs only
  reorder their own pages.
- Three narrower columns at 70% on the MacBook, not two at today's page size, knowing that
  some lists scroll sooner (seen in the mockup with real content).
- In the wide size a hover waits a little longer before it opens. A click opens at once.

## Approaches

**What fills the width**
1. **Each tab spreads its pages (chosen).** More on show with nothing new to learn. Each
   page has to work in a narrow column.
2. One dashboard without tabs. Everything at a glance, but each part is a small summary.
3. The same page with more air. Quickest, but short pages look empty.

**How the pages are built**
1. **The existing page views inside columns (our pick).** One view for each page, which
   adapts to the width it is given. A fix or a new feature reaches both sizes.
2. Separate views for the wide size. Free to look different, but every page is then
   written, translated and tested twice.

## Size

- The wide width is the chosen share of the screen the notch is on. It is never less
  than two pages with side icons need, 822 points, so on a small screen the low end
  of the slider has no further effect. At 70%: 1210 on the MacBook (1728), 1344 on the
  Dell (1920). A change of screen or resolution applies to the next opening.
- The slider moves in steps of 5%.
- "Wide size" is a switch in Settings, off by default. While it is off there is no size
  button and nothing in the notch changes. Turning it on goes to the wide size and shows
  the button.
- The size button sits beside the camera, on the side of the settings icon, at the same
  place in both sizes. At the outer edge it would leave the pointer outside the notch
  after narrowing, and the notch would close. An alert in the header covers it, as it
  covers the other icons there.
- The size last chosen with the button is the one the notch opens at, also after a
  restart.

## Columns

- A page or the music player needs 340 points, the clock 229 and each summary 220, with
  28 between columns. The side icons in the last column need 42 more.
- Columns fill in the user's order until the next one does not fit. The pages left over
  become side icons in the last column, which then switches between them. If everything
  fits there are no icons. The columns share the width that is left; the clock keeps its
  own, and music takes a third more than the others.
- The last column opens on the page last used in that tab, or on its first page if that
  one is already a column. Prayer, Today and Tools have a setting for this now, shared by
  both sizes; Home gets a new one. History is not remembered: closing the notch returns to
  today, as it does now. With Overview as the remembered page, Today's last column opens
  on Habits. Links that open a page, such as the prayer card, need no change.
- Columns are separated by a thin line, with their titles on one level.
- In Arabic the first column is on the right.
- Tabs show their names beside their icons when there is room for all of them.

| Tab | Columns, in the default order | At 70% on the MacBook |
|---|---|---|
| Home | Music, Clock, Up next, Habits and focus | All four |
| Prayer | Times, My day, Adhkar, Tasbeeh, Quran | Two, then a third with three icons |
| Today | Tasks, Focus, Habits, History | Two, then a third with two icons |
| Tools | Clipboard, System, Shortcuts | All three |
| Shelf | As today, with more files in view | |

- **Up next** is the next prayer and the current task; **Habits and focus** is today's
  circles and the goal. Both are the cards of today's Overview.
- **History** takes Overview's place in the wide size, because Overview's other cards
  are already on show. It opens on yesterday, and its arrows go through earlier days.
- **Clock** shows the calendar instead when the user has turned that on, with the button
  that switches between them, as on Home now.
- The camera mirror takes the place of Home's last column while it is open.

## Pages in a narrow column

A column at 70% on the MacBook is about 350 points; a page has 534 today. Below 480 a page
takes its narrow form. Nothing is removed, and text keeps its size.

| Page | Narrow form | Compared with today |
|---|---|---|
| Times, Tasks, Habits | Same | Nothing scrolls sooner; long names are cut sooner |
| My day | Same | More of the sunnah and extra worship is below the two visible lines |
| Adhkar, Tasbeeh, a playing surah | Same | Long texts scroll sooner |
| Stations | Two in a row | Four in view, six today |
| Surahs | Reciter above surah, play beside both | |
| Focus | Modes and buttons above the ring, goal above the week. In Timer, the usual lengths become a menu beside minus and plus | |
| Clipboard | One in a row | About three in view, six today |
| System | Two by two, number beside the title | |
| Shortcuts | Three in a row | Six in view, eight today; the rest scroll |
| History | One list that scrolls | |

## Choosing columns

In Settings, Look, a section "Open notch": the "Wide size" switch, then, while it is on,
the width slider and the columns of each tab. A row can be dragged, or moved with buttons that VoiceOver and the
keyboard reach. On Home rows can also be added and removed, and at least one stays. A row
that only fits as an icon at the current width says so. "Restore the default columns"
undoes everything.

If a column's feature is turned off, such as the shelf, Home leaves it out and keeps its
place for when it returns. Pages added by a later version appear at the end of their own
tab, and are not added to Home.

## Opening and closing

- A hover in the wide size waits 0.3 seconds longer than the user's own hover delay
  (0.3 by default, so 0.6). Click, swipe and dropping a file work as today.
- Dragging a file near the top of the screen keeps today's 640-point area, in both places
  that watch for it: the drag detector and the closed window's own drop area. A wide one
  would open the notch when a file is dragged to a browser tab.
- It closes as today: the pointer leaves, or a swipe up.
- While open it covers app menus and menu bar icons across its width. This is the cost
  of the size, and the size button is the way out.
- The width animates with today's opening spring. With Reduce Motion there is no
  growing, only a fade, as today.

## Privacy

The clipboard column stays covered until it is clicked, in Tools and on Home, and is
covered again when the notch closes, when the tab changes or when the Mac locks. In the
normal size today's rules stay.

## Performance

Limits are those of `docs/performance.md`: under 10% of one core and 200 MB while open.
A page works only while it is on show, so System measures while its column is visible.
Worst cases to measure: Home with a long scrolling title beside a running focus session
and the System column, and Prayer with the radio on. The closed notch must cost what it
costs now.

## How it is built

- `SakinaKit` gets the rules, with tests: width for a screen, how many columns fit, which
  pages become icons, and a saved order that survives unknown and new pages.
- The app side goes in `boringNotch/Sakina/Wide/`.
- `openNotchSize` and `windowSize` in `sizing/matters.swift` are constants today. They
  become values for a screen. Users: `ContentView`, `BoringViewModel.open()`, and the
  window in `boringNotchApp`. The window stays 640 wide while the notch is closed or in
  the normal size. It grows just before the notch opens or turns wide, and shrinks after the
  notch has closed or narrowed. (Changed while planning: a wide window behind the closed
  notch could catch files being dragged to a browser tab.) The drag detector and
  `ContentView`'s drop area, which fills the closed window, therefore keep 640. The task entry window reads only
  the height, and the lock screen has its own size.
- "The pointer is over something that scrolls" is one flag for the whole notch. With
  several scrolling columns it has to be kept for each column, or a swipe up closes the
  notch while a list scrolls.
- Suggested parts, each its own PR: (1) sizes, setting, button and hover delay, together
  with Prayer, Today and Tools in columns; (2) free Home, History and the column editor.
  The option is not shown until every tab has its wide form.

## Our calls (accepted with the design)

- History replaces Overview in the wide size.
- The size button sits beside the camera, not at the edge.
- The narrow form of each page, as in the table above.
- 0.3 seconds of extra waiting, fixed, with no setting of its own.
- Dragging files keeps the 640-point area.
- Existing page views are reused, with a narrow form where the table says so.
- Off by default, with no size button until it is turned on.
- A smallest width of 822 points, so that two pages always fit.

## Done when

- Every tab matches the mockup at 55%, 70% and 85% on 1440, 1728 and 1920 points, in Arabic and
  English and in every island style, with no cut text or overlap.
- With the option off, the open notch looks and measures the same as before.
- Clicking the size button many times in a row never closes the notch.
- Clicks and dragged files beside the closed notch reach what is under them, also right after
  the wide notch closes.
- Moving the pointer across the closed notch to a menu does not open it.
- The performance limits hold.

## Left to the builder

Type names, view structure, exact spacing, the button's icon and tooltip, and wording.
