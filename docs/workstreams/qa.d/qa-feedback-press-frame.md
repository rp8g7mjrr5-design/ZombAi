Done: **Main's flake, 2026-12-11** (the client smoke test's feedback check, run 48709165497) (ws/builder/feedback-press-frame)
The press frame now counts as the sample's own frame, so an answer drawn on that frame is held to its own length (capped at 1.5 medians), like answers a frame later already were.

Follow-ups:
- [ ] If the craft window's press frame keeps running well over the median on CI (it was 1.1 to 1.5 medians on four green runs, 2.5 on the red one), find what opening it does on that frame (icons drawn on demand, row rebuilds) and move it off the press frame.
