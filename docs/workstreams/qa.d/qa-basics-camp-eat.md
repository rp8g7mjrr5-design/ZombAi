Done: "The basics run, part 2: cook and eat", its camp-and-meal half (ws/builder/basics-camp-eat)
The basics bot sets down a workbench and a lit campfire after the loot and eats (hunger up); the server's test-only `--hunger-start` makes a fresh bot able to eat.

Follow-ups:
- [ ] **The basics run, part 2b: the hunt and the cook** (the rest of part 2). By day a grazer bolts at 4.5 m, outside a club's reach, so: make a short bow at the camp's bench (plus arrows; scrub for fibre), shoot a grazer from outside its alert ring, then cook (`c2s_place("cook")`) at the fire and eat the cooked meat. Move `cook` from `PENDING` to `STEPS` in `qa_basics_run.gd` and `fun_report.BASICS_*`. *Fun: the first meal you hunted and cooked yourself is tested every run.*
