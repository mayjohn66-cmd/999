extends Node3D

# godot --headless --fixed-fps 60 --quit-after 6200 tests/juice_baits.tscn
var results: Array[String] = []
var started: Array[Dictionary] = []
var ready_count := 0

func _ready() -> void:
	Sfx.muted = true
	GameState.save_enabled = false
	GameState._setup_fresh_run(true)
	GameState.title_active = false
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
	assert(not GameState.intro_throw_pending)   # ADR-023: 인트로 빵 단계 폐지
	assert(started.is_empty() and GameState.get_remaining_baits_count()==IncData.BAITS.size())
	var sequence: Array[String] = []
	for entry in IncData.BAITS:
		for section in (int(entry.size) if entry.family=="bread" else 1):
			sequence.append(entry.id)
	for i in sequence.size():
		var food: Dictionary = IncData.get_bait(sequence[i])
		main._attempt_park_throw()
		assert(started.size()==i+1 and started[i].bait_def.id==food.id)
		assert(GameState.begin_park_throw().is_empty())
		var ctx: Dictionary = started[i]
		if main._uses_prep(food):
			var frames := 0
			var bites := 0
			var released := false
			while not main._throw.is_empty():
				await get_tree().process_frame
				frames += 1
				assert(frames < 500)
				bites = maxi(bites,main._eating.played)
				released = released or main._released
				if frames == 120:
					main._attempt_park_throw()
					assert(started.size()==i+1)
			assert(released and results.size()==i+1)
			if food.family=="bread":
				assert(bites==2 and ctx.portions==food.size)
			continue
		assert(ctx.pieces==int(food.size)+int(ctx.tank)+int(ctx.clip))
		var pack: bool = main._is_pack(food)
		assert(main._left_bait.visible if (food.family=="bread" or pack) else main._held_bait.visible)
		var ticks := 0
		while GameState.throw_input_locked:
			await get_tree().process_frame
			ticks += 1
			assert(ticks < (40 if pack else 26))
		var lock: float = [.24,.30,.36][int(food.size)-1]
		if pack:
			# SB-02 ①: 개봉(0~.34s) 뒤 한 움큼을 쥐고 휙(.52s)한 뒤에야 풀린다
			assert(main._released and ticks/60.0 > .5 and ticks/60.0 < .6)
			# SB-02 v2.0: 방출 프레임에 왼손 잔여량 스왑 (감자칩 Half · 강냉이 TwoThird)
			assert(main._left_part==str(main.PACKS[food.id].after[0]))
			assert(main._plan.size()==int(food.size))
		else:
			assert(absf(ticks/60.0 - lock)<.035)
		assert(GameState.throw_in_flight)
		assert(GameState._settled_mask().count(true)==ctx.bag_idx)
		# ADR-029 §1.1: 빵은 칸수만큼 클릭 — 첫 클릭엔 0번 조각만 날고 나머지는 왼손에 남는다
		var flying: Array = main._swarm._flying_baits.filter(func(f):return f.ctx.get("throw_id",-1) == ctx.throw_id and not f.get("crumb",false))
		var held: Array = main._swarm._held_pieces.filter(func(f):return f.ctx.get("throw_id",-1) == ctx.throw_id)
		var multi: bool = pack and main._plan.size() > 1
		if multi:
			assert(flying.size()==1 and main._left_rig.visible and main._left_bait.visible)
			assert(held.size()==maxi(1,ctx.pieces-1))
			assert(main._plan.size()==(int(food.size) if pack else ctx.pieces))
			for c in range(1,main._plan.size()):
				var before: int = main._swarm.held_count()
				main._attempt_park_throw()
				assert(started.size()==i+1)   # 새 빵을 꺼내지 않는다
				assert(main._click==c)
				var guard := 0
				while not main._released:
					await get_tree().process_frame
					guard += 1
					assert(guard < 40)
				if pack and c == main._plan.size() - 1:
					assert(main._swarm.held_count()==0)   # 마지막 클릭: 탈탈 털어 남은 것 전부
					assert(main._left_part==str(main.PACKS[food.id].after[c]))
				else:
					assert(main._swarm.held_count()==before-1)
				var w := 0
				while main._elapsed < [.24,.30,.36][int(food.size)-1]:
					await get_tree().process_frame
					w += 1
					assert(w < 40)
			flying = main._swarm._flying_baits.filter(func(f):return f.ctx.get("throw_id",-1) == ctx.throw_id and not f.get("crumb",false))
			held = main._swarm._held_pieces.filter(func(f):return f.ctx.get("throw_id",-1) == ctx.throw_id)
			assert(main._pack_clicks_left()==0)
		else:
			assert(held.is_empty())
		var pieces: Array = (flying+held).filter(func(f):return not f.get("cosmetic",false))
		pieces.sort_custom(func(a,b):return a.index<b.index)
		# 빵은 앞 토막이 이미 착지해 사라졌을 수 있어 위의 클릭별 held 감소로 검증했다
		assert(pieces.size()==ctx.pieces or multi)
		if ctx.tank and not multi:
			assert(pieces[3].gold)
		if ctx.clip and not multi:
			assert(pieces.size()==5 and pieces[4].t<0)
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
