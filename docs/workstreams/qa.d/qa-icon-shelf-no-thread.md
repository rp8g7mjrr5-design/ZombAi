Done (in part): **Main's flakes, 2026-12-10**, the `test_client_item_icons` half (ws/builder/icon-shelf-no-thread)
Not a timing flake: the icon thread stalled for 30 s and then the test process crashed with signal 11 (2 of 3 failures on main today, and once locally). `IconShelf` now draws on the main thread, a pixel row at a time inside 3 ms a frame; no thread left. The bot test's `[client_dodge] 1.79 m off the server` flake is still open.

Follow-ups:
- [ ] The bot test's one-off `[client_dodge] 1.79 m off the server after a dodge settled` (run 48481385835), and bot06906_8 on main at 8045bdc (run 48546234104) getting no answer to any `/gloam` command and a sprinter that "closed at 0.3 m/s" for one bot only: find what that one bot had in common.
- [ ] `RealBody` and `TerrainStream` still build on GDScript threads in the real client (not in headless tests). If players ever report a crash at landing, suspect them the same way; their headless tests never start the threads, so a crash there would only show on a real GPU run.
