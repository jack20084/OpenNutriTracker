# Home penguin

Settings → Display → "Penguin instead of calorie ring" swaps the calorie
ring on Home for an animated penguin. The ring stays the default. The
choice is stored per device (`ConfigDBO.showHomeMascot`, app box only).

The penguin is drawn in code (`CustomPainter`), so there are no image
assets and no licences to track.

## How a scene is chosen

`lib/features/home/presentation/widgets/mascot/`

| File | Role |
| ---- | ---- |
| `mascot_context.dart` | The facts rules may read: time, calorie progress, which meals are logged |
| `mascot_look.dart` | What is drawn: mood, accessories, the prop in hand, effects, bubble text |
| `mascot_rules.dart` | The rules, run in list order; a later rule wins |
| `penguin_painter.dart` | Draws a look; every motion is a function of one 4-second loop |
| `penguin_mascot.dart` | The widget: resolves the look, re-checks the clock each minute, speech bubble |

Current rules, in order:

1. **Mood from the ring** – hungry below 90 % of the goal, full from 90 %,
   stuffed from 110 %.
2. **Winter daytime** (Dec–Feb, 07:00–17:59) – beanie, scarf, snowfall.
3. **Winter evening** (Dec–Feb, from 18:00) – scarf and a cup of tea.
4. **Missed breakfast** (from 11:00 with no breakfast, lunch or dinner
   logged) – rumbling stomach and a begging sign.

## Adding an animation

1. Add a value to `MascotAccessory`, `MascotProp`, `MascotEffect` or
   `MascotMessage` in `mascot_look.dart`.
2. Draw it in `PenguinPainter.paint`.
3. Write a `MascotRule` and add it to `defaultMascotRules`.
4. If the rule needs a new fact, add it to `MascotContext` and fill it in
   `DashboardWidget._buildMascot`.
5. Add a case to `mascot_rules_test.dart`.
