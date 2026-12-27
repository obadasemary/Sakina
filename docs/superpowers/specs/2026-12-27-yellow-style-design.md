# Sakina: the yellow island style

Date: 2026-12-27. Status: approved by the user on 2026-12-27, who chose it from three drawings.
Mockup: the "Yellow" style in `../mockups/2026-12-27-wide-notch.html` (Normal or Wide size).

## Intent

The user asked for yellow in the Look settings. The open notch gets a fifth style, "Yellow"
(أصفر), beside Night, Morning, Glass and Sky: a strong yellow with dark text.

## Approaches

1. **A bright yellow notch (chosen by the user).** Unmistakably yellow. Works like Morning,
   the other light style.
2. A dark notch with yellow text and marks. Calmer, but close to Night with the Gold color.
3. A pale yellow notch. Easy on the eye, but close to Morning.

## Colors

| Part | Value |
|---|---|
| Background | FFD43B |
| Text, secondary text | 231A00, 5C4700 |
| Card, control | FFE27A, F2BD1D |
| Line | 231A00 at 22% |
| Current item | D3E08A |
| Accent, selected item | 6B3F00, the same at 35% |

## Our calls

- The accent is always the brown of the chosen drawing, so the "Color" setting has no effect
  on the notch in Yellow. Mixed as in Morning, its colors would all turn into similar browns.
  The setting is dimmed while Yellow is chosen, with the note "Yellow has its own color".
- A selected item is a little darker than in the drawing, where F7C93A made a chosen chip
  look switched off beside the others.
- Night stays the default. The closed notch and the camera area stay black. The lock screen
  does not change.

## Done when

- Text reaches 4.5:1 and marks 3:1 on every surface, with every color. Tried on a copy of
  `SakinaKit` on 2026-12-27: the contrast tests pass with these values.
- Every page is readable in yellow, in Arabic and English, and Settings shows five previews
  without cut names.
