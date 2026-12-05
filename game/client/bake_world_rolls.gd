extends SceneTree
## CI, before exporting the clients: bakes the hash of the island-rolling code into
## `WorldCache.ROLLS_FILE`, so an installed game keeps its island cache across every update
## that leaves that code alone (scripts ship as tokens, so the game can't hash itself).
##   godot --headless --path game -s res://client/bake_world_rolls.gd


func _init() -> void:
	if not WorldCache.bake():
		push_error("WorldCache: could not bake the rolls id")
		quit(1)
		return
	print("WorldCache rolls id: ", FileAccess.get_file_as_string(WorldCache.ROLLS_FILE).strip_edges())
	quit(0)
