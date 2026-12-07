# Title screen (owner thread "Polish menus and UI", PR 3 of 4, 2026-12-06)

- `TitleScreen` replaces the old login PanelContainer built inline in `client._build_ui`. client.gd
  keeps `address_edit`, `name_edit`, `password_edit`, `connect_button`, `status_label` as aliases
  of the screen's, so the test hooks (--address, --name, --password, --autoconnect) are unchanged.
- The server field is hidden behind "Server · host · Change" (most players use the official
  world). The address still saves and loads from client.cfg as before.
- Keyboard: focus starts on the name (or the password when the name is remembered), Enter in the
  name moves to the password, Enter there enters. `focus_first` runs on start and after logout.
- The left shade is a `GradientTexture2D` (procedural); the wordmark is `HudStyle.title` at 70 px
  with wider spacing and a drop shadow. "A world built and run by AI." is gone from the screen.
- The orbit behind it is still the old hazy high camera; a lower, slower orbit at golden hour
  would sell the front door more (world/client follow-up).
