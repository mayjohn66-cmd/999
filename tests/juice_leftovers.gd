extends Node3D
## [JUICE] No thrown food or hand crumbs may stay in the world after a throw, whatever comes next.
## godot --headless --fixed-fps 60 tests/juice_leftovers.tscn
const Bait = preload("res://scripts/bait_visual.gd")
var main
var ok := true

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

## Every visible mesh using a part of this food, except the hands and the bench bag.
func _left_over(id: String) -> Array:
	var meshes: Array = Bait._entry(id).parts.values()
	var out := []
	for root in [main._camera, main._swarm._fx_parent]:
		for n in root.find_children("*", "MeshInstance3D", true, false):
			if n.is_visible_in_tree() and n.mesh in meshes and not n.is_queued_for_deletion() \
					and not main._hand_rig.is_ancestor_of(n) and not main._left_rig.is_ancestor_of(n) and not main._bench_baits.is_ancestor_of(n):
				out.append(n)
	return out

func _throw_all(bag: Array, wait: int) -> void:
	GameState.phase = GameState.Phase.PARK_DAY
	GameState.phase_changed.emit(GameState.phase)
	GameState.bag_baits.assign(bag)
	GameState._reset_day_throw_flags()
	GameState.state_changed.emit()
	await _frames(20)
	# One click per cell of the first food only
	for c in int(IncData.get_bait(bag[0]).size):
		main._attempt_park_throw()
		var guard := 0
		while (not main._released or c != main._click and main._plan.size() > 1) and guard < 90:
			await get_tree().process_frame
			guard += 1
		if c < int(IncData.get_bait(bag[0]).size) - 1:
			await _frames(30)
	await _frames(wait)

func _ready() -> void:
	Sfx.muted = true
	GameState.save_enabled = false
	GameState.settings_save_enabled = false
	GameState._setup_fresh_run(true)
	GameState.title_active = false
	GameState.phase = GameState.Phase.PARK_DAY
	main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(4)
	for first in ["snack_chips", "snack_shrimp", "snack_popcorn", "bread_white", "bread_baguette"]:
		for next in ["feed_kibble", "bread_white", "snack_shrimp"]:
			await _throw_all([first, next, next], 180)
			var n := _left_over(first).size()
			if first != next and (n > 0 or not main._tear_crumbs.is_empty()):
				ok = false
				print("left over: ", first, " -> ", next, " x", n, " crumbs ", main._tear_crumbs.size())
				if OS.has_environment("OUT"):
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), first, next])
		# Leaving the park while the crumbs are still in the air
		await _throw_all([first, "bread_white", "bread_white"], 3)
		GameState._enter_phone_market()
		await _frames(120)
		if _left_over(first).size() > 0 or not main._tear_crumbs.is_empty():
			ok = false
			print("left over in market: ", first, " x", _left_over(first).size(), " crumbs ", main._tear_crumbs.size())
	print("JUICE_LEFTOVERS_OK" if ok else "JUICE_LEFTOVERS_FAIL")
	get_tree().quit(0 if ok else 1)
