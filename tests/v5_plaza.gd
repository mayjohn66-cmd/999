extends SceneTree
## 광장 놀이 시험 (v7). 장면을 진짜로 켜고 걷고, 던지고, 줍고, 휘파람을 불고, 저녁을 맞고, 엔딩까지 본다.
##   HOME=$(mktemp -d) godot --headless --fixed-fps 60 --path . -s res://tests/v5_plaza.gd -- walk
## 갈래: walk flock colors first throw bread snack spec_walk spec_throw coins helpers feeders switch day tools charge ultimate talk mods neighbors friends whistle sky toast looks street phone title ending skip load
## 한꺼번에: bash tests/run_v5.sh   (마지막 줄이 V5_PLAZA_OK면 통과)

const Ground = preload("res://scripts/plaza_ground.gd")
const Cast = preload("res://scripts/companion_cast.gd")
const FPS := 60.0

var GS: Node
var m: Node3D
var part := ""
var _checks := 0
var _fails := 0

func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("FAIL: ", label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	part = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "walk"
	await process_frame
	GS = root.get_node("GameState")
	GS.settings_save_enabled = false
	GS.save_enabled = part in ["title","day","ending","skip","load"]
	GS.title_transition_failsafe_sec = 8.      # 화면 없이 돌려도 연출이 정산하는지 본다
	GS.throw_failsafe_sec = 5.
	seed(11)
	if part not in ["toast","switch","day"]:
		process_frame.connect(_greet)
	await call("_part_"+part)
	print("%s: %d개 확인, %d개 실패" % [part,_checks,_fails])
	print("V5_PLAZA_OK" if _fails==0 else "V5_PLAZA_FAIL")
	quit(0 if _fails==0 else 1)

# ---------------------------------------------------------------------------
# 도구
# ---------------------------------------------------------------------------
func _seconds(t: float) -> void:
	for i in ceili(t*FPS):
		await process_frame

## 새 손님을 소개하는 동안에는 광장이 멈춘다. 시험은 중간부터 시작해 수십 명이 한꺼번에 오므로,
## 소개를 살피는 갈래(toast, switch)가 아니면 바로 넘긴다.
func _greet() -> void:
	if is_instance_valid(m) and m.is_inside_tree() and (m.hud.toast.holding() or m.hud.toast.waiting()>0):
		m.hud.toast.clear()

## 조건이 될 때까지 기다린다. 걸린 시간(초)을 돌려주고, 끝내 안 되면 -1.
func _until(ready: Callable, most: float) -> float:
	for i in ceili(most*FPS):
		if ready.call():
			return i/FPS
		await process_frame
	return -1.

## 동물 모델을 다 읽을 때까지 진짜 시간으로 기다린다. 이 시험의 1초는 순식간이라 게임 시간으로는 셀 수 없다.
func _until_read(done: Callable) -> bool:
	var began := Time.get_ticks_msec()
	while not done.call():
		if Time.get_ticks_msec()-began>30000:
			return false
		await process_frame
	return true

## warm: 타이틀 화면에서 동물 모델을 다 읽고 들어간다. 끄면 읽는 도중에 바로 들어간다.
## prepare가 정해 둔 것(산 것, 와 있는 동료, 오늘 모은 비둘기)을 가지고 첫 아침의 광장에 선다. 시험하는 동안 해는 지지 않는다.
func _open(prepare := Callable(), settle := .95, warm := true) -> void:
	m = load("res://scenes/main.tscn").instantiate()
	m.bot = true
	root.add_child(m)
	await process_frame
	if warm:
		# 게임과 같은 차례로: 빵 모양을 다 만든 뒤에 동물을 읽는다. 겹치면 화면 없이 도는 엔진이 가끔 부딪힌다
		while load("res://scripts/swarm_sim.gd").warm():
			pass
		await _until_read(func() -> bool: return Cast.STAND_INS.keys().all(func(id: String) -> bool: return Cast.ready(id)))
	GS._rng.seed = 11
	GS.reset_run()
	if prepare.is_valid():
		prepare.call()
	var crowd: int = GS.pigeons
	GS.title_active = false
	GS.title_transitioning = false
	GS.title_dismissed.emit()
	GS.day_seconds = 1e6
	GS.day_left = 1e6
	if crowd>0:                    # 아침의 광장은 비어 있다. 그동안 모은 만큼을 세워 둔다
		GS.pigeons = crowd
		m.swarm.flock.settle(Vector3(0,0,1.2))
	await _seconds(settle)

## 오늘 total마리를 모은 광장. 그만큼 모아 본 사람이다.
func _flock(total: int) -> void:
	GS.pigeons = total
	GS.best = total
	GS.stage = 0
	while GS.stage<9 and total>=IncData.MILESTONES[GS.stage].at:
		GS.stage += 1

## 광장을 지금 값으로 다시 세운다: 동료와 살포기가 제자리에 서고, 바닥의 동전은 치운다.
func _again() -> void:
	m.looks.settle()
	m._reset_plaza(false)
	m.hud.snap()

## 하루를 마치고 저녁의 구구마켓을 연다 (evening._to_market의 차례 그대로).
func _evening_phone() -> void:
	GS.day_on = false
	m.rest_plaza()
	m.evening.phase = m.evening.MARKET
	m.evening._rest()
	m.hud.open_phone()

## 저녁을 건너뛰고 다음 날 아침을 연다 (evening._morning의 차례 그대로).
func _next_morning() -> void:
	GS.day_on = false
	GS.day += 1
	m.evening.clear()
	m.hud.put_phone_away()
	m.hud.still()
	m.open_plaza()
	GS.start_day()
	GS.day_seconds = 1e6
	GS.day_left = 1e6
	m.hud.snap()

## 해가 져서 시장님에게 쫓겨나고, 정산지의 숫자가 다 올라갈 때까지 본다. 이제 누르면 넘어간다.
func _to_book() -> void:
	GS.day_left = .03
	await _until(func() -> bool: return m.evening.phase==m.evening.PAGE,4.)
	await _until(func() -> bool: return m.evening.page.settled(),8.)

## [광장 나가기]를 누르고 셔터 너머의 아침까지 간다. 그날의 해는 지지 않는다.
func _leave_market() -> void:
	m.hud._exit.pressed.emit()
	await _until(func() -> bool: return not m.evening.on() and not m.evening.holds() and m.can_act(),6.)
	GS.day_seconds = 1e6
	GS.day_left = 1e6

## 살포기 앞에 서서 바라본다. E로 켤 수 있게 겨누어지면 true.
func _face(id: String) -> bool:
	var slot: Dictionary = m.feeders.SLOTS[id]
	_stand(Ground.nearest(slot.at+Vector3(1.1,0,1.7),.32),slot.at+Vector3.UP*float(m.feeders.rows[id].def.tall)*.55)
	return await _until(func() -> bool: return m._aim.get("key","")=="E",1.)>=0.

## 먹이를 사서 손에 든다.
func _hold(id: String) -> void:
	GS.baits[id] = true
	GS.equip_bait(id)

## p에 서서 q를 바라본다.
func _stand(p: Vector3, q: Vector3) -> void:
	m.player.at = Vector3(p.x,Ground.height(p.x,p.z),p.z)
	m.player.velocity = Vector3.ZERO
	m.player.floor_y = m.player.at.y
	var d: Vector3 = q-(m.player.at+Vector3.UP*m.player.EYE)
	m.player.yaw = atan2(-d.x,-d.z)
	m.player.pitch = clampf(atan2(d.y,Vector2(d.x,d.z).length()),-1.25,1.1)

## at에서 from만큼 떨어져 섰다가 곧장 걸어 들어간다. 가장 가까이 다가간 거리를 돌려준다.
func _charge(at: Vector3, from: Vector3) -> float:
	_stand(Ground.nearest(at+from,.32),at+Vector3.UP*1.5)
	m.bot_way = Vector2.UP
	var least := [INF]
	await _until(func() -> bool:
		least[0] = minf(least[0],Vector2(m.player.at.x-at.x,m.player.at.z-at.z).length())
		return false,1.3)
	m.bot_way = Vector2.ZERO
	return least[0]

## 살포기의 미끄러지는 부품이 밀린 만큼 (0 제자리, 1 끝까지)
func _slid(f: Node3D, id: String, part: String) -> float:
	var node: Node3D = f.rows[id].model.find_child(part,true,false)
	return node.position.distance_to(node.get_meta("rest"))/f.Gear.SLIDES[part].length()

func _click() -> void:
	m.click()
	m.release()

func _throw_once() -> bool:
	var before: int = GS.count("throws")
	m.press()
	m.release()
	return await _until(func() -> bool: return GS.count("throws")>before,1.5)>=0.

func _key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event)

## 마우스 단추를 누르거나 뗀다
func _mouse(down: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = root.get_visible_rect().size*.5
	event.global_position = event.position
	event.pressed = down
	root.push_input(event,true)

## 화면에 보이는 단추를 마우스로 누른다
func _tap(button: Control) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = down
		root.push_input(event,true)

## 설정대로 화면에 보일 비둘기의 수
func _shown() -> int:
	return roundi(m.swarm.flock.Mix.MOST*GS.get_swarm_density_scale())

## 지금 화면에 그려져 있는 동전 · 부스러기 · 하트와 반짝이 · 색종이 · 뒤질 곳의 반짝임. 광장이 멈추면 마지막에 그린 것이 그대로 남는다.
func _still_drawn() -> Dictionary:
	var out := {}
	for place: Node in [m.swarm.coins,m.swarm.specks,m.fx,m.confetti,m.spots]:
		var n := 0
		for node: Node in [place]+place.get_children():
			if node is MultiMeshInstance3D and node.visible:
				n += node.multimesh.instance_count if node.multimesh.visible_instance_count<0 else node.multimesh.visible_instance_count
		if n>0:
			out[{m.swarm.coins:"coins",m.swarm.specks:"specks",m.fx:"fx",m.confetti:"confetti",m.spots:"glints"}[place]] = n
	return out

func _on_ground_value() -> int:
	var sum := 0
	for c: Dictionary in m.swarm.coins.items:
		if not c.state in ["gift","show"]:      # 뒤져서 나온 돈은 이미 지갑에 들어갔고 보이기만 한다
			sum += c.value
	return sum

# ---------------------------------------------------------------------------
# 걷기
# ---------------------------------------------------------------------------
func _part_walk() -> void:
	await _open()
	_check(m.can_act(),"광장에 서면 바로 움직일 수 있다")
	var off := 0
	var far := Rect2(0,0,0,0)
	m.bot_run = true
	for k in 24:
		m.player.yaw = TAU*k/24.
		m.bot_way = Vector2.UP
		for i in 200:
			await process_frame
			if not Ground.open(m.player.at.x,m.player.at.z):
				off += 1
			far = far.expand(Vector2(m.player.at.x,m.player.at.z))
	_check(off==0,"막힌 칸을 밟지 않는다 (%d번)"%off)
	_check(far.size.x>28. and far.size.y>24.,"넓게 돌아다닐 수 있다 %s"%far)
	_check(far.position.x>-22.4 and far.end.x<22.4 and far.end.y<15.1 and far.position.y>-20.5,"광장 밖으로 나가지 않는다 %s"%far)
	# 본관 앞
	for x in [0.,4.6]:
		_stand(Vector3(x,0,-15.),Vector3(x,1.5,-40.))
		await _seconds(2.5)
		_check(m.player.at.z<-18.9 and m.player.at.z>-20.5,"본관 앞에서 멈춘다 (x %.0f, z %.2f)"%[x,m.player.at.z])
	# 잔디 스탠드: 가운데 계단으로만 올라간다
	_stand(Vector3(12.7,0,-8.4),Vector3(40.,1.9,-8.4))
	await _seconds(2.2)
	_check(m.player.at.x>17.5 and m.player.at.y>1.,"계단으로 잔디 스탠드 꼭대기에 선다 (%s)"%m.player.at)
	_check(absf(m.camera.position.y-m.player.at.y-m.player.EYE)<.12,"눈높이가 따라온다")
	_stand(Vector3(12.7,0,-10.3),Vector3(40.,1.9,-10.3))
	await _seconds(1.5)
	_check(m.player.at.y<.3 and m.player.at.x<14.1,"높은 턱은 그냥 넘지 못한다 (%s)"%m.player.at)
	# 버스정류장: 지붕 밑으로 들어서면 의자 앞에서 멈춘다
	var stop: Vector3 = Ground.Layout.placements().bus_stop[0][0]
	_stand(stop+Vector3(0,0,-3.4),stop+Vector3(0,1.2,0))
	await _seconds(1.6)
	_check(m.player.at.z>stop.z-.52 and m.player.at.z<stop.z-.1 and absf(m.player.at.x-stop.x)<.2,"정류장 안에 들어가 의자 앞에 선다 (%s)"%m.player.at)
	m.bot_way = Vector2.ZERO
	await _seconds(.5)
	_check(m.player.speed()<.05,"멈추면 선다")
	# 소품이 새로 서면 길찾기 표에서 그 둘레만 고친다
	Ground.path(Vector3.ZERO,Vector3.ZERO)
	for k in 24:
		Ground.block_box(Vector3(randf_range(-20.,20.),0,randf_range(-18.,14.)),Vector2(randf_range(.2,1.4),randf_range(.2,1.4)),randf()*TAU,0. if k%2 else randf_range(.2,1.4))
	var quick: AStarGrid2D = Ground._grid
	Ground._grid = null
	Ground.path(Vector3.ZERO,Vector3.ZERO)
	var wrong := 0
	for i in quick.region.size.x:
		for j in quick.region.size.y:
			wrong += int(quick.is_point_solid(Vector2i(i,j))!=Ground._grid.is_point_solid(Vector2i(i,j)))
	_check(wrong==0,"둘레만 고친 길찾기 표가 통째로 다시 만든 표와 같다 (다른 칸 %d)"%wrong)

# ---------------------------------------------------------------------------
# 새 떼의 모델: 멀리 있어도, 지붕에 있어도, 하늘을 날아도 같은 새다
# ---------------------------------------------------------------------------
## 지금 화면의 떼를 살핀다: 화면 안인데 안 그린 새, 가까운데 거친 모델인 새, 칸이 어긋난 새
func _flock_faults(faults: Dictionary) -> void:
	var flock: Node3D = m.swarm.flock
	var view: Transform3D = m.camera.get_camera_transform().affine_inverse()
	var tall := tan(deg_to_rad(m.camera.fov)*.5)
	var wide: float = tall*root.get_visible_rect().size.aspect()
	var drawn := [0,0,0,0]
	for i in flock.count.x:
		var q: Vector3 = view*flock.positions[i]
		var level: int = flock._level[i]
		if level==flock.HIDDEN:
			faults.lost += int(q.z<-.3 and absf(q.x)<-q.z*wide and absf(q.y)<-q.z*tall)
			continue
		drawn[level] += 1
		faults.loose += int(flock._ids[flock._tier[i]*flock.NEAR+level][flock._slot[i]]!=i)
		if level>0 and flock._drawn[level-1]<flock.REACH[level-1][2]:
			faults.coarse += int(q.length()<flock._reach[level-1]*.85-.4)
	for level in 4:
		faults.loose += int(drawn[level]!=flock._drawn[level])
		faults.crowded += int(level<3 and drawn[level]>flock.REACH[level][2])
	for k in flock._meshes.size():
		var used: int = flock._ids[k].size()
		faults.loose += int(flock._meshes[k].visible_instance_count!=used)+int(flock._holder[flock._meshes[k]].visible!=(used>0))

## 지금 떼를 그리는 데 드는 삼각형 (외곽선까지)
func _flock_triangles() -> int:
	var sum := 0
	for node: MultiMeshInstance3D in m.swarm.flock.find_children("*","MultiMeshInstance3D",true,false):
		var mesh: Mesh = node.multimesh.mesh
		if not node.visible:
			continue
		for k in mesh.get_surface_count():
			var twice := 2 if mesh.surface_get_material(k).next_pass else 1
			sum += mesh.surface_get_arrays(k)[Mesh.ARRAY_INDEX].size()/3*twice*node.multimesh.visible_instance_count
	return sum

func _part_flock() -> void:
	await _open(func() -> void: _flock(900_000_000))
	var flock: Node3D = m.swarm.flock
	_check(flock.count.x+flock.count.y+flock.count.z==_shown() and flock.count.x>=60 and flock.count.y>=20 and flock.count.z>=15,"9억 마리를 %d마리로 보여 준다 %s"%[_shown(),flock.count])
	# 바닥에서도 지붕에서도 종류마다 표에 적힌 키로 선다 (한 마리씩 4%까지 다르다)
	var tiers := IncData.tiers()
	var misfits := []
	for i in flock.count.x:
		if absf(flock._scale(i)/tiers[flock._tier[i]].tall-1.)>.041:
			misfits.append(["바닥",flock._tier[i],flock._scale(i)])
	for i in flock.count.y:
		var row: PackedFloat32Array = flock._rows[i]
		var high := Vector3(row[1],row[5],row[9]).length()
		if not flock._away.has(i) and absf(high/tiers[flock._seat_tier[i]].tall-1.)>.041:
			misfits.append(["지붕",flock._seat_tier[i],high])
	_check(misfits.is_empty(),"비둘기 8종이 저마다 표의 키로 선다 %s"%[misfits])
	# 종마다 가까운 새와 먼 새는 셰이더와 그림이 같다. 다른 것은 면의 수와 외곽선뿐이다
	var odd := []
	for t in tiers.size():
		var first: ShaderMaterial = flock._meshes[t*flock.NEAR].mesh.surface_get_material(0)
		for level in flock.NEAR:
			var skin: ShaderMaterial = flock._meshes[t*flock.NEAR+level].mesh.surface_get_material(0)
			if skin.shader!=first.shader or (skin.next_pass!=null)!=(level<flock.Lod.FAR):
				odd.append([t,level])
		var more: Array = range(flock.NEAR).map(func(k: int) -> Mesh: return flock._roof[t*flock.NEAR+k].mesh)+flock._sky_birds.slice(t*2,t*2+2)
		for mesh: Mesh in more:
			var skin: ShaderMaterial = mesh.surface_get_material(0)
			if skin.shader!=first.shader or t>0 and skin.get_shader_parameter("albedo_tex")!=first.get_shader_parameter("albedo_tex"):
				odd.append([t,mesh])
	_check(odd.is_empty(),"새마다 어디에 있든 같은 셰이더와 그림으로 그려진다 %s"%[odd])
	# 종마다 제 모델이다
	var bodies := {}
	for t in tiers.size():
		bodies[(flock._meshes[t*flock.NEAR].mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter("albedo_tex")] = true
	_check(bodies.size()==tiers.size(),"비둘기 8종의 모델이 저마다 다르다 (%d)"%bodies.size())
	# 하늘의 새는 종마다 나눠 그려도 저마다 다른 길로 난다
	var lanes := {}
	for i in flock.count.z:
		lanes[int(flock._sky_rows[i][18])] = true
	_check(lanes.size()==flock.count.z,"하늘의 새 %d마리의 길이 겹치지 않는다"%flock.count.z)
	var far_seats := func() -> int:
		return range(tiers.size()).reduce(func(sum: int, t: int) -> int: return sum+flock._roof[t*flock.NEAR+3].visible_instance_count,0)
	var sky_now := func(which: int) -> bool:
		return range(tiers.size()).all(func(t: int) -> bool: return flock._sky[t].mesh==flock._sky_birds[t*2+which])
	# 떼 사이를 걷고, 천천히 또 빠르게 돌아본다
	var faults := {lost=0,coarse=0,loose=0,crowded=0}
	var most := 0
	_stand(Vector3(0,0,7.),Vector3(0,.4,0))
	m.bot_way = Vector2.UP
	for k in 150:
		await process_frame
		if k>30:
			_flock_faults(faults)
	m.bot_way = Vector2.ZERO
	_check(faults.values().max()==0,"떼 사이를 걸어도 새마다 거리에 맞는 모델이다 %s"%faults)
	for rate: float in [.9,3.,14.]:
		faults = {lost=0,coarse=0,loose=0,crowded=0}
		for k in 130:
			m.player.yaw += deg_to_rad(rate)
			await process_frame
			_flock_faults(faults)
			if k%26==0:
				most = maxi(most,_flock_triangles())
		faults.coarse = 0                          # 방금 화면에 들어온 새는 몇 프레임 뒤에 자세해진다
		for k in 8:
			await process_frame
		_flock_faults(faults)
		_check(faults.values().max()==0,"한 프레임에 %.1f도씩 돌아보아도 새가 늦게 나타나지 않는다 %s"%[rate,faults])
	_check(absf(flock._rim-flock._reach[2])<.05,"외곽선은 선이 없는 모델로 바뀌는 자리에서 다 사라진다 (%.1f, %.1f)"%[flock._rim,flock._reach[2]])
	# 고리를 도는 동안은 지붕과 하늘의 새도 가까이 오므로 면이 더 많은 모델을 쓴다
	flock.launch()
	await _seconds(1.2)
	most = maxi(most,_flock_triangles())
	_check(sky_now.call(1) and far_seats.call()==0,"고리를 돌 때 하늘과 지붕의 새")
	_check(flock._drawn[0]+flock._drawn[1]+flock._drawn[2]+flock._drawn[3]==flock.count.x,"고리를 돌 때 바닥의 새가 모두 난다")
	_check(await _until(func() -> bool: return flock.march<0.,5.)>=0.,"고리가 끝난다")
	await _seconds(.3)
	var far_roof := 0
	for i in flock.count.y:
		far_roof += int(not flock._away.has(i) and flock._seats[i].distance_to(flock._roof_from)>=flock.SPECK_AT)
	_check(sky_now.call(0) and far_seats.call()==far_roof,"고리가 끝나면 멀리 있는 새로 돌아온다 (%d)"%far_roof)
	faults = {lost=0,coarse=0,loose=0,crowded=0}
	_flock_faults(faults)
	_check(faults.values().max()==0,"고리가 끝난 뒤에도 거리에 맞는 모델이다 %s"%faults)
	print("떼의 삼각형은 많아야 ",most)
	_check(most<330_000,"떼를 그리는 데 드는 삼각형 %d"%most)
	# 스킨을 바꿔도 모델의 단계는 그대로다
	GS.set_skin("santa",true)
	await _seconds(.2)
	for k in flock._meshes.size():
		_check(flock._meshes[k].mesh.get_surface_count()==2,"모자를 쓴 새 %d"%k)
	GS.set_skin("santa",false)
	# 몇 마리 없으면 멀리까지 원래 모델로 본다
	_flock(12)
	_again()
	await _seconds(1.)
	_check(flock.count.x==12 and flock._drawn[3]==0,"열두 마리는 모두 자세한 모델이다 %s"%[flock._drawn])
	# 다투는 새는 한 번 떠올라 날개만 퍼덕이다 내려앉는다. 몸이 들썩이지 않는다
	var bird: int = range(12).filter(func(i: int) -> bool: return flock._level[i]!=flock.HIDDEN)[0]
	flock._set_state(bird,flock.B.SQUABBLE,.7,flock._off[bird])
	var rises := 0
	var before := 0.
	var sinking := true
	while flock._st[bird]==flock.B.SQUABBLE:
		await process_frame
		var now: float = flock._pose[bird].a
		rises += int(sinking and now>before+.01)
		sinking = now<before-.01 or (sinking and now<before+.01)
		before = now
	_check(rises==1,"다투는 새가 한 번만 떠오른다 (%d번)"%rises)

## 보이는 비둘기의 색 [바닥, 지붕, 하늘]. 떠나는 새는 세지 않는다.
func _colors() -> Array[PackedInt32Array]:
	var flock: Node3D = m.swarm.flock
	var out: Array[PackedInt32Array] = []
	for layer in 3:
		var n := PackedInt32Array()
		n.resize(8)
		for i in flock.count[layer]:
			if layer>0 or flock._st[i]!=flock.B.LEAVE:
				n[[flock._tier,flock._seat_tier,flock._sky_tier][layer][i]] += 1
		out.append(n)
	return out

## 비둘기 8종: 군단이 커지면 낮은 종류가 떠나고 높은 종류가 날아온다. 화면의 새는 늘 150마리 안팎이다
func _part_colors() -> void:
	await _open(func() -> void: _flock(45_000))
	var flock: Node3D = m.swarm.flock
	var tiers := IncData.tiers()
	_check(_colors()==flock._want,"불러온 광장의 색이 바로 맞는다 %s"%[_colors()])
	var fresh := []
	GS.tier_unlocked.connect(func(index: int) -> void: fresh.append(index))
	var guests := 0
	var jump := 0.                    # 먹으러 온 새의 키와, 떼에 들어간 뒤의 키의 차이(m)
	for total: int in [60_000,700_000,8_000_000]:
		GS.add_pigeons(total-GS.pigeons)
		_check(await _throw_once(),"먹이를 던진다")
		var most := 0
		var least := 999
		var came := -1.
		for i in int(75*FPS):
			await process_frame
			m.player.yaw += .012          # 보고 있는 가까운 지붕 새는 색을 바꾸지 않으니 둘러본다
			most = maxi(most,flock.count.x)
			least = mini(least,flock.count.x)
			for guest: Dictionary in m.swarm._visitors:
				guests += 1
				jump = maxf(jump,absf(guest.node.scale.y*ToonFactory.BIRD_TALL-flock.height(guest.tier,guest.seed)))
			if came<0. and m.swarm._visitors.any(func(v: Dictionary) -> bool: return v.tier==IncData.top_tier(total)):
				came = i/FPS
			if i>240 and flock._have==flock._want[0] and _colors()==flock._want:
				break
		var now := _colors()
		_check(now==flock._want,"%s마리: 색이 모두 바뀐다 %s"%[IncData.comma(total),now])
		_check(came>=0.,"%s마리: 새 색의 첫 비둘기가 먹으러 온다 (%.1f초)"%[IncData.comma(total),came])
		var sum := 0.
		var shown := 0
		for layer in now:
			for t in 8:
				sum += float(layer[t])*float(tiers[t].worth)
				shown += layer[t]
		_check(shown==_shown() and absf(sum/total-1.)<.05,"%s마리: %d마리의 몫을 더하면 %s"%[IncData.comma(total),shown,IncData.comma(int(sum))])
		_check(most<=flock.Mix.count(flock._want[0])+24 and least>=60,"%s마리: 바뀌는 동안에도 바닥의 새가 %d~%d마리"%[IncData.comma(total),least,most])
	_check(fresh==[4,5,6],"새 비둘기를 한 번씩 알린다 %s"%[fresh])
	_check(guests>0 and jump<.004,"먹으러 온 새가 떼에 들어갈 때 키가 바뀌지 않는다 (%.3fm)"%jump)
	var look := func() -> bool:
		m.player.yaw += .012
		return _colors()==flock._want
	# 화면에 보이는 수를 줄여도 군단은 그대로다
	GS.set_setting("swarm_density",0)
	await _until(look,60.)
	var seen := func() -> int: return _colors().map(func(layer: PackedInt32Array) -> int: return flock.Mix.count(layer)).reduce(func(a: int, b: int) -> int: return a+b)
	_check(_shown()==75 and seen.call()==75 and GS.pigeons>=8_000_000,"설정에서 화면의 새를 줄여도 군단은 그대로다 %s"%flock.count)
	GS.set_setting("swarm_density",2)
	await _until(look,60.)
	_check(seen.call()==150,"가장 많이 보면 150마리 %s"%flock.count)
	# 엔딩에서는 온 광장을 채운다
	flock.summon()
	_check(await _until(func() -> bool: return flock.count.x>=580 and flock.count.y>300 and flock.count.z>600,20.)>=0.,"모두 부르면 광장이 가득 찬다 %s"%flock.count)

# ---------------------------------------------------------------------------
# 던지기: 먹이 18종을 모두 끝까지 던진다
# ---------------------------------------------------------------------------
# 빈 광장의 첫 빵: 모여든 새가 겹쳐 서지 않고, 동전은 새에 가리지 않는 사람 쪽 빈자리에 떨어진다.
func _part_first() -> void:
	await _open()
	for n in 4:
		GS.upgrades = {"upg_bait_power":[0,0,2,7][n]}          # 처음에는 빵 하나에 한 마리, 빵에 참기름을 바르면 여럿이 온다
		var come: int = [1,1,3,8][n]
		_stand(Vector3(0,0,6.2),Vector3(0,.2,1.))
		m.swarm.coins.clear()
		_check(await _throw_once(),"첫 빵 %d: 던진다"%(n+1))
		await _until(func() -> bool: return not m.swarm.coins.items.is_empty(),4.)
		var guests: Array = m.swarm._visitors
		var least := INF                       # 두 새의 몸 사이에 남는 거리
		for a in guests.size():
			for b in range(a+1,guests.size()):
				var apart := Vector2(guests[a].stand.x-guests[b].stand.x,guests[a].stand.z-guests[b].stand.z).length()
				least = minf(least,apart-m.swarm.flock.girth(guests[a].tier)-m.swarm.flock.girth(guests[b].tier))
		_check(guests.size()==mini(come,5) and least>-.03,"첫 빵 %d: 새 %d마리가 먹으러 오고 겹치지 않는다 (%d마리, 사이 %.2fm)"%[n+1,come,guests.size(),least])
		var middle := Vector3.ZERO
		for v: Dictionary in guests:
			middle += v.stand/guests.size()
		for c: Dictionary in m.swarm.coins.items:
			var spot: Array[Vector3] = [c.end]
			var close: float = m.swarm.room_at(c.end,m.swarm._around(spot))
			_check(close>.15,"첫 빵 %d: 동전이 새에 묻히지 않는다 (%.2fm)"%[n+1,close])
			_check(c.end.distance_to(m.player.at)<middle.distance_to(m.player.at),"첫 빵 %d: 동전이 사람 쪽에 떨어진다"%(n+1))
		await _until(func() -> bool: return m.swarm._visitors.is_empty() and m.hands.can_click(),8.)

func _part_throw() -> void:
	await _throw_all("bread",0)

func _part_bread() -> void:
	await _throw_all("bread",1)

func _part_snack() -> void:
	await _throw_all("snack")
	await _throw_all("feed")

## half 0과 1이면 그 갈래를 하나 걸러 나눠 본다.
func _throw_all(family: String, half := -1) -> void:
	if m==null:
		await _open(func() -> void:
			_flock(600)
			GS.stage = 8)
	for k in IncData.BAITS.size():
		var bait: Dictionary = IncData.BAITS[k]
		if bait.family!=family or half>=0 and k%2!=half:
			continue
		_hold(bait.id)
		var had: int = GS.pigeons
		var seen := {"done":-1.}
		var clock := {"t":0.}
		var done := func(_ctx: Dictionary, _result: Dictionary) -> void: seen.done = clock.t
		GS.throw_resolved.connect(done)
		var size := int(bait.size)
		for i in size*ceili(4./size):            # 큰 것은 두셋으로 나누어 던지고, 다음 것을 새로 집는다
			_check(GS.portion_of(bait.id)==i%size and await _throw_once(),"%s: %d번째 던지기"%[bait.id,i+1])
			seen.done = -1.
			clock.t = 0.
			while clock.t<6. and (seen.done<0. or GS.throw_locked or not m.hands.can_click()):
				await process_frame
				clock.t += 1./FPS
			_check(seen.done>=0.,"%s: 정산이 끝난다"%bait.id)
		GS.throw_resolved.disconnect(done)
		_check(GS.pigeons>had,bait.id+": 새가 늘었다")
		await _until(func() -> bool: return m.hands._throw.is_empty(),4.)
		await _seconds(.4)
		var hand: MeshInstance3D = m.hands._left_bait if m.hands._is_pack(bait) else m.hands.held
		_check(GS.can_throw() and hand!=null and hand.is_visible_in_tree(),bait.id+": 아무리 던져도 새것을 들고 있다")
		for extra: MeshInstance3D in m.hands._right_extra:
			_check(not extra.is_visible_in_tree(),bait.id+": 봉지나 부스러기가 남지 않는다")
		m.swarm.coins.clear()
		GS.ground_value = 0
	await _seconds(5.)
	_check(m.swarm._flying.is_empty() and m.swarm._visitors.is_empty(),"날아가던 것과 손님이 모두 정리된다")
	_specks_match("다 먹은 뒤")
	_check(m.swarm.specks.count()==0,"바닥에 먹이 그림이 하나도 남지 않는다 (%d)"%m.swarm.specks.count())
	_check(GS._pending.is_empty(),"정산을 기다리는 것이 없다")

# ---------------------------------------------------------------------------
# 내 스펙: 능력을 하나도 안 키웠을 때와 다 키웠을 때, 광장에서 정말 달라지는지
# ---------------------------------------------------------------------------
func _spec(full: bool) -> void:
	GS.upgrades.clear()
	if full:
		for up in IncData.upgrades():
			GS.upgrades[up.id] = up.max

func _part_spec_walk() -> void:
	await _open(func() -> void: _flock(40_000))
	# 걷기와 달리기
	for full: bool in [false,true]:
		_spec(full)
		for fast: bool in [false,true]:
			_stand(Vector3(4.6,0,11.),Vector3(4.6,1.5,-40.))
			m.bot_run = fast
			m.bot_way = Vector2.UP
			await _seconds(.7)
			var from: Vector3 = m.player.at
			await _seconds(1.)
			var gone: float = from.distance_to(m.player.at)
			var want := (8.2 if full else 4.2)+(2.8 if fast else 0.)
			_check(absf(gone-want)<.3,"%s %s 1초에 %.1fm를 간다 (%.2fm)"%["다 키우면" if full else "처음에는","달려서" if fast else "걸어서",want,gone])
	var off := 0
	var far := Rect2(0,0,0,0)
	for k in 24:
		m.player.yaw = TAU*k/24.
		for i in 130:
			await process_frame
			off += int(not Ground.open(m.player.at.x,m.player.at.z))
			far = far.expand(Vector2(m.player.at.x,m.player.at.z))
	_check(off==0 and far.position.x>-22.4 and far.end.x<22.4 and far.end.y<15.1 and far.position.y>-20.5,"가장 빨리 달려도 벽을 뚫지 않는다 (%d번, %s)"%[off,far])
	m.bot_way = Vector2.ZERO
	await _seconds(1.)
	# 휘파람: 멀리 들릴수록 지붕에서 많이 내려온다
	var called := []
	for full: bool in [false,true]:
		_spec(full)
		GS.fever_left = 0.
		GS.whistle_cooldown_remaining = 0.
		await _until(func() -> bool: return m.swarm.flock._away.is_empty() and not m.swarm.flock.rallying(),40.)
		var up: int = m.swarm.flock.count.y
		m.whistle()
		await _seconds(1.)
		called.append([m.swarm.flock._away.size(),up])
	_check(called[1][0]>called[0][0]+3,"휘파람이 멀리 들리면 지붕에서도 더 내려온다 %s"%[called])
	# 동전 자석: 멀리 있는 동전이 날아온다
	for full: bool in [false,true]:
		_spec(full)
		m.swarm.coins.clear()
		GS.money = 0
		GS.ground_value = 700
		_stand(Vector3(0,0,7.4),Vector3(0,.2,-1.))
		for i in 7:
			m.swarm.coins.drop(100,Vector3(-2.4+.8*i,.2,2.8),0.,Vector3(-2.4+.8*i,.16,2.8))
		await _seconds(2.2)
		_check(GS.money==(700 if full else 0) and GS.money+GS.ground_value==700,"5m 앞의 동전이 %s (₩%d)"%["모두 날아온다" if full else "그대로 있다",GS.money])
	# 뒤지기: 다 키우면 열에 여섯은 두 배가 나온다
	for full: bool in [false,true]:
		_spec(full)
		var finds := [0,0]                       # 뒤진 곳, 두 배가 나온 곳
		for morning in 12:
			m.spots.reset()
			for spot: Dictionary in m.spots.spots:
				if spot.done or spot.kind in m.spots.NO_COINS:
					continue
				var shown: int = m.fx._next_price
				m.spots._touch(spot)
				finds[0] += 1
				finds[1] += int(m.fx._next_price!=shown)        # 두 배가 나온 곳에는 값이 뜬다
		_check(finds[0]>=12*15 and (finds[1]>finds[0]*.45 and finds[1]<finds[0]*.75 if full else finds[1]==0),"뒤진 %d곳 가운데 %d곳에서 두 배"%finds)
	# 다 키우고 동료도 모두 있을 때, 달리면서 쉬지 않고 던지고 불어도 돈이 새지 않는다
	for def in IncData.companions():
		GS._join(def.id)
	_again()
	m.swarm.coins.clear()
	GS.ground_value = 0
	await _seconds(1.)
	var up: String = IncData.upgrade_for("charge_throw_max_pieces").id
	GS.upgrades.erase(up)                         # 꾹 눌러 와르르를 배우기 전
	var thrown: int = GS.count("throws")
	_mouse(true)
	m.bot_way = Vector2.UP
	for i in int(14*FPS):
		m.player.yaw += .021
		m.player.pitch = -.3
		if i%90==0:
			m.whistle()
		await process_frame
	_mouse(false)
	_check(GS.count("throws")-thrown>=13,"누르고 있으면 달리면서도 쉬지 않고 던진다 (14초에 %d번)"%(GS.count("throws")-thrown))
	# 배우고 나면 달리면서 모았다가 놓는다
	GS.upgrades[up] = 5
	await _until(func() -> bool: return m.hands.can_click() and GS.can_throw(),4.)
	thrown = GS.count("throws")
	var big := [0,0]
	GS.bait_throw_started.connect(func(ctx: Dictionary) -> void:
		big[0] = maxi(big[0],ctx.used)
		big[1] += int(ctx.used))
	var tries := 0
	for i in int(9*FPS):
		m.player.yaw += .021
		if i%150==10:
			tries += int(m._aim.is_empty())          # 달리다가 마침 동물을 겨누고 있었으면 던지지 않고 쓰다듬는다
			_mouse(true)
		elif i%150==130:
			_mouse(false)
		await process_frame
	m.bot_way = Vector2.ZERO
	_check(absi(GS.count("throws")-thrown-tries)<=1 and GS.count("throws")-thrown>=2 and big[0]>4,"달리면서도 모아서 던진다 (%d번, 많게는 %d개씩, 모두 %d개)"%[GS.count("throws")-thrown,big[0],big[1]])
	_specks_match("쉬지 않고 던지는 중")
	await _seconds(6.)
	await _until(func() -> bool: return m.swarm._flying.is_empty() and GS._pending.is_empty(),8.)
	_check(m.swarm._flying.is_empty() and GS._pending.is_empty(),"던진 것이 모두 정산된다 (%d, %d)"%[m.swarm._flying.size(),GS._pending.size()])
	_check(GS.ground_value==_on_ground_value(),"바닥의 동전과 셈이 맞다 (₩%d / ₩%d)"%[GS.ground_value,_on_ground_value()])

## 날아가는 조각과 부스러기는 묶어서 그린다. 셈하는 쪽과 그리는 쪽의 개수가 늘 같아야 한다.
func _specks_match(when: String) -> void:
	var specks: Node3D = m.swarm.specks
	var drawn := 0
	for batch: MultiMeshInstance3D in specks.get_children():
		drawn += batch.multimesh.visible_instance_count
	var seen := 0
	for fx: Dictionary in m.swarm._flying+m.swarm._crumbs:
		seen += int(fx.bit.visible)
	_check(specks.count()==m.swarm._flying.size()+m.swarm._crumbs.size(),"%s: 조각마다 그림이 하나씩이다 (%d)"%[when,specks.count()])
	_check(drawn==seen,"%s: 보이는 조각만 그린다 (%d / %d)"%[when,drawn,seen])

## 모든 먹이가 조각 수만큼 더 날아가고, 훨씬 빨리 다음을 던질 수 있다.
func _part_spec_throw() -> void:
	await _open(func() -> void:
		_flock(600)
		GS.stage = 8)
	var plain := {}
	for full: bool in [false,true]:
		_spec(full)
		for bait: Dictionary in IncData.BAITS:
			_hold(bait.id)
			await _until(func() -> bool: return m.hands.can_click() and not GS.throw_locked,3.)
			var had: int = GS.pigeons
			var ok: bool = await _throw_once()
			var bits := {}
			var pieces := 0
			var ready := -1.
			for i in int(5.*FPS):
				var left := 0
				for fly: Dictionary in m.swarm._flying:
					if fly.ctx.helper=="" and fly.ctx.bait_def.id==bait.id:
						bits[fly.bit.get_instance_id()] = true
						pieces = fly.ctx.pieces
						left += 1
				if ready<0. and m.hands.can_click() and not GS.throw_locked:
					ready = i/FPS
				if ready>=0. and pieces>0 and left==0:
					break
				await process_frame
			_check(ok and GS.pigeons>had and ready>=0. and GS._pending.is_empty(),"%s: 던지고 정산한다"%bait.id)
			if not full:
				plain[bait.id] = [bits.size(),pieces,ready]
				continue
			var was: Array = plain[bait.id]
			_check(pieces-int(was[1])>=6 and bits.size()-int(was[0])==pieces-int(was[1]),"%s: 는 조각만큼 더 날아간다 (%d조각에 %d개 → %d조각에 %d개)"%[bait.id,was[1],was[0],pieces,bits.size()])
			_check(ready<was[2]*.62,"%s: 훨씬 빨리 다음을 던진다 (%.2f → %.2f초)"%[bait.id,was[2],ready])

# ---------------------------------------------------------------------------
# 동전과 뒤지기
# ---------------------------------------------------------------------------
func _part_coins() -> void:
	await _open()
	# 먹고 나서 0.8~1.2초 뒤에 동전이 튄다
	_stand(Vector3(0,0,6.),Vector3(0,.2,-1.))
	await process_frame
	_check(await _throw_once(),"식빵을 던진다")
	await _until(func() -> bool: return not m.swarm.coins.items.is_empty(),4.)
	var wait: float = -m.swarm.coins.items[0].t
	_check(wait>.7 and wait<1.3,"먹은 뒤 %.2f초에 동전이 튄다"%wait)
	await _seconds(3.)
	_check(GS.money==0 and GS.ground_value>0 and GS.ground_value==_on_ground_value(),"멀리 있으면 줍지 못한다")
	# 다가가면 줍는다
	var value: int = GS.ground_value
	for i in 40:
		if m.swarm.coins.items.is_empty():
			break
		var c: Dictionary = m.swarm.coins.items[0]
		_stand(c.end+Vector3(0,0,.5),c.end)
		await _seconds(.5)
	_check(GS.money==value and GS.ground_value==0,"가까이 가면 모두 줍는다 (₩%d / ₩%d)"%[GS.money,value])
	_check(m.swarm.coins.eye.distance_to(m.camera.global_position)<.3 and m.swarm.coins.slim(m.swarm.coins.pocket)<.5,"주워지는 동전이 코앞에서 화면을 가리지 않는다")
	# 아주 많이 떨어져도 돈이 새지 않는다
	_stand(Vector3(0,0,11.),Vector3(0,.2,-8.))
	var total := 0
	for i in 400:
		var v := [100,500,1000,5000][i%4] as int
		m.swarm.coins.drop(v,Vector3(sin(i*2.)*4.,.2,-6.+cos(i*3.)*4.),.002*i)
		total += v
	GS.ground_value = total
	await _seconds(2.5)
	_check(_on_ground_value()==total and m.swarm.coins.items.size()<=m.swarm.coins.MOST+2,"합쳐져도 값이 그대로다 (%d개)"%m.swarm.coins.items.size())
	var purse: int = GS.money
	for k in 14:
		_stand(Vector3(-4.6+.7*k,0,-2.+k%2),Vector3(0,.2,-20.))
		for j in 8:
			m.player.at = Ground.nearest(Vector3(-4.6+.7*k,0,-1.5-j*1.3),.32)
			await _seconds(.16)
	await _seconds(.6)
	_check(GS.money-purse+_on_ground_value()==total and GS.ground_value==_on_ground_value(),"주운 돈과 남은 돈의 합이 맞다")
	_check(GS.money-purse>total*.8,"걸어 다니며 거의 다 주웠다 (%d%%)"%int((GS.money-purse)*100./total))
	# 모든 뒤질 자리를 조준할 수 있고, 한 곳에서는 하루에 한 번만 나온다. 이어진 수풀은 한 곳이다
	m.swarm.coins.clear()
	GS.ground_value = 0
	GS.money = 0
	var kinds := {}
	var beds := {}
	var clicks := 0
	for spot: Dictionary in m.spots.spots:
		if spot.kind in m.spots.NO_COINS:
			continue
		var hit := false
		for r in [0.,.5,-.5]:
			var side: Vector3 = (spot.stand-spot.at).cross(Vector3.UP).normalized()*r
			var feet := Ground.nearest(spot.stand+(spot.stand-spot.at).normalized()*.35+side,.32)
			_stand(feet,spot.aim)
			await process_frame
			await process_frame
			if not m._aim.is_empty() and m._aim.get("spot",{})==spot:
				hit = true
				break
		_check(hit,"조준할 수 있다: %s %s"%[spot.kind,spot.at])
		if not hit:
			continue
		var empty: bool = beds.has(spot.get("bed",-1))         # 같은 화단의 다른 수풀을 벌써 뒤졌다
		_check(spot.done==empty and (m._aim.label=="오늘은 다 뒤졌어요")==empty and m._aim.lens==not empty,"%s: 안내가 맞다 (%s)"%[spot.kind,m._aim.label])
		var before: int = GS.money
		var unit: float = GS.find_unit()
		_click()
		if not empty:
			clicks += 1
			_check(GS.money>=before+unit-5. and GS.money<=before+5.*unit+5.,"%s에서 ₩%d~%d이 나온다 (₩%d)"%[spot.kind,unit,5.*unit,GS.money-before])
			kinds[spot.kind] = int(kinds.get(spot.kind,0))+1
			if spot.has("bed"):
				beds[spot.bed] = true
		var again: int = GS.money
		await process_frame
		_click()
		_check(GS.money==again and GS.count("rummages")==clicks,"%s는 오늘 다시 나오지 않는다"%spot.kind)
	_check(kinds=={"trash_bin":4,"bench":10,"vending":1,"bush_cluster":28,"fountain":1,"mailbox":1,"bus_stop":1},"하루에 뒤질 수 있는 곳 %d곳 %s"%[clicks,kinds])
	_check(GS.money>=GS.bait_price("bread_morning") and GS.buy_bait("bread_morning") and GS.selected_bait=="bread_morning","첫날 뒤진 돈으로 다음 빵을 산다 (%d곳)"%clicks)
	m.open_plaza()
	_check(m.spots.spots.all(func(spot: Dictionary) -> bool: return not spot.done),"다음 날 아침이면 모두 다시 채워져 있다")
	# 먹이 금지 표지판: 꼭대기에 비둘기가 앉아 있고, 두드리면 할 수 없이 내려온다. 동전은 나오지 않는다
	_flock(5000)
	var birds: Node3D = m.swarm.flock
	birds.settle(Vector3(0,0,1.2))
	_check(birds.count.y>0 and not birds._away.has(0) and birds._seats[0].distance_to(Ground.Layout.RULE_TOP)<.01,"먹이 금지 표지판 위에 비둘기가 앉는다 (%d)"%birds.count.y)
	var rule: Dictionary = m.spots.spots.filter(func(spot: Dictionary) -> bool: return spot.kind=="nopigeon_sign")[0]
	_stand(Ground.nearest(rule.at+Vector3(.8,0,1.1),.32),rule.aim)
	await process_frame
	await process_frame
	_check(m._aim.get("spot",{})==rule and m._aim.label=="표지판 두드리기","표지판을 조준한다 %s"%m._aim.get("label",""))
	var kept: int = GS.money
	_click()
	_check(birds._away.has(0) and GS.money==kept,"두드리면 표지판 위의 비둘기가 날아 내려온다")
	# 단추만 이어 눌러도 큰일이 나지 않는다
	for i in 200:
		m.player.yaw += .37
		_click()
		if i%7==0:
			m.whistle()
		await process_frame

# ---------------------------------------------------------------------------
# 도우미: 뒤지고, 빵통을 채우고, 선물을 가져오고, 동전을 나르고, 한곳에 모은다
# ---------------------------------------------------------------------------
func _part_helpers() -> void:
	var chores: Script = load("res://scripts/plaza_chores.gd")
	var machines: Array = IncData.dispensers().map(func(def: Dictionary) -> String: return def.id)
	await _open(func() -> void:
		_flock(30_000_000)
		GS.money = 1_000_000
		for def in IncData.companions():
			if chores.job_of(def.id)!="":
				GS._join(def.id)
		for id: String in machines:
			GS.dispensers[id] = 3)
	GS.ending_seen = true
	m.looks.stage = GS.stage
	var rows: Dictionary = m.friends.rows
	var jobs := {}
	for id: String in rows:
		jobs[id] = rows[id].job
	var count := func(job: String) -> int: return jobs.values().count(job)
	_check(jobs.size()==15 and [count.call("search"),count.call("tend"),count.call("gift"),count.call("fetch"),count.call("gather")]==[6,4,2,2,1],"일하는 동물은 열다섯이다 %s"%jobs)
	for kind: String in IncData.SEARCHES:
		for place: String in IncData.SEARCHES[kind]:
			_check(m.friends.chores.places.get(place,[]).size()>0,"뒤질 곳이 광장에 있다: "+place)
	_check(machines.all(func(id: String) -> bool: return GS.machine_on(id)) and GS.counts.keys().all(func(id: String) -> bool: return not id.begins_with("on_")),"담당 동물이 있으면 살포기 넷이 아침부터 켜져 있다")
	_stand(Vector3(0,0,7.4),Vector3(0,.2,-2.))
	_hold("bread_soboro")
	# 다섯 가지 일을 한꺼번에 본다
	var tally := {"start":{},"gift":{},"carried":{},"friend":0,"off":{},"nap":{},"found":0,"finds":0,"pat":{}}
	m.friends.gifted.connect(func(id: String, coins: Array[int]) -> void: tally.gift[id] = int(tally.gift.get(id,0))+int(not coins.is_empty()))
	GS.money_changed.connect(func(_balance: int, delta: int, reason: String) -> void:
		tally.found += delta if reason=="rummage" else 0
		tally.finds += int(reason=="rummage"))
	m.swarm.coins.picked.connect(func(_value: int, by_friend: bool, _at: Vector3) -> void: tally.friend += int(by_friend))
	var beds := {}
	var places := [0,0]                           # 하루에 뒤질 수 있는 곳과 그 가운데 광장 안쪽의 것. 이어진 수풀은 한 곳이다
	var inside := func(spot: Dictionary) -> bool: return Vector2(spot.at.x,spot.at.z).length()<15.
	for spot: Dictionary in m.spots.spots:
		if not spot.kind in m.spots.NO_COINS and not beds.has(spot.get("bed",-1)):
			places[0] += 1
			places[1] += int(inside.call(spot))
		if spot.has("bed"):
			beds[spot.bed] = true
	var was := {}
	var since := {}                               # 일을 시작한 때
	for i in int(75*FPS):
		if i%90==0 and m.swarm.coins.items.size()<30:       # 가까운 데와 먼 데에 동전을 놓는다
			for spot: Vector3 in [Vector3(-3.4,0,3.4),Vector3(2.6,0,-3.),Vector3(-1.6,0,-9.4),Vector3(2.,0,-13.6)]:
				var at := Ground.nearest(spot+Vector3(randf_range(-1.,1.),0,randf_range(-1.,1.)),.22)
				GS.ground_value += 100
				m.swarm.coins.drop(100,at,0.,at)
		if i%int(25*FPS)==int(25*FPS)-1:                    # 뒤질 곳이 바닥나지 않게 다시 채운다
			m.spots.reset()
		await process_frame
		for id: String in rows:
			var row: Dictionary = rows[id]
			if row.state=="work" and was.get(id,"")!="work":
				tally.start[id] = int(tally.start.get(id,0))+1
				since[id] = i
			elif row.state=="work" and i-int(since.get(id,i))>35*FPS:
				tally.nap[id] = row.task.get("step","?")
			was[id] = row.state
			if row.state=="work" and row.task.get("step","")=="pat":
				var machine: String = row.task.machine
				tally.pat[id] = maxf(float(tally.pat.get(id,0.)),Vector2(row.actor.position.x-m.feeders.rows[machine].root.position.x,row.actor.position.z-m.feeders.rows[machine].root.position.z).length())
			if not row.bag.is_empty():
				tally.carried[id] = maxi(int(tally.carried.get(id,0)),row.bag.size())
			var p: Vector3 = row.actor.position
			if row.state!="peek" and not row.actor.flying() and p.y<1.2 and not Ground.open(p.x,p.z):
				tally.off[id] = int(tally.off.get(id,0))+1
	for id: String in jobs:
		_check(int(tally.start.get(id,0))>=(1 if jobs[id]!="search" or id in ["magpie","otter","fox"] else 3),"%s(%s)가 일을 한다 (75초에 %d번)"%[id,jobs[id],int(tally.start.get(id,0))])
	_check(tally.nap.is_empty(),"한 가지 일에 오래 붙잡혀 있지 않는다 %s"%tally.nap)
	_check(tally.off.values().all(func(n: int) -> bool: return n<FPS*1.5),"다닐 수 있는 곳에만 있다 %s"%tally.off)
	_check(tally.found>0 and tally.finds>=12 and tally.finds<=places[0]*3,"뒤지는 동물 여섯이 동전을 찾아 온다 (%d번, ₩%d)"%[tally.finds,tally.found])
	_check(tally.gift.size()==2,"뱁새와 펭귄이 동전을 물어다 준다 %s"%tally.gift)
	_check(tally.pat.size()==4 and tally.pat.values().max()<1.6,"담당 동물 넷이 맡은 살포기 곁에 와서 두드려 준다 %s"%tally.pat)
	_check(tally.friend>=12 and int(tally.carried.get("cat",0))>=2 and int(tally.carried.get("dog",0))>=2,"고양이와 황구가 동전을 몇 개씩 이고 온다 (%d개, %s)"%[tally.friend,tally.carried])
	_check(tally.carried.values().max()<=8,"한 번에 여덟 개까지만 인다")
	_check(_on_ground_value()==GS.ground_value,"동물이 나르는 동안에도 셈이 맞다 (₩%d / ₩%d)"%[_on_ground_value(),GS.ground_value])
	# 한 곳은 사람과 동물을 통틀어 하루에 한 번뿐이다. 다 뒤지고 나면 아무도 헛걸음하지 않는다
	_check(await _until(func() -> bool:
		for id: String in jobs:
			if rows[id].state!="work":            # 하던 일은 마저 하고 쉰다
				rows[id].job = ""
		return jobs.keys().all(func(id: String) -> bool: return rows[id].job==""),30.)>=0.,"하던 일을 마치고 모두 쉰다")
	m.spots.reset()
	tally.finds = 0
	var mine := 0
	for spot: Dictionary in m.spots.spots:
		if spot.kind in ["bench","vending"] and not spot.done:
			m.spots._touch(spot)
			mine += 1
	_check(mine==11 and tally.finds==11,"사람이 벤치와 자판기를 먼저 다 뒤졌다 (%d)"%mine)
	for id: String in jobs:
		rows[id].job = jobs[id] if jobs[id]=="search" else ""
	var idle := [0]
	await _until(func() -> bool:
		for id: String in jobs:
			if jobs[id]=="search":
				rows[id].due = minf(rows[id].due,.2)
		idle[0] += int(rows.magpie.state=="work" and rows.magpie.task.step=="dig")
		return m.spots.spots.all(func(spot: Dictionary) -> bool: return spot.done or spot.kind in m.spots.NO_COINS or not inside.call(spot)),60.)
	_check(tally.finds>=places[1] and tally.finds<=places[0] and idle[0]==0,"나머지는 동물이 한 번씩만 뒤진다. 까치는 벤치를 또 뒤지지 않는다 (%d번, 안쪽 %d곳, 모두 %d곳, %d)"%[tally.finds,places[1],places[0],idle[0]])
	# 래서판다: 흩어진 동전이 한가운데에 가지런히 모인다
	GS.machines = {}                              # 그사이 새 동전이 떨어지지 않게 나머지는 모두 쉰다
	await _until(func() -> bool:
		for row: Dictionary in rows.values():
			if row.state!="work":
				row.job = ""
		return m.swarm._flying.is_empty() and rows.values().all(func(row: Dictionary) -> bool: return row.job==""),40.)
	await _seconds(1.5)
	m.swarm.coins.clear()
	GS.ground_value = 0
	for i in 12:
		var at := Ground.nearest(Vector3(-4.+.7*i,0,-7.+3.*(i%3)),.22)
		GS.ground_value += 500
		m.swarm.coins.drop(500,at,0.,at)
	_stand(Vector3(0,0,11.),Vector3(0,.2,-2.))
	rows.red_panda.job = "gather"
	rows.red_panda.due = 0.
	var tidy := func() -> int: return m.swarm.coins.items.filter(func(c: Dictionary) -> bool: return c.has("tidy") and c.state=="rest").size()
	_check(await _until(func() -> bool: return tidy.call()>=6,30.)>=0.,"래서판다가 동전을 한곳에 모은다 (%d개)"%tidy.call())
	var heap: Array = m.swarm.coins.items.filter(func(c: Dictionary) -> bool: return c.has("tidy"))
	_check(heap.all(func(c: Dictionary) -> bool: return Vector2(c.end.x-chores.PILE.x,c.end.z-chores.PILE.z).length()<1.1),"모은 동전은 광장 한가운데에 있다")
	var packed := INF
	for a in heap.size():
		for b in range(a+1,heap.size()):
			packed = minf(packed,heap[a].end.distance_to(heap[b].end))
	_check(packed>.25,"모아 둔 동전이 서로 겹치지 않는다 (%.2fm)"%packed)
	_check(_on_ground_value()==6000 and GS.ground_value==6000,"모으는 동안 돈이 새지 않는다 (₩%d)"%_on_ground_value())
	# 휘파람을 불면 하던 일을 놓고 달려오고, 이고 있던 동전은 가져다준다
	await _until(func() -> bool: return rows.red_panda.state!="work",10.)
	m.spots.reset()
	for id: String in jobs:
		rows[id].job = jobs[id]
		rows[id].due = 0.
	await _until(func() -> bool: return rows.cat.bag.size()+rows.dog.bag.size()>=2,20.)
	var load_now: int = rows.cat.bag.size()+rows.dog.bag.size()
	for id: String in jobs:
		rows[id].since = 99.
	GS.whistle_cooldown_remaining = 0.
	var got: int = tally.friend
	m.whistle()
	await process_frame
	_check(jobs.keys().all(func(id: String) -> bool: return rows[id].state=="follow"),"휘파람을 불면 일하던 동물이 모두 달려온다")
	await _seconds(4.)
	_check(load_now>=2 and tally.friend-got>=load_now,"이고 있던 동전은 와서 건네준다 (%d개 중 %d개)"%[load_now,tally.friend-got])
	_check(await _until(func() -> bool: return rows.values().any(func(row: Dictionary) -> bool: return row.state=="work"),14.)>=0.,"다시 일하러 간다")
	# 다음 날 아침: 모두 제자리에서 새로 시작하고, 담당 동물이 맡은 살포기부터 들른다
	m.open_plaza()
	GS.day_on = false
	GS.start_day()
	GS.day_left = 1e6
	_check(machines.all(func(id: String) -> bool: return GS.machine_on(id)),"다음 날 아침에도 저절로 켜져 있다")
	await _seconds(2.)
	_check(GS.ground_value==_on_ground_value(),"아침의 바닥에는 어제 동전이 없다 (₩%d / ₩%d)"%[GS.ground_value,_on_ground_value()])
	var lost: Array = m.friends.rows.values().filter(func(row: Dictionary) -> bool: return row.state=="stay" and row.job!="fetch" and row.actor.position.distance_to(row.home)>2.6)
	_check(jobs.keys().all(func(id: String) -> bool: return m.friends.rows.has(id)) and lost.is_empty(),"저마다 제자리에서 다시 시작한다 %s"%[lost.map(func(row: Dictionary) -> String: return "%s %.1f"%[row.id,row.actor.position.distance_to(row.home)])])
	_check(await _until(func() -> bool: return m.friends.rows.values().filter(func(row: Dictionary) -> bool: return row.job=="tend" and row.state=="work").size()>=3,4.)>=0.,"담당 동물은 아침의 첫 일로 살포기에 간다")

# ---------------------------------------------------------------------------
# 손 도구 7종: 표의 숫자대로 나가고, 손과 도구가 제때 보이고, 먹이를 잃지 않는다
# ---------------------------------------------------------------------------
func _part_tools() -> void:
	await _open(func() -> void:
		_flock(60_000)
		GS.stage = 8
		GS.money = 2_000_000_000_000)
	m.looks.stage = 8
	var hands: Node = m.hands
	var t: Node3D = hands.tools
	var list: Array = IncData.tools().slice(1)
	_check(t.id=="" and not t.hold.visible,"처음에는 맨손이다")
	for tool: Dictionary in list:
		_check(t.HOLD.has(tool.id) and t.TIPS.has(tool.id) and t.SOUND.has(tool.mode) and t.has_method("_"+tool.mode),tool.id+": 쥔 모습, 안내 글, 소리, 쏘는 모양이 다 있다")
	var got := {"shots":0,"birds":0,"ctx":{}}
	GS.bait_throw_started.connect(func(ctx: Dictionary) -> void: got.ctx = ctx)
	GS.throw_resolved.connect(func(ctx: Dictionary, r: Dictionary) -> void:
		if ctx.helper=="":
			got.shots += 1
			got.birds += int(r.birds))
	# 저녁의 구구마켓에서 사면, 다음 날 아침에 손에 들려 있고 이름과 쓰는 법을 한 줄로 알린다
	_stand(Vector3(0,0,7.4),Vector3(0,.4,0))
	_hold("bread_soboro")
	_evening_phone()
	_check(GS.buy_tool(list[0].id),"저녁에 폰을 보며 첫 도구를 산다")
	await _seconds(.5)
	_check(not t.hold.visible and not hands.rig.visible and not hands.left_rig.visible,"폰을 보는 동안에는 손도 도구도 안 보인다")
	_check(t._loaves.all(func(loaf: Node3D) -> bool: return not loaf.visible),"도구에 담긴 먹이도 안 보인다")
	_check(not m.hud._banner.visible,"폰을 보는 동안에는 알림이 뜨지 않는다")
	_next_morning()
	_check(await _until(func() -> bool: return m.hud._banner.visible,2.)>=0.,"아침에 알림이 뜬다")
	var words: String = m.hud._banner_title.text+"|"+m.hud._banner_text.text
	_check(list[0].name in words and t.TIPS[list[0].id] in words,"무엇을 샀고 어떻게 쓰는지 알려 준다 (%s)"%words)
	await _seconds(.5)
	_check(t.id==list[0].id and t.hold.visible and hands.rig.visible,"새 도구를 들고 있다")
	for tool: Dictionary in list:
		var id: String = tool.id
		GS.buy_tool(id)
		_check(t.id==id and GS.equipped_tool_id==id,id+": 사면 바로 손에 든다")
		await _seconds(.6)
		var spot: Vector3 = m.camera.to_local(t.model.global_position)
		_check(t.hold.visible and spot.z<-.5 and absf(spot.x)<-spot.z and spot.y<0.,"%s: 눈앞에 들고 있다 %s"%[id,spot])
		# 한 번 쏘기
		_stand(Vector3(0,0,7.4),Vector3(0,.4,0))
		got.shots = 0
		got.birds = 0
		var pieces := [0,0,0]              # 정산하는 먹이, 닿을 수 없는 자리에 떨어진 먹이, 보이기만 하는 조각
		_check(await _throw_once(),id+": 눌러서 쏜다")
		await _until(func() -> bool:
			for fb: Dictionary in m.swarm._flying:
				if is_same(fb.ctx,got.ctx) and not fb.has("tested"):
					fb.tested = true
					pieces[2 if fb.has("cosmetic") else 0] += 1
					pieces[1] += int(not Ground.open(fb.end.x,fb.end.z))
			return false,2.4)
		_check(got.ctx.used==tool.breads,"%s: 먹이를 표에 적힌 %d개 던진다 (%d개)"%[id,tool.breads,got.ctx.used])
		_check(got.shots==1 and got.birds>0,"%s: 한 번에 한 번만 정산한다 (%d번, %d마리)"%[id,got.shots,got.birds])
		var flew: int = pieces[0]+(pieces[2] if tool.mode=="hold_minigun" else 0)     # 송풍기는 한 조각이 정산하고 나머지가 뒤따라 나간다
		_check((flew>=int(got.ctx.pieces) if tool.mode=="hold_minigun" else flew==int(got.ctx.pieces)) and got.ctx.pieces>=tool.pieces,"%s: 표에 적힌 만큼 나간다 (%d / %d조각)"%[id,flew,got.ctx.pieces])
		_check(pieces[1]==0,"%s: 다닐 수 있는 바닥에만 떨어진다 (%d개가 벗어남)"%[id,pieces[1]])
		_check(not GS.throw_locked and hands.can_click(),id+": 다시 쏠 수 있다")
		# 누르고 있으면 정해진 빠르기로 이어서 나간다
		for snap in [0,8]:
			GS.upgrades["upg_bait_rate"] = snap
			await _seconds(.3)
			var before: int = GS.count("throws")
			m._holding = true
			await _seconds(4.)
			m._holding = false
			m._wanted = 0.
			var want: float = 4./GS.throw_seconds()
			var shots: int = GS.count("throws")-before
			_check(absf(shots-want)<=1.05,"%s: 손목 스냅 %d단계에서 4초에 %.1f번 (%d번)"%[id,snap,want,shots])
			await _seconds(1.6)
		GS.upgrades.clear()
	# 드론은 조종기를 쥔 동안만 떠 있고, 엔딩 장면에서는 자리를 비운다
	GS.equip_tool("tool_07_drone")
	await _seconds(3.)
	_check(t._drone.visible and t._drone.position.y<Ground.height(0,0)+4.5,"드론이 보는 곳 위에 떠 있다 (%.1fm)"%t._drone.position.y)
	t.resting = true
	_check(await _until(func() -> bool: return not t._drone.visible,5.)>=0.,"엔딩이 시작되면 날아가 버린다")
	t.resting = false
	await _seconds(3.)
	GS.equip_tool("tool_03_slingshot")
	_check(await _until(func() -> bool: return not t._drone.visible,5.)>=0.,"다른 도구를 들면 날아가 버린다")
	# 아무리 쏘아도 도구가 비지 않고, 먹이를 바꿔 들면 그 먹이가 담긴다
	await _seconds(1.)
	_check(t.hold.visible and t._loaves[0].visible and t._food=="bread_soboro","도구에는 늘 먹이가 담겨 있다 (%s)"%t._food)
	_hold("feed_cheese")
	await _seconds(.2)
	_check(t._loaves[0].visible and t._food=="feed_cheese","먹이를 바꿔 들면 그 먹이가 담긴다")
	# 던지는 도중에 바꿔 쥐어도 먹이를 잃지 않고 손이 묶이지 않는다
	for pair: Array in [["tool_02_basket","tool_01_hand"],["tool_01_hand","tool_04_racket"]]:
		GS.equip_tool(pair[0])
		await _seconds(.8)
		_hold("bread_soboro")
		await _seconds(.4)
		got.shots = 0
		await _throw_once()
		await _seconds(.05)
		GS.equip_tool(pair[1])
		_check(await _until(func() -> bool: return got.shots==1,4.)>=0.,"%s로 던지다 바꿔도 새가 온다"%pair[0])
		_check(await _until(func() -> bool: return hands.can_click() and t.id==("" if pair[1]=="tool_01_hand" else pair[1]),2.)>=0.,"곧바로 %s(으)로 바꿔 쥔다"%pair[1])
	_check(not hands.held.visible,"도구를 쥐면 맨손에 들던 먹이는 안 보인다")
	GS.equip_tool("tool_01_hand")
	_hold("bread_redbean")
	await _seconds(.3)
	_check(not t.hold.visible and t._loaves.is_empty() and hands.rig.visible and hands.held.visible,"맨손으로 돌아오면 먹이를 손에 쥔다")
	GS.dispensers.clear()
	await _seconds(7.)
	_check(m.swarm._flying.is_empty() and t._stream.is_empty(),"날아가던 것이 모두 정리된다")
	_specks_match("도구를 다 쓴 뒤")
	_check(GS._pending.is_empty(),"정산을 기다리는 것이 없다")
	_check(t.get_child_count()<=1,"빛기둥과 바게트가 남지 않는다 (%d)"%t.get_child_count())

# ---------------------------------------------------------------------------
# 움직임 명세 (docs/animation_spec.md 1장과 3장): 도구와 비둘기의 박자
# ---------------------------------------------------------------------------
## 도구를 들고 한 번 쏜 뒤 [방아쇠를 당긴 뒤 흐른 시간, watch가 돌려준 값]을 프레임마다 적는다.
func _film(tool: String, seconds: float, watch: Callable) -> Array:
	GS.equip_tool(tool)
	await _seconds(2.6)
	_stand(Vector3(0,0,7.4),Vector3(0,.4,0))
	await _throw_once()
	var rows := []
	for i in int(seconds*FPS):
		rows.append([m.hands.tools._since,watch.call()])
		await process_frame
	return rows

func _shape_of(model: Node3D, shape: String) -> float:
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var at := part.find_blend_shape_by_name(shape)
		if at>=0:
			return part.get_blend_shape_value(at)
	return -1.

func _part_manners() -> void:
	await _open(func() -> void:
		_flock(900_000_000)
		GS.stage = 8
		GS.money = 2_000_000_000_000)
	m.looks.stage = 8
	_hold("bread_soboro")
	for tool: Dictionary in IncData.tools().slice(1):
		GS.buy_tool(tool.id)
	var t: Node3D = m.hands.tools
	var between := func(rows: Array, from: float, to: float) -> Array:
		return rows.filter(func(row: Array) -> bool: return row[0]>=from and row[0]<=to).map(func(row: Array) -> Variant: return row[1])
	# 소쿠리: 0.22초에 가장 멀리 털어 낸다
	var rows: Array = await _film("tool_02_basket",1.2,func() -> float: return t.hold.position.z)
	var far: Array = rows.reduce(func(a: Array, b: Array) -> Array: return b if b[1]<a[1] else a)
	_check(absf(far[0]-.22)<.03 and far[1]<t.HOLD.tool_02_basket.at.z-.15,"소쿠리: 0.22초에 앞으로 휙 턴다 (%.2f초)"%far[0])
	# 새총: 0.10초 동안 당기고 놓으면 고무줄이 떤다
	rows = await _film("tool_03_slingshot",1.,func() -> float: return _shape_of(t.model,"Pull"))
	_check(between.call(rows,.095,.128).min()>.95,"새총: 0.10초에 다 당긴다 %s"%[between.call(rows,.095,.128)])
	_check(between.call(rows,.15,.40).min()<.1,"새총: 놓으면 고무줄이 튕긴다")
	# 라켓: 0.18초에 친다
	rows = await _film("tool_04_racket",.6,func() -> bool: return m.swarm._flying.any(func(fb: Dictionary) -> bool: return fb.ctx.helper==""))
	var hit: Array = rows.filter(func(row: Array) -> bool: return row[1])
	_check(not hit.is_empty() and absf(hit[0][0]-.18)<.035,"라켓: 0.18초에 부순다 (%.2f초)"%(hit[0][0] if not hit.is_empty() else -1.))
	# 송풍기: 누르는 동안 떨면서 뒤로 밀려난다
	GS.equip_tool("tool_05_blower")
	await _seconds(2.)
	var home: Vector3 = t.HOLD.tool_05_blower.at
	m._holding = true
	await _seconds(.5)
	var pushed := []
	var turns := 0
	var was := 0.
	var way := 0.
	for i in 60:
		await process_frame
		pushed.append(t.hold.position.z-home.z)
		var step: float = t.hold.position.x-was
		turns += int(step*way<0.)
		was = t.hold.position.x
		way = step
	m._holding = false
	m._wanted = 0.
	_check(pushed.min()>.035 and turns>20,"송풍기: 밀려난 채로 부르르 떤다 (%.3fm, %d번)"%[pushed.min(),turns])
	await _seconds(1.5)
	_check(absf(t.hold.position.z-home.z)<.02,"송풍기: 놓으면 제자리로 온다")
	# 바주카: 크게 밀리고 들렸다가 0.45초에 돌아온다
	rows = await _film("tool_06_bazooka",1.,func() -> Vector2: return Vector2(t.hold.position.z-t.HOLD.tool_06_bazooka.at.z,rad_to_deg(t.hold.basis.get_euler().x)-t.HOLD.tool_06_bazooka.turn.x))
	var kick: Array = between.call(rows,.06,.2)
	_check(kick.any(func(v: Vector2) -> bool: return v.x>.18 and v.y>12.),"바주카: 뒤로 밀리며 포구가 들린다 %s"%[kick])
	_check(between.call(rows,.75,1.).all(func(v: Vector2) -> bool: return absf(v.x)<.03 and absf(v.y)<4.),"바주카: 다시 겨눈다")
	_check(absf(t.HOLD.tool_06_bazooka.long-.62)<.01 and between.call(rows,.52,.56).all(func(v: Vector2) -> bool: return absf(v.x)<.04),"바주카: 0.45초에 제자리로 떨어진다")
	# 드론 조종기: 부를 때는 노란 불이 다다닥, 기다릴 때는 초록 불이 천천히
	var lamp := func() -> Array: return [t._lamps[0].visible,(t._lamps[0].get_child(0).material_override as StandardMaterial3D).albedo_color.is_equal_approx(t.LAMPS[1])]
	rows = await _film("tool_07_drone",2.4,lamp)
	var blinks := func(list: Array) -> int:
		var n := 0
		for i in range(1,list.size()):
			n += int(list[i][0]!=list[i-1][0])
		return n
	var calling: Array = between.call(rows,.02,.58)
	var waiting: Array = between.call(rows,.8,2.4)
	_check(calling.all(func(v: Array) -> bool: return v[1]) and blinks.call(calling)>=7,"드론: 부르는 동안 노란 불이 빠르게 깜빡인다 (%d번)"%blinks.call(calling))
	_check(waiting.all(func(v: Array) -> bool: return not v[1]) and blinks.call(waiting)<=4,"드론: 기다릴 때는 초록 불이 천천히 깜빡인다 (%d번)"%blinks.call(waiting))
	GS.equip_tool("tool_01_hand")
	# 비둘기: 0.14초에 콕, 내려앉으면 0.82로 눌렸다가 1로
	_check(is_equal_approx(ToonFactory.peck_pulse(ToonFactory.STRIKE),1.) and ToonFactory.peck_pulse(.14)<.001 and ToonFactory.peck_pulse(0.)<.001,"0.14초에 한 번 쪼고 고개를 든다")
	_check(absf(ToonFactory.squash(0.)-.82)<.001 and absf(ToonFactory.squash(.5)-1.)<.001 and range(50).all(func(i: int) -> bool: return ToonFactory.squash(i*.01)<1.05),"내려앉으면 0.82로 눌렸다가 1로 돌아온다")
	var flock: Node3D = m.swarm.flock
	var wrong := []
	for tier in 8:
		var meshes: Array = range(flock.NEAR).map(func(k: int) -> Mesh: return flock._meshes[tier*flock.NEAR+k].mesh)+range(flock.NEAR).map(func(k: int) -> Mesh: return flock._roof[tier*flock.NEAR+k].mesh)+flock._sky_birds.slice(tier*2,tier*2+2)
		for mesh: Mesh in meshes:
			var skin := mesh.surface_get_material(0) as ShaderMaterial
			while skin:
				var habit: Variant = skin.get_shader_parameter("habit")
				if int(habit if habit!=null else 0)!=(tier if tier in [1,4,6,7] else 0):
					wrong.append([tier,habit])
				skin = skin.next_pass as ShaderMaterial
	_check(wrong.is_empty(),"공작·힙합·제왕·천사가 어디에 있든 제 버릇을 지닌다 %s"%[wrong])
	_stand(Vector3(0,0,7.),Vector3(0,.4,0))
	var low := 9.                 # 가장 눌린 키 (1이 제 키)
	var nods := 0
	var pecks := 0
	var turned := [0.,0.]
	for i in int(14*FPS):
		await process_frame
		for k in flock.count.x:
			if flock._level[k]>1:
				continue
			low = minf(low,flock._frame(k).basis.y.length()/flock._scale(k))
			if flock._st[k]==flock.B.IDLE:
				var dip: float = flock._pose[k].b
				nods += int(dip>.08 and dip<.22)
				pecks += int(dip>.9)
				turned[0] = minf(turned[0],flock._look[k])
				turned[1] = maxf(turned[1],flock._look[k])
	_check(low>.81 and low<.86,"뛰었다 내려앉은 새가 납작해진다 (%.2f)"%low)
	_check(nods>30 and pecks>10 and turned[0]<-.2 and turned[1]>.2,"서 있을 때 까딱이고, 두리번거리고, 바닥을 쫀다 (%d, %d, %s)"%[nods,pecks,turned])
	var pace: Array = await _stroll(flock)
	_check(pace[1]<pace[0]*.75 and pace[1]>.1,"황금 제왕은 거만하게 천천히 걷는다 (%.2f, 여느 비둘기 %.2fm/초)"%[pace[1],pace[0]])

## 모두에게 같은 길(1.9m)을 걷게 하고, 걸음이 붙은 뒤 1초 동안 간 거리를 잰다: [여느 비둘기, 황금 제왕]의 가운뎃값
func _stroll(flock: Node3D) -> Array[float]:
	var walkers := {}
	var roam: float = 1.-smoothstep(40.,360.,float(flock.count.x))*.75      # 새가 많으면 자리를 좁혀 거니는 만큼
	for k in flock.count.x:
		if flock._level[k]<=1 and flock._st[k]<=flock.B.LOOK and flock._air[k]==0 and _at_ease(flock,k):
			var way: Vector3 = (flock.positions[k]-m.player.at)*Vector3(1,0,1)
			flock._set_state(k,flock.B.WANDER,3.,(flock.positions[k]+way.normalized()*1.9-flock._home[k])/roam)
			walkers[k] = Vector3.ZERO
	await _seconds(.5)
	for k: int in walkers:
		walkers[k] = flock.positions[k]
	await _seconds(1.)
	var gone := [[],[]]
	for k: int in walkers:
		if flock._st[k]==flock.B.WANDER:             # 그새 다투거나 폴짝 뛴 새는 뺀다
			(gone[int(flock._tier[k]==flock.EMPEROR)] as Array).append(Vector2(flock.positions[k].x-walkers[k].x,flock.positions[k].z-walkers[k].z).length())
	var out: Array[float] = [0.,9.]
	for g in 2:
		if not gone[g].is_empty():
			gone[g].sort()
			out[g] = gone[g][gone[g].size()/2]
	return out

## 사람에게 밀리지 않을 만큼 떨어져 있는 새
func _at_ease(flock: Node3D, i: int) -> bool:
	return flock.positions[i].distance_squared_to(m.player.at)>9.

# ---------------------------------------------------------------------------
# 자동 살포기: 정해진 자리에 내려앉아 저절로 뿌린다
# ---------------------------------------------------------------------------
func _part_feeders() -> void:
	await _open(func() -> void:
		_flock(60_000)
		GS.stage = 3
		GS.money = 2_000_000_000)
	m.looks.stage = 3
	GS.counts = {"throws":30,"picked":30,"whistles":10,"charged":5,"pets":5}      # 처음 하는 조작의 안내가 끼어들지 않게
	var f: Node3D = m.feeders
	var slots: Dictionary = f.SLOTS
	var ids: Array = IncData.dispensers().map(func(def: Dictionary) -> String: return def.id)
	_check(slots.keys()==ids,"네 살포기마다 자리가 있다")
	for id: String in ids:
		var at: Vector3 = slots[id].at
		var reach: float = maxf(slots[id].block.length(),slots[id].round)
		_check(Ground.clear(at.x,at.z,reach),id+": 놓기 전에는 빈자리다")
		for other: String in ids:
			if other!=id:
				_check(f._far(at,slots[other].at)>3.,"%s와 %s가 넉넉히 떨어져 있다"%[id,other])
		for who: String in m.friends.LIVES:
			var life: Dictionary = m.friends.LIVES[who]
			if not life.has("perch"):
				_check(f._far(at,life.at)>reach+.45,"%s의 자리를 깔고 앉지 않는다 (%s)"%[who,id])
	# 저녁에 산 것은 다음 날 아침 하늘에서 떨어진다
	var fired := {}
	var settled := {}
	var born := {}                    # 살포기마다 쏘고 나서 정산될 때까지 걸린 가장 긴 시간
	GS.dispenser_fired.connect(func(id: String, _ctx: Dictionary) -> void:
		if f.rows.has(id) and f.rows[id].state=="work" and not f.resting:
			fired[id] = int(fired.get(id,0))+1)
	GS.throw_resolved.connect(func(ctx: Dictionary, r: Dictionary) -> void:
		settled[ctx.helper] = int(settled.get(ctx.helper,0))+1
		born[ctx.helper] = int(born.get(ctx.helper,0))+int(r.birds))
	_evening_phone()
	_check(GS.buy_dispenser(ids[0]),"저녁의 구구마켓에서 첫 살포기를 산다")
	await _seconds(1.)
	_check(f.rows.is_empty(),"폰을 보는 동안에는 떨어지지 않는다")
	_next_morning()
	var cries := [0,0]                # 떨어지는 동안 본 프레임과, 그동안 머리 위의 말이 떠 있던 프레임
	_check(await _until(func() -> bool:
		if f.rows.has(ids[0]) and f.rows[ids[0]].state=="fall":
			cries[0] += 1
			cries[1] += int(f.rows[ids[0]].cry.visible)
		return f.rows.has(ids[0]) and f.rows[ids[0]].state=="work",4.)>=0.,"아침에 자리에 내려앉는다")
	_stand(Vector3(0,0,7.4),Vector3(0,1.,0))
	await _seconds(.1)
	_check(cries[0]>10 and cries[1]==0 and f.rows[ids[0]].cry.visible and f.rows[ids[0]].cry.text==f.ASLEEP,"내려앉은 뒤에 '%s'가 뜬다 (떨어지는 %d프레임 가운데 %d프레임)"%[f.rows[ids[0]].cry.text,cries[0],cries[1]])
	var first: Vector3 = slots[ids[0]].at
	_check(not Ground.open(first.x,first.z),"선 자리는 지나갈 수 없다")
	_check(await _until(func() -> bool: return m.hud._banner.visible and IncData.get_dispenser(ids[0]).name in m.hud._banner_title.text and "E를 누르면" in m.hud._banner_text.text,6.)>=0.,"무엇이 왔고 어떻게 켜는지 알린다 (%s · %s)"%[m.hud._banner_title.text,m.hud._banner_text.text])
	# 자리에 서 있으면 비켜설 때까지 기다린다
	var second: Vector3 = slots[ids[1]].at
	_stand(second,second+Vector3(0,1.,-3))
	GS.buy_dispenser(ids[1])
	await _seconds(1.5)
	_check(not f.rows.has(ids[1]),"사람 머리 위로는 떨어지지 않는다")
	_stand(second+Vector3(-2.4,0,1.),second+Vector3.UP*.5)
	_check(await _until(func() -> bool: return f.rows.has(ids[1]) and f.rows[ids[1]].state=="work",2.)>=0.,"비켜서면 떨어진다")
	for id: String in ids.slice(2):
		GS.buy_dispenser(id)
	_check(await _until(func() -> bool: return f.rows.size()==4 and f.rows.values().all(func(row: Dictionary) -> bool: return row.state=="work"),5.)>=0.,"네 대가 모두 선다")
	for id: String in ids:
		var at: Vector3 = slots[id].at
		for way: Vector3 in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
			_check(not Ground.path(m.player.START,Ground.nearest(at+way*1.5,.3)).is_empty(),"%s 둘레로 돌아갈 수 있다"%id)
		var stop: float = await _charge(at,Vector3(0,0,2.6) if id!=ids[3] else Vector3(-2.6,0,0))
		_check(stop>maxf(slots[id].round,slots[id].block.x)+.1,"%s에 부딪히면 멈춘다 (%.2fm)"%[id,stop])
	# 꺼져 있으면 아무것도 뿌리지 않고 축 처져 있다
	_stand(Vector3(0,0,7.4),Vector3(0,1.,0))
	await _seconds(2.6)
	_check(ids.all(func(id: String) -> bool: return not GS.machine_on(id) and f.rows[id].cry.visible and f.rows[id].tired>.99) and fired.is_empty(),"켜기 전에는 잠들어 있다 %s"%fired)
	# 다가가서 E로 켠다. 왼쪽 단추는 먹이를 던질 뿐이다
	for id: String in ids:
		var row: Dictionary = f.rows[id]
		_check(await _face(id),"%s: 다가가면 E로 켤 수 있다고 알려 준다 (%s, %s)"%[id,m._aim.get("label",""),m._aim.get("key","")])
		_check(m._aim.label==slots[id].name+" 가동!" and m.hud._prompt.visible and not row.cry.visible,"%s: 머리 위의 말은 안내에 자리를 내준다 (%s)"%[id,m._aim.label])
		if id==ids[0]:
			var throws: int = GS.count("throws")
			_mouse(true)
			_mouse(false)
			await _until(func() -> bool: return GS.count("throws")>throws,1.5)
			_check(GS.count("throws")==throws+1 and not GS.machine_on(id),"살포기를 보며 왼쪽 단추를 누르면 먹이를 던진다")
			await _face(id)
		_key(KEY_E)
		_key(KEY_E)                            # 두 번 눌러도 한 번만 켜진다
		_check(GS.machine_on(id) and GS.hand_switched(id)==1 and is_equal_approx(GS.machines[id],IncData.WARM_UP),"%s: E를 누르면 켜진다"%id)
		var away: Vector3 = Ground.nearest(slots[id].at+Vector3(1.1,0,5.6),.32)
		_stand(away,slots[id].at+Vector3.UP*.6)
		await _seconds(1.)
		_check(m._aim.get("key","")!="E" and row.cry.visible and row.cry.text==f.WARMING and row.tired<.01 and not fired.has(id),"%s: 켜고 나면 잠시 예열한다 (%s)"%[id,row.cry.text])
		var warm: float = await _until(func() -> bool: return fired.has(id),6.)
		_check(absf(warm+1.-IncData.WARM_UP)<.15 and not row.cry.visible,"%s: %.1f초 뒤에 첫 먹이가 나온다"%[id,warm+1.])
	# 움직임과 뿌리기
	_stand(Vector3(0,0,7.4),Vector3(0,1.,0))
	await _seconds(1.)
	fired.clear()
	settled.clear()
	var seen := {"turn":{},"arm":[0.,-9.],"open":[1.,0.],"kick":[0.,0.],"off":0,"near":INF,"pieces":0,"left":0,"body":[1.,1.],"glow":[1.,0.],"back":0.,"shake":0.,"quick":0.}
	var heading: float = f.rows[ids[3]].turn
	for i in int(12*FPS):
		await process_frame
		seen.arm[0] = minf(seen.arm[0],f.rows[ids[1]].move.rotation.x)
		seen.arm[1] = maxf(seen.arm[1],f.rows[ids[1]].move.rotation.x)
		seen.body[0] = minf(seen.body[0],f.rows[ids[1]].model.scale.y)
		seen.body[1] = maxf(seen.body[1],f.rows[ids[1]].model.scale.y)
		var glow: float = f._paint(f.rows[ids[2]]).get_shader_parameter("glow")
		seen.glow[0] = minf(seen.glow[0],glow)
		seen.glow[1] = maxf(seen.glow[1],glow)
		seen.back = maxf(seen.back,f.rows[ids[3]].move.position.distance_to(f.rows[ids[3]].rest))
		seen.shake = maxf(seen.shake,absf(f.rows[ids[0]].move.rotation.x))
		seen.quick = maxf(seen.quick,absf(angle_difference(heading,f.rows[ids[3]].turn))*FPS)
		heading = f.rows[ids[3]].turn
		var drawer := _slid(f,ids[2],"Drawer")
		seen.open[0] = minf(seen.open[0],drawer)
		seen.open[1] = maxf(seen.open[1],drawer)
		for k in 2:
			seen.kick[k] = maxf(seen.kick[k],_slid(f,ids[3],["MuzzleLeft","MuzzleRight"][k]))
		seen.turn[roundi(f.rows[ids[3]].turn/(PI*.25))%8] = true
		for fb: Dictionary in m.swarm._flying:
			if fb.ctx.helper in ids and not fb.has("tested"):
				fb.tested = true
				seen.pieces += 1
				seen.off += int(not Ground.open(fb.end.x,fb.end.z))
				seen.near = minf(seen.near,f._far(fb.end,m.player.at))
				var root: Node3D = f.rows[fb.ctx.helper].root
				seen.left += int(fb.start.distance_to(root.position)>1.7)
	_check(seen.arm[0]<-.95 and seen.arm[1]>.12 and seen.arm[1]<.2,"투석기 팔이 뒤로 젖혔다가 넘어가고 다시 감긴다 %s"%[seen.arm])
	_check(seen.body[0]<.88 and seen.body[0]>.80 and seen.body[1]>1.12 and seen.body[1]<1.2,"투석기의 몸이 눌렸다 늘어난다 %s"%[seen.body])
	_check(seen.glow[0]<.12 and seen.glow[1]>.5,"배급기 간판이 은은히 깜빡이다가 내놓을 때 번쩍한다 %s"%[seen.glow])
	_check(seen.shake>.005 and seen.shake<.03,"스프링클러가 달달 떤다 (%.3f)"%seen.shake)
	_check(seen.open[0]<.01 and seen.open[1]>.98,"배급기 서랍이 열렸다 닫힌다 %s"%[seen.open])
	_check(seen.kick[0]>.6 and seen.kick[1]>.6,"포구가 번갈아 밀린다 %s"%[seen.kick])
	_check(seen.back>.04 and seen.back<.1,"쏠 때마다 포탑의 윗몸이 뒤로 밀린다 (%.3fm)"%seen.back)
	_check(seen.quick<f.SCAN*1.05,"포탑은 천천히 돈다 (%.2frad/초)"%seen.quick)
	_check(seen.pieces>30 and seen.off==0,"먹이는 다닐 수 있는 바닥에만 떨어진다 (%d개 가운데 %d개)"%[seen.pieces,seen.off])
	_check(seen.left==0,"먹이가 살포기에서 나온다")
	_check(seen.near>1.,"사람 발밑에는 떨어지지 않는다 (%.2fm)"%seen.near)
	for id: String in ids:
		var every: float = GS.dispenser_every(id)
		_check(absf(int(fired.get(id,0))-12./every)<=1.,"%s: %.1f초마다 뿌린다 (12초에 %d번)"%[id,every,int(fired.get(id,0))])
		_check(absi(int(fired.get(id,0))-int(settled.get(id,0)))<=2 and int(born.get(id,0))>0,"%s: 쏠 때마다 새가 온다 (%d번, %d마리)"%[id,int(settled.get(id,0)),int(born.get(id,0))])
	var round: float = await _until(func() -> bool:
		seen.turn[roundi(f.rows[ids[3]].turn/(PI*.25))%8] = true
		return seen.turn.size()==8,12.)
	_check(round>=0.,"포탑이 온 광장을 훑는다 (한 바퀴에 %.0f초쯤)"%(12.+round))
	# 네 대가 다 돌아도 사람이 던지면 새가 넉넉히 몰려온다
	var flock: Node3D = m.swarm.flock
	_check(await _throw_once(),"그 사이에도 던질 수 있다")
	var mine := [Vector3.INF]
	GS.throw_resolved.connect(func(ctx: Dictionary, _r: Dictionary) -> void:
		if ctx.helper=="":
			mine[0] = m.swarm._points[0])
	await _until(func() -> bool: return mine[0]!=Vector3.INF,4.)
	await _seconds(.1)
	var eager := 0
	for i in flock.count.x:
		eager += int(flock._focus[i].distance_to(mine[0])<2.2 and flock._st[i]>=flock.B.FEED)
	_check(eager>=24,"살포기에 새를 다 빼앗기지 않는다 (%d마리가 달려온다)"%eager)
	# 화면이 느려도 한 번도 거르지 않는다
	fired.clear()
	settled.clear()
	Engine.max_fps = 0
	for i in 40:
		GS.advance(.25)
		f._process(.25)
		m.swarm._process(.25)
	await _seconds(1.6)
	for id: String in ids:
		_check(int(fired[id])>=int(10./GS.dispenser_every(id)) and absi(int(fired[id])-int(settled[id]))<=2,"%s: 느린 화면에서도 거르지 않는다 (%d/%d)"%[id,int(settled[id]),int(fired[id])])
	# 먹이를 바꿔 들면 살포기도 그 먹이를 뿌린다
	_hold("bread_redbean")
	var foods := {}
	var on_fire := func(id: String, ctx: Dictionary) -> void: foods[id] = ctx.bait_def.id
	GS.dispenser_fired.connect(on_fire)
	await _seconds(5.5)
	GS.dispenser_fired.disconnect(on_fire)
	_check(foods.size()==4 and foods.values().all(func(id: String) -> bool: return id=="bread_redbean") and f.rows[ids[1]].food=="bread_redbean","살포기는 지금 든 먹이를 뿌린다 %s"%foods)
	# 키우면 커진다
	var small: float = f.rows[ids[0]].root.scale.x
	for k in 9:
		GS.buy_dispenser(ids[0])
	_check(GS.dispenser_maxed(ids[0]) and not GS.buy_dispenser(ids[0]),"열 단계까지 키운다")
	await _seconds(1.2)
	_check(f.rows[ids[0]].root.scale.x>small*1.1 and f.rows.size()==4,"키울수록 몸집이 커진다 (%.2f → %.2f)"%[small,f.rows[ids[0]].root.scale.x])
	# 열 단계면 훨씬 자주 뿌리고, 동작이 그만큼 빨라져 거르지 않는다
	GS.dispensers = {ids[0]:10,ids[1]:10,ids[2]:10,ids[3]:10}
	for id: String in ids:
		GS._auto_wait[id] = .1                     # 첫 단계의 긴 쉬는 시간이 남아 있지 않게
	_stand(Vector3(0,0,7.4),Vector3(0,1.,0))
	await _seconds(1.)
	fired.clear()
	settled.clear()
	var arm := [0.,-9.]
	for i in int(8*FPS):
		await process_frame
		arm = [minf(arm[0],f.rows[ids[1]].move.rotation.x),maxf(arm[1],f.rows[ids[1]].move.rotation.x)]
	for id: String in ids:
		var every: float = GS.dispenser_every(id)
		_check(every<IncData.get_dispenser(id).slow*.45 and absf(int(fired.get(id,0))-8./every)<=1.5 and absi(int(fired.get(id,0))-int(settled.get(id,0)))<=3,"%s: 10단계에서는 %.2f초마다 뿌린다 (8초에 %d번, 정산 %d번)"%[id,every,int(fired.get(id,0)),int(settled.get(id,0))])
	_check(arm[0]<-.9 and arm[1]>.1,"빨라져도 투석기의 팔은 끝까지 넘어갔다가 다 감긴다 %s"%[arm])
	# 메뉴를 열면 멈춘다
	GS.paused = true
	var held: float = f.rows[ids[0]].turn
	fired.clear()
	await _seconds(3.)
	_check(is_equal_approx(held,f.rows[ids[0]].turn) and fired.is_empty(),"멈춤 화면에서는 쉰다")
	GS.paused = false
	# 다음 날 아침: 꺼진 채 말없이 제자리에 있다
	_next_morning()
	_check(f.rows.size()==4 and f.rows.values().all(func(row: Dictionary) -> bool: return row.state=="work" and row.model.position.is_zero_approx()) and GS.machines.is_empty(),"다음 날 아침에는 모두 꺼진 채 서 있다")
	for id: String in ids:
		_check(not Ground.open(slots[id].at.x,slots[id].at.z),id+": 그 자리는 여전히 지나갈 수 없다")
		_check(is_equal_approx(f.rows[id].root.scale.x,f.size_at(GS.dispenser_level(id))),id+": 키운 만큼 크다")
	# 기계 앞에 바짝 서도 머리 위의 말이 화면 위의 마릿수나 남은 시간과 겹치지 않는다
	await _seconds(1.2)
	var under := 0.
	for part: Control in [m.hud.goal,m.hud.clock]:
		under = maxf(under,part.get_global_rect().end.y)
	var shown := 0
	for level: int in [1,10]:
		for id: String in ids:
			var one: Dictionary = f.rows[id]
			var grown: Vector3 = one.root.scale
			one.root.scale = Vector3.ONE*f.size_at(level)
			for far: float in [1.5,2.2,2.9,4.2,5.4]:
				for up: float in [.55,1.2]:                # 기계를 볼 때와 그 위를 볼 때
					_stand(Ground.nearest(slots[id].at+Vector3(.35,0,1.).normalized()*far,.32),slots[id].at+Vector3.UP*one.def.tall*up)
					await _seconds(.05)
					if not one.cry.visible:
						_check(one.eyed or far<5.,"%s %d단계: %.1fm 앞에서 켜라고 알려 준다"%[id,level,far])
						continue
					shown += 1
					var at: Vector3 = m.camera.global_transform.affine_inverse()*one.cry.global_position
					var tall: float = -at.z*tan(deg_to_rad(m.camera.fov*.5))/360.
					var top: float = 360.-(at.y+.10)/tall
					_check(top>=under-2. or far>=5.,"%s %d단계: %.1fm 앞에서 말이 화면 위의 정보와 겹치지 않는다 (%.0f / %.0f)"%[id,level,far,top,under])
			one.root.scale = grown
	_check(shown>=8,"머리 위의 말을 %d번 보았다"%shown)
	# 고슴도치가 있으면 예열하지 않는다
	GS._join("hedgehog")
	fired.clear()
	_check(await _face(ids[2]),"배급기를 겨눈다")
	_key(KEY_E)
	await _seconds(.3)
	_check(fired.get(ids[2],0)==1 and not f.rows[ids[2]].cry.visible,"고슴도치가 있으면 켜자마자 나온다 %s"%fired)

# ---------------------------------------------------------------------------
# 담당 동물: 살포기를 손으로 몇 번 켜면 찾아오고, 그 뒤로는 아침마다 대신 켠다
# ---------------------------------------------------------------------------
func _part_switch() -> void:
	var id := "auto_01_sprinkler"
	var rat := IncData.get_companion("rat")
	await _open(func() -> void:
		_flock(60_000)
		for def in IncData.companions():       # 이미 만난 동물들
			if def.by=="pigeons_total" and def.need<=70_000:
				GS._join(def.id)
		GS.counts = {"throws":30,"picked":30,"whistles":10,"charged":5,"pets":5}      # 처음 하는 조작의 안내도, 다른 동물도 끼어들지 않게
		GS.dispensers = {id:1})
	var toast: Control = m.hud.toast
	_check(not GS.has_companion("rat") and m.friends.rows.size()>5 and not m.friends.rows.has("rat"),"스프링클러를 막 샀을 때 시궁쥐는 아직 없다")
	_check(await _until(func() -> bool: return m.hud._guide.visible and "E를 누르면" in m.hud._guide.text,2.)>=0.,"처음에는 켜는 법을 알려 준다 (%s)"%m.hud._guide.text)
	for k in rat.need-1:
		_check(not GS.machine_on(id) and await _face(id),"%d번째 아침: 꺼져 있다"%(k+1))
		_key(KEY_E)
		var left: int = rat.need-k-1
		_check("새 친구까지 %d번 더 켜기"%left in m.hud.notes.texts() and not GS.has_companion("rat"),"%d번째: 얼마나 남았는지 알려 준다 %s"%[k+1,m.hud.notes.texts()])
		await _seconds(.5)
		_check(not m.hud._guide.visible or not "E를 누르면" in m.hud._guide.text,"한 번 켜 본 뒤에는 켜는 법을 더 알려 주지 않는다")
		_next_morning()
		await _seconds(.2)
	m.hud.notes.clear()
	await _face(id)
	_key(KEY_E)
	_check(GS.has_companion("rat") and not m.hud.notes.texts().any(func(words: String) -> bool: return "새 친구까지" in words),"%d번째에 시궁쥐가 온다 %s"%[rat.need,m.hud.notes.texts()])
	var shown: float = await _until(func() -> bool: return toast.holding(),2.)
	_check(shown>=0. and shown<1. and toast.row.id=="rat" and GS.paused,"시궁쥐를 소개한다 (%.2f초 뒤)"%shown)
	await _seconds(.7)
	toast.close()
	_check(await _until(func() -> bool: return m.friends.rows.has("rat"),12.)>=0.,"시궁쥐가 광장에 들어온다")
	# 다음 날부터는 저절로 켜져 있고, 시궁쥐가 와서 살핀다
	_next_morning()
	_check(GS.machine_on(id) and GS.hand_switched(id)==rat.need and m.hud.notes.texts().is_empty(),"그 뒤로는 아침마다 저절로 켜진다 (손으로 %d번)"%GS.hand_switched(id))
	var row: Dictionary = m.friends.rows.rat
	_check(await _until(func() -> bool: return row.state=="work" and row.task.get("step","")=="pat",15.)>=0.,"시궁쥐가 스프링클러 곁에 와서 두드린다")

# ---------------------------------------------------------------------------
# 하루의 끝: 시장님 쫓아내기 → 정산 → 구구마켓 → 셔터 → 다음 날 아침
# ---------------------------------------------------------------------------
func _part_day() -> void:
	await _open(func() -> void: GS.money = 700)
	var hud: CanvasLayer = m.hud
	var eve: Node3D = m.evening
	var page: Control = eve.page
	var books := []
	GS.day_ended.connect(func(result: Dictionary) -> void: books.append(result))
	GS.day_seconds = 45.
	GS.day_left = 30.
	for i in 3:
		await _throw_once()
		await _until(func() -> bool: return m.hands.can_click() and GS._pending.is_empty(),4.)
	# 마지막 한 조각은 날아가는 중에 해가 진다. 그것까지 오늘 몫이다
	m.press()
	m._holding = false
	await _until(func() -> bool: return not GS._pending.is_empty(),2.)
	var won: int = GS.day_won
	var ground: int = GS.ground_value
	# 하트가 피고 색종이가 날리는 한가운데서 하루가 끝난다
	m.fx.hearts(Vector3(0,1,2),6)
	m.fx.ring(Vector3(0,.1,2),4.,9.,Color.WHITE)
	m.confetti.burst(Vector3(0,.4,2))
	GS.day_left = .01
	await _until(func() -> bool: return eve.on(),1.)
	_check(books.size()==1 and books[0].birds==4 and books[0].day==1 and books[0].record and books[0].won>=won+roundi(ground*.5/10.)*10,"날아가던 먹이까지 세어 오늘의 장부를 적는다 %s"%[books])
	_check(eve.phase==eve.CHASE and not m.can_act() and hud.cinematic,"해가 지면 시장님이 쫓아낸다")
	await process_frame
	var drawn := _still_drawn()
	_check(drawn.has("coins") and drawn.has("fx") and drawn.has("confetti"),"쫓겨나는 동안은 동전과 하트와 색종이가 그대로 보인다 %s"%[drawn])
	_check(not hud._play.visible and not m.hands.rig.is_visible_in_tree(),"화면 정보와 손을 치운다")
	# 1.5초 동안: 달려와 코앞에서 밀어낸다. 무엇을 눌러도 건너뛰거나 메뉴가 열리지 않는다
	var near := 99.
	var back := 0.
	var eye: Vector3 = m.camera.global_position
	var flying := 0
	var took := 0.
	while eve.phase==eve.CHASE and took<4.:
		if int(took*FPS)%9==0:
			for key in [KEY_SPACE,KEY_ESCAPE,KEY_TAB,KEY_Q,KEY_E]:
				_key(key)
			_mouse(true)
			_mouse(false)
		await process_frame
		took += 1./FPS
		if eve._mayor and eve._mayor.visible:
			near = minf(near,Vector2(eve._mayor.position.x-m.player.at.x,eve._mayor.position.z-m.player.at.z).length())
		back = maxf(back,m.camera.global_position.distance_to(eye))
		flying = maxi(flying,m.swarm.flock.count.y if "count" in m.swarm.flock else 0)
	_check(absf(took-1.5)<.1,"쫓아내기는 1.5초다 (%.2f초)"%took)
	_check(near<1.4 and back>1.8,"코앞(%.2fm)까지 달려와 %.1fm 밀어낸다"%[near,back])
	_check(not hud.menu_open() and not hud.phone_open and eve.phase==eve.PAGE and page.on() and not page.settled(),"끝나면 정산지가 펼쳐진다. 마구 누른 글쇠는 듣지 않는다")
	_check(page.book==books[0] and GS.pigeons==0 and m.swarm.flock.count==Vector3i.ZERO and _on_ground_value()==0,"정산지에는 오늘의 장부가 실리고, 그 뒤에서 광장이 빈다 (%d마리, 동전 %d)"%[GS.pigeons,_on_ground_value()])
	drawn = _still_drawn()
	_check(drawn.is_empty(),"광장이 멈추기 전에 그려 둔 동전과 하트와 색종이도 함께 지워진다 %s"%[drawn])
	_check(eve._mayor==null and root.disable_3d,"정산지가 덮은 동안은 광장을 그리지 않는다")
	# 숫자가 올라가는 동안 누르면 끝까지 보여 주고, 다 보고 누르면 구구마켓이다
	_key(KEY_SPACE)
	_check(not page.settled(),"펼쳐지자마자는 넘어가지 않는다")
	await _seconds(.7)
	_key(KEY_ESCAPE)
	await process_frame
	_check(hud.menu_open(),"정산을 보다가도 Esc로 메뉴를 연다")
	_key(KEY_ESCAPE)
	await process_frame
	_key(KEY_SPACE)
	_check(page.settled() and eve.phase==eve.PAGE,"한 번 누르면 숫자가 끝까지 올라간다")
	_key(KEY_SPACE)
	_check(eve.phase==eve.MARKET and hud.phone_open and not page.on() and not root.disable_3d and GS.paused,"한 번 더 누르면 구구마켓이다")
	_check(GS.day==2 and not GS.day_on and GS.read_save().day==2,"정산이 끝나면 이튿날로 저장된다 (DAY %d)"%GS.day)
	await _seconds(.5)
	# 번 돈으로 빵을 산다. 나가면 셔터 너머로 그 빵을 쥔 새 아침이 열린다
	_press(hud.market.cards.bread_morning.button)
	_check(GS.selected_bait=="bread_morning","번 돈으로 모닝빵을 산다 (₩%d)"%GS.money)
	hud._exit.pressed.emit()
	hud._exit.pressed.emit()
	_check(eve.phase==eve.LEAVE and hud.phone_open,"[광장 나가기]를 누르면 셔터가 내려온다")
	took = await _until(func() -> bool: return eve.phase==eve.NONE,3.)
	_check(took>.1 and took<1.2 and not hud.phone_open and GS.day_on and GS.day==2 and GS.pigeons==0,"셔터 뒤에서 둘째 날 아침이 열린다 (%.2f초, DAY %d)"%[took,GS.day])
	await _frames(3)
	var shut: bool = GS.clock_held
	took = await _until(func() -> bool: return not GS.clock_held and m.can_act(),2.)
	_check(shut and took>.1 and GS.day_left>GS.day_length()-.1,"셔터가 다 열린 뒤에 하루가 흐르기 시작한다 (%.2f초, %.2f초 남음)"%[took,GS.day_left])
	_check(m.swarm.flock.count.x==0 and _on_ground_value()==0 and m.player.at.distance_to(Vector3(0,m.player.at.y,8.))<4.,"빈 광장의 입구에서 시작한다 (%s, %d마리)"%[m.player.at,m.swarm.flock.count.x])
	_check(hud._play.visible and not hud.cinematic and not GS.paused,"화면 정보가 돌아온다 %s"%[[hud._play.visible,hud.cinematic,GS.paused]])
	await _throw_once()
	await _until(func() -> bool: return GS._pending.is_empty(),4.)
	_check(GS.pigeons==2,"모닝빵 한 조각에 두 마리 (%d마리)"%GS.pigeons)
	# 해가 지기 직전에 닿은 단계와 새 친구는 저녁을 방해하지 않고, 다음 날 아침에 축하한다
	GS.day_left = .12
	GS.add_pigeons(60)
	await _until(func() -> bool: return eve.on(),1.)
	_check(GS.stage==1 and m.looks.stage==0 and GS.has_companion("sparrow"),"해가 지기 직전에 50마리에 닿고 참새가 온다")
	var shown := 0
	for i in int(6.*FPS):
		await process_frame
		shown += int(hud.toast.visible or hud._card.is_visible_in_tree())
		if eve.phase==eve.PAGE and i%20==0:
			_key(KEY_SPACE)
		if eve.phase==eve.MARKET:
			break
	_check(eve.phase==eve.MARKET and shown==0,"저녁에는 축하 카드도 새 친구 배너도 나오지 않는다 (%d번)"%shown)
	await _leave_market()
	_check(await _until(func() -> bool: return hud._card.is_visible_in_tree(),2.)>=0.,"아침이 되면 단계를 축하한다")
	_check(await _until(func() -> bool: return hud.toast.holding(),12.)>=0. and m.looks.stage==1,"그다음에 새 친구를 소개한다 (%s)"%hud.toast.row.get("name",""))
	var met: Array = await _watch_toasts(20.,func() -> bool: return hud.toast.waiting()==0 and not hud.toast.visible)
	_check("sparrow" in met and IncData.tiers()[1].id in met,"참새와 새 비둘기를 차례로 소개한다 %s"%[met])
	# 낮에 [오늘 종료]로 일찍 마친다. 산 만큼만 하루로 친다
	GS.day_seconds = 45.
	GS.day_left = 30.
	_key(KEY_TAB)
	await _seconds(.4)
	hud._exit.pressed.emit()
	_check(books.size()==3 and absf(books[2].seconds-15.)<.2 and eve.phase==eve.CHASE and not hud.phone_open,"[오늘 종료]를 누르면 그 자리에서 하루를 마친다 %s"%[books[-1]])
	# 여러 날을 이어서 살아도 쌓이는 것이 없다
	var counts := []
	for i in 3:
		await _until(func() -> bool: return eve.phase==eve.PAGE,4.)
		await _seconds(.7)
		_key(KEY_SPACE)
		_key(KEY_SPACE)
		await _seconds(.3)
		await _leave_market()
		await _seconds(1.)
		counts.append([int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))])
		if i<2:
			GS.end_day()
	_check(absi(counts[2][0]-counts[1][0])<=6 and counts[2][1]<=counts[0][1],"여러 날을 살아도 쌓이는 것이 없다 %s"%[counts])
	_check(GS.day==6 and m.can_act(),"여섯째 날 아침이다 (DAY %d)"%GS.day)

# ---------------------------------------------------------------------------
# 꾹 눌러 와르르: 누르는 동안 모이고, 놓으면 모은 만큼 한꺼번에 날아간다. 조준점의 왼쪽 반원이 따라 찬다
# ---------------------------------------------------------------------------
func _part_charge() -> void:
	await _open(func() -> void:
		_flock(60_000)
		GS.stage = 8
		GS.money = 2_000_000_000_000)
	m.looks.stage = 8
	for tool: Dictionary in IncData.tools().slice(1):
		GS.buy_tool(tool.id)
	GS.equip_tool("tool_01_hand")
	m.hud._banner_queue.clear()
	var cross: Control = m.hud.cross
	var pile: Node3D = m.hands.pile
	var up: String = IncData.upgrade_for("charge_throw_max_pieces").id
	var shots := []                    # 던진 것마다 [쓴 먹이, 흐른 시간]
	var clock := {"t":0.}
	var tick := func() -> void:
		clock.t += 1./FPS
	process_frame.connect(tick)
	GS.bait_throw_started.connect(func(ctx: Dictionary) -> void: shots.append([int(ctx.used),clock.t]))
	var showing := func() -> int:
		return pile._loaves.filter(func(loaf: Node3D) -> bool: return loaf.visible).size()
	var free := func() -> bool: return m.hands.can_click() and GS.can_throw()
	_stand(Vector3(0,0,7.4),Vector3(0,.4,0))
	# 배우기 전: 왼쪽 반원이 없고, 누르고 있으면 하나씩 이어서 던진다
	await _seconds(.5)
	_check(not cross._learned and GS.throw_most()==1 and not GS.can_charge(),"배우기 전에는 왼쪽 반원이 없다")
	_mouse(true)
	await _seconds(6.2)
	_mouse(false)
	_check(shots.size()>=2 and shots.all(func(s: Array) -> bool: return s[0]==1) and cross.breads==0 and showing.call()==0,"누르고 있으면 하나씩 이어서 던진다 %s"%[shots])
	await _until(free,6.)
	# 도구마다, 처음 배운 단계와 끝까지 배운 단계
	for tool: Dictionary in IncData.tools():
		GS.equip_tool(tool.id)
		await _seconds(1.2)
		for level: int in [1,5]:
			GS.upgrades = {up:level}
			await _until(free,8.)
			await _seconds(.3)
			var least: int = GS.throw_least()
			var most: int = GS.throw_most()
			var tag := "%s %d단계"%[tool.name,level]
			_check(least==tool.breads and cross._learned,"%s: 왼쪽 반원이 있다"%tag)
			# 톡 누르면 하나 값만 쓴다
			shots.clear()
			_mouse(true)
			_mouse(false)
			await _until(func() -> bool: return not shots.is_empty(),1.)
			_check(shots.size()==1 and shots[0][0]==least,"%s: 톡 누르면 %d개다 %s"%[tag,least,shots])
			await _until(free,8.)
			await _seconds(.4)
			shots.clear()
			var began: float = clock.t
			_mouse(true)
			if GS.streams():               # 송풍기: 누르는 동안 쉬지 않고 뿜으며 점점 세진다
				_check(most==1+level,"%s: %d개씩까지 세진다"%[tag,most])
				await _seconds(4.)
				var strong: float = cross.windup
				_mouse(false)
				var spent: Array = shots.map(func(s: Array) -> int: return s[0])
				var calmer := range(1,spent.size()).filter(func(i: int) -> bool: return spent[i]<spent[i-1])
				_check(spent[0]==1 and spent[-1]==most and calmer.is_empty() and strong>.99,"%s: 누르고 있을수록 한 번에 더 뿜는다 %s"%[tag,spent])
				await _until(func() -> bool: return cross.breads==0,.5)
				_check(cross.breads==0 and cross.windup==0.,"%s: 놓으면 반원이 빈다"%tag)
				continue
			_check(most==least-1+3*level,"%s: %d개까지 모은다"%[tag,most])
			var climbs := true
			var was := 0.
			while cross.windup<1. and clock.t-began<9.:
				await process_frame
				climbs = climbs and cross.windup>=was
				was = cross.windup
			var took: float = clock.t-began
			var want: float = IncData.CHARGE_AFTER+(most-least)*IncData.CHARGE_PART*GS.throw_seconds()/least
			_check(climbs and absf(took-want)<.12,"%s: %.2f초 만에 가득 찬다 (%.2f초)"%[tag,want,took])
			await _seconds(.35)
			_check(shots.is_empty(),"%s: 누르고 있는 동안에는 던지지 않는다"%tag)
			_check(cross.breads==most and showing.call()==mini(pile.MOST,most-least),"%s: ×%d이 붙고 더미가 그만큼 쌓인다 (×%d, %d개)"%[tag,most,cross.breads,showing.call()])
			var pieces := true
			for loaf: MeshInstance3D in pile._loaves:
				if loaf.visible:
					var box := loaf.transform*loaf.get_aabb()
					pieces = pieces and box.get_longest_axis_size()<.065
			_check(pieces,"%s: 통빵 대신 뜯은 조각을 모은다"%tag)
			_mouse(false)
			_check(shots.size()==1 and shots[0][0]==most,"%s: 놓는 순간 한꺼번에 던진다 %s"%[tag,shots])
			await _seconds(.5)
			if tool.id=="tool_01_hand":
				var extras: Array = m.swarm._flying.filter(func(f: Dictionary) -> bool: return f.has("kind") and f.has("crumb_scale"))
				_check(extras.size()==most-least and extras.all(func(f: Dictionary) -> bool: return not f.has("whole")),"%s: 모은 빵도 조각으로 날아간다"%tag)
			_check(showing.call()==0 and cross.breads==0,"%s: 더미가 다 날아갔다 (%d)"%[tag,showing.call()])
			_check(await _until(func() -> bool: return GS._pending.is_empty(),5.)>=0. and GS.count("charged")>0,"%s: 모아 던진 것도 한 번에 정산된다"%tag)
	# 손이 바쁠 때 누르고 있어도, 손이 비면 그동안 누른 것을 쳐서 바로 모은다
	GS.equip_tool("tool_02_basket")
	GS.upgrades = {up:5}
	await _until(free,8.)
	await _seconds(.5)
	_mouse(true)
	_mouse(false)
	await _seconds(.2)
	_mouse(true)
	await _until(func() -> bool: return m._held>=0.,4.)
	_check(m._held>=IncData.CHARGE_AFTER,"던지고 곧바로 다시 누르면 손이 비는 대로 모으기 시작한다 (%.2f)"%m._held)
	# 폰을 열면 모으던 것을 그만둔다
	await _seconds(.8)
	shots.clear()
	_check(cross.breads>3 and showing.call()>0,"모으는 중이다 (×%d)"%cross.breads)
	_key(KEY_TAB)
	await _seconds(.6)
	_mouse(false)
	_check(shots.is_empty() and m._held<0. and cross.breads==0,"폰을 열면 던지지 않고 그만둔다")
	_key(KEY_TAB)
	await _until(func() -> bool: return m.can_act(),2.)
	await _seconds(.6)
	_check(shots.is_empty() and showing.call()==0,"모으던 빵이 남아 있지 않다")
	# 다른 창으로 가도 마찬가지다
	_mouse(true)
	await _seconds(1.2)
	m.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _seconds(.4)
	_check(shots.is_empty() and m._held<0. and not m._holding,"다른 창으로 가면 그만둔다")
	_mouse(false)
	# 과자를 나눠 던지다가 모아 던져도 셈이 맞는다
	GS.equip_tool("tool_01_hand")
	_hold("snack_chips")
	await _until(free,6.)
	await _seconds(.5)
	shots.clear()
	_mouse(true)
	await _until(func() -> bool: return cross.windup>=1.,14.)
	_mouse(false)
	_check(shots.size()==1 and shots[0][0]==15 and GS.portion_of("snack_chips")==0,"과자도 열다섯 개까지 모아 던진다 %s"%[shots])
	await _until(func() -> bool: return GS._pending.is_empty(),6.)
	# E로도 만진다: 뒤지기
	GS.upgrades = {}
	m.spots.reset()                               # 그사이 까마귀가 뒤졌을 수 있다
	for spot: Dictionary in m.spots.spots:
		if spot.kind=="trash_bin":
			_stand(Ground.nearest(spot.stand+(spot.stand-spot.at).normalized()*.35,.32),spot.aim)
			break
	await _seconds(.1)
	var purse: int = GS.money
	shots.clear()
	_check(m._aim.has("spot") and not m._aim.has("key"),"쓰레기통을 조준한다 %s"%[m._aim.keys()])
	_key(KEY_E)
	_check(GS.money>purse and shots.is_empty(),"E를 누르면 뒤진다 (₩%d)"%(GS.money-purse))
	process_frame.disconnect(tick)

# ---------------------------------------------------------------------------
# 필살기 "궤도 바게트" (Q): 손이 호출기를 누르고 → 과녁이 켜지고 → 바게트가 꽂히고 → 부스러진다
# ---------------------------------------------------------------------------
# 화면 없는 실행에서는 MultiMesh를 다시 읽을 수 없어, 나무에 넘길 변환을 여기서 받는다.
class TreeProbe extends Node3D:
	var tops := [Vector3.UP,Vector3.UP]
	var planted := true
	var gusts: Array[Vector3] = []

	func add_to_wave(wave: RefCounted) -> void:
		wave.add_prop("tree_round",0,Vector3(7,0,-4))
		wave.add_prop("tree_round",1,Vector3(19,0,-20))

	func wave_pose(_id: String, i: int, turn: Basis, height: float) -> void:
		tops[i] = turn.y
		planted = planted and is_zero_approx(height)

	func shower(_at: Vector3, _count: int, _color: Color, wind: Vector3) -> void:
		gusts.append(wind)
	func shoo(_at: Vector3, _distance: float) -> void: pass

func _check_trees() -> void:
	var probe := TreeProbe.new()
	var wave := preload("res://scripts/plaza_impact.gd").new()
	wave.center = Vector3(10,0,-8)
	wave.reach = 25.
	var away := Vector3(-.6,0,.8)       # 착탄점에서 5m, 반대편은 15m
	wave.sweep(probe,probe,probe)
	wave.advance(.30)
	_check(away.dot(probe.tops[0])>.08 and probe.tops[1]==Vector3.UP,"충격파가 닿은 쪽만 바게트에서 멀어지는 방향으로 휜다")
	wave.advance(.65)
	_check(away.dot(probe.tops[1])<-.04 and probe.planted,"반대편 가로수는 뿌리를 들지 않고 반대 방향으로 휜다")
	_check(probe.gusts.size()==2 and away.dot(probe.gusts[0])>3. and away.dot(probe.gusts[1])<0.,"나뭇잎은 착탄점 반대 방향으로 날아간다")
	for distance in [1.2,5.,11.,18.,25.]:
		_check(is_equal_approx(wave.radius(wave.arrival(distance)/wave.TRAVEL),distance),"나무와 플레이어에게 같은 압력선이 도달한다")
	wave.advance(2.5)
	_check(probe.tops==[Vector3.UP,Vector3.UP],"반동이 끝나면 두 나무가 똑바로 선다")
	wave.sweep(probe,probe,probe)
	wave.advance(.30)
	wave.clear()
	_check(probe.tops==[Vector3.UP,Vector3.UP],"착탄 연출을 중간에 지우면 기울어진 나무도 복구된다")
	probe.free()

## 다른 동물은 하던 일을 유지한 채 몸과 들고 있는 것만 뜬다. 연타/취소 때는 주인이던 파동만 풀 수 있다.
func _check_lift() -> void:
	var wave := preload("res://scripts/plaza_impact.gd").new()
	wave.center = Vector3(0,.16,0)
	wave.reach = 25.
	wave._fx = m.fx
	var near := Cast.add(m,"rat_chef",Vector3(3,.16,0),.83)
	var far := Cast.add(m,"capybara",Vector3(-16,.16,0))
	var outside := Cast.add(m,"cat_base",Vector3(-27,.16,0))
	var flying := Cast.add(m,"sparrow",Vector3(-2,.16,0))
	var duck := Cast.add(m,"white_duck",Vector3(-3,.16,0))
	var shadow: Vector3 = duck._shadow.position
	flying.fly(Vector3(4,.16,3),1.2)
	var foot := near.transform
	var held := Node3D.new()
	near.carrier.add_child(held)
	held.position = near.hand()
	var hand := held.global_position
	var head: Vector3 = near.top()
	for actor: Node3D in [near,far,outside,flying,duck]:
		wave.toss(actor)
	wave.advance(.36)
	_check(duck.carrier.position.y<1. and duck.carrier.position.x< -1. and duck._shadow.position.x<shadow.x-1.,"흰오리는 낮고 길게 밀리고 그늘도 몸을 따라간다")
	_check(near.carrier.position.y>1.6 and far.launch_id==0,"압력선이 가까운 동물부터 크게 들어 올린다")
	_check(near.transform==foot and held.global_position.y>hand.y+1. and near.carrier.global_position.x>near.position.x,"발밑 자리는 보존하고 동물과 들고 있던 물건이 함께 밀린다")
	_check(near.top().y>head.y+1. and near.top().x>head.x,"머리에 이고 있는 동전의 위치도 기울기에 맞춰 뜬다")
	_check(outside.launch_id==0 and flying.launch_id==0,"충격파가 지나는 중에도 범위 밖이나 비행 중인 동물은 제외한다")
	var other := preload("res://scripts/plaza_impact.gd").new()
	other.reach = wave.reach
	other.center = wave.center
	other.toss(near)
	other.advance(.25)
	other.clear()
	_check(near.launch_id==wave.get_instance_id(),"연속 착탄은 공중에 있는 동물의 기존 궤적을 끊지 않는다")
	wave.advance(.97)
	_check(far.carrier.position.y>.5 and far.carrier.position.x<0.,"먼 동물도 조금 늦게 바깥쪽으로 튄다")
	wave.advance(2.8)
	_check(duck.launch_id==0 and duck._shadow.position==shadow,"흰오리가 균형을 되찾으면 그늘도 제자리로 돌아온다")
	_check(outside.launch_id==0 and flying.launch_id==0 and flying.flying(),"범위 밖과 이미 날던 동물은 건드리지 않는다")
	_check(near.carrier.transform==Transform3D.IDENTITY and far.carrier.transform==Transform3D.IDENTITY and held.global_position.is_equal_approx(hand),"반동이 끝나면 착지하고 파지 위치도 복구된다")
	wave.toss(near)
	wave.advance(.45)
	wave.clear()
	_check(near.launch_id==0 and near.carrier.transform==Transform3D.IDENTITY,"도중 취소해도 뜬 채로 남지 않는다")
	for actor: Node3D in [near,far,outside,flying,duck]:
		actor.free()

func _part_ultimate() -> void:
	_check_trees()
	await _open(func() -> void:
		_flock(80_000_000)
		GS.ending_seen = false
		GS.money = 2_000_000_000_000)
	m.looks.stage = GS.stage
	var call: Node3D = m.orbital
	var strike_script: Script = call.Strike
	_check_lift()
	var slot: Control = m.hud.baits
	GS.counts = {"throws":40,"picked":40,"whistles":9}
	_hold("bread_soboro")
	_stand(Vector3(0,0,7.4),Vector3(0,.8,0))
	await _seconds(.6)
	# 사기 전에는 Q가 아무 일도 하지 않는다
	_key(KEY_Q)
	await _seconds(.4)
	_check(GS.count("ultimates")==0 and not call.busy(),"사기 전에는 Q를 눌러도 아무 일이 없다")
	_evening_phone()
	_check(GS.buy_ultimate() and GS.ultimate==1,"저녁에 필살기를 산다")
	_key(KEY_Q)
	_next_morning()
	_check(GS.count("ultimates")==0 and is_equal_approx(GS.ultimate_left,45.),"저녁에는 부를 수 없고, 아침에는 반만 기다리면 된다 (%.1f초)"%GS.ultimate_left)
	_flock(80_000_000)
	m.looks.stage = GS.stage
	m.swarm.flock.settle(Vector3(0,0,1.2))
	_stand(Vector3(0,0,7.4),Vector3(0,.8,0))
	await _seconds(.2)
	_check(m.hud._banner.visible and "필살기" in m.hud._banner.find_children("*","Label",true,false).reduce(func(a: String, b: Label) -> String: return a+b.text+"|",""),"무엇이고 어떻게 쓰는지 알려 준다")
	await _until(func() -> bool: return not m.hud._banner.visible and m.hud._banner_queue.is_empty(),12.)
	await _seconds(.6)
	_check(not "Q" in m._next_hint(),"아직 쉬는 중이면 Q를 권하지 않는다 (%s)"%m._next_hint())
	GS.ultimate_left = 0.
	_check("Q" in m._next_hint(),"한 번도 쓰지 않았으면 Q를 귀띔한다 (%s)"%m._next_hint())
	# 한 번 부른다. 프레임마다 적어 둔다
	var log := {"lid":[],"press":[],"stow":[],"resolved":-1.,"struck":-1.,"born":-1.,"gone":-1.,"free":-1.,"hold":[],"low":9.,"look":0.,"birds":0,"coins":[],"won":0,"peak":0}
	GS.throw_resolved.connect(func(ctx: Dictionary, r: Dictionary) -> void:
		if ctx.has("ultimate"):
			if log.resolved<0. and is_instance_valid(call.strike):
				log.resolved = call.strike.t
			log.birds += int(r.birds)
			log.coins = r.coins
			log.won += r.coins.reduce(func(a: int, b: int) -> int: return a+b))
	var before: int = GS.pigeons
	var bait: Dictionary = IncData.get_bait("bread_soboro")
	var flash_frames := 0
	var glints := [0,0]
	var black_frames := 0
	var previous_tip := INF
	var previous_step := INF
	var full_speed_frames := 0
	var brake_frames := 0
	var slows := true
	var swept := false
	var crater_seen := false
	var patched := false
	var shock_clean := true
	var crest := false
	var recoil_seen := false
	var lifted := false
	var scattered := false
	var settled := false
	var release_clean := false
	var flash_after_hit := false
	var orbit_seen := false
	var panels_open := false
	var in_frame := true
	var close_up := 0
	var shock_frames := 0
	var last_radius := 0.
	var tracked := 0
	var overtook := 0
	var trail_only := 0
	var last_gap := 0.
	var split_frames := 0
	var cleared := false
	var unobstructed := true
	var axis := Transform3D.IDENTITY
	var drift := 0.
	var camera_step := 0.
	var last_view := Transform3D.IDENTITY
	var locked_view := Transform3D.IDENTITY
	var locked_fov := 0.
	var fixed_view := true
	var delay_frames := 0
	var aimed_frames := 0
	var turn_frames := 0
	var tilt := 0.
	var recoil := 0.
	var aligned := true
	var descent := true
	var cut: CanvasLayer = call.cut
	var climbing := true
	var altitude := 0.
	var ground_frames := 0
	var approaching := true
	var nearest := INF
	var approach_frames := 0
	var dip_y := 0.
	var start_fov := 0.
	var narrow_fov := INF
	var first_half := 0.
	var banking := 0.
	var rush_frames := 0
	var hidden_cut := false
	var spring := 0.
	var settled_view := false
	var shake := 0.
	var hull_kick := 0.
	var frozen := []
	var charging := 0
	var accelerated := true
	var boom_seen := false
	var prepared := false
	var clear_aim := true
	var counts := [0,0,0,0]
	var previous := 0
	var ordered := true
	var ground_wait := 0
	var waiting := true
	var waiting_eye := Vector3.ZERO
	var waiting_frames := 0
	var streams := 0
	var side_pose := Basis.IDENTITY
	var side_frames := 0
	var first_nose := Vector2.ZERO
	var last_nose := Vector2.ZERO
	var diagonal := true
	var synchronized := true
	var sounds: Array[AudioStream] = []
	var launched := false
	var locked := false
	var t0 := 0.
	var inspect_frames := 0
	var lifted_frames := 0
	var contact_frames := 0
	var unlit := true
	var quiet_sky := true
	var rising := 0.
	var early_lift := false
	var wave_frozen := false
	var mark: Node3D = m.looks.made.sign.get_node("Mount")
	var expected_target: Vector3 = call._target(m.player.look())
	var sun: float = GS.day_left               # 하루가 얼마나 남았는지
	var dusk := [0.,0.]                        # 꽂히기 전과 뒤에 흐른 하루
	_key(KEY_Q)
	_check(GS.count("ultimates")==1 and is_equal_approx(GS.ultimate_left,90.),"Q를 누르면 부르고 90초를 쉰다 (%.1f초)"%GS.ultimate_left)
	_key(KEY_Q)
	_check(GS.count("ultimates")==1 and slot._nope>.5,"또 누르면 칸만 흔들린다")
	var cover: PackedVector2Array = slot.Comic.grown(slot.Comic.slab(Rect2(494.5,38.,slot.SLOT,slot.TALL),slot.LEAN),-3.)
	_check(range(1,901).all(func(k: int) -> bool: return not Geometry2D.triangulate_polygon(slot._shutter(cover,k/900.)).is_empty()),"쉬는 칸의 덮개는 막 부른 순간(꽉 찬 바퀴)부터 걷힐 때까지 끊기지 않고 그려진다")
	for i in int((call.FIRE+strike_script.SPAN+.36)*FPS):
		await process_frame
		t0 += 1./FPS
		dusk[0 if log.struck<0. else 1] += sun-GS.day_left
		sun = GS.day_left
		if cut.visible:
			var t: float = cut.elapsed
			var eye: Camera3D = cut.ascent.eye
			if not cut.motion.space:
				var up: float = eye.global_position.y-m.camera.global_position.y
				if ground_frames==0:
					start_fov = eye.fov
					climbing = eye.global_position.distance_to(m.camera.global_position)<.02 and eye.global_basis.z.dot(m.camera.global_basis.z)>.998
				climbing = climbing and cut.ascent.visible and cut.ascent.ground.visible and not cut.frame.visible and not cut.space.visible
				climbing = climbing and Vector2(eye.global_position.x,eye.global_position.z).is_equal_approx(Vector2(m.camera.global_position.x,m.camera.global_position.z))
				climbing = climbing and eye.get_world_3d()==m.camera.get_world_3d() and root.get_camera_3d()==m.camera
				unlit = unlit and not cut.flash.visible
				if t<=cut.Sequence.DIP:
					climbing = climbing and up<=altitude+.001 and eye.fov<narrow_fov+.001 and not cut.lines.visible
					narrow_fov = eye.fov
					dip_y = up
				else:
					climbing = climbing and up>=altitude-.001
					if t<=cut.Sequence.DIP+cut.Sequence.RISE*.5:
						first_half = up-dip_y
					banking = maxf(banking,absf(eye.rotation.z))
					if cut.lines.visible:
						rush_frames += 1
				altitude = up
				ground_frames += 1
			elif t<cut.ARRIVED:
				if approach_frames==0:
					hidden_cut = absf(t-cut.Sequence.SWAP)<.018 and cut.ascent.visible and absf(cut.ascent.material.get_shader_parameter("crossing"))<.024
					hidden_cut = hidden_cut and cut.ascent.clouds.size()==2 and cut.ascent.clouds[0].emitting and not cut.ascent.ground.visible
					hidden_cut = hidden_cut and is_equal_approx(eye.fov,130.) and absf(cut.hinges[0].rotation.y)>1.
				var gap: float = cut.camera.global_position.distance_to(cut.bus.global_position)
				approaching = approaching and cut.frame.visible and not cut.flash.visible and cut.space.visible and cut.earth.visible
				approaching = approaching and cut.ascent.feed.render_target_update_mode==SubViewport.UPDATE_DISABLED and m.camera.cull_mask==0
				approaching = approaching and cut._uv(cut.bus.global_position).distance_to(Vector2(.5,.5))<.25
				nearest = minf(nearest,gap)
				spring = maxf(spring,cut.motion.dock)
				approach_frames += 1
			if t>=cut.RELEASE+.26 and t<cut.ENTRY:
				quiet_sky = quiet_sky and not cut.flash.visible and cut.rings.all(func(r: Node3D) -> bool: return not r.visible)
			orbit_seen = orbit_seen or t<.3
			var view: Transform3D = cut.camera.global_transform
			if last_view!=Transform3D.IDENTITY and t>=cut.ARRIVED and t<cut.RELEASE:
				camera_step = maxf(camera_step,last_view.origin.distance_to(view.origin))
				descent = descent and view.origin.y<=last_view.origin.y+.001
			last_view = view
			synchronized = synchronized and is_equal_approx(t,call.strike.t)
			if t>=cut.ARRIVED and t<cut.ARRIVED+.018:
				approaching = approaching and is_equal_approx(cut.motion.hatch,1.)
				settled_view = not cut.lines.visible and not cut.ascent.visible and is_equal_approx(cut.camera.fov,75.) and is_equal_approx(cut.motion.dock,1.)
				settled_view = settled_view and cut.camera.global_position.distance_to(cut.bus.global_position)>nearest+.4
			if t>=cut.CHARGE and t<cut.CHARGE+.017:
				panels_open = cut.hinges.size()==6 and cut.hinges.all(func(leaf: Node3D) -> bool: return absf(leaf.rotation.y)<.01) and not cut.rings[2].visible and cut.petals[0].rotation.x< -1.
			synchronized = synchronized and cut.motion.fired==(t>=cut.RELEASE)
			if t<cut.CHARGE:
				for ring: MeshInstance3D in cut.rings:
					clear_aim = clear_aim and not ring.visible and is_zero_approx(ring.material_override.get_shader_parameter("fade"))
				if t>=cut.CHARGE-.025:
					prepared = cut.petals[0].rotation.x< -1. and is_zero_approx(cut.pulse.light_energy)
			elif t<cut.RELEASE:
				charging += 1
				if cut.motes.filter(func(mote: Node3D) -> bool: return mote.visible).size()>=36:
					streams += 1
				accelerated = accelerated and absf(cut.motion.charge-pow((t-cut.CHARGE)/cut.Sequence.BUILD,2.))<.0001
				var lit := 0
				for ring: MeshInstance3D in cut.rings:
					if ring.visible:
						ordered = ordered and ring==cut.rings[lit] and ring.material_override.get_shader_parameter("fade")>0.
						lit += 1
				ordered = ordered and lit>=previous and lit<=previous+1
				counts[lit] += 1
				previous = lit
			if t>=cut.RELEASE-.055 and t<cut.RELEASE:
				frozen = [view,cut.camera.fov,cut.bus.transform,cut.cannon.transform]
				locked_view = view
				locked_fov = cut.camera.fov
				locked = prepared and cut.rings.all(func(r: Node3D) -> bool: return r.visible and r.scale.x<.7) and not cut.exhaust.visible
				axis = cut.payload.global_transform
				var high: Vector2 = cut._uv(axis*(Vector3.UP*cut.HALF_LOAF))
				var low: Vector2 = cut._uv(axis*(Vector3.DOWN*cut.HALF_LOAF))
				var framing := minf(1.,float(cut.stage.size.x)/(.86*cut.stage.size.y))
				if low.y-high.y>.32*framing and high.lerp(low,.5).distance_to(Vector2(.5,.5))<.06 and is_equal_approx(locked_fov,75.):
					close_up += 1
			if t>=cut.RELEASE and cut.frame.visible:
				var local: Vector3 = axis.affine_inverse()*cut.payload.global_position
				aligned = aligned and cut.payload.global_basis.is_equal_approx(axis.basis)
				drift = maxf(drift,Vector2(local.x,local.z).length())
				if t<cut.ENTRY:
					var fire: float = t-cut.RELEASE
					fixed_view = fixed_view and is_equal_approx(cut.camera.fov,locked_fov)
					if fire>=cut.TURN_DELAY:
						aligned = aligned and absf(view.basis.x.y)<.001
						fixed_view = fixed_view and view.origin.is_equal_approx(locked_view.origin)
					if fire<cut.TURN_DELAY:
						shake = maxf(shake,locked_view.origin.distance_to(view.origin))
						fixed_view = fixed_view and locked_view.basis.z.angle_to(view.basis.z)<.08
						if fire>.06:
							delay_frames += 1
					elif fire<cut.TURN_END:
						var angle := locked_view.basis.z.angle_to(view.basis.z)
						fixed_view = fixed_view and angle>=tilt-.001 and angle-tilt<.41
						tilt = angle
						turn_frames += 1
					elif cut.payload.visible and -view.basis.z.dot(view.origin.direction_to(cut.payload.global_position))>.999:
						aimed_frames += 1
					recoil = maxf(recoil,cut.cannon.position.y-frozen[3].origin.y)
					hull_kick = maxf(hull_kick,cut.bus.position.y-frozen[2].origin.y)
					if t>=cut.RELEASE+.05 and t<cut.RELEASE+.22:
						var fronts := true
						for ring: MeshInstance3D in cut.rings:
							var local_ring: Vector3 = axis.affine_inverse()*ring.global_position
							fronts = fronts and Vector2(local_ring.x,local_ring.z).length()<.001 and ring.visible
							fronts = fronts and ring.material_override.get_shader_parameter("wave")>0. and ring.scale.x>1.
						if fronts and cut.rings[0].scale.x>last_radius:
							shock_frames += 1
						last_radius = cut.rings[0].scale.x
					if t<=cut.RELEASE+.06 and cut.exhaust.visible and cut.payload.visible and cut._uv(cut.payload.to_global(Vector3.UP*cut.HALF_LOAF)).y>1.:
						launched = true
				else:
					var tail: Vector2 = cut._uv(cut.payload.to_global(Vector3.UP*cut.HALF_LOAF))
					var nose: Vector2 = cut._uv(cut.payload.to_global(Vector3.DOWN*cut.HALF_LOAF))
					var bounds := Rect2(.04,.04,.92,.92)
					var rail: Vector2 = cut.sky.material.get_shader_parameter("rail")
					var gap := nose.distance_to(rail)
					if side_frames==0:
						waiting_eye = view.origin
					if t<cut.ENTRY+cut.WAIT:
						if view.origin.distance_to(waiting_eye)<.001:
							waiting_frames += 1
					elif t<cut.ENTRY+cut.WAIT+cut.PAN:
						in_frame = in_frame and view.origin.y<waiting_eye.y
					elif t<=cut.BOOST:
						in_frame = in_frame and cut.payload.visible and bounds.has_point(tail) and bounds.has_point(nose)
						if gap<.001 and nose.lerp(tail,.5).distance_to(Vector2(.5,.5))<.07:
							tracked += 1
					elif gap>last_gap:
						overtook += 1
						if tail.x>1. or tail.y>1.:
							trail_only += 1
					last_gap = gap
					if side_frames==0:
						side_pose = view.basis
						first_nose = nose
					# 컷 전환은 한 번만. 빵은 자전하지 않고, 꼬리가 실제 빵의 왼쪽 위에 붙는다.
					diagonal = diagonal and view.basis.is_equal_approx(side_pose) and nose.x>tail.x and nose.y>tail.y
					diagonal = diagonal and (side_frames==0 or nose.x+.0001>=last_nose.x and nose.y+.0001>=last_nose.y)
					var trail: ShaderMaterial = cut.sky.material
					diagonal = diagonal and not cut.exhaust.visible and trail.get_shader_parameter("entry")
					diagonal = diagonal and nose.is_equal_approx(trail.get_shader_parameter("nose")) and tail.is_equal_approx(trail.get_shader_parameter("tail"))
					side_frames += 1
					last_nose = nose
		var lid: float = rad_to_deg((call._model.get_node("Move") as Node3D).rotation.x)
		if call._hold.visible:
			log.lid.append([t0,lid])
			log.press.append([t0,_shape_of(call._model,"Press")])
			log.hold.append(t0)
			var clock: float = call._t
			if clock>=.63 and clock<1.04 and not call._right.visible and call._left.visible:
				if m.camera.rotation.x<m.player.pitch-.33 and m.hud._play.modulate.a<.01:
					inspect_frames += 1
			if call._right.visible:
				var cap: Vector3 = call._hold.transform * (Vector3.UP*call._cap_height())
				# 손목이 꺾이면 손날도 손목 뼈와 함께 돈다.
				var rig = call._right_fingers
				var bones: Skeleton3D = rig.skeleton
				var wrist := bones.find_bone("Wrist")
				var rest: Transform3D = rig.model.transform*bones.get_bone_global_rest(wrist)
				var posed: Transform3D = rig.model.transform*bones.get_bone_global_pose(wrist)
				var hand: Vector3 = call._right.transform*posed*rest.affine_inverse()*call.HAMMER
				if clock>=1.62 and clock<1.72 and hand.y>cap.y+.23:
					lifted_frames += 1
				if clock>=1.84 and clock<1.96 and hand.distance_to(cap)<.003:
					contact_frames += 1
			var spot: Vector3 = m.camera.to_local(call._model.global_position)
			_check(spot.z<-.4 and absf(spot.x)<.4,"호출기는 눈앞에 있다 %s"%spot) if i%6==0 else null
		log.stow.append([t0,m.hands.stowed])
		if log.free<0. and not call.busy():
			log.free = t0
		if is_instance_valid(call.strike):
			if call.strike.t<cut.RETURN:
				unlit = unlit and not (call.strike._mark.visible or call.strike._beam.visible or call.strike._core.visible)
			if not call.strike._hit:
				early_lift = early_lift or mark.position.y!=0.
			elif mark.position.y>.1 and not wave_frozen:
				GS.paused = true
				var held := mark.position.y
				await _seconds(.12)
				wave_frozen = is_equal_approx(held,mark.position.y)
				GS.paused = false
			rising = maxf(rising,mark.position.y)
			var clip: AudioStream = call.strike._audio.stream
			if sounds.is_empty() or sounds.back()!=clip:
				sounds.append(clip)
			var expected: AudioStream = strike_script.LOAD_SOUND
			if call.strike._hit:
				expected = strike_script.IMPACT_SOUND
			elif call.strike.t>=cut.RELEASE:
				expected = strike_script.LAUNCH_SOUND
			elif call.strike.t>=cut.CHARGE:
				expected = strike_script.CHARGE_SOUND
			elif call.strike.t>=cut.PREPARE:
				expected = strike_script.ARM_SOUND
			elif call.strike.t<cut.Sequence.DIP:
				expected = strike_script.ASCENT_SOUND
			synchronized = synchronized and clip==expected and call.strike._audio.bus==&"SFX"
			if log.born<0.:
				log.born = t0
				log.at = call.strike.position
			log.low = minf(log.low,Vector2(call.strike.position.x-m.player.at.x,call.strike.position.z-m.player.at.z).length())
			if call.strike.t>=cut.LENGTH and call.strike.t<strike_script.AIM:
				ground_wait += 1
				waiting = waiting and not cut.visible and call.strike._mark.visible and not call.strike._loaf.visible
				waiting = waiting and not call.strike._hit and not call.strike._flash.visible and log.resolved<0.
			var shot_now: Node3D = call.strike
			boom_seen = boom_seen or (shot_now._boom.visible and shot_now._hit and not shot_now._flash.visible)
			var tip: Vector3 = shot_now._loaf.transform*shot_now._tip
			shock_clean = shock_clean and not shot_now.approach.glint.visible
			if shot_now.t<strike_script.CONTACT:
				shock_clean = shock_clean and not shot_now._flash.visible and not shot_now._hit
				if shot_now.t>=strike_script.AIM:
					var drop := previous_tip-tip.y
					slows = slows and tip.y>=0. and drop>0. and drop<=previous_step+.0001
					if shot_now.t<strike_script.CONTACT-strike_script.BRAKE:
						if is_finite(previous_step) and absf(drop-previous_step)<.0001:
							full_speed_frames += 1
					elif tip.y<1.:
						brake_frames += 1
					previous_tip = tip.y
					previous_step = drop
			elif shot_now._flash.visible:
				var phase: float = shot_now._flash.material.get_shader_parameter("phase")
				if phase < -1.:
					black_frames += 1
					shock_clean = shock_clean and tip.length()<.001 and glints[0]==0
				elif phase<0.:
					glints[0 if phase<-.5 else 1] += 1
					shock_clean = shock_clean and black_frames>=2 and flash_frames==0
				else:
					flash_frames += 1
				flash_after_hit = flash_after_hit or shot_now._hit or call.cut.visible
			if shot_now._wake.visible:
				crest = crest or shot_now._wake.scale.x>shot_now._wave.scale.x
				shock_clean = shock_clean and shot_now._hit
			if shot_now._gust.visible and shot_now.recoil>.05:
				recoil_seen = true
			if shot_now.rubble.visible and not (lifted and swept):
				var birds = m.swarm.flock
				for bird in birds.count.x:
					lifted = lifted or birds._drift[bird].y>1.
					if birds._mate[bird]==birds.BLOWN:
						swept = swept or (birds._arc[bird]<1. and birds._goal[bird].distance_to(birds._from[bird])>2.)
			if shot_now.crater.radius>1. and shot_now.crater._boards.visible:
				var hole: Vector4 = m.spots.props.paving.get_shader_parameter("pit0")
				crater_seen = hole.w>1. and shot_now.crater._boards.multimesh.visible_instance_count>0 and m.spots.props.paving.shader==m.spots.props.HOLED
			if crater_seen and shot_now.crater.radius==0.:
				patched = m.spots.props.paving.get_shader_parameter("pit0").w==0. and not shot_now.crater._boards.visible and m.spots.props.paving.shader!=m.spots.props.HOLED
			if shot_now.rubble.visible and not scattered:
				scattered = shot_now._hit and shot_now.rubble._chips.size()>=20 and shot_now.rubble.multimesh.visible_instance_count>0
			if shot_now.t>strike_script.HIT+2.4:
				var flock = m.swarm.flock
				settled = not shot_now.rubble.visible and shot_now.rubble._chips.all(func(chip) -> bool: return chip.landed)
				settled = settled and flock._gust.slice(0,flock.count.x).count(0)==flock.count.x
			if shot_now.t>strike_script.HIT+1.8:
				release_clean = not shot_now._wake.visible and not shot_now._gust.visible and shot_now.recoil==0.
			if log.struck<0. and call.strike._hit:
				log.struck = t0
				m.hud.celebrate("알림 대기 시험","",.6)
			var age: float = call.strike.t-strike_script.HIT-strike_script.STUCK
			if age>=0.:
				unobstructed = unobstructed and not m.hud._banner.visible
				var parts: Node3D = call.strike._chunks
				var loose := 0
				var intact := 0
				for part: MeshInstance3D in parts.get_children():
					if part.visible:
						if part.transform.is_equal_approx(call.strike._loaf.transform):
							intact += 1
						else:
							loose += 1
				if parts.visible and not call.strike._loaf.visible and loose>0 and intact>0:
					split_frames += 1
				if age>strike_script.BREAK_FRONT and loose+intact==0 and is_zero_approx(call.strike.girth()):
					cleared = true
		elif log.born>=0. and log.gone<0.:
			log.gone = t0
		log.look = maxf(log.look,m.camera.rotation.x-m.player.pitch)
	_check(orbit_seen and locked and launched and not call.cut.visible,"위성 발사 후 광장 복귀")
	_check(dusk[0]<=3./FPS and dusk[1]>3.3 and dusk[1]<4.3,"장면을 보는 동안에는 하루가 흐르지 않고, 꽂히면 다시 흐른다 (%.2f초, %.2f초)"%dusk)
	_check(dip_y<-.13 and narrow_fov<start_fov-8.9 and first_half>0. and first_half<4.,"0.14초 동안 눈높이와 화각이 줄고 지수 가속으로 올라간다 (%.2f, %.1f°, 중간 %.2fm)"%[dip_y,narrow_fov,first_half])
	_check(climbing and altitude>60. and ground_frames>=50 and banking>.10 and rush_frames>=24,"지붕 위로 솟으면서 화면이 기울고 속도선이 생긴다 (%.1fm, %d프레임)"%[altitude,ground_frames])
	_check(hidden_cut and approaching and approach_frames>=62,"130도 광각에서 구름에 가려진 한 프레임 안에 지상과 위성을 바꾼다 (%d프레임)"%approach_frames)
	_check(settled_view and spring>1.075 and not cut.relay.picture.has_node("Reticle"),"목표를 지난 뒤 75도로 복귀하고 위성 화면에 조준 UI가 없다")
	_check(unlit and call._hold.get_child_count()==1 and call.get_child_count()==0,"단추를 누를 때 섬광, 불꽃과 지상 광선이 없다")
	_check(quiet_sky,"발사 직후 포구 충격파가 사라지면 재진입 전까지 추가 섬광이 없다")
	_check(not early_lift and rising>.20 and wave_frozen and mark.position.is_zero_approx(),"착탄 뒤 입간판이 들리고 정지 중에는 멈췄다가 제자리에 내려온다 (최고 %.2fm)"%rising)
	_check(accelerated and charging==110 and streams>=75 and is_equal_approx(cut.RELEASE,3.72) and is_equal_approx(strike_script.HIT,7.61),"도킹 직후 1.83초간 입자를 모아 3.72초에 발사하고 7.61초에 폭발")
	_check(boom_seen,"흑백 프리즈가 끝나고 폭발할 때 BOOM 그림을 띄운다")
	_check(panels_open and prepared and clear_aim,"발사관을 열고 조준을 마칠 때까지 가속 링이 보이지 않는다")
	_check(ordered and counts[1]>=3 and counts[2]>=3 and counts[3]>=6 and locked,"포구부터 링이 하나씩 켜지고 세 개가 함께 조여든다 (프레임 %s)"%[counts])
	_check(close_up>=3 and shock_frames>=9,"충전 완료 때 빵을 중앙에 크게 담고 발사축에서 고리 충격파가 퍼진다 (%d, %d프레임)"%[close_up,shock_frames])
	_check(tracked>=22 and overtook>=36 and trail_only>=6,"재진입 때 빵을 중앙에 잡았다가 가속으로 놓쳐 연기만 남는다 (%d, %d, %d프레임)"%[tracked,overtook,trail_only])
	_check(launched and waiting_frames>=10 and in_frame,"0.06초 안에 발사대 화면을 벗어나 대기권에서 다시 빵 전체를 보여 준다")
	_check(waiting and ground_wait in [13,14],"과녁만 보이며 광장 복귀 후 잠시 기다린다 (%d프레임)"%ground_wait)
	_check(synchronized and sounds.size()==6,"상승, 전개, 장전, 충전, 발사, 착탄마다 소리를 한 번씩 맞춘다")
	_check(is_equal_approx(strike_script.ARRIVAL_PAUSE,.22) and strike_script.IMPACT_SOUND.get_length()<strike_script.STUCK,"복귀 후 0.22초간 과녁을 보여주고 착탄음이 끝날 때까지 재생한다")
	_check(log.resolved>=strike_script.HIT and log.resolved<strike_script.HIT+.04,"자동 정산보다 착탄 판정이 먼저다 (과녁 이후 %.3f초)"%log.resolved)
	_check(descent and aligned and camera_step<.42,"준비 중 카메라가 부드럽게 내려가고 발사축이 돌지 않는다 (최대 이동 %.3f)"%camera_step)
	_check(shake>.13 and recoil>.12 and hull_kick>.18,"발사대와 본체가 차례로 밀리고 카메라가 진동한다 (렌즈 %.3f, 포신 %.3f, 본체 %.3f)"%[shake,recoil,hull_kick])
	_check(fixed_view and delay_frames>=10,"반동이 가라앉고 나면 위치와 화각을 잠근 채 회전한다 (%d프레임)"%delay_frames)
	_check(turn_frames>=30 and tilt>1.45 and aimed_frames>=6,"반 박자 뒤에 고개만 돌려 낙하 중인 바게트를 다시 잡는다 (%d, %.2f, %d)"%[turn_frames,tilt,aimed_frames])
	_check(diagonal and side_frames>=98 and first_nose.x<0. and first_nose.y<0. and last_nose.x>.79 and last_nose.y>.72,"대기권을 뚫은 뒤 왼쪽 위부터 오른쪽 아래까지 불길이 이어진다 (%d프레임, %s → %s)"%[side_frames,first_nose,last_nose])
	_check(drift<.001,"발사대가 반동으로 기울어도 바게트는 조준축을 따라간다 (편차 %.5f)"%drift)
	_check(cut.stage.render_target_update_mode==SubViewport.UPDATE_DISABLED and cut.ascent.feed.render_target_update_mode==SubViewport.UPDATE_DISABLED and m.camera.cull_mask==cut.ascent.eye.cull_mask,"복귀 후 위성과 상승 화면은 끄고 광장의 표시 레이어를 복구한다")
	_check(log.hold[0]<.12 and absf(log.hold[-1]-2.40)<.05,"호출기를 꺼내고 신호를 보낸 다음 내린다 (%.2f ~ %.2f초)"%[log.hold[0],log.hold[-1]])
	var span := func(rows: Array, from: float, to: float) -> Array:
		return rows.filter(func(row: Array) -> bool: return row[0]>=from and row[0]<=to).map(func(row: Array) -> float: return row[1])
	_check(inspect_frames>=21 and absf(span.call(log.lid,.14,1.03).min()-call.LID_SHUT)<1.,"닫힌 가드를 잠시 내려다본다 (%d프레임)"%inspect_frames)
	_check(span.call(log.lid,1.35,1.93).max()<call.LID_OPEN+4. and lifted_frames>=5,"가드를 열고 주먹을 치켜든다 (%d프레임)"%lifted_frames)
	_check(contact_frames>=6 and log.at.distance_to(expected_target)<.1,"주먹은 버튼을 따라 움직이고 과녁은 시선 연출에 끌려가지 않는다 (%d프레임)"%contact_frames)
	_check(span.call(log.press,.1,1.83).max()<.05 and span.call(log.press,1.91,2.09).min()>.99,"덮개가 열린 다음에 단추를 누른다")
	_check(span.call(log.stow,.16,2.22).min()>.99 and span.call(log.stow,2.65,6.).max()<.01,"들고 있던 것은 내려갔다가 돌아온다")
	_check(absf(log.born-2.10)<.05 and absf(log.struck-call.FIRE-strike_script.HIT)<.06 and absf(log.gone-call.FIRE-strike_script.SPAN)<.15,"내려찍은 다음 감속과 쇼크 코마를 거쳐 착탄과 분해가 이어진다 (%.2f, %.2f, %.2f초)"%[log.born,log.struck,log.gone])
	_check(split_frames>=36 and cleared,"윗조각이 먼저 떨어지고 밑동과 충돌까지 차례로 사라진다 (%d프레임)"%split_frames)
	_check(unobstructed and not m.hud.hold_celebrations and m.hud._banner.visible,"무너지는 바게트를 가리지 않고 기다린 알림이 뒤에 나온다")
	_check(full_speed_frames>=44 and brake_frames in [7,8,9],"등속 낙하를 유지하다 마지막 1m 안에서만 감속한다 (%d, %d프레임)"%[full_speed_frames,brake_frames])
	_check(slows and previous_step<.04 and black_frames in [2,3,4],"접촉 직전만 느려지고 닿는 시점에 암전한다 (%d프레임)"%black_frames)
	_check(glints[0]>=2 and glints[1]>=2 and shock_clean,"접촉 전에는 반짝이지 않고 암전 후 두 번 반짝인 다음 흑백 작화로 잇는다")
	_check(crest and recoil_seen and release_clean,"먼지보다 압력선이 먼저 지나가고 반동과 화면 효과가 풀린다")
	_check(lifted and swept and scattered and settled,"일부 새는 높게, 일부는 낮고 멀리 날아가고 큐브가 모두 착지한다")
	_check(crater_seen and patched,"착탄 지면이 패이고 타일이 들렸다가 빵이 사라질 때 모두 복구된다")
	_check(flash_frames>=4 and flash_frames<=6 and not flash_after_hit,"광장 복귀 후 착탄 직전에만 흑백 섬광 (%d프레임)"%flash_frames)
	_check(absf(log.free-2.46)<.04 and m.hud._play.modulate.a>.99,"호출기를 내린 뒤 손과 안내가 돌아온다 (%.2f초)"%log.free)
	_check(log.low>5.5 and Ground.clear(log.at.x,log.at.z,1.),"바게트는 사람에게서 떨어진 빈 바닥에 꽂힌다 (%.1fm)"%log.low)
	_check(log.look>.05,"떨어지는 바게트를 올려다본다 (%.2f)"%log.look)
	var want: float = 100.*GS.bait_birds(bait)*250.*1.5*IncData.RUSH
	_check(absf(log.birds-want)<=1. and GS.pigeons-before>=log.birds,"먹이 100개가 250배에 피버 1.5배와 대군 2배로 곱해져 온다 (%d마리, 셈은 %d)"%[log.birds,int(want)])
	_check(log.coins.size()==IncData.TOOL_COIN_COUNT[7] and log.won>0,"동전 분수가 솟는다 (%d개, ₩%d)"%[log.coins.size(),log.won])
	_check(GS.fever_left>0. and GS.rush_left>5. and GS.rush_left<IncData.RUSH_SECONDS and is_equal_approx(GS.fever_mult(),1.5*IncData.RUSH),"꽂힌 뒤에는 피버와 비둘기 대군이 이어진다 (피버 %.1f초, 대군 %.1f초)"%[GS.fever_left,GS.rush_left])
	_check(is_equal_approx(m.camera.fov,m.player.FOV) or absf(m.camera.fov-m.player.FOV)<1.,"끝나면 화면이 제자리로 돌아온다 (%.1f)"%m.camera.fov)
	_check(not call.falling() and call.get_child_count()<=2,"부스러진 바게트가 남지 않는다 (%d)"%call.get_child_count())
	_check(_on_ground_value()==GS.ground_value,"바닥의 동전과 셈이 맞다 (₩%d / ₩%d)"%[_on_ground_value(),GS.ground_value])
	await _until(func() -> bool: return GS.rush_left<=0. and GS.fever_left<=0.,14.)
	_check(is_equal_approx(GS.fever_mult(),1.),"대군이 지나가면 원래대로다")
	_check(is_equal_approx(IncData.ultimate().birds,250.),"표에 적힌 힘이다")
	# 떨어지는 동안에도 먹이를 던질 수 있다. 과녁 쪽으로 걸어가도 깔리지 않고 밀려난다
	GS.ultimate_left = 0.
	_stand(Vector3(0,0,7.4),Vector3(0,.8,0))
	await _seconds(.4)
	_key(KEY_Q)
	await _seconds(call.FREE+.1)
	var reloaded: Vector3 = call.cut.payload.position
	_check(GS.count("ultimates")==2 and not call.broadcast and cut.frame.size==root.get_visible_rect().size,"두 번째 호출도 전체 화면이다")
	_check(Vector2(reloaded.x,reloaded.z).length()<.001 and not call.cut.exhaust.visible and call.cut.rings.all(func(r: Node3D) -> bool: return not r.visible),"다시 부른 바게트는 발사관 중앙에서 시작한다")
	_check(await _throw_once(),"바게트가 떨어지는 동안에도 던진다")
	m.bot_run = true
	m.bot_way = Vector2.UP
	var near := 9.
	for i in int((strike_script.HIT+.6)*FPS):
		if is_instance_valid(call.strike):
			var d: Vector3 = call.strike.position-m.player.at
			m.player.yaw = atan2(-d.x,-d.z)
			if call.strike.t>strike_script.HIT:
				near = minf(near,Vector2(d.x,d.z).length()-call.strike.girth())
		await process_frame
	m.bot_way = Vector2.ZERO
	m.bot_run = false
	_check(near>.25 and near<1.6 and Ground.open(m.player.at.x,m.player.at.z),"꽂힌 바게트에 부딪히면 멈춘다 (%.2fm)"%near)
	await _until(func() -> bool: return not call.falling() and not is_instance_valid(call.strike),6.)
	# 옆이나 뒤에 자리가 잡히면 고개를 돌려 준다
	GS.ultimate_left = 0.
	_stand(Vector3(0,0,11.6),Vector3(0,1.2,30.))         # 길 쪽을 보고 섰다
	await _seconds(.3)
	_key(KEY_Q)
	await _until(func() -> bool: return is_instance_valid(call.strike),call.FIRE+.5)
	await _seconds(.32)
	var held_eye: Transform3D = cut.ascent.eye.global_transform
	var held_time: float = cut.elapsed
	GS.paused = true
	await _seconds(.20)
	_check(not cut.visible and held_eye==cut.ascent.eye.global_transform and held_time==cut.elapsed and cut.ascent.feed.render_target_update_mode==SubViewport.UPDATE_DISABLED,"상승 도중 멈추면 시점과 광장 촬영도 멈춘다")
	GS.paused = false
	await _seconds(.1)
	_check(cut.ascent.is_visible_in_tree() and cut.ascent.eye.global_position.y>held_eye.origin.y and is_equal_approx(cut.elapsed,call.strike.t),"다시 시작하면 같은 높이에서 상승이 이어진다")
	await _seconds(cut.ARRIVED-.32)
	_check(GS.count("ultimates")==3 and not cut.relay.active and cut.frame.size==root.get_visible_rect().size,"세 번째 호출까지 위성을 전체 화면으로 보여 준다")
	var aim: Vector3 = call.strike.position-m.player.at
	var off: float = absf(angle_difference(m.player.yaw,atan2(-aim.x,-aim.z)))
	_check(aim.length()>call.SAFE-.1 and off<.75,"과녁이 화면 안에 들어온다 (%.1fm, %.0f도)"%[aim.length(),rad_to_deg(off)])
	# 새 손님을 소개하는 동안에는 떨어지던 것도 멈춘다
	GS.paused = true
	var froze: float = call.strike.t
	var orbit_time: float = call.cut.elapsed
	await _seconds(.5)
	_check(is_equal_approx(call.strike.t,froze),"광장이 멈추면 바게트도 멈춘다")
	_check(orbit_time>0. and is_equal_approx(call.cut.elapsed,orbit_time) and not call.cut.visible,"멈춘 동안 위성 연출과 발사 시계도 멈춘다")
	GS.paused = false
	await _until(func() -> bool: return not is_instance_valid(call.strike) and not call.falling(),strike_script.SPAN)
	await _seconds(.5)
	# 네 번째부터는 작은 창으로 본다. 손이 자유로우니 하루도 흐른다
	GS.ultimate_left = 0.
	var previous_birds: int = log.birds
	var yaw: float = m.player.yaw
	sun = GS.day_left
	_key(KEY_Q)
	await _seconds(call.FREE-.1)
	_check(sun-GS.day_left<=1./FPS+.001 and call.busy(),"호출기를 누르는 동안은 하루가 멈춰 있다 (%.2f초)"%(sun-GS.day_left))
	await _seconds(call.FIRE+cut.Sequence.SWAP+.08-call.FREE+.1)
	_check(call.falling() and sun-GS.day_left>.3,"중계가 시작되면 하루가 다시 흐른다 (%.2f초)"%(sun-GS.day_left))
	var relay: Control = cut.relay
	var window := relay.get_global_rect()
	_check(GS.count("ultimates")==4 and call.broadcast and relay.active and cut.visible and cut.frame.visible and cut.ascent.visible,"네 번째부터 왼쪽 위 중계 안에서 구름을 뚫고 위성에 접근한다")
	_check(window.position.x>=0. and window.position.y>=0. and not window.intersects(Rect2(m.hud.goal.global_position+m.hud.goal.BOX.position,m.hud.goal.BOX.size).grow(8.)) and window.end.y<root.get_visible_rect().size.y*.5,"중계 창은 목표 막대와 조준점을 비운다")
	_check(m.can_act() and not call.busy() and m.hud.call_focus==0. and call.gaze().is_zero_approx() and is_equal_approx(yaw,m.player.yaw),"중계 카메라가 플레이어의 시선과 조작을 가져가지 않는다")
	m.hud.toggle_menu()
	var stopped: float = cut.elapsed
	await _seconds(.25)
	_check(not cut.visible and is_equal_approx(stopped,cut.elapsed) and cut.stage.render_target_update_mode==SubViewport.UPDATE_DISABLED,"메뉴에서는 중계와 위성 카메라가 멈춘다")
	m.hud.close_menu()
	await _seconds(.15)
	_check(cut.visible and cut.elapsed>stopped and is_equal_approx(cut.elapsed,call.strike.t),"메뉴를 닫으면 같은 시각에서 중계가 이어진다")
	var shot: Node3D = call.strike
	_check(relay.size==relay.VIDEO+Vector2(8,8) and relay.get_child_count()==2,"중계는 영상과 테두리만 남긴다")
	var laser := true
	for frame in ceili((cut.LENGTH+.1)*FPS):
		if shot.t>=cut.RETURN:
			break
		laser = laser and shot._mark.visible and shot._beam.visible and shot._beam.scale.x<.16
		laser = laser and not shot.approach.signpost.visible and cut.visible
		await process_frame
	_check(shot.t>=cut.RETURN and laser and root.get_camera_3d()==m.camera and m.camera.cull_mask!=0,"중계 내내 실제 착탄점을 가는 레이저로 조준한다")
	await _seconds(.22)
	_check(not cut.visible and not relay.active and cut.stage.render_target_update_mode==SubViewport.UPDATE_DISABLED,"낙하 영상 뒤에는 중계를 끝낸다")
	_check(shot.approach.signpost.visible and shot._ring.get_shader_parameter("warning")>.5,"상공에 도달하면 바닥 위험 구역을 펼치고 삼각 표지를 띄운다")
	await _until(func() -> bool: return shot.t>=strike_script.CONTACT-.04,2.5)
	_check(not shot.approach.glint.visible and not shot._flash.visible,"중계도 접촉 직전에는 별이 뜨지 않는다")
	await _until(func() -> bool: return shot.t>=strike_script.CONTACT,.2)
	_check(shot.approach.glint.visible and shot.approach._cel.get_shader_parameter("phase")==-2. and not shot._flash.visible,"중계에서는 접촉한 곳만 먼저 검게 물든다")
	await _until(func() -> bool: return shot.t>=strike_script.HIT-.30,2.5)
	_check(not shot._hit and shot.approach.glint.visible and not shot.approach.signpost.visible and shot.approach._cel.get_shader_parameter("phase")<0.,"경고 표지 뒤에 별빛이 반짝인다")
	var moving := true
	var local_cuts := 0
	for frame in ceili(.5*FPS):
		if shot._hit:
			break
		if shot.approach.glint.visible and shot.approach._cel.get_shader_parameter("phase")>=0.:
			local_cuts += 1
		var prior: float = shot._loaf.position.y
		await process_frame
		moving = moving and not shot._flash.visible and shot._loaf.position.y<=prior+.001
	_check(shot._hit and moving and not cut.visible and not shot.approach.glint.visible and local_cuts>=4,"중계 뒤에는 화면을 멈추지 않고 착탄점에서만 쇼크 코마가 터진다")
	_check(log.birds>previous_birds and GS._pending.is_empty(),"중계가 닫혀도 실제 충돌 시각에만 정산한다")
	slot._nope = 0.
	_key(KEY_Q)
	_check(GS.ultimate_left>0. and slot._nope>.5 and GS.count("ultimates")==4,"쉬는 동안 누른 것은 세지 않는다")
	await _until(func() -> bool: return not call.falling() and not is_instance_valid(call.strike),6.)
	_check(not cut.visible and not is_instance_valid(shot),"중계를 마치고 광장에 잔상이 없다")
	# 떨어지는 도중에 해가 지면 하늘을 비우고, 그 바게트는 오늘 몫으로 센다
	GS.ultimate_left = 0.
	_key(KEY_Q)
	await _seconds(call.FIRE+.55)
	_check(is_instance_valid(call.strike) and relay.active and cut.ascent.is_visible_in_tree() and cut.ascent.feed.size==cut.stage.size,"다섯 번째 호출도 작은 창에서 상승한다")
	_check(await _throw_once(),"위성 중계 중에도 손으로 먹이를 던질 수 있다")
	_check(relay.active and not call.strike._hit,"일반 투척으로 중계가 끊기지 않는다")
	before = GS.pigeons
	previous_birds = log.birds
	GS.day_left = .01
	await _seconds(.1)
	_check(not GS.day_on and not is_instance_valid(call.strike) and not call.falling() and not cut.visible and not relay.active,"해가 지면 하늘과 중계 창이 모두 비워진다")
	_check(GS._pending.is_empty() and GS.pigeons-before>=log.birds-previous_birds and log.birds>previous_birds and m.evening._book.birds==GS.pigeons,"떨어지던 바게트도 오늘 몫으로 센다 (%d마리)"%(log.birds-previous_birds))
	await _until(func() -> bool: return m.evening.phase==m.evening.PAGE,4.)
	_next_morning()
	_check(m.hands.stowed==0. and m.can_act() and GS.pigeons==0,"다음 날 아침의 손과 하늘은 비어 있다")
	_flock(80_000_000)
	# 바게트로 10억을 넘기면, 다 떨어진 뒤에 엔딩이 시작된다
	await _until(func() -> bool: return m.can_act(),4.)
	GS.pigeons = IncData.GOAL-1000
	GS.stage = 8
	m.looks.stage = 8
	GS.ultimate_left = 0.
	await _seconds(.5)
	_key(KEY_Q)
	_check(await _until(func() -> bool: return GS.pigeons>=IncData.GOAL,call.FIRE+strike_script.HIT+.5)>=0. and m.ending==null and call.falling(),"바게트가 10억을 채운다")
	var waited: float = await _until(func() -> bool: return m.ending!=null,4.)
	_check(waited>.6 and waited<2.,"다 떨어지는 것을 보고 나서 엔딩이 시작된다 (%.1f초)"%waited)

# ---------------------------------------------------------------------------
# 놀러 오는 이웃 셋: 휘파람을 불면 달려오고, 쓰다듬으면 동전을 놓고 간다
# ---------------------------------------------------------------------------
func _part_neighbors() -> void:
	await _open(func() -> void: _flock(80))
	_stand(Vector3(0,0,5.5),Vector3(-6.,.6,4.))
	var gifts := []
	m.strays.petted.connect(func(id: String, coins: Array[int]) -> void: gifts.append([id,coins]))
	var met := {}
	for turn in 30:
		if met.size()==IncData.NEIGHBORS.size():
			break
		if turn%3==0:                 # 아무도 없을 때 불어도 곧 하나가 고개를 내민다
			m.strays._next = 20.
			GS.whistle_cooldown_remaining = 0.
			m.whistle()
			_check(m.strays._next<=5.,"휘파람을 불면 곧 누가 내다본다")
		else:
			m.strays._next = .1
		_check(await _until(func() -> bool: return m.strays.state=="peek" and m.strays._t>.5,24.)>=0.,"수풀에서 고개를 내민다 (%d번째)"%(turn+1))
		var actor: Node3D = m.strays.actor
		_check(IncData.NEIGHBORS.has(actor.who),"이웃 셋 가운데 하나다 (%s)"%actor.who)
		_check(m.strays.peeking_near() or actor.position.distance_to(m.player.at)>=12.,"가까우면 휘파람을 불어 보라고 알려 줄 수 있다")
		GS.whistle_cooldown_remaining = 0.
		m.whistle()
		_check(m.strays.state=="hear","휘파람 소리에 귀를 세운다")
		var took: float = await _until(func() -> bool: return m.strays.state=="wait",12.)
		_check(took>=0.,"앞까지 쪼르르 온다 (%.1f초)"%took)
		if took<0.:
			break
		_check(actor.position.distance_to(m.player.at)<2.6,"손 닿는 곳에 선다 (%s %s %.1fm %.1f초)"%[actor.who,actor.position.snapped(Vector3.ONE*.1),actor.position.distance_to(m.player.at),took])
		await _until(func() -> bool: return actor.position.distance_to(m.player.at)<2.3,2.)
		_stand(m.player.at,actor.position+Vector3.UP*actor.tall*.6)
		await process_frame
		await process_frame
		_check(m._aim.get("label","")==IncData.NEIGHBORS[actor.who]+" 쓰다듬기","쓰다듬을 수 있다 (%s)"%m._aim.get("label",""))
		var had := gifts.size()
		var unit: float = GS.find_unit()
		var on_ground: int = GS.ground_value
		_click()
		_check(gifts.size()==had+1 and gifts[-1][0]==actor.who,"쓰다듬으면 고마워한다")
		var won := 0
		for v: int in gifts[-1][1]:
			won += v
		_check(won>=100 and absf(won-unit*3.)<=100. and GS.ground_value==on_ground+won and _on_ground_value()==GS.ground_value,"동전을 놓고 간다 (₩%d)"%won)
		met[actor.who] = turn
		_check(await _until(func() -> bool: return m.strays.state=="away",16.)>=0.,"수풀로 돌아간다")
		await _seconds(.5)
	_check(met.size()==3,"이웃 셋을 모두 만난다 %s"%met)
	_check(GS.count("pets")>=3 and GS.companions.keys().all(func(id: String) -> bool: return not IncData.NEIGHBORS.has(id)),"몇 번을 쓰다듬어도 이웃은 이웃이다 (%d번)"%GS.count("pets"))
	# 자판기나 가로등에 가린 수풀은 피해서 나온다 (가려진 곳뿐인 구석이 있어 아예 없지는 않다)
	var tries := 0
	var covered := 0
	m.strays.facing = Vector3.FORWARD
	for x in range(-9,10,3):
		for z in range(-4,9,3):
			m.strays.player = Ground.nearest(Vector3(x,0,z),.32)
			for k in 12:
				var place: Dictionary = m.strays._hideout("cat_base",true)
				tries += int(not place.is_empty())
				covered += int(not place.is_empty() and m.strays.blind(m.strays.player,place)>0.)
	_check(tries>400 and covered<tries*.25,"이웃이 가려진 수풀에서 나오지 않는다 (%d번 중 %d번)"%[tries,covered])
	# 부르지 않으면 한참 뒤 고개를 내밀었다가 숨는다
	_check(await _until(func() -> bool: return m.strays.state=="peek",30.)>=0.,"혼자서도 고개를 내민다")
	_check(await _until(func() -> bool: return m.strays.state=="away",18.)>=0.,"부르지 않으면 도로 숨는다")

# ---------------------------------------------------------------------------
# 스킬 개조를 권하는 이웃 (v6.9)
# ---------------------------------------------------------------------------
## 화면의 한 곳을 마우스로 누르거나 뗀다
func _at(spot: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = spot
	event.global_position = spot
	event.pressed = down
	root.push_input(event,true)

## 글꼴에 없는 글자가 섞이지 않았는지
func _has_all(font: Font, text: String) -> bool:
	for i in text.length():
		if text[i]!=" " and not font.has_char(text.unicode_at(i)):
			print("글꼴에 없는 글자: ",text[i])
			return false
	return true

## 만화 컷의 글과 그림: 빠진 글자나 그림이 없고, 말은 말풍선 안에, 형광펜 줄은 단추 앞까지 들어간다
func _talk_words(talk: Control) -> void:
	var skill: GDScript = load("res://scripts/ui/skill_words.gd")
	var art: GDScript = load("res://scripts/ui/skill_art.gd")
	var ink: GDScript = load("res://scripts/ui/ink_ui.gd")
	var comic: GDScript = load("res://scripts/ui/comic.gd")
	var figure: GDScript = load("res://scripts/ui/npc_figure.gd")
	var px := func(words: String) -> int: return comic.fit(ink.BOLD,"\"%s\""%words,27,talk.SAY_WIDE)
	var ways := art.get_script_method_list().map(func(d: Dictionary) -> String: return d.name)
	for group in IncData.mod_groups():
		var three := IncData.mods_in(group)
		var says: String = three[0].says
		_check(three.size()==3 and three.all(func(d: Dictionary) -> bool: return d.says==says and d.npc==three[0].npc) and px.call(says)>=20 and _has_all(ink.BOLD,says),"%s: 들어서며 하는 말이 말풍선에 들어간다 (%d)"%[group,px.call(says)])
		_check(comic.wide(ink.BOLD,three[0].npc_name,17)+28.<talk.MAIN[1].x-talk.MAIN[0].x-4. and _has_all(ink.BOLD,three[0].npc_name),"%s: 이름표가 이웃의 컷 안에 있다 (%s)"%[group,three[0].npc_name])
		var who: RefCounted = figure.new(three[0].npc)
		_check(who.root!=null and not who.root.find_children("*","MeshInstance3D",true,false).is_empty() and who.person==(three[0].npc=="baker"),"%s: 이웃의 컷에 설 모습이 있다 (%s)"%[group,three[0].npc])
		who.root.free()
		for def: Dictionary in three:
			_check(px.call(def.hover)>=20 and px.call(talk.REPLY[def.id])>=20 and _has_all(ink.BOLD,def.hover+talk.REPLY[def.id]),"%s: 가리킬 때의 말과 고른 뒤의 말이 말풍선에 들어간다 (%d, %d)"%[def.id,px.call(def.hover),px.call(talk.REPLY[def.id])])
			var x := 0.
			var shiny := [0,0]
			for k in 2:
				for bit: Array in skill.parts([def.up,def.down][k]):
					x += comic.wide(ink.BOLD,bit[0],17)+(26. if bit[1] else 0.)
					shiny[k] += int(bit[1])
				x += 9.
			_check(x<=talk.GO.position.x-talk.MARKS.x-8. and shiny.min()>=1 and _has_all(ink.BOLD,skill.plain(def.up+def.down)),"%s: 좋아지는 것과 아쉬운 것이 단추 앞까지 한 줄로 들어가고, 형광펜이 하나씩은 있다 (%.0f, %s)"%[def.id,x,shiny])
			_check(art.LOOK.has(def.id) and ways.has(def.id.trim_prefix("mod")) and comic.wide(ink.BOLD,def.name,17)<talk.CUTS[2][1].x-talk.CUTS[2][0].x-30.,"%s: 컷의 그림이 있고 이름이 컷 너비에 들어간다 (%s)"%[def.id,def.name])
	_check(art.LOOK.size()==12,"컷의 그림은 열둘이다")

## 이웃의 스킬 고르기: 배운 날의 저녁, 정산을 넘기면 찾아와 셋을 권하고, 고르고 나면 구구마켓이 열린다
func _part_talk() -> void:
	await _open(func() -> void:
		_flock(1_200)
		GS.money = 20_000_000_000)
	var talk: Control = m.hud.talk
	var evening: Node3D = m.evening
	var gone := func() -> bool: return not talk.holding()
	var ripe := func() -> bool: return talk.ripe()
	var middle := func(i: int) -> Vector2: return talk.get_global_transform()*talk.middle(i)
	var point := func(at: Vector2) -> void:
		var move := InputEventMouseMotion.new()
		move.position = at
		move.global_position = at
		root.push_input(move,true)
	_talk_words(talk)
	_stand(Vector3(0,0,7.4),Vector3(0,.8,0))
	_check(GS.mod_due()=="" and m.can_act(),"배우지 않은 스킬은 아무도 권하지 않는다")
	await _to_book()
	_key(KEY_ENTER)
	await process_frame
	_check(evening.phase==evening.MARKET and not talk.holding() and m.hud.phone_open,"권할 것이 없으면 정산 뒤에 바로 구구마켓이다")

	# 첫 번째, 빵집 사장님: 꾹 눌러 와르르를 배운 다음 저녁. 마우스로 고른다
	_check(GS.buy_upgrade("upg_bait_charge") and GS.mod_due()=="throw","저녁에 꾹 눌러 와르르를 배운다")
	await _seconds(1.)
	_check(not talk.holding() and evening.phase==evening.MARKET,"산 자리에서 바로 오지는 않는다")
	await _leave_market()
	_stand(Vector3(0,0,7.4),Vector3(0,.8,0))
	_check(await _throw_once(),"다음 날 낮에는 그대로 논다")
	await _seconds(5.)
	_check(m.can_act() and not talk.holding() and GS.mod_due()=="throw","낮에는 아무도 놀이를 끊지 않는다")
	await _to_book()
	_check(not talk.holding(),"정산을 다 볼 때까지 기다린다")
	_key(KEY_ENTER)
	await process_frame
	var ids: Array = talk._ids.duplicate()
	var now := func() -> Array: return [GS.money,GS.count("throws"),GS.count("whistles"),GS.count("ultimates"),GS.mods.duplicate()]
	var before: Array = now.call()
	_check(evening.phase==evening.TALK and talk.holding() and talk.group=="throw" and talk._name=="빵집 사장님" and talk.figure.person,"정산을 넘기면 빵집 사장님이 온다")
	_check(GS.paused and not m.can_act() and m.hud.blocking() and not m.hud.phone_open and not evening.page.visible and not m.hud._play.visible,"고를 때까지 광장이 멈추고 정산지와 화면 정보는 물러난다")
	_check(ids==["mod_throw_minigun","mod_throw_megaloaf","mod_throw_firework"] and talk._line==IncData.get_mod(ids[0]).says,"던지기 셋을 권한다 %s"%[ids])
	_key(KEY_ENTER)                                       # 연달아 누르던 손
	_key(KEY_SPACE)
	await _seconds(.4)
	for i in 3:
		_at(middle.call(i),true)
		_at(middle.call(i),false)
	_key(KEY_1)
	_check(GS.mods.is_empty() and talk.holding() and not talk.ripe(),"막 들어서는 동안에는 눌러도 골라지지 않는다")
	var took := await _until(ripe,3.)
	_check(took>=0. and talk._t>=talk.GUARD and talk._t<1.3 and talk.cuts.all(func(c: Control) -> bool: return c.visible and c.scale.is_equal_approx(Vector2.ONE)),"컷 셋이 다 찍히면 고를 수 있다 (%.2f초)"%talk._t)
	_check(not talk.button.visible and talk._hot==-1,"가리키기 전에는 단추가 없다")
	for i in 3:
		var shape := PackedVector2Array(talk.CUTS[i])
		_check(talk.cut_at(talk.middle(i))==i and Array(shape).all(func(p: Vector2) -> bool: return talk.cut_at(p.lerp(talk.middle(i),.02))==i),"컷 %d: 어디를 눌러도 그 컷이다"%[i+1])
		_check(talk.cuts[i].find_children("*","MeshInstance3D",true,false).size()>=1,"컷 %d에 그림이 있다"%[i+1])
	_check([Vector2(200,300),Vector2(338,300),Vector2(632,300),Vector2(932,300),Vector2(640,600),Vector2(1236,500),Vector2(8,8)].all(func(p: Vector2) -> bool: return talk.cut_at(p)<0),"이웃의 컷과 말풍선, 컷 사이의 틈은 고르는 자리가 아니다")
	point.call(middle.call(2))
	await _seconds(.4)
	_check(talk._hot==2 and talk._lift[2]>.9 and talk._lift[0]<.1 and talk.cuts[2].get_index()>talk.cuts[1].get_index(),"가리킨 컷이 도드라진다 (%d %s)"%[talk._hot,talk._lift])
	_check(talk._line==IncData.get_mod(ids[2]).hover and talk.button.visible,"가리키면 그 스킬을 말해 주고 단추가 나온다 (%s)"%talk._line)
	# 크기가 0인 판은 자리가 화면 밖으로 조금만 나가도 통째로 사라진다
	_check(talk.find_children("*","Control",true,false).all(func(c: Control) -> bool: return c.size.x>1. and c.size.y>1.),"컷을 키우거나 흔들어도 그림과 글이 사라지지 않는다")
	_at(middle.call(0),true)
	_at(middle.call(2),false)
	_at(middle.call(0),true)
	_at(Vector2(8,8),false)
	_at(Vector2(200,300),true)
	_at(Vector2(200,300),false)
	_check(GS.mods.is_empty() and talk.holding(),"한 컷 위에서 눌렀다 떼야 고른다. 컷 밖은 눌러도 그대로다")
	point.call(middle.call(1))
	point.call(Vector2(200,300))
	_check(talk._hot==1 and talk.button.visible,"단추로 가는 동안에도 가리키던 컷이 남는다")
	for code: Key in [KEY_TAB,KEY_ESCAPE,KEY_Q,KEY_E,KEY_4]:
		_key(code)
		await process_frame
	_mouse(true,MOUSE_BUTTON_RIGHT)
	_mouse(false,MOUSE_BUTTON_RIGHT)
	await _seconds(6.)
	_check(talk.holding() and GS.paused and not m.hud.phone_open and not m.hud.menu_open(),"고르기 전에는 닫히지 않고, 다른 글쇠는 아무 일도 하지 않는다")
	_check(now.call()==before,"그동안 광장은 그대로다 %s"%[now.call()])
	_at(middle.call(1),true)
	_at(middle.call(1),false)
	_check(GS.mods=={ids[1]:1} and GS.paused and talk._line==talk.REPLY[ids[1]] and not talk.button.visible or talk._picked==1,"누른 것을 고르고, 이웃이 한마디 한다 (%s)"%talk._line)
	_at(middle.call(0),true)
	_at(middle.call(0),false)
	took = await _until(gone,6.)
	_check(took>1. and took<2.4 and GS.mods=={ids[1]:1},"한마디를 읽을 만큼 있다가 물러난다 (%.1f초)"%took)
	_check(evening.phase==evening.MARKET and m.hud.phone_open and m.hud._exit.visible,"이웃이 가면 구구마켓이 열린다")

	# 두 번째: 셋을 한꺼번에 배워도 하루 저녁에 한 사람씩. 숫자 글쇠로 고른다
	GS.counts["whistles"] = 10
	_check(GS.buy_dispenser("auto_01_sprinkler") and GS.buy_ultimate() and GS.mod_due()=="whistle","휘파람을 열 번 불었고, 살포기와 필살기를 산다")
	var seen := []
	var keys := [KEY_3,0,KEY_KP_1]
	for row: Array in [["whistle","신입 순경",false],["dispenser","배달 라이더",false],["orbital","빵집 사장님",true]]:
		var count: int = GS.mods.size()
		await _leave_market()
		await _seconds(2.)
		_check(not talk.holding(),"낮에는 오지 않는다 (%s)"%row[0])
		await _to_book()
		_key(KEY_ENTER)
		await process_frame
		_check(talk.holding() and talk.group==row[0] and talk._name==row[1] and talk.figure.person==row[2],"%s이 %s 셋을 권한다 (%s)"%[row[1],row[0],talk._name])
		await _until(ripe,3.)
		if row[0]=="dispenser":                            # 화살표와 Enter
			_key(KEY_ENTER)
			_check(talk.holding() and talk._picked<0,"가리킨 것이 없으면 Enter는 고르지 않는다")
			await _until(ripe,2.)
			_key(KEY_LEFT)
			_check(talk._hot==2,"←를 누르면 끝 컷부터 (%d)"%talk._hot)
			_key(KEY_RIGHT)
			_check(talk._hot==0,"→를 누르면 한 바퀴 돈다 (%d)"%talk._hot)
			_key(KEY_RIGHT)
			_key(KEY_ENTER)
		else:
			_key(keys[seen.size()])
		seen.append(row[0])
		_check(GS.mods.size()==count+1,"하나를 골랐다 %s"%GS.mods)
		if row[0]=="whistle":                              # 다 읽었으면 눌러서 넘긴다
			await _seconds(.5)
			_key(KEY_SPACE)
			_key(KEY_SPACE)
			took = await _until(gone,3.)
			_check(took<.5,"다 읽었으면 눌러서 넘길 수 있다 (%.2f초)"%took)
		await _until(gone,6.)
		_check(evening.phase==evening.MARKET and m.hud.phone_open,"한 사람이 가면 바로 구구마켓이다 (%s)"%row[0])
	_check(GS.has_mod("mod_whistle_coinrain") and GS.has_mod("mod_disp_eco") and GS.has_mod("mod_orbital_heavy") and GS.mod_due()=="","숫자 3, 화살표와 Enter, 오른쪽 숫자판 1로 골랐다 %s"%GS.mods)
	await _leave_market()
	await _to_book()
	_key(KEY_ENTER)
	await process_frame
	_check(not talk.holding() and evening.phase==evening.MARKET,"넷을 다 고르면 더 오지 않는다")

	# 단추로 고르기, 그리고 이야기하는 도중에 타이틀로 돌아가거나 새로 시작하면 남지 않는다
	await _leave_market()
	GS.mods = {}
	await _to_book()
	_key(KEY_ENTER)
	await _until(ripe,3.)
	point.call(middle.call(2))
	await _seconds(.2)
	talk.button.pressed.emit()
	_check(GS.has_mod("mod_throw_firework") and talk._picked==2,"[이걸로 간다!]를 눌러도 고른다")
	await _until(gone,6.)
	await _leave_market()
	await _to_book()
	_key(KEY_ENTER)
	await _seconds(.5)
	_check(talk.holding(),"다음 이웃이 왔다")
	GS.reset_run()
	GS.title_dismissed.emit()
	await _seconds(.5)
	_check(not talk.holding() and not GS.paused and not evening.on() and m.can_act() and GS.mods.is_empty() and not talk.visible,"새로 시작하면 남지 않는다")

## 고른 스킬 개조대로 광장에서 다르게 보이고, 셈은 규칙과 같은지
func _part_mods() -> void:
	await _open(func() -> void:
		_flock(600)
		GS.upgrades = {"upg_bait_charge":3})
	var got := {"n":0,"birds":0,"ctx":{}}
	GS.throw_resolved.connect(func(ctx: Dictionary, r: Dictionary) -> void:
		got.n += 1
		got.birds += int(r.birds)
		got.ctx = ctx)
	var ready_ := func() -> void:
		await _until(func() -> bool: return GS._pending.is_empty() and m.swarm._flying.is_empty() and m.hands.can_click() and GS.can_throw() and m._holding==false,8.)
		_stand(Vector3(0,0,7.4),Vector3(0,.2,1.))
		GS._carry = 0.
		got.n = 0
		got.birds = 0
	# 끝까지 모아 던진다. [던지기까지 걸린 시간, 한꺼번에 떠 있던 불꽃 수, 큰 빵을 안고 있었는지, 큰 빵이 날아갔는지]
	var heap := func() -> Array:
		var seen := [0.,0,false,false]
		m.press()
		seen[0] = await _until(func() -> bool:
			seen[2] = seen[2] or m.hands.pile._mega.visible
			return m.hands.pile._n>=GS.throw_most(),12.)
		await _until(func() -> bool:
			seen[2] = seen[2] or m.hands.pile._mega.visible
			return false,.3)
		m.release()
		await _until(func() -> bool:
			seen[1] = maxi(seen[1],m.fx._items.size())
			seen[3] = seen[3] or m.swarm._flying.any(func(f: Dictionary) -> bool: return f.has("lump"))
			return false,3.)
		return seen
	# 기관총 손목
	for tool: String in ["tool_01_hand","tool_04_racket"]:
		GS.tools = {tool:true}
		GS.equip_tool(tool)
		var rate := []
		for on: bool in [false,true]:
			GS.mods = {"mod_throw_minigun":1} if on else {}
			GS.upgrades.erase("upg_bait_charge")
			await ready_.call()
			var threw: int = GS.count("throws")
			m.press()
			await _seconds(6.)
			rate.append(GS.count("throws")-threw)
			if on:
				_check(m.mods._heat>m.mods.SMOKING and m.fx._items.any(func(p: Dictionary) -> bool: return p.cell==m.fx.PUFF),"%s: 쉬지 않고 던지면 손목에서 김이 난다 (%.2f)"%[tool,m.mods._heat])
			m.release()
		_check(rate[1]>=rate[0]*1.6 and rate[1]<=rate[0]*2.5+1.,"%s: 누르고 있으면 훨씬 빨리 던진다 (6초에 %d → %d번)"%[tool,rate[0],rate[1]])
		await _seconds(3.6)
		_check(m.mods._heat==0.,"%s: 쉬면 식는다 (%.2f)"%[tool,m.mods._heat])
	GS.equip_tool("tool_01_hand")
	# 거대 압축빵 · 산탄 폭죽
	for row: Array in [["",1.],["mod_throw_megaloaf",2.2],["mod_throw_firework",2.]]:
		GS.mods = {row[0]:1} if row[0]!="" else {}
		GS.upgrades.upg_bait_charge = 3
		await ready_.call()
		var seen: Array = await heap.call()
		await _until(func() -> bool: return GS._pending.is_empty(),4.)
		var most: int = GS.throw_most()
		_check(got.n==1 and got.birds==int(most*row[1]+.0001),"%s: 끝까지 모아 던지면 %d마리 (%d번, %d마리)"%[row[0],int(most*row[1]+.0001),got.n,got.birds])
		_check(seen[2]==(row[0]=="mod_throw_megaloaf") and seen[3]==seen[2],"%s: 큰 빵 한 덩어리 %s"%[row[0],seen])
		_check(seen[1]<=m.fx.MOST and (seen[1]>120)==(row[0]=="mod_throw_firework"),"%s: 불꽃 %d개"%[row[0],seen[1]])
		# 톡 던지면 여느 때와 같다
		await ready_.call()
		_click()
		await _until(func() -> bool: return got.n>0,4.)
		_check(got.n==1 and got.birds==1 and got.ctx.finish=="","%s: 톡 던지면 한 마리 (%d)"%[row[0],got.birds])
	# 필살기 셋
	var call: Node3D = m.orbital
	GS.ultimate = 1
	for row: Array in [["",1,1.,1.],["mod_orbital_heavy",1,2.5,1.55],["mod_orbital_aura",1,.7,1.],["mod_orbital_triple",3,1.2,.70]]:
		var id: String = row[0]
		GS.mods = {id:1} if id!="" else {}
		GS.rush_left = 0.
		GS.fever_left = 0.
		GS.aura_left = 0.
		GS.ultimate_left = 0.
		await ready_.call()
		var log := {"most":0,"spots":[],"bulk":0.,"near":99.,"hit":[],"gold":0.,"gone":-1.,"chip":false}
		_key(KEY_Q)
		var clock := 0.
		var base_end: float = call.FIRE+call.Strike.HIT+call.Strike.CRUMBLE+call.VOLLEY*(row[1]-1)
		var finish: float = base_end+(IncData.AURA_SECONDS if id=="mod_orbital_aura" else call.Strike.STUCK)
		var aura_beats := 0
		var aura_clear := false
		var holes := 0
		while clock<finish+.6:
			await process_frame
			clock += 1./FPS
			log.most = maxi(log.most,call.strikes.size())
			log.gold = maxf(log.gold,m.sky.gold)
			log.chip = log.chip or GS.aura_left>0. and m.hud.clock._fever_left>0. and GS.fever_left<=0. and GS.rush_left<=0.
			var open := 0
			for one: Node3D in call.strikes:
				if one.crater.radius>.3:
					var pit: Vector4 = m.spots.props.paving.get_shader_parameter(one.crater._slot)
					if Vector2(pit.x,pit.y).distance_to(Vector2(one.position.x,one.position.z))<.001 and is_equal_approx(pit.w,one.crater.radius):
						open += 1
				if one.aura and one.aura.visible:
					aura_beats = maxi(aura_beats,one.aura._beat+1)
				if one.aura and one.t>one.HIT+one.stay:
					aura_clear = not one.aura.visible and not one._beam.visible
				log.bulk = one.bulk
				if not log.spots.has(one.position):
					log.spots.append(one.position)
					log.near = minf(log.near,Vector2(one.position.x-m.player.at.x,one.position.z-m.player.at.z).length())
				if one._hit and not log.hit.has(one.get_instance_id()):
					log.hit.append(one.get_instance_id())
			holes = maxi(holes,open)
			if log.gone<0. and not log.hit.is_empty() and call.strikes.is_empty():
				log.gone = clock
		var closed: bool = call.Strike.Crater.MASKS.all(func(key: StringName) -> bool:
			var pit = m.spots.props.paving.get_shader_parameter(key)
			return pit==null or pit.w==0.) and m.spots.props.paving.shader!=m.spots.props.HOLED
		_check(holes==row[1] and closed,"%s: 각 착탄점에 독립적인 구멍을 냈다가 모두 복구한다 (%d)"%[id,holes])
		_check(got.n==row[1] and log.hit.size()==row[1] and log.spots.size()==row[1],"%s: %d번 떨어지고 그때마다 정산한다 (%d, %d)"%[id,row[1],log.hit.size(),got.n])
		_check(is_equal_approx(log.bulk,row[3]),"%s: 바게트의 몸집 ×%.2f (%.2f)"%[id,row[3],log.bulk])
		_check(log.near>call.SAFE-.1 and log.spots.all(func(p: Vector3) -> bool: return Ground.clear(p.x,p.z,.7)),"%s: 사람에게서 떨어진 빈 바닥 (%.1fm)"%[id,log.near])
		var apart := 99.
		for a in log.spots.size():
			for b in a:
				apart = minf(apart,log.spots[a].distance_to(log.spots[b]))
		_check(apart>call.APART-.1,"%s: 서로 떨어져 꽂힌다 (%.1fm)"%[id,apart])
		if id=="mod_orbital_aura":
			_check(aura_beats==9 and aura_clear,"잔향 빵가루는 15초 동안 아홉 번 퍼지고 부스러질 때 고리가 꺼진다")
			_check(log.gold>.95 and log.chip and absf(log.gone-finish)<.15,"오오라: 15초 동안 꽂혀 금빛을 뿜는다 (%.2f, %.1f초에 사라짐)"%[log.gold,log.gone])
			await _seconds(1.5)
			_check(m.sky.gold<.01 and GS.aura_left==0. and not m.hud.clock._fever_left>0.,"오오라: 다 지나면 하늘도 돌아온다 (%.2f)"%m.sky.gold)
		else:
			_check(aura_beats==0,"%s: 오오라를 고르지 않았으면 밀 이삭 빛이 생기지 않는다"%id)
			_check(log.gold<.01 and absf(log.gone-finish)<.15,"%s: 떨어진 뒤 부스러진다 (%.1f초)"%[id,log.gone])
		_check(is_equal_approx(GS.ultimate_blow(),250.*row[2]),"%s: 모두 더해 %.1f배 (%.0f)"%[id,row[2],GS.ultimate_blow()])
		var want: float = 100.*GS.ultimate_blow()*1.5*IncData.RUSH*(1.5 if id=="mod_orbital_aura" else 1.)
		_check(absf(got.birds/want-1.)<.40,"%s: 비둘기 %d마리 (셈으로는 %d 안팎)"%[id,got.birds,int(want)])
		_check(_on_ground_value()==GS.ground_value,"%s: 바닥의 동전과 셈이 맞다"%id)
	# 휘파람 셋
	for id: String in ["mod_whistle_symphony","mod_whistle_snap","mod_whistle_coinrain"]:
		GS.mods = {id:1}
		GS.rush_left = 0.
		GS.fever_left = 0.
		GS.whistle_cooldown_remaining = 0.
		await ready_.call()
		await _seconds(1.2)
		m.swarm.coins.clear()
		GS.ground_value = 0
		var had: int = GS.pigeons
		var purse: int = GS.money
		var rained := [0,0]                                          # 규칙이 떨어뜨린 횟수와 돈
		var count := func(value: int) -> void:
			rained[0] += 1
			rained[1] += value
		GS.coin_rained.connect(count)
		_mouse(true,MOUSE_BUTTON_RIGHT)
		_mouse(false,MOUSE_BUTTON_RIGHT)
		await _seconds(.6)
		_check(m.sky._outer.visible==(id=="mod_whistle_symphony"),"%s: 쌍무지개는 교향곡만"%id)
		_check((GS.pigeons>had)==(id=="mod_whistle_snap") and (GS.fever_left<=0.)==(id=="mod_whistle_snap") and (m.sky.fever<.01)==(id=="mod_whistle_snap"),"%s: 피버이거나, 바로 몰려오거나 (%d마리, 피버 %.1f초)"%[id,GS.pigeons-had,GS.fever_left])
		var kinds := {}                                              # 하늘에서 떨어진 금화마다의 값
		var off := 0
		await _until(func() -> bool:
			for c: Dictionary in m.swarm.coins.items:
				if c.has("sky"):
					kinds[c.seed] = c.value
					off += int(not Ground.open(c.end.x,c.end.z))
			return GS.fever_left<=0.,12.)
		GS.coin_rained.disconnect(count)
		var gold: int = kinds.values().reduce(func(sum: int, won: int) -> int: return sum+won,0)
		_check((kinds.size()>=22 if id=="mod_whistle_coinrain" else kinds.is_empty()) and off==0,"%s: 하늘에서 떨어진 금화 %d개"%[id,kinds.size()])
		_check(kinds.size()==2*rained[0] and gold==rained[1] and rained[1]>=500*rained[0],"%s: 규칙이 한 번 주는 돈이 금화 두 닢으로 떨어진다 (₩%d, %d번에 ₩%d)"%[id,gold,rained[0],rained[1]])
		_check(_on_ground_value()==GS.ground_value and GS.ground_value+GS.money-purse>=gold,"%s: 바닥의 동전과 셈이 맞다 (₩%d / ₩%d, 금화 ₩%d)"%[id,_on_ground_value(),GS.ground_value,gold])
		await _seconds(1.2)
		_check(not m.sky._outer.visible and not m.sky._rainbow.visible,"%s: 끝나면 무지개가 걷힌다"%id)
	# 살포기 셋
	_evening_phone()
	for machine in IncData.dispensers():
		GS.dispensers[machine.id] = 4
		GS.dispenser_grew.emit(machine.id,4)
	_next_morning()
	_stand(Vector3(0,0,7.4),Vector3(0,.8,0))
	await _until(func() -> bool: return m.feeders.rows.size()==4,9.)
	_check(m.feeders.rows.size()==4,"저녁에 산 살포기 넷이 아침 광장에 하나씩 내려앉는다 (%d)"%m.feeders.rows.size())
	await _seconds(2.)
	var most := {}
	# 궤도 연출과 동물 등장 시각이 바뀌어도 수풀에서 날린 잎을 살포기의 새싹으로 세지 않는다.
	var sprouts := [m.feeders.LEAFY,m.feeders.LEAFY.lightened(.2)]
	for id: String in ["","mod_disp_overclock","mod_disp_eco","mod_disp_idleking"]:
		GS.mods = {id:1} if id!="" else {}
		GS.machines = {}
		for machine in IncData.dispensers():
			GS.switch_on(machine.id,false)
		var warm: float = await _until(func() -> bool: return GS.machines.values().max()<=0.,GS.warm_up()+1.)
		_check(absf(warm-GS.warm_up())<.1,"%s: %.0f초 예열한다 (%.1f초)"%[id,GS.warm_up(),warm])
		await _until(func() -> bool: return m.swarm._flying.is_empty(),3.)      # 앞의 카드로 던진 빵과 연기가 걷히기를 기다린다
		await _seconds(1.)
		m.fx.clear()
		var seen := {"smoke":0,"leaf":0,"blink":{}}
		var shot := [0]
		var count := func(_id: String, _ctx: Dictionary) -> void: shot[0] += 1
		GS.dispenser_fired.connect(count)
		_stand(Vector3(0,0,9.),Vector3(0,1.,-2.))
		await _until(func() -> bool:
			for p: Dictionary in m.fx._items:
				seen.smoke += int(p.cell==m.fx.PUFF and p.color in m.feeders.SMOKE)
				seen.leaf += int(p.cell==m.fx.LEAF and p.color in sprouts)
			for r: Dictionary in m.feeders.rows.values():
				if r.has("lamp") and id=="mod_disp_idleking":
					seen.blink[r.lamp[1].visible] = true
			return false,9.)
		GS.dispenser_fired.disconnect(count)
		most[id] = shot[0]
		var due: float = IncData.dispensers().reduce(func(n: float, d: Dictionary) -> float: return n+9./GS.dispenser_every(d.id),0.)
		_check(absf(shot[0]-due)<=4.,"%s: 9초에 %d번 뿌린다 (셈으로는 %.1f번)"%[id,shot[0],due])
		_check((seen.smoke>0)==(id=="mod_disp_overclock"),"%s: 연기는 오버클럭만 (%d)"%[id,seen.smoke])
		_check((seen.leaf>0)==(id=="mod_disp_eco"),"%s: 새싹은 알뜰 압축만 (%d)"%[id,seen.leaf])
		_check((seen.blink.size()==2)==(id=="mod_disp_idleking"),"%s: 초록 등은 완전 자동화만"%id)
	_check(most["mod_disp_overclock"]>most["mod_disp_eco"]+8 and most["mod_disp_idleking"]>most["mod_disp_eco"]+5,"고른 것에 따라 바쁘기가 눈에 띄게 다르다 %s"%[most])


# ---------------------------------------------------------------------------
# 하늘과 색: 마릿수의 날씨, 휘파람 피버의 팝아트와 무지개, 10억 뒤의 축제
# ---------------------------------------------------------------------------
func _part_sky() -> void:
	await _open(func() -> void: GS.ending_seen = false)
	var sky: Node3D = m.sky
	var env: Environment = sky.environment
	_check(env.adjustment_enabled and not sky.clear,"광장에 들어오면 마릿수의 날씨가 된다")
	for row: Array in [[0,.68,.85,"흐림",1.04],[600,.68,.85,"흐림",1.04],[50_000,.85,1.,"구름 사이로 갬",.50],[7_000_000,1.02,1.12,"맑음",.15]]:
		GS.pigeons = row[0]
		sky.snap()
		_check(absf(env.adjustment_saturation-row[1])<.005 and absf(sky.sun.light_energy-row[2])<.005,
			"%d마리는 %s: 채도 %.2f, 햇빛 %.2f (%.2f, %.2f)"%[row[0],row[3],row[1],row[2],env.adjustment_saturation,sky.sun.light_energy])
		_check(is_equal_approx(env.adjustment_contrast,1.) and not sky._rainbow.visible and not sky._dots.visible,"여느 때에는 무지개도 망점도 없다")
		var cover: float = sky._clouds.get_shader_parameter("cover")
		_check(absf(cover-row[4])<.005 and sky.get_node("Fair").visible and sky.get_node("Rest").visible==(cover>sky.FAIR),"%s: 구름이 하늘의 %.2f을 덮는다 (%.2f)"%[row[3],row[4],cover])
	var last := 0.
	var fell := false
	var leap := 0.
	for k in 181:
		GS.pigeons = int(pow(10.,k*.05))
		sky.snap()
		fell = fell or env.adjustment_saturation<last-.0001
		if k>0:
			leap = maxf(leap,env.adjustment_saturation-last)
		last = env.adjustment_saturation
	_check(not fell and leap<.02,"마릿수가 늘수록 조금씩 밝아지고 뒤로 가지 않는다 (가장 큰 걸음 %.3f)"%leap)
	# 한꺼번에 늘어도 하늘은 천천히 갠다
	GS.pigeons = 300
	sky.snap()
	GS.pigeons = 8_000_000
	last = env.adjustment_saturation
	leap = 0.
	for i in int(6.*FPS):
		await process_frame
		leap = maxf(leap,env.adjustment_saturation-last)
		last = env.adjustment_saturation
	_check(leap<.02 and last>1.01,"갑자기 많아져도 몇 초에 걸쳐 갠다 (한 장면에 %.3f, 끝 %.2f)"%[leap,last])
	# 피버: .35초에 켜지고 .8초에 걸쳐 돌아온다
	GS.pigeons = 300
	GS.stage = 0
	sky.snap()
	var tint: Color = m.landmarks.mapo_office.get_node("../Plaza/ParkProps")._paint.get_shader_parameter("tint")
	m.whistle()
	await _seconds(.1)
	_check(env.adjustment_saturation>1.,"휘파람을 불자마자 색이 확 달라진다 (0.1초에 %.2f)"%env.adjustment_saturation)
	await _seconds(.28)
	_check(absf(env.adjustment_saturation-1.35)<.005 and absf(env.adjustment_contrast-1.12)<.005,"0.35초면 팝아트가 된다: 채도 1.35, 대비 1.12 (%.2f, %.2f)"%[env.adjustment_saturation,env.adjustment_contrast])
	_check(sky._rainbow.visible and sky._dots.visible and sky._dots.get_parent().layer<m.hud.layer,"무지개가 뜨고, 망점은 화면 글씨 뒤에 깔린다")
	_check(m.confetti.visible and m.fx._rings.size()>=5,"색종이가 터지고 무지갯빛 소리 고리가 퍼진다 (%d겹)"%m.fx._rings.size())
	var notes := {}
	for i in int(2.5*FPS):
		await process_frame
		for item: Dictionary in m.fx._items:
			if item.cell<=m.fx.NOTES:
				notes[item.seed] = true
	_check(notes.size()>=14,"피버 내내 음표가 피어오른다 (%d개)"%notes.size())
	for z: float in [12.,7.4,0.,-6.,-12.]:
		var eye := Vector3(0,1.71,z)
		var top: Vector3 = sky.HEART+Vector3.UP*sky.FEET-eye
		var roof := Vector3(0,16.,-28.)-eye
		_check(top.y/-top.z>roof.y/-roof.z+.05,"z %.0f에서도 무지개가 본관 지붕 위로 보인다"%z)
	_check(await _until(func() -> bool: return GS.fever_left<=0.,3.)>=0.,"피버가 끝난다")
	await process_frame
	_check(m.hud.clock._fever_left<=0.,"타이머 아래의 피버 표시도 함께 사라진다")
	await _seconds(.3)
	_check(env.adjustment_saturation>.75 and env.adjustment_saturation<1.34,"색이 부드럽게 빠진다 (%.2f)"%env.adjustment_saturation)
	await _seconds(.55)
	_check(absf(env.adjustment_saturation-.68)<.005 and is_equal_approx(env.adjustment_contrast,1.) and not sky._rainbow.visible and not sky._dots.visible,
		"0.8초면 원래 날씨로 돌아온다 (%.2f)"%env.adjustment_saturation)
	_check(tint.is_equal_approx(m.landmarks.mapo_office.get_node("../Plaza/ParkProps")._paint.get_shader_parameter("tint")),"광장의 칠도 그대로 돌아온다")
	# 피버가 길게 이어지면 눈이 쉬게 조금 옅어지고, 새로 불면 다시 또렷해진다
	GS._whistle_fever()
	GS.fever_left = 30.
	await _seconds(8.)
	_check(absf(sky.fever-sky.CALM)<.01,"길게 이어지면 조금 옅어진다 (%.2f)"%sky.fever)
	GS._whistle_fever()
	await _seconds(.4)
	_check(sky.fever>.97,"새로 불면 다시 또렷하다 (%.2f)"%sky.fever)
	# 10억 뒤: 늘 맑은 하늘에 무지개
	GS.fever_left = 0.
	GS.pigeons = 40
	GS.stage = IncData.MILESTONES.size()
	GS.ending_seen = true
	await _seconds(8.)
	_check(absf(env.adjustment_saturation-1.18)<.005 and absf(sky.sun.light_energy-1.22)<.005 and sky._rainbow.visible and not sky._dots.visible,
		"항복한 뒤에는 맑은 하늘에 무지개가 늘 떠 있다: 채도 1.18, 햇빛 1.22 (%.2f, %.2f)"%[env.adjustment_saturation,sky.sun.light_energy])
	GS.paused = true
	GS._whistle_fever()
	await _seconds(.5)
	_check(sky.fever<.01,"멈춰 두면 하늘도 멈춘다")
	GS.paused = false

# ---------------------------------------------------------------------------
# 동물 동료 28종
# ---------------------------------------------------------------------------
## 28종을 모두 불러 제자리에 앉힌다.
func _all_friends(warm := true) -> void:
	await _open(func() -> void:
		_flock(30_000_000)
		for def in IncData.companions():
			GS._join(def.id),.95,warm)
	GS.ending_seen = true
	m.looks.stage = GS.stage

func _apart(a: Node3D, b: Node3D) -> float:
	return Vector2(a.position.x-b.position.x,a.position.z-b.position.z).length()

func _part_friends() -> void:
	# 타이틀을 바로 넘겨 모델을 읽는 도중에 들어가도 빠짐없이 온다
	var all := IncData.companions().size()
	await _all_friends(false)
	_check(await _until_read(func() -> bool: return m.friends.rows.size()==all),"모델을 읽는 도중에 시작해도 모두 들어온다 (%d종)"%m.friends.rows.size())
	m.friends.settle()
	_check(all==28 and m.friends.rows.size()==all,"이어하면 %d종이 모두 광장에 있다"%m.friends.rows.size())
	for id: String in m.friends.rows:
		var row: Dictionary = m.friends.rows[id]
		_check(row.actor.position.distance_to(row.home)<.8,"%s가 제자리에 있다"%id)
	# 겹쳐 서지 않고, 제집 근처를 벗어나지 않고, 사람을 뚫지 않는다
	_stand(Vector3(1.,0,3.),Vector3(0,.2,-4.))
	var worst := {}
	var strayed := {}
	var through := {}
	for i in int(25*FPS):
		await process_frame
		var list: Array = m.friends.bodies()
		for a in list.size():
			for b in range(a+1,list.size()):
				if _apart(list[a][0],list[b][0])<(list[a][1]+list[b][1])*.6:
					var names := [String(list[a][0].who),String(list[b][0].who)]
					names.sort()
					worst["-".join(names)] = int(worst.get("-".join(names),0))+1
		for id: String in m.friends.rows:
			var row: Dictionary = m.friends.rows[id]
			if row.job!="fetch" and row.state=="stay" and Vector2(row.actor.position.x-row.home.x,row.actor.position.z-row.home.z).length()>float(m.friends.LIVES[id].get("roam",0.))+1.2:
				strayed[id] = 1
			if row.actor.position.y<1. and Vector2(row.actor.position.x-m.player.at.x,row.actor.position.z-m.player.at.z).length()<.3:
				through[id] = int(through.get(id,0))+1
	var long := 0
	for n: int in worst.values():
		long = maxi(long,n)
	_check(long<FPS*1.2,"동물끼리 오래 겹쳐 있지 않는다 %s"%worst)
	_check(strayed.is_empty(),"제집 근처를 벗어나지 않는다 %s"%[strayed.keys()])
	_check(through.values().all(func(n: int) -> bool: return n<20),"사람을 뚫고 다니지 않는다 %s"%through)
	# 가까이 가서 쓰다듬기
	var love := {}                    # 키에 견준 가장 큰 하트
	for id in ["chicken","bushtit","white_duck","penguin","capybara","rabbit","sparrow","hedgehog"]:
		var actor: Node3D = m.friends.rows[id].actor
		var feet := Ground.nearest(actor.position+Vector3(0,0,1.5),.32)
		for k in 2:
			_stand(feet,actor.position+Vector3.UP*actor.tall*.55)
			await process_frame
			await process_frame
		_check(m._aim.get("label","")==IncData.get_companion(id).name+" 쓰다듬기","%s를 쓰다듬을 수 있다 (%s)"%[id,m._aim.get("label","")])
		m.fx.clear()
		_click()
		for item: Dictionary in m.fx._items:
			if item.cell==m.fx.HEART:
				love[id] = maxf(love.get(id,0.),item.size/actor.tall)
		await _seconds(.3)
	_check(love.size()==8 and love.values().max()<.6,"하트가 피고, 작은 동물에게서는 작은 하트가 핀다 %s"%love)
	# 높은 데 앉은 새에게는 손이 닿지 않는다. 올려다보며 인사한다
	var owl: Node3D = m.friends.rows.horned_owl.actor
	_stand(Ground.nearest(owl.position+Vector3(-1.2,0,.4),.32),owl.position+Vector3.UP*.3)
	await process_frame
	await process_frame
	_check(m._aim.get("label","")=="부엉이에게 인사하기","가로등 위의 부엉이 (%s)"%m._aim.get("label",""))
	# 푹 앉은 카피바라는 뚫고 지나가지 못한다
	var at: Vector3 = m.friends.rows.capybara.actor.position
	_stand(Ground.nearest(at+Vector3(.12,0,3.),.32),at+Vector3.UP*1.9)
	m.bot_way = Vector2.UP
	var close := INF
	for i in 150:
		await process_frame
		close = minf(close,Vector2(m.player.at.x-at.x,m.player.at.z-at.z).length())
	m.bot_way = Vector2.ZERO
	_check(close>.6,"카피바라를 뚫고 가지 않는다 (%.2fm)"%close)
	_check(GS.skin_open("santa"),"산타 스킨이 열려 있다")
	var hats := func(on: bool) -> Array:
		var odd := []
		for id: String in m.friends.rows:
			var hat: Node3D = m.friends.rows[id].actor.find_child("SantaHat",true,false)
			if hat==null or hat.is_visible_in_tree()!=on:
				odd.append(id)
		return odd
	GS.set_skin("santa",true)
	await _seconds(.5)
	_check(hats.call(true).is_empty(),"산타 스킨을 켜면 28종이 모두 모자를 쓴다 %s"%[hats.call(true)])
	GS.set_skin("santa",false)
	await _seconds(.1)
	_check(hats.call(false).is_empty(),"끄면 벗는다 %s"%[hats.call(false)])
	_evening_phone()
	_check(m.friends.rows.size()==all,"저녁에도 그대로 있다")
	_next_morning()
	await _seconds(1.)
	_check(m.friends.rows.size()==all and m.friends.rows.values().all(func(row: Dictionary) -> bool: return row.actor.position.distance_to(row.home)<2.4 or row.job!=""),"다음 날 아침에도 저마다 제자리에 있다")

## 처음 오는 장면과 휘파람: 대기 시간, 집결, 피버, 메아리
func _part_whistle() -> void:
	await _open(func() -> void: _flock(300))
	_stand(Vector3(0,0,6.),Vector3(0,.6,-3.))
	var guests := ["sparrow","chick","hamster","fox","horned_owl","capybara"]
	var greeted := {}
	for id: String in guests:
		GS._welcome(id)
	for i in int(24*FPS):
		await process_frame
		for id: String in m.friends.rows:
			var row: Dictionary = m.friends.rows[id]
			if row.state=="greet" and not greeted.has(id):
				var p: Vector3 = row.actor.position
				greeted[id] = m.camera.is_position_in_frustum(p+Vector3.UP*row.actor.tall*.6)
		if greeted.size()==guests.size():
			break
	_check(greeted.size()==guests.size(),"새로 온 동료가 모두 와서 인사한다 %s"%[greeted.keys()])
	greeted.erase("horned_owl")                   # 부엉이는 곧장 가로등에 앉는다
	_check(greeted.values().count(false)<=1,"인사하는 모습이 화면에 보인다 %s"%greeted)
	_check(await _until(func() -> bool:
		return m.friends.rows.values().all(func(row: Dictionary) -> bool: return row.state in ["stay","stand","walk","work"]),30.)>=0.,"인사가 끝나면 제자리로 간다")
	# 28종을 모두 부른다
	for def in IncData.companions():
		GS._join(def.id)
	_again()
	await _seconds(1.)
	_stand(Vector3(.6,0,4.6),Vector3(.6,.6,-8.))
	await process_frame
	var fov: float = m.camera.fov
	var tally := {"echo":0,"ready":0,"wide":0.,"hearts":0}
	GS.whistle_echoed.connect(func() -> void: tally.echo += 1)
	GS.whistle_ready.connect(func() -> void: tally.ready += 1)
	for id: String in m.friends.rows:
		m.friends.rows[id].since = 99.
	m.whistle()
	_check(GS.count("whistles")==1 and is_equal_approx(GS.whistle_cooldown_remaining,15.),"휘파람을 불면 15초 동안 숨을 고른다 (%.1f)"%GS.whistle_cooldown_remaining)
	_check(is_equal_approx(GS.fever_mult(),1.5) and is_equal_approx(GS.fever_left,5.),"5초 동안 비둘기가 1.5배로 온다 (%.1f배, %.1f초)"%[GS.fever_mult(),GS.fever_left])
	await process_frame
	var gauge: Control = m.hud.cross
	var middle := root.get_visible_rect().size*.5
	_check(gauge.is_visible_in_tree() and gauge.global_position.distance_to(middle)<1.,"휘파람 게이지는 조준점 둘레에 있다 %s"%gauge.global_position)
	_check(gauge.fever>.97 and gauge.charge==0.,"불자마자 무지개 링이 꽉 찬다 (피버 %.2f, 충전 %.2f)"%[gauge.fever,gauge.charge])
	for i in int(1.2*FPS):
		await process_frame
		tally.wide = maxf(tally.wide,absf(m.camera.fov-fov))
	_check(tally.wide>1. and absf(m.camera.fov-fov)<.02,"부는 순간 화면이 한 번 일렁이고 제자리로 돌아온다 (%.1f도, %.3f)"%[tally.wide,m.camera.fov-fov])
	m.whistle()
	_check(GS.count("whistles")==1 and gauge._shake>.5,"아직 숨이 차면 불지 않고 링이 붉게 흔들린다")
	_check(gauge.fever<.80 and gauge.charge==0.,"피버가 지나가는 만큼 링이 줄어든다 (%.2f)"%gauge.fever)
	# 앵무새가 3초 뒤에 한 번 더 분다
	_check(await _until(func() -> bool: return tally.echo==1,3.)>=0. and GS.fever_left>4.8 and GS.whistle_cooldown_remaining<13.,"앵무새의 메아리는 공짜로 피버를 다시 켠다 (%.1f초, 대기 %.1f초)"%[GS.fever_left,GS.whistle_cooldown_remaining])
	await _seconds(1.6)
	var far := []
	var hidden := []
	for id: String in m.friends.rows:
		var row: Dictionary = m.friends.rows[id]
		if id=="capybara":
			continue
		var gap: float = row.actor.position.distance_to(m.player.at)
		if row.job=="" and row.state!="follow" or gap>7.5 and row.state!="work":
			far.append("%s %s %.1f"%[id,row.state,gap])
		if row.state=="follow" and not m.camera.is_position_in_frustum(row.actor.position+Vector3.UP*row.actor.tall*.7):
			hidden.append(id)
	_check(far.size()<=2,"휘파람을 불면 앞으로 모인다 %s"%[far])
	_check(hidden.size()<=2,"모인 동료가 한 화면에 들어온다 %s"%[hidden])
	_check(m.friends.rows.capybara.state=="stay","카피바라는 꿈쩍도 하지 않는다")
	# 누르고 있어도, 연달아 눌러도 15초에 한 번만 불린다
	var first := -1.                              # 피버가 끝난 뒤 처음 그린 만큼
	var last := 0.
	var slip := 0
	for i in int(7.*FPS):
		if i%9==0:
			m.whistle()
		await process_frame
		if gauge.fever<=0.:
			first = gauge.charge if first<0. else first
			slip += int(gauge.charge<last)
			last = gauge.charge
	_check(GS.count("whistles")==1 and tally.ready==0,"연달아 눌러도 15초가 지나야 다시 불린다")
	_check(GS.fever_mult()==1.,"피버가 끝나면 원래대로 돌아온다")
	_check(first>=0. and first<.03 and slip==0 and last>.4 and last<1.,"피버가 끝나면 링이 0부터 차오른다 (%.2f → %.2f, 되돌아간 적 %d번)"%[first,last,slip])
	_check(await _until(func() -> bool: return tally.ready==1,5.)>=0. and GS.can_whistle(),"숨이 돌아오면 알린다")
	await process_frame
	_check(gauge._pop>.5 and gauge.charge==1.,"링이 다 차며 통! 튄다")
	await _seconds(.8)
	_check(gauge._pop==0. and gauge._still,"옅은 링만 남아 가만히 있다")
	_check(await _until(func() -> bool: return m.friends.rows.values().all(func(row: Dictionary) -> bool: return row.state!="follow"),12.)>=0.,"한참 뒤에는 저마다 돌아간다")
	# 자주 불어도 일이 밀리지 않는다: 방금 모였다 간 일꾼은 제자리에서 대답만 한다
	var busy := []
	for id: String in m.friends.rows:
		if m.friends.rows[id].job!="":
			m.friends.rows[id].since = 5.
			busy.append(id)
	m.whistle()
	_check(busy.all(func(id: String) -> bool: return m.friends.rows[id].state!="follow") and m.friends.rows.chick.state=="follow","방금 모였던 일꾼은 하던 일을 마저 한다")
	await _seconds(16.)
	var astray := []
	var home := func() -> bool:
		astray.clear()
		for id: String in m.friends.rows:
			var row: Dictionary = m.friends.rows[id]
			if row.job=="" and row.actor.position.distance_to(row.home)>float(m.friends.LIVES[id].get("roam",0.))+1.4:
				astray.append("%s %s %.1f"%[id,row.state,row.actor.position.distance_to(row.home)])
		return astray.is_empty()
	_check(await _until(home,12.)>=0.,"집으로 돌아가 있다 %s"%[astray])      # 뒤뚱거리는 펭귄은 오래 걸린다

# ---------------------------------------------------------------------------
# 새 동물 발견: 광장을 멈추고 화면 가운데에 소개한다
# ---------------------------------------------------------------------------
## 지금부터 seconds초 동안 소개한 손님을 차례로 적는다. 한 장마다 읽을 만큼 보고 닫는다.
func _watch_toasts(seconds: float, until := Callable()) -> Array:
	var out := []
	var toast: Control = m.hud.toast
	for i in int(seconds*FPS):
		await process_frame
		if toast.holding():
			if out.is_empty() or out[-1]!=toast.row.id:
				out.append(toast.row.id)
				_check(not m.hud._card.visible,"단계 카드와 겹치지 않는다 (%s)"%toast.row.id)
			_check(GS.paused and not m.can_act(),"소개하는 동안 광장이 멈춘다 (%s)"%toast.row.id) if i%20==0 else null
			toast.close()
		if until.is_valid() and until.call():
			break
	return out

## 광장이 멈췄는지 보려고 움직이는 것들을 한 줄로 적는다.
func _still_life() -> String:
	var birds := 0.
	for p: Vector3 in m.swarm.flock.positions:
		birds += p.x+p.y*3.+p.z*7.
	return "%s %s %.4f %.4f %.4f %.4f %s %s %.4f"%[GS.pigeons,GS.money,GS.play_seconds,GS.day_left,GS.whistle_cooldown_remaining,birds,m.player.at,GS.count("throws"),m._clock]

func _part_toast() -> void:
	await _open(func() -> void: _flock(15))
	var toast: Control = m.hud.toast
	var Comic: GDScript = load("res://scripts/ui/comic.gd")
	var Ink: GDScript = load("res://scripts/ui/ink_ui.gd")
	var meet := func(id: String) -> bool:
		GS._welcome(id)
		return await _until(func() -> bool: return toast.holding() and toast.row.id==id,8.)>=0.
	# 걸으면서 던지던 중에 온다
	m.whistle()
	_mouse(true)
	m.bot_way = Vector2.LEFT
	await _seconds(.4)
	GS.add_pigeons(10)
	_check(GS.has_companion("sparrow") and await _until(func() -> bool: return toast.holding(),.2)>=0.,"스물다섯 마리가 모이면 참새를 바로 소개한다")
	_check(toast.row.id=="sparrow" and toast.row.name=="참새" and toast.row.chip=="새 동료 합류" and toast.row.quip==IncData.get_companion("sparrow").quip and toast.row.photo!=null and not toast.row.rare,"참새의 배너 %s"%toast.row)
	_check(DisplayServer.get_name()=="headless" or toast.booth!=null and toast._animal!=null,"그림 대신 진짜 참새 모델이 튀어나온다")
	_check(GS.paused and not m.can_act() and m.hud.blocking(),"소개하는 동안 광장이 멈춘다")
	await process_frame
	var frozen := _still_life()
	for button in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_WHEEL_DOWN]:
		_mouse(true,button)
	_key(KEY_Q)
	_key(KEY_E)
	_key(KEY_SPACE)
	_key(KEY_TAB)
	await _seconds(.35)
	_check(toast.holding() and _still_life()==frozen and not m.hud.phone_open,"0.5초 안에 마구 눌러도 닫히지 않고, 하루도 광장도 그대로 멈춰 있다\n  %s\n  %s"%[frozen,_still_life()])
	_check(m._holding,"던지려고 누르고 있던 손은 그대로다")
	_mouse(false)
	_check(not m._holding,"소개하는 동안 손을 떼면 던지기를 멈춘다")
	var box: Rect2 = toast.BAND
	_check(absf(box.get_center().x-640.)<8. and absf(box.get_center().y-360.)<8. and box.size.x>1200. and box.size.y>440.,"배너가 화면 한가운데를 가로지른다 %s"%box)
	await _seconds(.2)
	var throws: int = GS.count("throws")
	_mouse(true)
	_check(not toast.holding() and not GS.paused and m.can_act(),"그다음부터는 클릭하면 바로 닫히고 광장이 다시 움직인다")
	_mouse(false)
	await _seconds(.5)
	m.bot_way = Vector2.ZERO
	_check(GS.count("throws")==throws and not toast.visible and _still_life()!=frozen,"닫는 클릭으로 먹이를 던지지 않는다 (%d번 → %d번)"%[throws,GS.count("throws")])
	_check(toast.booth==null,"물러나면 모델이 서 있던 무대를 치운다")
	# 가만히 두면 3초 뒤에 저절로 닫힌다
	_check(await meet.call("rat"),"쥐를 소개한다")
	var took: float = await _until(func() -> bool: return not toast.holding(),6.)
	_check(absf(took-3.)<.1 and not GS.paused,"가만히 두면 3초 뒤에 닫힌다 (%.2f초)"%took)
	# 먹이가 날아가는 중에 둘이 이어서 와도(6초) 그동안 정산되지 않고, 닫힌 뒤에 떨어져 비둘기가 모인다
	await _until(func() -> bool: return GS._pending.is_empty() and m.hands.can_click(),8.)
	m.press()
	m._holding = false
	await _until(func() -> bool: return not m.swarm._flying.is_empty(),4.)
	GS._welcome("magpie")
	GS._welcome("rabbit")
	await _until(func() -> bool: return toast.holding(),1.)
	var had: int = GS.pigeons
	var left: float = GS.day_left
	var aloft: int = m.swarm._flying.size()
	took = await _until(func() -> bool: return not toast.holding() or GS.pigeons!=had,9.)
	_check(aloft>0 and absf(took-6.)<.2 and GS.pigeons==had and m.swarm._flying.size()==aloft and GS._pending.size()==1,"둘을 이어서 소개하는 동안 날아가던 먹이도 멈춰 있다 (%.2f초, %d마리 → %d마리)"%[took,had,GS.pigeons])
	_check(left-GS.day_left<.05,"그 6초 동안 하루가 줄지 않는다 (%.2f초)"%(left-GS.day_left))
	_check(await _until(func() -> bool: return GS.pigeons>had and GS._pending.is_empty(),3.)>=0.,"닫히면 떨어져 비둘기가 모인다")
	throws = GS.count("throws")
	# Space · Enter · Esc로도 닫힌다. 메뉴는 열리지 않는다
	for row: Array in [["chick",KEY_SPACE],["seagull",KEY_ENTER],["hamster",KEY_KP_ENTER],["bushtit",KEY_ESCAPE]]:
		_check(await meet.call(row[0]),"%s을 소개한다"%row[0])
		await _seconds(.55)
		_key(row[1])
		_check(not toast.holding() and not GS.paused and not m.hud.menu_open() and not m.hud.phone_open,"%s 글쇠로 닫힌다"%OS.get_keycode_string(row[1]))
		await _seconds(.3)
	_check(GS.count("throws")==throws,"닫는 글쇠로 먹이를 던지지 않는다")
	# 글: 이름 · 어떤 손님인지 · 한마디가 배너 안에 읽을 만한 크기로 들어가고, 글꼴에 없는 글자가 없다
	var small := []
	var missing := []
	var out := []
	for def in IncData.companions()+IncData.tiers():
		toast.add(def.id)
		var row: Dictionary = toast._queue.pop_back()
		var quip: String = toast.quoted(row.quip)
		var px := [Comic.fit(Ink.BOLD,row.name,toast.PX.name,360.),Comic.fit(Ink.BOLD,quip,toast.PX.quip,toast.QUIP_WIDE)]
		if px[0]<32 or px[1]<17:
			small.append([row.name,px])
		var ends := [toast.NAME_BOX.position.x+Comic.wide(Ink.BOLD,row.name,px[0])+58.+10.+Comic.wide(Ink.BOLD,row.chip,toast.PX.chip)+40.,toast.QUIP_BOX.position.x+Comic.wide(Ink.BOLD,quip,px[1])+48.]
		if ends.max()>1236.:
			out.append([row.name,ends])
		for words: String in [row.name,row.chip,quip]:
			if not _has_all(Ink.BOLD,words):
				missing.append([row.name,words])
	_check(small.is_empty(),"이름과 한마디가 읽을 만한 크기로 들어간다 %s"%[small])
	_check(out.is_empty(),"이름표와 말풍선이 배너 밖으로 나가지 않는다 %s"%[out])
	_check(missing.is_empty(),"글꼴에 없는 글자가 없다 %s"%[missing])
	# 여럿이 한꺼번에 와도 한 장씩, 온 차례대로. 단계 카드가 있으면 그것이 먼저다
	var came := []
	GS.companion_unlocked.connect(func(id: String) -> void: came.append(id))
	GS.tier_unlocked.connect(func(index: int) -> void: came.append(IncData.tiers()[index].id))
	GS.add_pigeons(2600)
	_check(came.size()>=3 and "crow" in came and IncData.tiers()[2].id in came,"한꺼번에 여럿이 온다 %s"%[came])
	await process_frame
	await process_frame
	_check(m.hud._card.visible and not toast.holding() and not GS.paused,"단계 카드가 먼저 나온다")
	await _until(func() -> bool: return toast.holding(),12.)
	_check(m.looks.stage==GS.stage,"광장이 새 단계로 바뀐 뒤에 손님을 소개한다 (%d / %d)"%[m.looks.stage,GS.stage])
	var gap := [0]
	var watch := func() -> void: gap[0] += int(not GS.paused and toast.waiting()>0)
	process_frame.connect(watch)
	var shown: Array = await _watch_toasts(60.,func() -> bool: return toast.waiting()==0 and not toast.visible)
	process_frame.disconnect(watch)
	_check(shown==came,"한 장씩 차례대로 소개한다 %s"%[shown])
	_check(gap[0]==0,"다음 손님이 기다리는 동안에는 광장이 잠깐씩 움직이지 않는다 (%d번)"%gap[0])
	# 소개하는 동안 Tab을 누르면 그 동물의 도감이 열린다. 도감을 보는 동안에도 하루는 멈춰 있다
	await _until(func() -> bool: return m._party.is_empty() and m.hud._banner_queue.is_empty(),20.)
	_check(await meet.call("fox") and toast.row.rare and toast.row.chip=="★ 희귀 동료","여우는 희귀한 손님이다")
	await _seconds(.55)
	_key(KEY_TAB)
	await process_frame
	var market: Control = m.hud.market
	_check(m.hud.phone_open and market.tab=="book" and market.chip.book=="friend" and market.pick.friend=="fox" and not toast.visible and GS.paused,"Tab을 누르면 여우의 도감이 바로 열린다")
	left = GS.day_left
	await _seconds(.5)
	_check(market._about_card.name.text=="여우","펼친 칸은 여우다 (%s)"%market._about_card.name.text)
	_check(GS.day_left==left,"도감을 보는 동안 하루가 줄지 않는다")
	# 폰을 보는 동안 온 동물은 폰을 닫은 뒤에 소개한다
	GS._welcome("otter")
	await _seconds(1.2)
	_check(not toast.visible and toast.waiting()==1,"폰을 보는 동안은 기다린다")
	_key(KEY_TAB)
	_check(not m.hud.phone_open and await _until(func() -> bool: return toast.holding() and toast.row.id=="otter",2.)>=0.,"닫으면 소개한다")
	# 막 소개하려던 참에 단계 카드가 나오면 자리를 비켜 준다
	GS._welcome("penguin")
	m.hud.milestone(3)
	_check(not toast.visible and not GS.paused,"단계 카드가 먼저다")
	shown = await _watch_toasts(30.,func() -> bool: return toast.waiting()==0 and not toast.visible)
	_check(shown==["otter","penguin"],"카드가 물러난 뒤 이어서 소개한다 %s"%[shown])
	# 저장을 다시 불러오면 남은 소개를 지운다
	GS._welcome("dog")
	await _until(func() -> bool: return toast.holding(),8.)
	GS._welcome("raccoon")
	GS.title_dismissed.emit()
	_check(toast.waiting()==0 and not toast.visible and m.evening.phase==m.evening.MARKET,"다시 불러오면 지난 소개는 없고 구구마켓부터 연다")
	await _leave_market()
	_check(not toast.visible and not GS.paused and m.can_act(),"나가면 그대로 놀 수 있다")
	# 10억에 닿으면, 소개할 손님이 남아 있어도 엔딩이 먼저다
	GS.add_pigeons(IncData.GOAL-GS.pigeons)
	_check(toast.waiting()>=10 and await _until(func() -> bool: return m.ending!=null,1.)>=0. and not GS.paused,"남은 소개 %d장이 엔딩을 막지 않는다"%toast.waiting())
	var seen := 0
	for i in int(3.*FPS):
		await process_frame
		seen += int(toast.visible or GS.paused)
	_check(seen==0,"엔딩을 보는 동안에는 소개하지 않는다")
	m.ending.skip()
	await _seconds(1.)
	_check(not toast.visible and not GS.paused,"결과 만화가 나온 뒤에도 겹치지 않는다")
	# 무대 위의 동물은 얼마나 자주 그리든 제자리에 발을 붙이고 있다
	var Studio: GDScript = load("res://scripts/ui/photo_studio.gd")
	var stage := Node3D.new()
	root.add_child(stage)
	var slipped := []
	for def in IncData.companions():
		for fps: float in [24.,60.,144.]:
			var animal: Node3D = Studio.pose(stage,def.id,-28.)
			for i in int(3.*fps):
				Studio.live(animal,1./fps)
			if animal.position.length()>.02:
				slipped.append("%s %d %s"%[def.id,fps,animal.position])
			animal.free()
	stage.free()
	_check(slipped.is_empty(),"배너 속 동물 28종의 발이 바닥에 붙어 있다 %s"%[slipped])

# ---------------------------------------------------------------------------
# 단계마다 달라지는 광장
# ---------------------------------------------------------------------------
func _part_looks() -> void:
	await _open()
	var cards := []
	for stage in range(1,9):
		_flock(IncData.MILESTONES[stage-1].at)
		var took: float = await _until(func() -> bool: return m.looks.stage==stage,8.)
		_check(took>=0.,"%d단계 축하가 끝나고 광장이 바뀐다 (%.1f초)"%[stage,took])
		cards.append(stage)
		await _seconds(1.2)
		var seated := 0
		for row: Array in m.looks.CLERKS:
			seated += int(stage>=int(row[2]))
		var there := range(m.looks.CLERKS.size()).filter(func(i: int) -> bool: return m.looks.get_node("Clerk%d"%i).visible).size()
		_check(m.looks.clerks==seated and there==seated,"%d단계 로비 비둘기 %d마리"%[stage,seated])
	_check(m.looks.clerks>=5,"8단계에는 로비가 북적인다")
	_check(m.looks.mayor!=null,"시장님이 발코니에 나와 있다")
	# 만질 수 있는 소품
	for spot: Dictionary in m.spots.spots:
		if not spot.kind in m.spots.NO_COINS:
			continue
		var out: Vector3 = Vector3(spot.stand.x-spot.at.x,0,spot.stand.z-spot.at.z).normalized()
		_stand(Ground.nearest(spot.stand+out*.3,.32),spot.aim)
		await process_frame
		await process_frame
		if m._aim.get("spot",{})!=spot:
			continue
		_click()
		cards.append(spot.kind)
	for kind: String in m.spots.NO_COINS:
		_check(kind in cards,"만져 볼 수 있다: "+kind)
	# 단계마다 저장을 불러와도 같은 모습. 처음이면 첫 아침의 광장으로, 그 뒤로는 구구마켓으로 들어간다
	for stage in range(0,9):
		_flock(0 if stage==0 else IncData.MILESTONES[stage-1].at)
		GS.money_earned = stage
		GS.title_dismissed.emit()
		_check(m.evening.phase==(m.evening.MARKET if stage>0 else m.evening.NONE) and m.hud.phone_open==(stage>0),"%d단계에서 이어한 첫 화면"%stage)
		await _seconds(.4)
		_check(m.looks.stage==stage and m._party.is_empty(),"%d단계 저장을 불러온다"%stage)
		_check((m.looks.mayor!=null)==(stage>=8),"%d단계 시장님"%stage)

# ---------------------------------------------------------------------------
# 둘레 길의 자동차
# ---------------------------------------------------------------------------
func _part_street() -> void:
	await _open()
	var street: Node3D = m.street
	var tight := INF
	var stops := 0
	var stood := false
	var fast := 0.
	for i in 24000:
		street._drive(.05)
		var bus: Dictionary = {}
		for car: Dictionary in street._cars:
			fast = maxf(fast,car.v)
			if car.kind=="bus":
				bus = car
			for other: Dictionary in street._cars:
				if other!=car and other.lane==car.lane:
					var d: float = fposmod(other.s-car.s,street._roads[car.lane][2])
					tight = minf(tight,d-(street.LONG[car.kind]+street.LONG[other.kind])*.5)
		if bus.wait>0. and not stood:
			stops += 1
		stood = bus.wait>0.
	_check(tight>.9,"앞차와 부딪치지 않는다 (가장 가까울 때 %.2fm)"%tight)
	_check(stops>=12 and stops<=40,"20분에 버스가 %d번 정류장에 선다"%stops)
	_check(fast<8.,"너무 빠르지 않다 (%.1fm/s)"%fast)
	street._show()

# ---------------------------------------------------------------------------
# 구구마켓: 모든 탭의 모든 단추를 눌러 본다
# ---------------------------------------------------------------------------
func _part_phone() -> void:
	await _open(func() -> void:
		_flock(3000)
		GS.money = 5000
		for id in ["rat","hamster","cat","sparrow","crow"]:
			GS._join(id))
	var hud: CanvasLayer = m.hud
	var market: Control = hud.market
	# 낮: 도감만 보인다. 보는 동안 하루가 멈추고, 닫는 길은 넷이다
	GS.day_seconds = 60.
	GS.day_left = 50.
	_key(KEY_TAB)
	await _seconds(.6)
	_check(hud.phone_open and GS.paused and not m.can_act() and GS.day_left>49.9,"낮에 Tab을 누르면 하루를 멈추고 폰을 꺼낸다 (%.2f초 남음)"%GS.day_left)
	_check(market.tab=="book" and not market._foot.is_visible_in_tree() and not market._tip.is_visible_in_tree(),"낮의 폰에는 도감만 있다 (%s)"%market.tab)
	_check(hud._exit.visible and hud._exit.text.begins_with("오늘 종료") and hud._close.visible and hud._close.text.contains("TAB"),"바깥에 [%s]와 [%s]가 있다"%[hud._exit.text,hud._close.text])
	_phone_outside(hud,[hud._exit,hud._close])
	var ways := {"Tab":func() -> void: _key(KEY_TAB),"[닫기]":func() -> void: hud._close.pressed.emit(),"폰 바깥":func() -> void: hud.phone.clicked_outside.emit(),"Esc":func() -> void: _key(KEY_ESCAPE)}
	for way: String in ways:
		if not hud.phone_open:
			_key(KEY_TAB)
			await _seconds(.4)
		ways[way].call()
		_check(not hud.phone_open and m.can_act() and not GS.paused and not hud.menu_open(),"%s로 닫으면 바로 광장이다"%way)
		await _seconds(.5)
		_check(not hud.phone.visible and not hud._exit.visible and not hud._close.visible,"%s: 폰과 단추가 함께 사라진다"%way)
	_key(KEY_TAB)
	await _seconds(.5)
	market.show_tab("book","friend")
	market._fresh["cat"] = "friend"
	_key(KEY_TAB)
	_check(market._fresh.is_empty(),"도감을 펼친 채 닫아도 본 것으로 친다")
	await _seconds(.5)
	market._mark()
	await _seconds(.2)
	_check(market._dirty,"닫아 둔 폰은 뒤에서 다시 그리지 않는다")
	_key(KEY_TAB)
	_check(await _until(func() -> bool: return hud.phone_open and not market._dirty,.5)>=0.,"다시 꺼내면 새로 그려진다")
	_key(KEY_TAB)
	await _seconds(.5)
	_key(KEY_ESCAPE)
	await process_frame
	_check(hud.menu_open() and GS.paused,"Esc로 메뉴를 열면 멈춘다")
	_key(KEY_ESCAPE)
	await process_frame
	_check(not hud.menu_open() and not GS.paused,"다시 누르면 이어진다")
	# 저녁: 네 탭을 모두 쓴다. 나가는 길은 바깥의 [광장 나가기] 하나뿐이다
	_evening_phone()
	await _seconds(.6)
	_check(market.TABS.map(func(t: Dictionary) -> String: return t.label)==["빵","장비","도감","스펙"] and market._foot.is_visible_in_tree(),"저녁의 구구마켓은 탭이 넷이다")
	_check(market.tab=="bread","저녁에 처음 꺼내면 빵 탭이 보인다 (%s)"%market.tab)
	_check(hud._exit.visible and hud._exit.text.begins_with("광장 나가기") and not hud._close.visible,"바깥에 [%s]만 있다"%hud._exit.text)
	_phone_outside(hud,[hud._exit])
	hud.phone.clicked_outside.emit()
	_key(KEY_TAB)
	_key(KEY_SPACE)
	_key(KEY_ENTER)
	await _seconds(.3)
	_check(hud.phone_open and m.evening.phase==m.evening.MARKET,"바깥이나 Tab · Space · Enter를 잘못 눌러도 나가지 않는다")
	_key(KEY_ESCAPE)
	await process_frame
	_check(hud.menu_open(),"저녁에도 Esc로 메뉴를 연다")
	_key(KEY_ESCAPE)
	await process_frame
	_check(not hud.menu_open() and hud.phone_open,"메뉴를 닫으면 보던 폰으로 돌아온다")
	# 살 수 있는 것을 모두 눌러 본다
	GS.money = 90_000_000_000_000
	var bought := 0
	for t: Dictionary in market.TABS:
		for c: Array in t.chips:
			market.show_tab(t.id,c[0])
			await _seconds(.1)
			_check(market.cards.size()=={"bread":18,"hand":8,"auto":4,"skin":1,"stat":5,"bait":5,"whistle":5}.get(c[0],0),"%s·%s의 카드 %d장"%[t.id,c[0],market.cards.size()])
			_check(market.cells.size()=={"friend":28,"color":8}.get(c[0],0),"%s·%s의 도감 %d칸"%[t.id,c[0],market.cells.size()])
			_check(market._chip_row.is_visible_in_tree()==(t.chips.size()>1),"%s: 칩이 하나뿐이면 칩 줄을 감춘다"%t.id)
			_check(market._list.size.x<=market._scroll.size.x+.5,"%s·%s의 카드가 화면보다 넓지 않다 (%.0f)"%[t.id,c[0],market._list.size.x])
			for id: String in market.cells:
				var title: String = market._entry(c[0],id).name
				_check(market._fit(title,market.cells[id].size.x-8.)>=10,"도감 칸에 이름이 읽을 만한 크기로 들어간다: "+title)
			for id: String in market.cards.keys():
				var card: Dictionary = market.cards[id]
				var tight := [card.name,card.text].filter(func(l: Label) -> bool: return l.get_minimum_size().x>market.ROOM+1.).map(func(l: Label) -> String: return l.text)
				_check(card.photo.texture!=null and card.text.text!="" and not "%" in card.text.text.replace("%","" if c[0] in ["stat","bait","whistle"] else "%") and tight.is_empty(),"%s: 그림이 있고 글이 제자리에 들어간다 (%s) %s"%[id,card.text.text,tight])
				if card.button.disabled or not card.button.visible:
					continue
				var purse: int = GS.money
				_press(card.button)
				await process_frame
				bought += int(GS.money<purse)
	_check(bought==17+6+1+4+15,"빵 열일곱, 도구 여섯, 필살기, 살포기 넷, 스펙 열다섯을 모두 샀다 (%d가지)"%bought)
	_check(market.cards.keys().all(func(id: String) -> bool: return GS.upgrade_level(id)==1),"한 번 누르면 한 단계만 오른다")
	await _phone_bread(market)
	await _phone_gear(market)
	await _phone_spec(market)
	await _phone_mods(market)
	await _phone_dots(market)
	await _phone_tip(market)
	# 도감: 온 친구는 이름과 좋은 점, 아직이면 ???와 조건
	for which: String in ["friend","color"]:
		market.show_tab("book",which)
		await process_frame
		var odd := []
		for id: String in market.cells.keys():
			_press(market.cells[id])
			await process_frame
			await process_frame
			var here: bool = GS.has_companion(id) if which=="friend" else GS.best>=market._tier(id).at
			var about: Dictionary = market._about_card
			if market.pick[which]!=id or (about.name.text=="???")==here or about.line.text=="" or about.bar.visible==here:
				odd.append(id)
		_check(odd.is_empty(),"도감의 %s 칸을 누르면 설명이 바뀐다 %s"%[which,odd])
	# 산타 스킨: 하루에 십만 마리를 모아 보기 전에는 조건만, 모아 봤으면 폰에서 씌우고 벗긴다
	market.show_tab("book","skin")
	await process_frame
	_check(market.cards.santa.button.disabled and market.cards.santa.text.text.contains("10만"),"스킨은 십만 마리를 모아야 열린다고 알려 준다 (%s)"%market.cards.santa.text.text)
	GS.best = 100_000
	market._mark()
	await _seconds(.1)
	for on: bool in [true,false]:
		_press(market.cards.santa.button)
		await _seconds(.1)
		_check(GS.skin_on("santa")==on and market.cards.santa.face==("장착 중" if on else "장착"),"스킨을 %s (%s)"%["씌운다" if on else "벗긴다",market.cards.santa.face])
	# 누르고 있으면 이어서 키운다. 손을 떼면 바로 멈춘다
	GS.upgrades = {}
	market.show_tab("spec","stat")
	await process_frame
	var walk: Button = market.cards.upg_day_time.button
	walk.button_down.emit()
	await _seconds(1.1)
	walk.button_up.emit()
	var held: int = GS.upgrade_level("upg_day_time")
	_check(held>=5,"누르고 있으면 연달아 키운다 (%d단계)"%held)
	await _seconds(.6)
	_check(GS.upgrade_level("upg_day_time")==held,"손을 떼면 멈춘다")
	# 다음 날 저녁에는 마지막에 보던 탭이 다시 열린다
	await _leave_market()
	_check(m.can_act() and not hud.phone_open and GS.day_length()==45.+2.+7.5*held,"[광장 나가기]를 누르면 다음 날 아침이고, 하루가 그만큼 길다 (%.1f초)"%GS.day_length())
	_evening_phone()
	await _seconds(.5)
	_check(market.tab=="spec","저녁의 구구마켓은 마지막에 보던 탭을 연다 (%s)"%market.tab)

## 폰 바깥의 단추가 화면 안에 있고, 폰의 화면을 가리지 않는다.
func _phone_outside(hud: CanvasLayer, buttons: Array) -> void:
	var glass: Rect2 = hud.phone.screen_transform*Rect2(Vector2.ZERO,hud.phone.DISPLAY)
	var screen := Rect2(Vector2.ZERO,hud._root.size)
	for b: Button in buttons:
		_check(screen.encloses(b.get_global_rect()) and not glass.grow(10.).intersects(b.get_global_rect()),"[%s]가 폰 바깥에 있다 %s"%[b.text,b.get_global_rect()])
	if buttons.size()>1:
		_check(not (buttons[0] as Button).get_global_rect().intersects((buttons[1] as Button).get_global_rect()),"두 단추가 겹치지 않는다")

## 빵: 한 번 사면 영원히 내 것이고, 사자마자 장착된다. 산 빵은 돈 없이 바꿔 낀다.
func _phone_bread(market: Control) -> void:
	GS.baits = {IncData.START_BAIT:true}
	GS.selected_bait = IncData.START_BAIT
	GS.money = 4000
	market.show_tab("bread")
	await _frames(3)
	_check(market.cards.keys()==IncData.BAITS.map(func(b: Dictionary) -> String: return b.id),"빵 열여덟이 값이 오르는 차례로 있다")
	var odd := []
	for bait in IncData.BAITS:
		var card: Dictionary = market.cards[bait.id]
		var look: String = "on" if bait.price==0 else "buy" if bait.price<=4000 else "poor"
		if card.chip.text!="T%d"%bait.tier or card.text.text!="조각당 비둘기 "+IncData.fmt_birds(GS.bait_birds(bait)) or card.look!=look or card.face!=("장착 중" if bait.price==0 else IncData.fmt_won_short(bait.price)) \
				or card.button.disabled!=(look!="buy") or (card.sheet.modulate.a<1.)!=(look=="poor"):
			odd.append([bait.name,card.chip.text,card.text.text,card.look,card.face])
	_check(odd.is_empty(),"등급 · 효과 · 값이 적혀 있고, 돈이 모자란 빵은 흐리다 %s"%[odd])
	_press(market.cards.bread_morning.button)
	await _frames(2)
	_check(GS.money==3400 and GS.has_bait("bread_morning") and GS.selected_bait=="bread_morning" and market.cards.bread_morning.face=="장착 중" and market.cards.bread_white.face=="장착","사면 바로 장착된다 (₩%d, %s, %s)"%[GS.money,market.cards.bread_morning.face,market.cards.bread_white.face])
	for id: String in ["bread_white","bread_morning"]:
		_press(market.cards[id].button)
		await _frames(2)
		_check(GS.money==3400 and GS.selected_bait==id and market.cards[id].face=="장착 중" and market.cards[id].button.disabled,"산 빵은 언제든 돈 없이 바꿔 낀다 (%s, ₩%d)"%[market.cards[id].name.text,GS.money])
	GS.money = 90_000_000_000_000
	for bait in IncData.BAITS:
		GS.buy_bait(bait.id)
		GS.equip_bait(bait.id)
		market.show_tab("bread")
		await _frames(3)
		var at: float = market.cards[bait.id].root.position.y-market._scroll.scroll_vertical
		_check(at>=-1. and at+market.cards[bait.id].root.size.y<=market._scroll.size.y+1.,"%s: 탭을 열면 장착한 빵이 보인다 (%.0f)"%[bait.name,at])

func _press(button: Button) -> void:
	button.button_down.emit()
	button.button_up.emit()
	button.pressed.emit()

## 장비: 도구는 산 것을 언제든 다시 장착하고, 살포기와 필살기는 단계마다 적힌 만큼 내고 키운다.
func _phone_gear(market: Control) -> void:
	_check(GS.tools.size()==6 and GS.ultimate>0 and GS.dispensers.size()==4,"손 도구 여섯과 필살기, 살포기 넷을 모두 샀다 (%d, %d, %d)"%[GS.tools.size(),GS.ultimate,GS.dispensers.size()])
	market.show_tab("gear","hand")
	await _frames(3)
	var purse: int = GS.money
	for tool in IncData.tools():
		GS.equip_tool("tool_01_hand" if tool.tier>1 else "tool_02_basket")
		market.refresh()
		var card: Dictionary = market.cards[tool.id]
		_check(card.face=="장착" and not card.button.disabled and card.text.text==market.tool_words(tool),"%s: 산 도구는 장착 단추가 있다 (%s)"%[tool.name,card.text.text])
		_press(card.button)
		market.refresh()
		_check(GS.equipped_tool_id==tool.id and card.face=="장착 중" and card.button.disabled,"%s: 누르면 바로 든다"%tool.name)
		market.show_tab("gear","hand")
		await _frames(3)
		var at: float = market.cards[tool.id].root.position.y-market._scroll.scroll_vertical
		_check(at>=-1. and at+market.cards[tool.id].root.size.y<=market._scroll.size.y+1.,"%s: 탭을 열면 지금 든 도구가 보인다 (%.0f)"%[tool.name,at])
	_check(GS.money==purse,"산 도구를 다시 드는 데는 돈이 들지 않는다")
	# 살포기: 몇 초마다 비둘기가 얼마나 오는지. 능력을 다 키워 수가 커져도 카드가 넘치지 않는다
	var keep: Dictionary = GS.upgrades
	GS.upgrades = {}
	for up in IncData.upgrades():
		GS.upgrades[up.id] = up.max
	market.show_tab("gear","auto")
	await _frames(3)
	for machine in IncData.dispensers():
		var card: Dictionary = market.cards[machine.id]
		var lies := []
		while not GS.dispenser_maxed(machine.id):
			var level: int = GS.dispenser_level(machine.id)
			var every: float = machine.slow*pow(machine.fast/machine.slow,(level-1.)/(machine.max-1.))
			var price: int = GS.dispenser_price(machine.id)
			var had: int = GS.money
			if card.chip.text!="%d/%d"%[level,machine.max] or not card.text.text.begins_with(market._short(every)+"초마다 비둘기 ") or card.face!=IncData.fmt_won_short(price):
				lies.append([level,card.chip.text,card.text.text,card.face])
			_press(card.button)
			market.refresh()
			if had-GS.money!=price or GS.dispenser_level(machine.id)!=level+1:
				lies.append([level,"값",had-GS.money,price])
				break
			await process_frame
			if market._list.size.x>market._scroll.size.x+.5 or card.text.get_minimum_size().x>market.ROOM+1.:
				lies.append([level,"너비",market._list.size.x,card.text.text])
		_check(lies.is_empty() and card.face=="MAX" and card.button.disabled and card.text.text.begins_with(market._short(machine.fast)+"초마다"),"%s: 적힌 대로 크고 적힌 만큼 낸다 %s"%[machine.name,lies])
	GS.upgrades = keep
	# 필살기: 다섯 단계까지, 적힌 대로 자주 쓸 수 있게 된다
	market.show_tab("gear","hand")
	await _frames(3)
	var bomb: Dictionary = market.cards[IncData.ultimate().id]
	GS.ultimate = 0
	market.refresh()
	_check(bomb.name.text.begins_with("[Q]") and bomb.chip.text=="0/5" and bomb.face=="₩3,000만" and bomb.text.text.contains("초대형 바게트"),"필살기 카드가 무엇을 하는지 적어 둔다 (%s, %s, %s)"%[bomb.name.text,bomb.text.text,bomb.face])
	var wrong := []
	while not GS.ultimate_maxed():
		var level: int = GS.ultimate
		var price: int = GS.ultimate_price()
		var had: int = GS.money
		_press(bomb.button)
		market.refresh()
		if had-GS.money!=price or GS.ultimate!=level+1 or bomb.chip.text!="%d/5"%(level+1) or not bomb.text.text.begins_with(market._short(90.-11.25*level)+"초마다 비둘기 "):
			wrong.append([level,had-GS.money,price,bomb.chip.text,bomb.text.text])
			if had==GS.money:
				break
	_check(wrong.is_empty() and bomb.face=="MAX" and bomb.button.disabled and GS.ultimate_cooldown()==45.,"필살기: 적힌 대로 크고 적힌 만큼 낸다 %s"%[wrong])

func _frames(n: int) -> void:
	for i in n:
		await process_frame

## 스펙: 열다섯 능력을 끝까지 산다. 카드에 적힌 만큼 오르고, 적힌 값만큼 돈이 나간다.
func _phone_spec(market: Control) -> void:
	var seen := []
	for group: String in ["stat","bait","whistle"]:
		market.show_tab("spec",group)
		await process_frame
		for id: String in market.cards.keys():
			var up := IncData.get_upgrade(id)
			GS.upgrades.erase(id)
			market.refresh()
			var card: Dictionary = market.cards[id]
			seen.append(id)
			_check(card.photo.texture.resource_path.begins_with("res://assets/ui/icons/ico_upg_"),"%s의 그림이 있다 (%s)"%[up.name,card.photo.texture.resource_path])
			var unit: String = market.SPEC[up.stat][1]
			var step: float = up.step*(100. if unit=="%" else 1.)
			var words := "%s %s%s%s"%[market.SPEC[up.stat][0],"+" if step>0. else "-",market._short(absf(step)),unit]
			var lies := []
			while GS.upgrade_level(id)<up.max:
				var level: int = GS.upgrade_level(id)
				var price: int = GS.upgrade_price(id)
				var purse: int = GS.money
				var was: float = GS.ability(up.stat)
				if card.text.text!=words+(" (%s초)"%market._short(45.+7.5*level) if id=="upg_day_time" else "") or card.chip.text!="%d/%d"%[level,up.max] or card.face!=IncData.fmt_won_short(price):
					lies.append([level,card.text.text,card.chip.text,card.face])
				_press(card.button)
				market.refresh()
				if purse-GS.money!=price or GS.upgrade_level(id)!=level+1 or signf(GS.ability(up.stat)-was)!=signf(step):
					lies.append([level,purse-GS.money,price,was,GS.ability(up.stat)])
					break
			_check(lies.is_empty(),"%s: 적힌 대로 오르고 적힌 만큼 낸다 %s"%[up.name,lies])
			_check(card.button.disabled and card.face=="MAX" and card.chip.text=="%d/%d"%[up.max,up.max],"%s: 끝까지 올리면 MAX다 (%s)"%[up.name,card.face])
	_check(seen.size()==15 and seen[0]=="upg_day_time" and IncData.upgrades().all(func(u: Dictionary) -> bool: return u.id in seen),"능력 열다섯이 모두 폰에 있고, 여유로운 산책이 맨 위다 %s"%[seen])

## 이웃에게서 고른 스킬은 그 스킬이 달라지게 하는 것들 아래에 붙는다. 사는 것이 아니므로 단추가 없다.
func _phone_mods(market: Control) -> void:
	var keep: Array = [GS.mods.duplicate(),GS.upgrades.duplicate(),GS.equipped_tool_id]
	var skill: GDScript = load("res://scripts/ui/skill_words.gd")
	var places := {"throw":["spec","bait"],"whistle":["spec","whistle"],"dispenser":["gear","auto"],"orbital":["gear","hand"]}
	GS.mods = {}
	for group: String in places:
		market.show_tab(places[group][0],places[group][1])
		_check(not market.cards.keys().any(func(id: String) -> bool: return id.begins_with("mod_")),"아직 고르지 않은 스킬은 목록에 없다 (%s)"%group)
	for def in IncData.mods():
		GS.mods = {def.id:1}
		market.show_tab(places[def.group][0],places[def.group][1])
		await _frames(2)
		var card: Dictionary = market.cards.get(def.id,{})
		if card.is_empty():
			_check(false,"고른 스킬이 목록에 없다: "+def.name)
			continue
		var words: Array = card.words.find_children("*","Label",true,false).map(func(l: Label) -> String: return l.text)
		_check(card.name.text==def.name and card.chip.text==def.npc_name and skill.plain(def.up) in words and skill.plain(def.down) in words and not card.button.visible and card.photo.texture!=null,"고른 것이 누구에게서 배웠는지, 장점 · 아쉬운 점과 함께 보인다: %s %s"%[def.name,words])
		_check(market._list.size.x<=market._scroll.size.x+.5 and market.cards.keys()[-1]==def.id,"%s: 카드가 넘치지 않고 맨 아래에 있다 (%.0f)"%[def.name,market._list.size.x])
	# 기관총 손목을 고르면 꾹 눌러 와르르는 팔지 않는다
	GS.mods = {"mod_throw_minigun":1}
	GS.equipped_tool_id = "tool_02_basket"
	GS.upgrades.erase("upg_bait_charge")
	market.show_tab("spec","bait")
	await _frames(2)
	var shut: Dictionary = market.cards.upg_bait_charge
	_check(shut.button.disabled and shut.face=="안 써요" and shut.text.text.contains("기관총"),"쓰지 않는 강화는 왜 안 파는지 적혀 있다 (%s · %s)"%[shut.face,shut.text.text])
	# 즉발 기습 휘파람을 고르면 피버 대신 한 번 불 때 오는 비둘기로 적는다
	GS.mods = {"mod_whistle_snap":1}
	GS.upgrades.erase("upg_whistle_fever")
	market.show_tab("spec","whistle")
	await _frames(2)
	var snap: Dictionary = market.cards.upg_whistle_fever
	_check(snap.text.text.begins_with("한 번 불면") and "→" in snap.text.text,"피버가 없으면 한 번에 오는 비둘기로 적는다 (%s)"%snap.text.text)
	GS.mods = keep[0]
	GS.upgrades = keep[1]
	GS.equipped_tool_id = keep[2]
	market.show_tab("spec","stat")
	await _frames(2)

## 빨간 점: 도감에 새로 온 것이 있을 때만 켜진다. 눌러 들어가면 그것이 바로 보인다.
func _phone_dots(market: Control) -> void:
	var dots := func(on: Dictionary) -> Array:
		return on.keys().filter(func(id: String) -> bool: return on[id].get_node("Dot").visible)
	var best: int = GS.best
	market._fresh.clear()
	GS.upgrades = {}
	market.show_tab("bread")
	_check(dots.call(market.nav)==[],"살 수 있는 것이 많아도 점은 켜지 않는다 %s"%[dots.call(market.nav)])
	GS._welcome("fox")
	GS.best = 60_000
	GS.tier_unlocked.emit(4)
	market.refresh()
	_check(dots.call(market.nav)==["book"],"새 친구가 오면 도감에 점이 켜진다 %s"%[dots.call(market.nav)])
	market.nav.book.pressed.emit()
	await process_frame
	_check(market.chip.book=="friend" and market.pick.friend=="fox","들어가면 새 친구가 바로 보인다 (%s)"%market.pick.friend)
	_check(dots.call(market.chips)==["color"],"다른 칸의 소식은 그 칩에 점으로 보인다 %s"%[dots.call(market.chips)])
	market.show_tab("bread")
	_check(dots.call(market.nav)==["book"],"아직 못 본 비둘기가 있으면 점이 남는다")
	market.nav.book.pressed.emit()
	await process_frame
	_check(market.chip.book=="color" and market.pick.color==IncData.tiers()[4].id,"점을 보고 들어가면 소식이 있는 칸이 펼쳐진다 (%s, %s)"%[market.chip.book,market.pick.color])
	market.show_tab("bread")
	_check(dots.call(market.nav)==[],"보고 나면 점이 꺼진다 %s"%[dots.call(market.nav)])
	GS.best = best

## 코끼리 땃쥐의 추천: 까만 띠를 누르면 그 카드로 데려가고, 그 카드에 주황 테가 둘러져 있다.
func _phone_tip(market: Control) -> void:
	GS.companions.erase("elephant_shrew")
	GS.baits = {IncData.START_BAIT:true}
	GS.selected_bait = IncData.START_BAIT
	GS.tools = {}
	GS.equipped_tool_id = IncData.START_TOOL
	GS.upgrades = {}
	GS.money = 20000
	market.show_tab("bread")
	await _frames(2)
	_check(not market._tip.is_visible_in_tree(),"땃쥐가 오기 전에는 추천이 없다")
	GS._join("elephant_shrew")
	var steps := []
	for i in 4:
		market.show_tab("book")
		await _frames(2)
		_check(not market._tip.is_visible_in_tree(),"도감에서는 추천을 감춘다")
		market.show_tab("bread")
		await _frames(2)
		if market._tip_row.is_empty():
			break
		var tip: Dictionary = market._tip_row.duplicate()
		_check(market._tip.is_visible_in_tree() and tip.price<=GS.money,"지금 살 수 있는 것을 하나 권한다 (%s, ₩%d)"%[tip.name,tip.price])
		market._tip.pressed.emit()
		await _frames(3)
		var card: Dictionary = market.cards.get(tip.id,{})
		if card.is_empty():
			_check(false,"추천을 눌러도 카드가 없다: "+tip.name)
			break
		var at: float = card.root.position.y-market._scroll.scroll_vertical
		_check(market.tab==tip.tab and market.chip[tip.tab]==tip.chip and at>=-1. and at+card.root.size.y<=market._scroll.size.y+1. and card.lit,"누르면 %s 카드로 데려간다 (%.0f)"%[tip.name,at])
		var purse: int = GS.money
		_press(card.button)
		await _frames(2)
		_check(purse-GS.money==tip.price,"적힌 값에 산다")
		steps.append(tip.name)
	_check(steps.size()>=2,"하나를 사면 다음 것을 권한다 %s"%[steps])
	GS.money = 90_000_000_000_000

# ---------------------------------------------------------------------------
# 타이틀 → 문자 → 광장 → 타이틀 → 이어하기
# ---------------------------------------------------------------------------
## 게임을 켠 것처럼 첫 장면부터 시작해, 불러오기 화면이 걷히고 타이틀이 보일 때까지 지켜본다.
func _switch_on() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await process_frame
	await process_frame
	var boot: Node = current_scene
	_check(boot._percent.text=="0%" and boot._status.text.ends_with("...") and boot._tip.text.begins_with("TIP"),"켜면 막대와 문구가 먼저 보인다")
	var marks := {}                    # 막대에 쓰였던 숫자
	var goals := {}                    # 본 게임이 뜨기 전에 막대가 향했던 값
	var backward := false
	var last := 0.
	m = null
	for i in 900:
		if not is_instance_valid(boot):
			break
		if is_instance_valid(boot.page):
			marks[boot._percent.text] = true
		if current_scene==boot:
			goals[boot._goal] = true
		backward = backward or boot._shown<last
		last = boot._shown
		if m==null and current_scene!=boot:
			m = current_scene
		if m!=null and i%8==0:             # 가림막 뒤의 단추를 자꾸 눌러 본다
			_tap(m.hud._title.buttons[0])
			_key(KEY_ESCAPE)
		await process_frame
	_check(not is_instance_valid(boot) and m!=null and m.scene_file_path=="res://scenes/main.tscn","다 불러오면 본 게임으로 넘어간다")
	_check(marks.size()>=30 and marks.has("100%") and not backward,"막대는 조금씩 차오르고 뒤로 가지 않는다 (숫자 %d가지)"%marks.size())
	_check(goals.size()>=20,"막대는 불러온 파일을 따라간다 (%d걸음)"%goals.size())
	_check(GS.title_active and not GS.title_opening_sms and not m.hud.menu_open(),"불러오는 동안 누른 것은 듣지 않는다")
	_check(m.find_children("*","GeometryInstance3D",true,false).all(func(n: GeometryInstance3D) -> bool: return n.layers!=0),"나눠 그리려고 감춘 물건을 모두 돌려놓는다")

## act로 첫 화면에 돌아가, 장면이 새로 설 때까지 기다린다.
func _to_title(act: Callable) -> void:
	var before: int = m.get_instance_id()
	act.call()
	await _until(func() -> bool: return current_scene!=null and current_scene.get_instance_id()!=before and current_scene.is_node_ready(),6.)
	m = current_scene
	m.bot = true
	await _seconds(.6)

## 셰이더 파일은 모두 시작 화면 뒤에서 미리 그려 둔다. 빠진 것은 처음 나오는 순간에 화면을 멈칫하게 한다.
func _drawn_early() -> void:
	var tour: RefCounted = load("res://scripts/first_draw.gd").new()
	tour._things(m)
	tour._screens(m)
	for part: GeometryInstance3D in m.orbital.cut.find_children("*","GeometryInstance3D",true,false):    # 위성 장면은 통째로 미리 그린다
		tour._dress(part,[false])
	var ready := ["plaza_sky","plaza_prop","npc_toon","npc_toon_line"]       # 하늘, 쓰는 물건이 없는 것, 이웃의 무대에서 그려 보는 것
	for bit: Node in tour._dots:
		var paint: Material = bit.material if bit is Control else (bit.multimesh.mesh if bit is MultiMeshInstance3D else bit.mesh).material
		while paint:
			if paint is ShaderMaterial:
				ready.append(paint.shader.resource_path.get_file().get_basename())
			paint = paint.next_pass
		bit.free()
	var missing: Array[String] = []
	for dir in ["res://scripts","res://scripts/ui"]:
		for file in DirAccess.get_files_at(dir):
			if file.get_extension()=="gdshader" and not file.get_basename() in ready:
				missing.append(file)
	_check(missing.is_empty(),"셰이더를 모두 시작할 때 미리 그려 둔다. 빠진 것은 scripts/first_draw.gd의 목록에 적는다: %s"%[missing])

func _menu_words() -> Array:
	return m.hud._title.buttons.map(func(b: Button) -> String: return b.text)

func _part_title() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.SAVE_PATH))
	# 장면이 뜨면 첫 화면은 _process보다 먼저 그려진다
	var fresh: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(fresh)
	_check(not fresh.hud._play.visible and fresh.hands.prep.right.is_visible_in_tree(),"처음 그려지는 화면부터 손이 있고 게임 정보는 없다")
	fresh.free()
	await _switch_on()
	m.bot = true
	_check(GS.title_active and not m.can_act(),"처음에는 타이틀")
	await _seconds(1.)
	_check(not m.swarm.warm(),"시작 화면 뒤에서 먹이 모습을 모두 만들어 둔다")
	_drawn_early()
	var menu: Control = m.hud._title
	var art: TextureRect = menu.wordmark.get_node("Logo")
	var spot := art.get_global_rect()
	var screen := Rect2(0,0,1280,720)
	var spots: Array = menu.buttons.map(func(b: Button) -> Rect2: return b.get_global_rect())
	_check(art.texture.resource_path.get_file()=="ui_title_logo.png" and art.texture.get_image().has_mipmaps() and screen.encloses(spot) \
		and spots.all(func(box: Rect2) -> bool: return screen.encloses(box) and not box.intersects(spot)),"로고 그림이 단추와 겹치지 않게 보인다")
	_check(range(1,spots.size()).all(func(i: int) -> bool: return spots[i].position.y>spots[i-1].end.y and is_equal_approx(spots[i].position.x,spots[0].position.x)),"단추가 겹치지 않고 한 줄로 내려간다 %s"%[spots])
	# 빈 광장을 누르면 던진 빵 조각마다 비둘기가 한 마리씩 온다
	var show: Node3D = m._title
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = Vector2(560,560)
		event.global_position = event.position
		event.pressed = down
		root.push_input(event,true)
	await _until(func() -> bool: return show.elapsed>=show.peck_at+show.LATE*(show.CREW.size()-1)+.1,5.)
	var eaters: Array = show.birds.filter(func(bird: Node3D) -> bool:
		var at: Vector2 = m.camera.unproject_position(bird.global_position)
		return bird.visible and at.x>330. and at.x<860. and at.y>420. and at.y<640.)      # 두 무릎 사이
	_check(eaters.size()==5,"빵 조각에 비둘기 다섯 마리가 와서 먹는다 (%d마리)"%eaters.size())
	_check(await _until(func() -> bool: return show.elapsed<0.,4.)>=0. and show.birds.all(func(bird: Node3D) -> bool: return not bird.visible),"다 먹으면 날아가고 다시 던질 수 있다")
	_check(_menu_words()==["게임 시작","설정","종료"] and menu.continue_button==null,"저장한 판이 없으면 [이어하기]가 없다 %s"%[_menu_words()])
	var broken := FileAccess.open(GS.SAVE_PATH,FileAccess.WRITE)
	broken.store_string("{깨진 저장")
	broken.close()
	var other: Control = load("res://scripts/title_menu.gd").new()
	root.add_child(other)
	_check(other.buttons[0].text=="게임 시작" and other.buttons.size()==3,"읽을 수 없는 저장도 없는 것으로 친다")
	other.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.SAVE_PATH))
	menu.settings_requested.emit()
	var tucked: bool = m.hud.menu_open() and not art.is_visible_in_tree()
	_key(KEY_ESCAPE)
	_check(tucked and not m.hud.menu_open() and art.is_visible_in_tree(),"설정 창이 열린 동안만 로고를 치우고, Esc로 닫는다")
	_tap(menu.buttons[0])
	await _seconds(2.)
	_check(m.hud._sms.visible and m.hud._subtitle.text.contains("47번째 탈락"),"불합격 문자와 속마음")
	var took: float = await _until(func() -> bool: return not GS.title_active,6.)
	_check(took>=0.,"문자를 읽고 나면 광장이다 (%.1f초)"%(took+2.))
	_check(await _until(func() -> bool: return m.can_act() and not GS.clock_held,2.)>=0. and GS.day==1 and GS.day_on and GS.day_left>44.8 and GS.pigeons==0 and GS.selected_bait=="bread_white" and not m.hud.phone_open,"첫날은 곧장 광장이고, 카메라가 자리를 잡은 뒤에 하루가 흐른다 (%.2f초 남음)"%GS.day_left)
	for i in 3:
		await _throw_once()
		await _until(func() -> bool: return m.hands.can_click() and GS._pending.is_empty(),4.)
	_check(GS.pigeons==3,"세 번 던져 %d마리"%GS.pigeons)
	# 하루 도중에 타이틀로 나간다. 한 푼도 벌지 않은 첫날이면 첫 아침부터 다시 한다
	var leave := func() -> void:
		_key(KEY_ESCAPE)
		m.hud.settings_panel.title_requested.emit()
	await _to_title(leave)
	_check(GS.title_active,"메뉴에서 타이틀로 돌아간다")
	_check(_menu_words()==["이어하기","새로 시작","설정","종료"] and m.hud._title._save_caption(GS.read_save())=="DAY 1","저장이 있으면 [이어하기]가 맨 위고 며칠째인지 적혀 있다 %s"%[_menu_words()])
	_tap(m.hud._title.continue_button)
	took = await _until(func() -> bool: return not GS.title_active,3.)
	_check(took>=0. and took<1. and await _until(func() -> bool: return m.can_act(),2.)>=0.,"이어하기는 문자 없이 바로 광장이다")
	_check(GS.day==1 and GS.pigeons==0 and GS.best==3 and GS.count("throws")==3 and m.swarm.flock.count.x==0,"그날 아침부터 다시 하고, 최고 기록은 남는다 (%d마리, 최고 %d)"%[GS.pigeons,GS.best])
	# 번 돈이 있으면 그날 아침의 구구마켓부터 연다
	GS.day = 3
	GS._earn(700,"test")
	await _to_title(leave)
	_check(m.hud._title._save_caption(GS.read_save())=="DAY 3","며칠째인지 바뀌어 있다")
	_tap(m.hud._title.continue_button)
	await _until(func() -> bool: return not GS.title_active,3.)
	_check(m.evening.phase==m.evening.MARKET and m.hud.phone_open and GS.day==3 and GS.money==700 and not GS.day_on,"그다음부터 이어하기는 오늘 아침의 구구마켓을 연다")
	await _leave_market()
	_check(GS.day==3 and GS.day_on and GS.pigeons==0 and m.can_act(),"나가면 사흘째 아침이다 (DAY %d)"%GS.day)
	# 새로 시작은 저장을 지우므로 한 번 되묻고, 문자 장면은 건너뛸 수 있다
	await _to_title(leave)
	var again: Button = m.hud._title._fresh
	_tap(again)
	_check(GS.title_active and not GS.title_transitioning and again.text.contains("저장을 지우고") and again.get_minimum_size().x<=again.size.x+.5,"[새로 시작]은 한 번 되묻는다 (%s)"%again.text)
	await _seconds(m.hud._title.SURE+.2)
	_check(again.text=="새로 시작" and not GS.title_transitioning,"가만히 두면 없던 일이 된다")
	_tap(again)
	await _seconds(.2)
	_tap(again)
	await _seconds(.4)
	_check(GS.title_transitioning and GS.title_opening_sms,"두 번 누르면 새로 시작한다")
	_key(KEY_SPACE)
	took = await _until(func() -> bool: return not GS.title_active,2.)
	_check(took>=0.,"문자 장면은 건너뛸 수 있다")
	_check(GS.day==1 and GS.pigeons==0 and GS.best==0 and GS.money==0 and GS.money_earned==0,"새 게임은 처음부터")

# ---------------------------------------------------------------------------
# 10억 마리 엔딩
# ---------------------------------------------------------------------------
func _near_goal() -> void:
	_flock(999_999_999)
	if part=="ending":                # 잠든 살포기 하나. 머리 위의 "스위치 켜기"가 장면을 가리지 않아야 한다
		GS.dispensers = {"auto_04_bread_turret":1}
	GS.upgrades = {}

func _part_ending() -> void:
	await _open(_near_goal)
	current_scene = m                 # [타이틀로]가 이 장면을 다시 연다
	GS.day = 14
	GS.play_seconds = 28.*60.
	var reached := {"n":0}
	GS.goal_reached.connect(func() -> void: reached.n += 1)
	_check(m.looks.stage==8 and m.ending==null,"9.9억에서는 아직 엔딩이 아니다")
	_check(await _throw_once(),"마지막 한 번을 던진다")
	_check(await _until(func() -> bool: return m.ending!=null,6.)>=0.,"10억에 닿으면 그 자리에서 엔딩이 시작된다")
	_check(reached.n==1 and GS.best>=IncData.GOAL and m.evening.phase==m.evening.NONE,"10억 마리 (%d). 시장님이 쫓아내지 않는다"%GS.best)
	_check(m.hud.cinematic and not m.can_act() and not GS.ending_seen,"보는 동안 화면 정보와 조작을 치운다")
	var ending: Node3D = m.ending
	_check(ending.book.goal and ending.book.day==14 and ending.book.birds>=IncData.GOAL and not GS.day_on and GS.day==15,"그날의 장부가 결과로 넘어간다 %s"%[ending.book])
	var spot: Vector3 = ending.SPOT
	var said := []                     # [말, 나온 때]
	var starts := {}                   # 장면이 시작된 때
	var stretch := [1.,1.]             # 몸이 가장 눌린 때와 늘어난 때
	var wrists := {}
	var wrist_step := 0.
	var cough_clear := false
	var seen := {"roll":0.,"far":0.,"near":99.,"gloom":0.,"cover":0.,"walk":0.,"perch":-1.,"feathers":0,"frame":null}
	for i in int(24*FPS):
		if not starts.has(ending.phase):
			starts[ending.phase] = ending._t
		if ending.final():
			break
		if ending._staged:
			var mayor: Node3D = m.looks.mayor
			var words: String = ending.card._words
			if words!="" and (said.is_empty() or said[-1][0]!=words):
				said.append([words,ending._t])
			if ending.pile._crown.down and seen.perch<0.:
				seen.perch = ending._t
			var tall: float = mayor._skeleton.get_bone_pose_scale(mayor._bone.Body).y
			if ending._t>.1 and ending._t<ending.SHOCK+.35:
				# 몸 전체의 점프와 스트레치를 제외하고 가슴 기준 손목 이동만 검사한다.
				var rig: Skeleton3D = mayor._skeleton
				var chest: int = mayor._bone.Chest
				var local := rig.get_bone_global_rest(chest)*rig.get_bone_global_pose(chest).affine_inverse()
				for bone in ["HandR","HandL"]:
					var wrist := local*rig.get_bone_global_pose(mayor._bone[bone]).origin
					if wrists.has(bone):
						wrist_step = maxf(wrist_step,wrist.distance_to(wrists[bone]))
					wrists[bone] = wrist
					if bone=="HandR" and mayor._cough>.12 and mayor._cough<.20 and wrist.x>.25:
						cough_clear = true
			stretch = [minf(stretch[0],tall),maxf(stretch[1],tall)]
			seen.roll = maxf(seen.roll,absf(mayor.body.rotation.z))
			var away: float = m.camera.position.distance_to(mayor.position)
			seen.near = minf(seen.near,away)
			if ending.phase=="shock":
				seen.far = maxf(seen.far,away)
			seen.gloom = maxf(seen.gloom,m.sky.gloom)
			seen.cover = maxf(seen.cover,ending._cover)
			if ending.phase=="enter":
				seen.walk = maxf(seen.walk,spot.z-mayor.position.z)
				var at: Vector2 = m.camera.unproject_position(mayor.crown())
				seen.frame = Rect2(at,Vector2.ZERO) if seen.frame==null else (seen.frame as Rect2).expand(at)
			seen.feathers = maxi(seen.feathers,m.fx._items.filter(func(c: Dictionary) -> bool: return c.cell==m.fx.FEATHER).size())
		await process_frame
	_check(m.feeders.rows.size()==1 and m.feeders.resting and m.feeders.rows.values().all(func(r: Dictionary) -> bool: return not r.cry.visible),"살포기도 쉬고, 머리 위의 말도 감춘다")
	_check(starts.keys()==["cover","enter","shock","bury","yield","final"],"장면이 차례로 흐른다 %s"%[starts])
	_check(absf(starts.shock-3.)<.1 and absf(starts.bury-6.)<.3 and absf(starts["yield"]-10.)<.1 and starts.final>12. and starts.final<13.,"3초, 6초, 10초에 장면이 바뀌고 13초 안에 끝난다")
	_check(said.size()==2 and said[0][0]=="아니, 중앙 광장이 왜 이래?!" and said[0][1]<3. and said[1][0]=="구?" and absf(said[1][1]-seen.perch)<.05,"시장님의 한마디, 첫 새가 머리에 앉자마자 '구?' %s %.2f"%[said,seen.perch])
	_check(range(1,ending._cues.size()).all(func(k: int) -> bool: return ending._cues[k][0]>=ending._cues[k-1][0]),"장면의 일들은 때의 차례대로 적혀 있다")
	_check(seen.walk>2. and Rect2(420,62,440,458).encloses(seen.frame),"걸어 들어와 화면 가운데에 선다 (%.1fm, %s)"%[seen.walk,seen.frame])
	_check(stretch[1]>1.2 and stretch[0]<.92,"화들짝 놀라 몸이 늘었다 줄어든다 %s"%[stretch])
	_check(cough_clear and wrist_step<.18,"헛기침 때 손이 옆으로 빠지고 놀랄 때 손목이 튀지 않는다 (최대 %.3fm)"%wrist_step)
	_check(seen.near<4. and seen.far>8. and seen.gloom>.95 and seen.cover>.95,"멀리 물러나면 하늘이 비둘기로 덮여 어둡다 (%.1f→%.1fm)"%[seen.near,seen.far])
	_check(absf(rad_to_deg(seen.roll)-22.)<1.5,"버둥거리며 좌우로 %.0f도씩 구른다"%rad_to_deg(seen.roll))
	_check(seen.feathers>=30,"깃털이 폭발한다 (%d장)"%seen.feathers)
	var heap := {}
	for b in ending.pile._birds:
		heap[b.tier] = heap.get(b.tier,0)+1
	_check(heap.size()==8 and heap.values().min()>=20,"여덟 종이 고루 쌓인다 %s"%[heap])
	_check(ending.final() and GS.ending_seen,"도장이 찍히면 엔딩을 봤다고 적는다")
	_check(" ".join(ending.card._stamp)=="광장 점령 완료! 클리어!","붉은 도장의 글")
	var flag: Node3D = m.looks.mayor
	_check(flag.surrender>.95 and flag.limp>.95 and flag.sprout>.4 and flag.flag_size>1.4 and not flag.armed,"더미 위로 백기가 나와 힘없이 펄럭인다")
	# 결과: 광장이 왼쪽 칸으로 오므라들고 네 컷이 끼어든다. 단추는 [타이틀로] 하나뿐이다
	var page: Control = ending.page
	_key(KEY_ENTER)
	await _seconds(.1)
	_check(page.on() and not page.settled() and not ending.over,"장면을 넘기려던 글쇠가 결과까지 넘기지 않는다")
	var took := await _until(func() -> bool: return page.settled(),8.)
	_check(took>1. and took<4.,"네 컷이 차례로 찍히고 숫자가 다 올라간다 (%.1f초)"%took)
	_check(page.framed()>=1. and not ending.card.visible and is_zero_approx(m.sky.gloom) and m.sky.party>.5,"왼쪽 칸으로 맑은 하늘과 무지개가 보인다")
	_check(page.find_children("*","Button",true,false).size()==1 and page.button.text=="타이틀로" and Rect2(0,0,1280,720).encloses(page.button.get_global_rect()),"단추는 [%s] 하나뿐이다"%page.button.text)
	_check(page.days_taken(ending.book)==14 and page.play_time(GS.play_seconds)=="28분" and page.play_time(3900.)=="1시간 5분","걸린 일수와 논 시간을 적는다 (%d일, %s)"%[page.days_taken(ending.book),page.play_time(GS.play_seconds)])
	_check(Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED,"마우스로 누를 수 있다")
	await _seconds(3.)
	_check(m.ending==ending and not ending.over,"단추를 누를 때까지 기다린다")
	await _to_title(func() -> void: _tap(page.button))
	_check(GS.title_active and m.ending==null and m.hud._title.is_visible_in_tree(),"[타이틀로]를 누르면 첫 화면이다")
	# 이어 하면 다음 날의 구구마켓이고, 광장은 구구광장으로 남아 있다
	GS.continue_game_from_title()
	await _until(func() -> bool: return not GS.title_active,3.)
	_check(GS.ending_seen and GS.best>=IncData.GOAL and GS.day==15 and m.evening.phase==m.evening.MARKET and m.ending==null,"본 엔딩이 저장에 남아 있고, 이어 하면 다음 날이다 (DAY %d)"%GS.day)
	await _leave_market()
	_check(m.can_act() and GS.pigeons==0 and m.looks.stage==9 and m.looks.made.has("flags") and m.sky.party>.95 and is_zero_approx(m.sky.gloom),"맑은 구구광장의 아침이다")
	_check(m.friends.visible and m.swarm.coins.process_mode==Node.PROCESS_MODE_INHERIT and not m.feeders.resting,"동료와 동전, 살포기가 돌아온다")
	_check(await _throw_once(),"엔딩 뒤에도 던질 수 있다")
	_check(await _until(func() -> bool: return GS.pigeons>0,4.)>=0.,"새가 다시 모인다")
	GS.add_pigeons(IncData.GOAL)
	await _seconds(3.)
	_check(m.ending==null and reached.n==1,"엔딩은 한 번만 나온다")
	# 항복한 시장님과 인사
	var mayor: Node3D = m.looks.mayor
	await _until(func() -> bool: return not mayor.moving(),12.)
	_check(mayor.glad>.9 and mayor.panic<.1 and mayor.surrender>.9,"항복한 시장님은 웃으며 백기를 흔든다")
	_stand(Ground.nearest(mayor.position+Vector3(0,0,1.8),.32),mayor.position+Vector3.UP*.95)
	await process_frame
	await process_frame
	_check(m._aim.get("label","")=="시장님과 인사하기","시장님과 인사할 수 있다 (%s)"%m._aim.get("label",""))
	_click()
	await _seconds(1.)
	var stop: float = await _charge(mayor.position,Vector3(.8,0,2.2))
	_check(stop>.75 and stop<1.2,"시장님 얼굴 앞에서 멈춘다 (%.2fm)"%stop)

## 도감을 보다가 닫는 순간 시작되고, 중간에 건너뛴다
func _part_skip() -> void:
	await _open(_near_goal)
	current_scene = m
	m.hud.open_phone()
	await _seconds(.5)
	GS.add_pigeons(50)
	await _seconds(.5)
	_check(m.ending==null and GS.paused,"도감을 보는 동안은 광장이 멈춰 있어 엔딩도 기다린다")
	_key(KEY_TAB)
	_check(await _until(func() -> bool: return m.ending!=null,2.)>=0. and not m.hud.phone_open,"닫으면 바로 시작한다")
	await _seconds(.5)
	_key(KEY_SPACE)
	await process_frame
	_check(not m.ending.final(),"시작하자마자는 건너뛰지 않는다")
	await _seconds(6.5)
	_key(KEY_ESCAPE)
	await _seconds(.2)
	_check(m.ending.phase=="final" and m.ending.final() and GS.ending_seen,"건너뛰면 바로 마지막 장면이고 기록도 남는다")
	_key(KEY_ESCAPE)
	_check(not m.hud.menu_open() and not m.ending.page.settled(),"엔딩 중에는 메뉴가 열리지 않고, 잇달아 누른 글쇠가 결과를 넘기지 않는다")
	var mayor: Node3D = m.looks.mayor
	_check(is_zero_approx(m.sky.gloom) and m.looks.stage==9 and mayor.sprout>.4 and mayor.struggle==0. and mayor.panic==0.,"하늘이 개고 백기가 올라와 있다")
	_check(m.ending.pile._birds.all(func(b) -> bool: return b.settled>0. or b.gone),"쏟아지던 새는 모두 내려앉았다")
	await _seconds(.9)
	_key(KEY_SPACE)
	_check(m.ending.page.settled() and not m.ending.over,"올라가는 숫자를 기다리지 않고 끝까지 볼 수 있다")
	await _to_title(func() -> void: _key(KEY_SPACE))
	_check(GS.title_active and m.ending==null,"한 번 더 누르면 첫 화면이다")
	GS.continue_game_from_title()
	await _until(func() -> bool: return not GS.title_active,3.)
	await _leave_market()
	await _seconds(1.)
	_check(m.ending==null and m.can_act() and GS.ending_seen and m.looks.stage==9 and m.sky.party>.95 and is_zero_approx(m.sky.gloom),"이어 하면 엔딩 없이 맑은 광장이다")

## 저장: 엔딩을 보다가 창을 닫은 것, 엔딩을 본 것
func _part_load() -> void:
	await _open(_near_goal)
	current_scene = m
	GS.day = 9
	GS.add_pigeons(100)
	await _until(func() -> bool: return m.ending!=null and m.ending._t>=.5,4.)
	var saved: Dictionary = GS.read_save()
	_check(int(saved.day)==10 and int(saved.stage)==9 and not saved.ending_seen,"장면이 시작될 때 그날의 결과가 저장된다 (DAY %s)"%saved.day)
	await _to_title(func() -> void: GS.return_to_title())
	GS.continue_game_from_title()
	_check(await _until(func() -> bool: return m.ending!=null,5.)>=0.,"다시 켜면 못 본 엔딩을 보여 준다")
	_check(m.ending.book.is_empty() and m.ending.page.days_taken(m.ending.book)==9,"장부가 없어도 걸린 일수는 맞다 (%d일)"%m.ending.page.days_taken(m.ending.book))
	await _until(func() -> bool: return m.ending._t>=1.,4.)
	m.ending.skip()
	_check(m.ending.final(),"1초가 지나면 건너뛸 수 있다")
	await _until(func() -> bool: return m.ending.page.settled(),8.)
	await _to_title(func() -> void: m.ending.press())
	_check(GS.title_active and GS.read_save().ending_seen,"엔딩을 봤다고 저장한다")
	GS.continue_game_from_title()
	await _until(func() -> bool: return not GS.title_active,3.)
	_check(m.ending==null and m.evening.phase==m.evening.MARKET and GS.day==10,"엔딩을 본 저장은 다음 날의 구구마켓부터 연다 (DAY %d)"%GS.day)
	await _leave_market()
	_check(m.can_act() and m.looks.stage==9 and m.looks.made.has("flags") and m.looks.made.has("banner"),"구구광장의 모습 그대로다")
	_check(m.looks.mayor!=null and m.looks.mayor.surrender>.9,"시장님은 백기를 들고 서 있다")
	var stop: float = await _charge(m.looks.mayor.position,Vector3(-2.2,0,.9))
	_check(stop>.75 and stop<1.2,"불러온 광장에서도 시장님 얼굴 앞에서 멈춘다 (%.2fm)"%stop)
	_check(await _throw_once(),"다시 던진다")
