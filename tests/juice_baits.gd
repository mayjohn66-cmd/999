extends Node3D

# godot --headless --fixed-fps 60 --quit-after 1800 tests/juice_baits.tscn
var results: Array[String] = []
var started: Array[Dictionary] = []
var ready_count := 0

func _ready() -> void:
	Sfx.muted = true
	Sfx._bgm_player.stop()
	GameState.save_enabled = false
	GameState._setup_fresh_run(true)
	GameState.title_active = true
	GameState.phase = GameState.Phase.PARK_DAY
	# Exercise visual landing callbacks instead of the headless instant fallback.
	GameState.resolve_failsafe_sec = 3.0
	GameState.day_finish_failsafe_sec = 4.0
	GameState.bag_baits.clear()
	for food in IncData.BAITS:
		GameState.bag_baits.append(food.id)
	GameState._reset_day_throw_flags()
	GameState.equipped.top = "top_tank"
	GameState.equipped.acc1 = "acc_clip"
	GameState.equipped.acc2 = "acc_cheese"
	var main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	GameState.bait_throw_started.connect(func(ctx): started.append(ctx))
	GameState.bait_throw_resolved.connect(func(food,_ev): results.append(food.id))
	GameState.day_auto_finish_ready.connect(func(): ready_count += 1)
	for i in 4:
		await get_tree().process_frame
	var white := MeshInstance3D.new()
	main.Bait.apply(white,"bread_white")
	assert(main._prep.half.mesh==white.mesh and not main._prep.other.visible)
	var balance := GameState.money
	main._title.toss(.2)
	var camera: Camera3D = main._camera
	assert(not camera.is_position_in_frustum(main._title.approach))
	assert(not main._title.running)
	var first: Vector3 = main._title.target
	main._title.toss(-.5)
	assert(main._title.target==first)
	for tick in 214:
		await get_tree().process_frame
		if tick==9:
			main.Bait.apply_part(white,"bread_white","Torn")
			assert(main._prep.half.mesh==white.mesh and main._prep.other.visible)
			main.Bait.apply_part(white,"bread_white","Pinch1")
			assert(main._prep.other.mesh==white.mesh)
		if tick==22:
			assert(main._title.bread.visible and main._title.bread.mesh==white.mesh)
			assert(not main._prep.other.visible)
		if tick==100:
			assert(main._title.bird.visible)
	assert(not main._title.bird.visible and GameState.money==balance)
	main.Bait.apply(white,"bread_white")
	assert(main._prep.half.mesh==white.mesh and not main._title.crumb_shadow.visible)
	white.free()
	main._title.toss(-.3)
	assert(main._title.running and not camera.is_position_in_frustum(main._title.approach))
	for tick in 266:
		await get_tree().process_frame
		if tick==120:
			assert(camera.is_position_in_frustum(main._title.bird.position))
	assert(not main._title.bird.visible)
	GameState.title_transitioning = true
	GameState.finish_title_transition()
	await get_tree().process_frame
	await get_tree().process_frame
	for i in main._swarm.flock.count.x:
		assert(not camera.is_position_in_frustum(main._swarm.flock.positions[i]))
	var point := Vector3(0,.19,-2)
	for i in 3:
		main._swarm._spawn_visitor_animal("pigeon_base",point+Vector3.LEFT,"",false,0,point)
		var actor: Dictionary = main._swarm._visitors.back()
		assert(not camera.is_position_in_frustum(actor.start))
		assert(actor.node.get_meta("run_in") == (i==2))
		assert(actor.node.scale == main._title.bird.scale)
		assert(actor.node.get_child(0).scene_file_path == main._title.bird.get_child(0).scene_file_path)
	for tick in 222:
		await get_tree().process_frame
	assert(main._swarm._visitors.is_empty())
	assert(started.is_empty() and GameState.get_remaining_baits_count()==9)
	for i in IncData.BAITS.size():
		var food: Dictionary = IncData.BAITS[i]
		main._attempt_park_throw()
		assert(started.size()==i+1 and started[i].bait_def.id==food.id)
		assert(GameState.begin_park_throw().is_empty())
		var ctx: Dictionary = started[i]
		assert(ctx.pieces==int(food.size)+int(ctx.tank)+int(ctx.clip))
		assert(main._held_bait.visible)
		var prep: float = main.Bait.prep_duration(food.id)
		var ticks := 0
		var before_snap := Quaternion.IDENTITY
		var previous_x := -INF
		while GameState.throw_input_locked:
			await get_tree().process_frame
			ticks += 1
			assert(ticks < 140)
			if ticks == 15 and prep > 0:
				assert(not main._released and main._prep.stage.visible)
			if food.id == "bread_white":
				var rig: Skeleton3D = main._fingers.skeleton
				var wrist := rig.get_bone_pose_rotation(rig.find_bone("Wrist"))
				if ticks == 112:
					assert(main._hand_rig.position.x < -.41)
					before_snap = wrist
					assert(not main._released and main._prep.bits.visible)
				if ticks >= 112:
					assert(main._hand_rig.position.x >= previous_x)
					previous_x = main._hand_rig.position.x
					var in_hand := 0
					for bit in main._prep.bits.get_children():
						in_hand += int(main._prep.bits.visible and bit.visible)
					assert(in_hand+main._next_crumb == 9)
				if ticks == 119:
					assert(main._next_crumb > 1 and main._next_crumb < 8)
				if ticks == 125:
					assert(main._next_crumb == 9 and main._hand_rig.position.x > .51)
					assert(main._released and before_snap.angle_to(wrist)>deg_to_rad(35))
				if ticks in [40,63,86]:
					var n := [40,63,86].find(ticks)+1
					assert(main._prep.torn_count == n and not main._released)
					var visible := 0
					for bit in main._prep.bits.get_children():
						visible += int(bit.visible)
					assert(visible == 3*n)
			elif food.family == "bread":
				assert(main._fingers.skeleton.get_bone_pose_rotation(main._fingers.skeleton.find_bone("Wrist")).is_equal_approx(Quaternion.IDENTITY))
				if ticks == 16:
					assert(absf(main._prep.left.position.y - main._hand_rig.position.y) < .02)
					assert(main._prep.left.position.x < main._hand_rig.position.x)
					for hand in [main._prep.left, main._hand_rig]:
						assert(hand.basis.y.dot(Vector3.UP) > .65)
					assert(main._prep.half.transform.is_equal_approx(main._prep.other.transform))
				if ticks == 27:
					assert(main._prep.half.position.x < main._prep.other.position.x - .1)
			if ticks == int(prep*60)-1 and main.Bait.handful(food.id):
				assert(main._prep.bits.visible and not main._held_bait.visible)
		assert(absf(ticks/60.0 - prep - [.24,.30,.36][int(food.size)-1])<.035)
		assert(GameState.throw_in_flight)
		assert(GameState._settled_mask().count(true)==results.size())
		var pieces: Array = main._swarm._flying_baits.filter(func(f):return f.ctx.get("throw_id",-1) == ctx.throw_id)
		assert(pieces.size()==ctx.pieces)
		assert(not main._prep.stage.visible and not main._prep.bits.visible)
		if main.Bait.handful(food.id) and food.id!="bread_white":
			for j in int(food.size):
				assert(pieces[j].t == pieces[0].t and pieces[j].node.get_child_count()>0)
		if food.id == "bread_white":
			var fan: Array = main._swarm._swept_crumbs.filter(func(f):return f.ctx.get("throw_id",-1) == ctx.throw_id)
			assert(fan.size()==8)
			fan.insert(4,pieces[0])
			for j in range(1,fan.size()):
				assert(fan[j].t < fan[j-1].t)
				assert(fan[j].start.x > fan[j-1].start.x)
				assert(fan[j].end.x > fan[j-1].end.x)
			assert(fan.back().start.x-fan.front().start.x > .85)
			assert(fan.back().end.x-fan.front().end.x > 11)
		if ctx.tank:
			assert(pieces[3].gold)
		if ctx.clip:
			assert(pieces.size()==5 and pieces[4].t<0)
		if food.family=="feed":
			for piece in pieces:
				assert(piece.end.z>4.8 and piece.end.z<6.21)
	for i in 42:
		await get_tree().process_frame
	assert(not GameState.throw_in_flight and ready_count==1)
	for ctx in started:
		GameState.resolve_park_throw(ctx)
	assert(results==GameState.bag_baits)
	assert(GameState.day_finish_pending)
	for i in 228:
		await get_tree().process_frame
	assert(GameState.phase==GameState.Phase.PHONE_MARKET and ready_count==1)
	print("JUICE_BAITS_OK ",results)
	get_tree().quit()
