extends SceneTree

# godot --headless -s tests/juice_fingers.gd
const Hand = preload("res://scripts/finger_rig.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	# Let the autoload release its looping WAV before this short-lived test quits.
	await process_frame
	for player: AudioStreamPlayer in root.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
		player.stream = null
	for side in [1, -1]:
		var rig := Hand.new(side)
		root.add_child(rig.model)
		var skeleton := rig.skeleton
		var tips: Array[int] = []
		var rest: Array[Vector3] = []
		for digit in Hand.NAMES:
			var tip := skeleton.find_bone(digit + "_Tip")
			assert(tip >= 0)
			tips.append(tip)
			rest.append(skeleton.get_bone_global_pose(tip).origin)
		var skin: MeshInstance3D = rig.model.find_children("*", "MeshInstance3D", true, false)[0]
		var data := skin.mesh.surface_get_arrays(0)
		var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
		var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
		var weighted := {}
		for i in range(0, weights.size(), 4):
			var total := 0.0
			for j in 4:
				total += weights[i+j]
				if weights[i+j] > 0.1:
					weighted[skin.skin.get_bind_name(bones[i+j])] = true
			assert(abs(total - 1.0) < 0.001)
		for digit in 5:
			for joint in range(1,4):
				var name := "%s_%d" % [Hand.NAMES[digit], joint]
				assert(weighted.has(name), name)
				rig.set_joint(digit as Hand.Finger, joint, -12.0)
				for i in 5:
					var shift := rest[i].distance_to(skeleton.get_bone_global_pose(tips[i]).origin)
					assert(shift > 0.001 if i == digit else shift < 0.00001, name)
				rig.reset()
				assert(rest[digit].is_equal_approx(skeleton.get_bone_global_pose(tips[digit]).origin))
		rig.model.free()
	print("JUICE_FINGERS_OK  2 hands x 5 digits x 3 joints")
	await create_timer(0.35).timeout
	quit()
