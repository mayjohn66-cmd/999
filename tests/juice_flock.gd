extends Node

# Godot --fixed-fps 60 --quit-after 1400 tests/juice_flock.tscn
# Pass -- --capture for optional visual checks in the isolated user:// directory.
var flock
var capture := false
var main
var start: int

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _shot(label: String) -> void:
	if capture:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://flock-"+label+".png")

func _distance(points: PackedVector3Array, n: int, gap: float) -> int:
	var overlaps := 0
	for i in n:
		for j in range(i):
			if points[i].distance_squared_to(points[j])<gap*gap:
				overlaps += 1
	return overlaps

func _check_counts(expected: Vector3i) -> void:
	assert(flock.count==expected)
	assert(flock.ground.multimesh.visible_instance_count==expected.x)
	assert(flock.roof.multimesh.visible_instance_count==expected.y)
	assert(flock.sky.multimesh.visible_instance_count==expected.z)

func _ready() -> void:
	capture = OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless"
	Sfx.muted = true
	Sfx._bgm_player.stop()
	GameState.save_enabled = false
	GameState._setup_fresh_run(true)
	GameState.title_active = false
	main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	flock = main._swarm.flock
	GameState.settings_save_enabled = false
	GameState.set_setting("swarm_density",2)
	await _frames(5)
	_check_counts(Vector3i(10,0,0))
	assert(_distance(flock._seats,600,.349)==0)
	var flyers := 0
	for i in 10:
		if flock._arrival[i]==flock.FLY:
			flyers += 1
		assert(not main._camera.is_position_in_frustum(flock.positions[i]))
	assert(flyers>=6 and flyers<=7)
	for i in 5:
		assert(flock.population(mini(i*2+1,8),IncData.DEADLINES[mini(i*2+1,8)].target)==flock.SIZES[i])
		flock.preview(i+1)
		_check_counts(flock.SIZES[i])
		await _frames(8)
		await _shot("stage%d"%(i+1))
	assert(GameState.get_total_army()==0 and GameState.deadline_idx==0)
	var total := 0
	start = Time.get_ticks_usec()
	for frame in 120:
		await get_tree().process_frame
		total += flock._spacing.last_usec
	print("Idle frame µs: ",(Time.get_ticks_usec()-start)/120," spacing µs: ",total/120)
	print("Idle pairs <0.35: ",_distance(flock.positions,1200,.35))
	await _shot("idle")
	flock.attract(Vector3(.3,.16,-2.1),[])
	for delay in flock._delay:
		assert(delay>=.0499 and delay<=.3501)
	await _frames(70)
	await _shot("wave")
	var pairs := _distance(flock.positions,1200,.35)
	print("Feeding pairs <0.35: ",pairs)
	assert(pairs==0)
	await _frames(50)
	print("Settled pairs <0.35: ",_distance(flock.positions,1200,.35))
	# Previously the middle tiers compressed the same number of rows into
	# too little space. Test a full hand of bread in addition to a single bait.
	var center := Vector3(.3,.16,-2.1)
	var fan: Array[Vector3] = []
	for offset in SwarmSim.SLICE_FAN:
		fan.append(center+offset)
	for stage in [2,3,5]:
		flock.preview(stage)
		flock.attract(center,fan)
		await _frames(70)
		assert(_distance(flock.positions,flock.count.x,.35)==0)
	for quality in 3:
		main._hud._density_segs[quality].pressed.emit()
		assert(GameState.get_setting("swarm_density")==quality)
		assert(main._hud._density_segs[quality].button_pressed and main._hud._density_segs[quality].text.contains(GameState.SWARM_DENSITY_NAMES[quality]))
		flock.preview(5)
		_check_counts(Vector3i(600,300,400)+Vector3i(300,150,200)*quality)
	flock.preview(0)
	_check_counts(Vector3i(10,0,0))
	GameState.deadline_idx = 8
	GameState.army_counts.pigeon_base = 999999999.
	GameState.state_changed.emit()
	await _frames(2)
	_check_counts(Vector3i(1200,600,800))
	await _frames(105)
	await _shot("arrive")
	await _frames(220)
	await _shot("arrived")
	var landed := _distance(flock.positions,1200,.35)
	print("After entry pairs <0.35: ",landed)
	assert(landed==0)
	GameState._start_protest_showdown()
	await _frames(30)
	assert(main._hud.march_playing and not main._hud._protest_panel.visible)
	await _shot("lift")
	await _frames(45)
	await _shot("charge")
	await _frames(76)
	await _shot("surround")
	await _frames(78)
	assert(main._hud._protest_panel.visible and not main._hud.march_playing)
	await _shot("result")
	assert(main._hud._protest_panel.cta.text.contains("취임"))
	assert(not main._stinger.visible, "headless skips the stinger")
	# ADR-041 v12: 날짜 칩은 공원에만(시위는 마감 배지 + 군단 수), 위치·영문은 세 곳 모두, 마켓·귀갓길·엔딩은 전환 없음
	assert(StingerTransition.stop_for(GameState.Phase.PARK_DAY).slice(0,3)==["DAY %d"%GameState.total_day,"구포구청 광장","GUPO PLAZA"])
	for p in [GameState.Phase.HOME_PREP,GameState.Phase.PROTEST]:
		var stop := StingerTransition.stop_for(p)
		var rally: bool = p==GameState.Phase.PROTEST
		assert(stop[0]==("%d차 마감 · D-DAY"%int(GameState.get_deadline_def().num) if rally else "") and stop[1]!="" and stop[2]!="")
		main._stinger._fill(stop)
		assert(main._stinger._rally==rally and main._stinger._iris.visible==rally and main._stinger._left.visible!=rally and main._stinger._tally.visible==rally)
		assert(main._stinger._chip.visible==rally and main._stinger._place.visible!=main._stinger._lettering.visible)
	assert(StingerTransition.stop_for(GameState.Phase.PHONE_MARKET).is_empty() and StingerTransition.stop_for(GameState.Phase.EVENT).is_empty() and StingerTransition.stop_for(GameState.Phase.VICTORY).is_empty())
	# ADR-041 결산 카드: 종족 합계 = 군단 전체 · 규모별 한 줄 · 9자리도 칸 안
	var card: ResultCard = main._hud._protest_panel
	var kinds := ResultCard.count_kinds(GameState.army_counts)
	assert(is_equal_approx(kinds[0]+kinds[1]+kinds[2]+kinds[3],GameState.get_total_army()))
	assert(is_equal_approx(ResultCard.count_kinds({"pigeon_emperor":3.,"rat_base":2.})[3],5.))
	var said := [99.,100.,2999.,49999.,50000.].map(ResultCard.joke_for)
	assert(said[0]!=said[1] and said[1]!=said[2] and said[2]!=said[3] and said[3]!=said[4])
	card.fill(true,"",999999999.,"",[["","",Color.WHITE],["","",Color.WHITE]],"도장으로 강해져서 다시 도전!",120)
	assert(card.number.text=="999,999,999" and card.number.size.x<=ResultCard.NUMBER_ROOM+2)
	main._hud._protest_panel.cta.pressed.emit()
	await _frames(5)
	assert(GameState.phase==GameState.Phase.VICTORY)
	print("JUICE_FLOCK_OK")
	get_tree().quit()
