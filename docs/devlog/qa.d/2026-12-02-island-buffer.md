Item: the island bot flake, "Buffer payload full! Dropping data." (qa backlog, integrator 2026-12-02).

It hit `main` CI on #308 and then PR #310's run (13 copies from `i3n3` on the v3 island). The message is Godot's `PacketBuffer` refusing a write into a WebSocket peer's inbound ring buffer, which is 64 KiB by default. The island phase runs 12 bot processes and 2 servers side by side on a 2-core runner, so a bot misses frames while its server streams island data, and the buffer fills. A real player with a loading hitch could hit the same thing, and a dropped reliable packet is a desync, so the fix is for every client, not just bots.

What changed: `Transport.create_client` gives the WebSocket client a 4 MiB inbound buffer (`WS_CLIENT_INBOUND_BYTES`) and 16384 queued packets. The server keeps Godot's defaults: clients send it small inputs, and the ring buffer is allocated up front, so 4 MiB times 100 players would be waste. Unit test `test_websocket_client_has_room_for_a_stall` in `test_misc.gd`. The checker still fails on the error (never ignore it).

Not done: staggering the island bots' joins further (they already start 0.3 s apart) or polling more often. If the flake comes back with the bigger buffer, look at what the server sends an island bot in its first seconds (likely the whole chunk set at once) and pace it server-side.

PR #310's red run was this flake; I re-ran its failed job rather than touch its diff.
