extends Node3D

# godot --headless --fixed-fps 60 --quit-after 2600 tests/juice_baits.tscn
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
	for tick in ceili(main._title.end_at*60)+4:
		await get_tree().process_frame
		if tick==14:
			assert(main._prep.split_count==1 and main._prep.other.visible)
		if tick in [46,64,82]:
			var pinch := [46,64,82].find(tick)
			assert(main._prep.half.mesh==main.Bait.tear_mesh("bread_white","Left",3))
			assert(main._prep.strips[pinch].visible and main._prep.strips[pinch].mesh==main.Bait.tear_mesh("bread_white","Left",pinch))
		if tick==126:

			assert(main._title.released==main.Bait.SLICE_COUNT)
			for piece in main._title.pieces:
				main.Bait.apply_crumb(white,"bread_white",main.Bait.DROP_ORDER[main._title.pieces.find(piece)])
				assert(piece.visible and piece.mesh==white.mesh)
			assert(not main._prep.other.visible)
		if tick==135:
			assert(main._title.bird.visible)
	assert(not main._title.bird.visible and GameState.money==balance)
	assert(results.is_empty() and started.is_empty() and not GameState.day_first_throw_done)
	for piece in main._title.pieces:
		assert(not piece.visible)
	main.Bait.apply(white,"bread_white")
	assert(main._prep.half.mesh==white.mesh and not main._title.crumb_shadow.visible)
	white.free()
	main._title.toss(-.3)
	assert(main._title.running and not camera.is_position_in_frustum(main._title.approach))
	for tick in ceili(main._title.end_at*60)+62:
		await get_tree().process_frame
		if tick==194:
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
	var sequence: Array[String] = []
	for entry in IncData.BAITS:
		for n in (int(entry.size) if entry.family=="bread" else 1):
			sequence.append(entry.id)
	for i in sequence.size():
		var food: Dictionary = IncData.get_bait(sequence[i])
		var idx := GameState.selected_bag_idx
		var used := GameState.bread_used(idx)
		if used>0:
			for wait_frame in 33:
				await get_tree().process_frame
			assert(main._throw.is_empty() and not main._held_bait.visible)
			assert(GameState.bread_used(idx)==used and not GameState.thrown_mask[idx])
			assert(started.size()==i)
		main._attempt_park_throw()
		assert(started.size()==i+1 and started[i].bait_def.id==food.id)
		assert(GameState.begin_park_throw().is_empty())
		var ctx: Dictionary = started[i]
		assert(ctx.portion==used and ctx.bag_idx==idx)
		assert(ctx.pieces==(1 if food.family=="bread" else int(food.size))+int(ctx.tank)+int(ctx.clip))
		assert(GameState.thrown_mask[idx]==(used+1==ctx.portions))
		assert(main._held_bait.visible==(used==0))
		var prep: float = main.Bait.prep_duration(food.id,used)
		var ticks := 0
		var before_snap := Quaternion.IDENTITY
		var previous_x := -INF
		while GameState.throw_input_locked:
			await get_tree().process_frame
			ticks += 1
			assert(ticks < ceili(prep*60)+34)
			if ticks == 15 and prep > 0:
				assert(not main._released and main._prep.stage.visible)
			if food.family == "bread":
				var rig: Skeleton3D = main._fingers.skeleton
				var wrist := rig.get_bone_pose_rotation(rig.find_bone("Wrist"))
				var swing_tick := ticks-roundi(prep*60)
				if used>0 and ticks==roundi(.35*prep*60):
					var rig_p = main._prep
					var node = rig_p.middle if food.size==3 and used==1 else rig_p.other
					assert(rig_p.split_count==0 and node.visible and not rig_p.half.visible)
					var part: String = main.Bait.portion_part(food.size,used)
					assert(node.mesh==main.Bait.tear_mesh(food.id,part,3))
					assert(rig_p.strips[0].visible and rig_p.strips[1].visible and rig_p.strips[2].visible)
					assert(node.transform.is_equal_approx(rig_p.strips[1].transform))
					assert(node.scale.is_equal_approx(rig_p.strips[0].scale))
					assert(rig_p.strips[0].position.x>node.position.x)
				if used==0:
					var p = main._prep
					if ticks==roundi(.24*prep*60):
						assert(p.split_count==1 and p.torn_count==0 and not p.bits.visible)
						assert(p.half.mesh==main.Bait.part_mesh(food.id,"Left" if food.size<3 else "TwoThird"))
						assert(p.other.mesh==main.Bait.part_mesh(food.id,"Right" if food.size<3 else "Chunk"))
					if food.size==3 and ticks==roundi(.37*prep*60):
						assert(p.split_count==2 and p.torn_count==0 and not p.bits.visible)
						assert(p.half.mesh==main.Bait.part_mesh(food.id,"Third"))
						assert(p.middle.visible and p.middle.mesh==main.Bait.part_mesh(food.id,"Mid"))
						assert(p.other.visible and p.other.mesh==main.Bait.part_mesh(food.id,"Chunk"))
					if ticks==roundi(.74*prep*60):
						assert(p.bits.visible and p.half.visible and not p.other.visible and not p.middle.visible)
				if swing_tick == 1:
					assert(main._hand_rig.position.x < -.41)
					before_snap = wrist
					assert(not main._released and main._prep.bits.visible)
				if swing_tick >= 1 and main._elapsed <= main.Bait.SLICE_SWING:
					assert(main._hand_rig.position.x >= previous_x)
					previous_x = main._hand_rig.position.x
					var in_hand := 0
					for bit in main._prep.bits.get_children():
						in_hand += int(main._prep.bits.visible and bit.visible)
					assert(in_hand+main._next_crumb == 9+int(ctx.clip))
				if swing_tick == 8:
					assert(main._next_crumb > 1 and main._next_crumb < 8)
				if swing_tick == 14:
					assert(main._next_crumb == 9 and main._hand_rig.position.x > .51)
					assert(main._released and before_snap.angle_to(wrist)>deg_to_rad(35))
				if food.size==1 and ticks in [62,80,98]:
					var cut := [62,80,98].find(ticks)
					assert(main._prep.strips[cut].visible and main._prep.strips[cut].mesh == main.Bait.tear_mesh(food.id,"Left",cut))
				if food.size==1 and ticks in [69,87,105]:
					var n := [69,87,105].find(ticks)+1
					assert(main._prep.torn_count == n and not main._released)
					var visible := 0
					for bit in main._prep.bits.get_children():
						visible += int(bit.visible)
					assert(visible == 3*n)
			if ticks == int(prep*60)-1 and main.Bait.handful(food.id):
				assert(main._prep.bits.visible and not main._held_bait.visible)
		assert(absf(ticks/60.0 - prep - [.24,.30,.36][int(food.size)-1])<.035)
		assert(GameState.throw_in_flight)
		assert(GameState._settled_mask().count(true)==idx)
		var pieces: Array = main._swarm._flying_baits.filter(func(f):return f.ctx.get("throw_id",-1) == ctx.throw_id)
		assert(pieces.size()==ctx.pieces)
		if food.id=="snack_shrimp":
			assert(main._prep.snacks.filter(func(s):return s.visible).size()==3)
			assert(pieces[0].node.get_child_count()==3 and main._prep.half.visible)
			var bites := 0
			var holding := false
			for frame in 150:
				if main._throw.is_empty():
					break
				await get_tree().process_frame
				if main._prep.bits.visible and not holding:
					bites += 1
					main._attempt_park_throw()
					assert(started.size()==i+1)
				holding = main._prep.bits.visible
			assert(bites==2 and main._throw.is_empty())
		assert(not main._prep.stage.visible and not main._prep.bits.visible)
		if food.id=="feed_kibble":
			for j in int(food.size):
				assert(pieces[j].t == pieces[0].t and pieces[j].node.get_child_count()>0)
		if food.family == "bread":
			var fan: Array = main._swarm._swept_crumbs.filter(func(f):return f.ctx.get("throw_id",-1) == ctx.throw_id)
			assert(fan.size()==8-int(ctx.tank))
			fan.append_array(pieces.slice(0,1+int(ctx.tank)))
			fan.sort_custom(func(a,b): return a.t>b.t)
			for j in fan.size():
				var part := "Crumb%d" % (1+int(main.Bait.DROP_ORDER[j])%3)
				assert(fan[j].node.mesh==main.Bait.part_mesh(food.id,part))
			for j in range(1,fan.size()):
				assert(fan[j].t < fan[j-1].t)
				assert(fan[j].start.x > fan[j-1].start.x)
				assert(fan[j].end.x > fan[j-1].end.x)
			assert(fan.back().start.x-fan.front().start.x > .85)
			assert(fan.back().end.x-fan.front().end.x > 11)
			var bites := 0
			for frame in 216:
				if main._throw.is_empty():
					break
				await get_tree().process_frame
				if main._eating.played>bites:
					bites = main._eating.played
					assert(main._eating.piece.mesh==main._eating.bitten)
					main._attempt_park_throw()
					assert(started.size()==i+1)
			assert(bites==2 and main._throw.is_empty() and not main._prep.stage.visible)
		if ctx.tank:
			assert(pieces.any(func(p): return p.gold and p.index==(1 if food.family=="bread" else 3)))
		if ctx.clip:
			assert(pieces.size()==5 and (pieces[4].t<0 or food.family=="bread"))
		if food.family=="feed":
			for piece in pieces:
				assert(piece.end.z>4.8 and piece.end.z<6.21)
	for i in 42:
		await get_tree().process_frame
	assert(not GameState.throw_in_flight and ready_count==1)
	for ctx in started:
		GameState.resolve_park_throw(ctx)
	assert(results==sequence)
	assert(GameState.day_finish_pending)
	for i in 228:
		await get_tree().process_frame
	assert(GameState.phase==GameState.Phase.PHONE_MARKET and ready_count==1)
	print("JUICE_BAITS_OK ",results)
	get_tree().quit()
