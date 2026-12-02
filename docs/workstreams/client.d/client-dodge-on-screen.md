Done: "Basics 2: the dodge on screen" (ws/builder/dodge-on-screen)
Space dashes on the press (predicted, confirmed by s2c_dodge, eased back if refused) and a dodge motion plays on your body and on everyone in view.

Follow-ups:
- [ ] A short scuff of feet on the turf as a dodge lands (procedural, `sfx.gd`), so the end of the dash is heard as well as the whoosh at its start.
- [ ] If the protocol is bumped for something else: put the server's dash start tick in s2c_dodge so `Prediction.dash_unseen` is exact instead of timed from the answer.
