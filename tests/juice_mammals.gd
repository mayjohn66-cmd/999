extends Node

# Godot --headless --fixed-fps 60 --quit-after 300 tests/juice_mammals.tscn
func _ready() -> void:
	Sfx.muted = true
	Sfx._bgm_player.stop()
	GameState.save_enabled = false
	GameState.settings_save_enabled = false
	GameState._setup_fresh_run(true)
	GameState.title_active = false
	var main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var sim: SwarmSim = main._swarm
	sim.residents.sync(["rat_capybara","cat_lucky"])
	var target := Vector3(.1,.16,2.)
	for id in ["cat_base","rat_base","cat_calico","rat_chef","rat_capybara","cat_lucky"]:
		sim._spawn_visitor_animal(id,target+Vector3(.4,0,0),"",false,0.,target)
	assert(sim._visitors.size()==6)
	for frame in 212:
		await get_tree().process_frame
		if frame in [25,105]:
			assert(sim._visitors.size()==6)
			for visitor in sim._visitors:
				var actor: Node3D = visitor.node
				var skeleton: Skeleton3D = actor.find_children("*","Skeleton3D",true,false)[0]
				assert(skeleton.get_bone_count()==17)
				assert(actor.get_meta("skull").bone_idx==skeleton.find_bone("Head"))
				var player: AnimationPlayer = actor.get_meta("mammal")
				assert(player.current_animation==(&"Run" if frame==25 else &"Eat"))
				assert(absf(actor.position.y-.16)<.001)
				if frame==105:
					assert(skeleton.get_bone_pose_rotation(skeleton.find_bone("Head")).x<-.2)
					assert(not actor.get_meta("morsel").visible)
	assert(sim._visitors.is_empty())
	assert(sim.residents.actors.size()==2)
	for actor in sim.residents.actors.values():
		assert(actor.get_meta("mammal").current_animation==&"Idle")
		assert(not actor.has_meta("morsel"))
		var player: AnimationPlayer = actor.get_meta("mammal")
		var pose := &"Loaf" if actor.name == "cat_lucky" else &"Stand"
		for motion in [pose, &"Stretch", &"Groom", &"Shake", pose]:
			sim.residents._rest_motion(actor, 6.)
			assert(player.current_animation == motion)
			player.advance(player.current_animation_length + .1)
			sim.residents._rest_motion(actor, .02)
			assert(player.current_animation == &"Idle")
	print("JUICE_MAMMALS_OK")
	get_tree().quit()
