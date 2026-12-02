extends TestCase


func test_parse_address() -> void:
	check_eq(Transport.parse_address("1.2.3.4:9000", "enet"), ["enet", "1.2.3.4", 9000])
	check_eq(Transport.parse_address("ws://game.example.com:443", "enet"), ["websocket", "game.example.com", 443])
	check_eq(Transport.parse_address("myhost", "enet"), ["enet", "myhost", GameConfig.DEFAULT_PORT])


func test_websocket_client_has_room_for_a_stall() -> void:
	# A bot or player that misses frames while the server streams the island must not overflow
	# its inbound buffer (the island bot flake, 2026-12-02). Port 9 has no server; nothing connects.
	var made := Transport.create_client("websocket", "127.0.0.1", 9)
	var ws: WebSocketMultiplayerPeer = made[0]
	check(ws.inbound_buffer_size >= 1 << 22, "client inbound buffer is at least 4 MiB")
	check(ws.max_queued_packets >= 16384, "client may queue at least 16384 packets")
	ws.close()
	var srv := WebSocketMultiplayerPeer.new()
	check(ws.inbound_buffer_size > srv.inbound_buffer_size, "the server keeps the smaller default")


func test_cli_args() -> void:
	var a := CliArgs.parse(PackedStringArray(["--server", "--port=9", "junk"]))
	check_eq(a.get("server"), true)
	check_eq(a.get("port"), "9")
	check(not a.has("junk"), "positional args ignored")


func test_changelog_top_entry() -> void:
	var text := PatchNotes.load_text()
	var re := RegEx.create_from_string("(?m)^## Week (\\d\\d) — (.+)$")
	var m := re.search(text)
	check(m != null, "CHANGELOG.md starts entries with '## Week NN — Headline'")
	check(PatchNotes.to_bbcode(text).find("[b]") != -1, "renders to bbcode")
