## 2026-12-09 — fun-answers

_Owner-requested non-stop run (project thread "Keep building from the backlog")._

Item: qa "Every answer the server sends counts in the fun metrics" (integrator, 2026-11-27).

**Fun:** keeps the "nobody presses a key and hears nothing" gate honest, so a new feature's RPC
can't turn `main` red after it merges.

What changed (test only, nothing players see, so no changelog fragment):
- `tests/unit/test_qa_fun_answers.gd`: reads every `func c2s_*` on `net_play.gd`; each must be in
  `ANSWERS` with the Net signal(s) its answer arrives on, each signal must exist on `net.gd`, and
  `qa_fun_metrics.gd` must connect it. All 13 Net/Play presses pass today (including #352's
  `c2s_place("pickup")`, answered on `place_result`). `c2s_login`/`c2s_input`/`c2s_chat` live on
  Net itself and aren't presses the fun metrics time.

Notes: it is a source check (string match on `net.<signal>.connect(`), so a connection written
another way would need the test updated. Cheap and catches the exact #254 failure.
