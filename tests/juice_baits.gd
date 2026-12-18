extends Node3D

# godot --headless --fixed-fps 60 --quit-after 600 tests/juice_baits.tscn
var results: Array[String] = []
var started: Array[Dictionary] = []
var ready_count := 0

func _ready() -> void:
	Sfx.muted = true
	GameState.save_enabled = false
	GameState._setup_fresh_run(true)
	GameState.title_active = false
	GameState.intro_throw_pending = true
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
	main._attempt_park_throw()
	main._attempt_park_throw()
	for tick in 34:
		await get_tree().process_frame
	assert(not GameState.intro_throw_pending and not main._intro_throw_in_flight)
	assert(started.is_empty() and GameState.get_remaining_baits_count()==9)
	for i in IncData.BAITS.size():
		var food: Dictionary = IncData.BAITS[i]
		main._attempt_park_throw()
		assert(started.size()==i+1 and started[i].bait_def.id==food.id)
		assert(GameState.begin_park_throw().is_empty())
		var ctx: Dictionary = started[i]
		assert(ctx.pieces==int(food.size)+int(ctx.tank)+int(ctx.clip))
		assert(main._held_bait.visible)
		var ticks := 0
		while GameState.throw_input_locked:
			await get_tree().process_frame
			ticks += 1
			assert(ticks < 26)
		assert(absf(ticks/60.0 - [.24,.30,.36][int(food.size)-1])<.035)
		assert(GameState.throw_in_flight)
		assert(GameState._settled_mask().count(true)==results.size())
		# SB-01 v1.7: bread keeps its last piece (or a cosmetic half) in the left hand for one beat
		var flying: Array = main._swarm._flying_baits.filter(func(f):return f.ctx.get("throw_id",-1) == ctx.throw_id)
		var held: Array = main._swarm._held_pieces.filter(func(f):return f.ctx.get("throw_id",-1) == ctx.throw_id)
		if food.family=="bread":
			assert(held.size()==1 and main._left_rig.visible and main._left_bait.visible)
			assert(flying.size()==ctx.pieces-(0 if held[0].get("cosmetic",false) else 1))
		else:
			assert(held.is_empty())
		var pieces: Array = (flying+held).filter(func(f):return not f.get("cosmetic",false))
		pieces.sort_custom(func(a,b):return a.index<b.index)
		assert(pieces.size()==ctx.pieces)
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
