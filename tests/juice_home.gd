extends Node3D
## godot --headless --fixed-fps 60 --quit-after 540 tests/juice_home.tscn
func _ready() -> void:
	Sfx.muted = true
	GameState.save_enabled = false
	GameState._setup_fresh_run(true)
	GameState.title_active = false
	GameState.intro_throw_pending = false
	var main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	for count in [2,0,5]:
		GameState.pending_parcels.clear()
		for k in count: GameState.pending_parcels.append({"kind":"bait","id":"bread_white","label":"bread"})
		GameState.phase = GameState.Phase.HOME_PREP
		GameState.home_use_hallway_cutscene = true
		GameState.phase_changed.emit(GameState.phase)
		main._hud.visible = false
		# The plaza's ground plane must not cover the stairwell and the wood floor
		assert(not main.get_node("MapoVistaDiorama").visible)
		for i in 170:
			if i == 9:
				assert(main._focused_target_id == "hall_door")
				main._trigger_home_interaction()
			await get_tree().process_frame
		assert(main._home_entered_room and not GameState.home_input_locked)
		assert(main._home_refs.door_hinge.rotation.y == 0)
		assert(main._home_refs.desk_parcels.filter(func(n):return n.visible).size()==count)
		print("ENTRY_OK ",count)
		for key in main._home_refs.targets:
			if key=="hall_door" or (key=="room_parcel" and count==0): continue
			main._camera.position=Vector3(0,1.68,80)
			main._camera.look_at(main._home_refs.targets[key])
			main._update_home_focus_target()
			assert(main._focused_target_id==key,key)
		print("FOCUS_OK")
	GameState.phase = GameState.Phase.PARK_DAY
	GameState.phase_changed.emit(GameState.phase)
	assert(main.get_node("MapoVistaDiorama").visible)
	# A run saved at home still shows the plaza behind the title
	GameState.title_active = true
	GameState.phase = GameState.Phase.HOME_PREP
	GameState.phase_changed.emit(GameState.phase)
	assert(main.get_node("MapoVistaDiorama").visible)
	print("PLAZA_VISIBILITY_OK")
	get_tree().quit()
