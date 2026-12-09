## gameplay_gathering waits for a borrowed bot (2026-12-09)

In a local run, gameplay_gathering walked bot *_8 off to a pine and typed /gather in the middle of
gameplay_brute's fight. That gave "brute N never raised a slam to dodge", the same three brute
failures CI showed this morning. gathering was the one bot behaviour that ignored the
"wildlife_stalking" borrow. It now waits while the bot is borrowed, and its target timer
restarts when the borrow ends.
