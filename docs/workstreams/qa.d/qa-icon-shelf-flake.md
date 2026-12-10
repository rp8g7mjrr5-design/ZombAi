Done: unit test flake, `test_shelf_draws_on_a_thread` ran out of a flat 20 s budget on CI (ws/builder/icon-shelf-flake)
The test waits while the thread makes progress and fails only on a 10 s stall or 180 s overall.
