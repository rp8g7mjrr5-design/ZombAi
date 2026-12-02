Done: **Flaky: "Buffer payload full! Dropping data." on island bots** (ws/builder/island-buffer)
WebSocket clients (players and bots) get a 4 MiB inbound buffer and 16384 queued packets; the server keeps the defaults.

Follow-ups:
- [ ] If "Buffer payload full" comes back on island bots after ws/builder/island-buffer, pace what the server sends a freshly joined player (chunks over a few ticks, not all at once) instead of growing the buffer again.
