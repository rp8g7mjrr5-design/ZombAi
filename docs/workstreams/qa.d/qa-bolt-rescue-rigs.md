Done: keep `main` green: `gameplay_bolt` and `gameplay_rescue` false alarms on defef60 (ws/builder/bolt-rescue-rigs)
The bolt check reads how many packmates were still standing; the rescue check swings only with time left and tells apart a walker another blow already turned.

Follow-ups:
- [ ] If `gameplay_rescue` fails again, read its new "before the blow" detail; if `meddled` is often non-zero, find which *_7 behaviour swings while `wildlife_stalking` is held.
