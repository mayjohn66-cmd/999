extends Node3D
## [JUICE] A hand or bag slot must never keep the previous food's texture (soboro with the chips can art).
## godot --headless --fixed-fps 60 tests/juice_bait_swap.tscn
const Bait = preload("res://scripts/bait_visual.gd")
const PrepBait = preload("res://scripts/bait_prep_visual.gd")

func _textures(node: MeshInstance3D) -> Array:
	var out := []
	if node.material_override:
		return out
	for i in node.mesh.get_surface_count():
		var mat := node.get_active_material(i) as BaseMaterial3D
		if mat and mat.albedo_texture:
			out.append(mat.albedo_texture.resource_path.get_file())
	return out

func _ready() -> void:
	Sfx.muted = true
	GameState.save_enabled = false
	GameState.settings_save_enabled = false
	GameState._setup_fresh_run(true)
	GameState.title_active = false
	GameState.phase = GameState.Phase.PARK_DAY
	var main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var bad := {}
	for first in IncData.BAITS:
		for next in IncData.BAITS:
			main._show_food(first)
			main._show_food(next)
			# Both helpers may touch the same node in either order
			var shared := MeshInstance3D.new()
			for order in [[Bait, PrepBait], [PrepBait, Bait]]:
				order[0].apply(shared, first.id)
				order[1].apply(shared, next.id)
				for t in _textures(shared):
					if not t.begins_with(next.id):
						bad["helper %s -> %s" % [first.id, next.id]] = t
			shared.free()
			for t in _textures(main._held_bait):
				if not t.begins_with(next.id):
					bad["hand %s -> %s" % [first.id, next.id]] = t
	# The two helpers must not change each other's materials
	for food in IncData.BAITS:
		var mesh: Mesh = Bait._entry(food.id).parts["Held"]
		if food.family != "feed":
			PrepBait.part_mesh(food.id, "Held")
		var mat := mesh.surface_get_material(0) as BaseMaterial3D
		if mat and mat.albedo_texture and mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			bad["shared material " + food.id] = "unshaded"
	for k in bad:
		print("wrong texture: ", k, " = ", bad[k])
	print("JUICE_BAIT_SWAP_OK" if bad.is_empty() else "JUICE_BAIT_SWAP_FAIL")
	get_tree().quit(0 if bad.is_empty() else 1)
