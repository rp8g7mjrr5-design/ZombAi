# Window tidy and keyboard start (owner thread "Polish menus and UI", PR 4 of 4, 2026-12-06)

- `ControlsOverlay`: two columns (`columns_for` puts whole sections in the shorter column, in
  order), 860 px wide, margins 22/18 so no row touches the stitching. It was taller than a 720 p
  screen before.
- `MapWindow`: the title goes through `HudStyle.title_case` (it set its text after `title()`,
  so it lost the capitals) and sits 8 px in from the rim.
- `CraftWindow.open` focuses the first enabled Craft button (else Close): arrows walk the list,
  Enter crafts, E and Esc still close.

Not done, on purpose: merging the pack's craft column and the workbench window into one list.
They already share `CraftWindow.row()`, so they never disagree; only the row layout differs, and
the workbench window is covered by the bot test and the feedback smoke check. Worth doing as its
own change: one `RecipeRow` control used by both.
