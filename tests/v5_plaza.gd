extends SceneTree
## 광장 놀이 시험 (v6.3). 장면을 진짜로 켜고 걷고, 던지고, 줍고, 휘파람을 불고, 엔딩까지 본다.
##   HOME=$(mktemp -d) godot --headless --fixed-fps 60 --path . -s res://tests/v5_plaza.gd -- walk
## 갈래: walk flock colors first throw bread snack spec_walk spec_throw coins helpers feeders tools neighbors friends whistle sky toast looks street phone title ending skip load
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
	GS.save_enabled = part in ["title","skip","load"]
	GS.title_transition_failsafe_sec = 8.      # 화면 없이 돌려도 연출이 정산하는지 본다
	GS.throw_failsafe_sec = 5.
	seed(11)
	if part!="toast":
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
## 소개를 살피는 갈래(toast)가 아니면 바로 넘긴다.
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
func _open(prepare := Callable(), settle := .95, warm := true) -> void:
	m = load("res://scenes/main.tscn").instantiate()
	m.bot = true
	root.add_child(m)
	await process_frame
	if warm:
		await _until_read(func() -> bool: return Cast.STAND_INS.keys().all(func(id: String) -> bool: return Cast.ready(id)))
	GS._rng.seed = 11
	GS.reset_run()
	if prepare.is_valid():
		prepare.call()
	GS.title_active = false
	GS.title_transitioning = false
	GS.title_dismissed.emit()
	await _seconds(settle)

func _flock(total: int) -> void:
	GS.pigeons = total
	GS.stage = 0
	while GS.stage<9 and total>=IncData.MILESTONES[GS.stage].at:
		GS.stage += 1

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

func _click() -> void:
	m.click()
	m._holding = false

func _throw_once() -> bool:
	var before: int = GS.count("throws")
	m.press()
	m._holding = false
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
	# 구청 앞
	for x in [0.,4.6]:
		_stand(Vector3(x,0,-15.),Vector3(x,1.5,-40.))
		await _seconds(2.5)
		_check(m.player.at.z<-18.9 and m.player.at.z>-20.5,"구청 앞에서 멈춘다 (x %.0f, z %.2f)"%[x,m.player.at.z])
	# 잔디 스탠드: 가운데 계단으로만 올라간다
	_stand(Vector3(12.7,0,-8.4),Vector3(40.,1.9,-8.4))
	await _seconds(2.2)
	_check(m.player.at.x>17.5 and m.player.at.y>1.,"계단으로 잔디 스탠드 꼭대기에 선다 (%s)"%m.player.at)
	_check(absf(m.camera.position.y-m.player.at.y-m.player.EYE)<.12,"눈높이가 따라온다")
	_stand(Vector3(12.7,0,-10.3),Vector3(40.,1.9,-10.3))
	await _seconds(1.5)
	_check(m.player.at.y<.3 and m.player.at.x<14.1,"높은 턱은 그냥 넘지 못한다 (%s)"%m.player.at)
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
	m._on_title_dismissed()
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
	# 엔딩에서는 온 광장을 채웠다가, 끝나면 도로 줄어든다
	flock.summon()
	_check(await _until(func() -> bool: return flock.count.x>=580 and flock.count.y>300 and flock.count.z>600,20.)>=0.,"모두 부르면 광장이 가득 찬다 %s"%flock.count)
	flock.release()
	var look := func() -> bool:
		m.player.yaw += .012
		return _colors()==flock._want
	_check(await _until(func() -> bool: return look.call() and flock.count.x<=_shown(),60.)>=0.,"끝나면 %d마리로 돌아온다 %s"%[_shown(),flock.count])
	# 화면에 보이는 수를 줄여도 군단은 그대로다
	GS.set_setting("swarm_density",0)
	await _until(look,60.)
	var seen := func() -> int: return _colors().map(func(layer: PackedInt32Array) -> int: return flock.Mix.count(layer)).reduce(func(a: int, b: int) -> int: return a+b)
	_check(_shown()==75 and seen.call()==75 and GS.pigeons>=8_000_000,"설정에서 화면의 새를 줄여도 군단은 그대로다 %s"%flock.count)
	GS.set_setting("swarm_density",2)
	await _until(look,60.)
	_check(seen.call()==150,"가장 많이 보면 150마리 %s"%flock.count)

# ---------------------------------------------------------------------------
# 던지기: 먹이 18종을 모두 끝까지 던진다
# ---------------------------------------------------------------------------
# 빈 광장의 첫 빵: 모여든 새가 겹쳐 서지 않고, 동전은 새에 가리지 않는 사람 쪽 빈자리에 떨어진다.
func _part_first() -> void:
	await _open()
	for n in 4:
		_stand(Vector3(0,0,6.2),Vector3(0,.2,1.))
		GS.stock = {"bread_white":2}
		GS.stock_changed.emit()
		m.swarm.coins.clear()
		_check(await _throw_once(),"첫 빵 %d: 던진다"%(n+1))
		await _until(func() -> bool: return not m.swarm.coins.items.is_empty(),4.)
		var guests: Array = m.swarm._visitors
		var least := INF                       # 두 새의 몸 사이에 남는 거리
		for a in guests.size():
			for b in range(a+1,guests.size()):
				var apart := Vector2(guests[a].stand.x-guests[b].stand.x,guests[a].stand.z-guests[b].stand.z).length()
				least = minf(least,apart-m.swarm.flock.girth(guests[a].tier)-m.swarm.flock.girth(guests[b].tier))
		_check(guests.size()>=2 and least>-.03,"첫 빵 %d: 먹으러 온 새 %d마리가 겹치지 않는다 (사이 %.2fm)"%[n+1,guests.size(),least])
		var middle := Vector3.ZERO
		for v: Dictionary in guests:
			middle += v.stand/guests.size()
		for c: Dictionary in m.swarm.coins.items:
			var close: float = m.swarm._elbow(c.end)
			_check(close>.15,"첫 빵 %d: 동전이 새에 묻히지 않는다 (%.2fm)"%[n+1,close])
			_check(c.end.distance_to(m.player.at)<middle.distance_to(m.player.at),"첫 빵 %d: 동전이 사람 쪽에 떨어진다"%(n+1))
		await _until(func() -> bool: return m.swarm._visitors.is_empty() and m.hands.can_click(),8.)

## 먹이를 세는 동안에는 참새 같은 동물이 먹이를 선물하지 않게 한다.
func _no_gifts() -> void:
	for row: Dictionary in m.friends.rows.values():
		if row.job=="gift" and row.state!="work":
			row.due = 99.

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
		var portion := int(bait.quick)                    # 과자와 사료는 한 개를 여러 번에 나누어 던진다
		GS.stock = {bait.id:mini(4,int(bait.clicks)) if portion==1 else 1}
		GS.selected_bait = bait.id
		GS.stock_changed.emit()
		var had: int = GS.pigeons
		var seen := {"coin":-1.,"done":-1.}
		var clock := {"t":0.}
		var done := func(_ctx: Dictionary, _result: Dictionary) -> void: seen.done = clock.t
		GS.throw_resolved.connect(done)
		var many: int = GS.stock_of(bait.id)*portion
		for i in many:
			_no_gifts()
			_check(await _throw_once(),"%s: %d번째 던지기"%[bait.id,i+1])
			seen.done = -1.
			seen.coin = -1.
			clock.t = 0.
			while clock.t<6. and (seen.done<0. or GS.throw_locked or not m.hands.can_click()):
				await process_frame
				clock.t += 1./FPS
			_check(seen.done>=0.,"%s: 정산이 끝난다"%bait.id)
		GS.throw_resolved.disconnect(done)
		_check(GS.pigeons>had,bait.id+": 새가 늘었다")
		_check(GS.stock_total()==0,bait.id+": 다 던졌다")
		await _until(func() -> bool: return m.hands._throw.is_empty(),4.)
		await _seconds(.4)
		_check(not m.hands.held.is_visible_in_tree(),bait.id+": 빈손에 먹이가 남지 않는다 (오른손)")
		_check(m.hands._left_bait==null or not m.hands._left_bait.is_visible_in_tree(),bait.id+": 빈손에 먹이가 남지 않는다 (왼손)")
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
	GS.stock = {}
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
	# 뒤지기: 다시 차는 시간
	for full: bool in [false,true]:
		_spec(full)
		m.spots.reset()
		var waits := []
		for spot: Dictionary in m.spots.spots:
			if not spot.kind in m.spots.NO_COINS:
				m.spots._touch(spot)
				waits.append(spot.wait)
		_check(waits.size()>=8 and waits.min()>(6. if full else 15.) and waits.max()<(8.7 if full else 21.7),"뒤진 곳이 %.1f~%.1f초 뒤에 다시 찬다"%[waits.min(),waits.max()])
	# 다 키우고 동료도 모두 있을 때, 달리면서 쉬지 않고 던지고 불어도 돈이 새지 않는다
	for def in IncData.companions():
		GS._join(def.id)
	m._on_title_dismissed()
	m.swarm.coins.clear()
	GS.ground_value = 0
	GS.stock = {"bread_white":400}
	GS.selected_bait = "bread_white"
	GS.stock_changed.emit()
	await _seconds(1.)
	var thrown: int = GS.count("throws")
	m.press()
	m.bot_way = Vector2.UP
	for i in int(14*FPS):
		m.player.yaw += .021
		m.player.pitch = -.3
		if i%90==0:
			m.whistle()
		await process_frame
	m._holding = false
	m.bot_way = Vector2.ZERO
	_check(GS.count("throws")-thrown>=13,"누르고 있으면 달리면서도 쉬지 않고 던진다 (14초에 %d번)"%(GS.count("throws")-thrown))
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
			GS.stock = {bait.id:2}
			GS.selected_bait = bait.id
			GS.stock_changed.emit()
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
	# 돈도 먹이도 없을 때: 모든 뒤질 자리를 조준할 수 있고, 뒤지면 빵값이 모인다
	m.swarm.coins.clear()
	GS.ground_value = 0
	GS.money = 0
	GS.stock = {}
	var kinds := {}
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
		var before: int = GS.money
		var unit: float = GS.find_unit()
		_click()
		clicks += 1
		_check(GS.money>=before+unit-5. and GS.money<=before+5.*unit+5.,"%s에서 ₩%d~%d이 나온다 (₩%d)"%[spot.kind,unit,5.*unit,GS.money-before])
		kinds[spot.kind] = true
		var again: int = GS.money
		await process_frame
		_click()
		_check(GS.money==again,"%s는 바로 다시 나오지 않는다"%spot.kind)
	_check(kinds.size()==7,"벤치·쓰레기통·수풀·자판기·분수대·우체통·버스 표지판을 모두 뒤졌다 %s"%[kinds.keys()])
	_check(GS.money>=GS.bait_price("bread_white") and GS.buy_bait("bread_white") and GS.can_throw(),"뒤진 돈으로 식빵을 사서 다시 던진다 (%d곳, ₩%d)"%[clicks,GS.money])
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
	_check(jobs.size()==18 and [count.call("search"),count.call("refill"),count.call("gift"),count.call("fetch"),count.call("gather")]==[6,4,5,2,1],"일하는 동물은 열여덟이다 %s"%jobs)
	for kind: String in IncData.SEARCHES:
		for place: String in IncData.SEARCHES[kind]:
			_check(m.friends.chores.places.get(place,[]).size()>0,"뒤질 곳이 광장에 있다: "+place)
	_stand(Vector3(0,0,7.4),Vector3(0,.2,-2.))
	# 다섯 가지 일을 한꺼번에 본다
	var tally := {"start":{},"gift":{},"carried":{},"fill":{},"friend":0,"off":{},"nap":{},"found":0}
	m.friends.gifted.connect(func(id: String, _what: Dictionary) -> void: tally.gift[id] = int(tally.gift.get(id,0))+1)
	GS.tank_changed.connect(func(id: String) -> void: tally.fill[id] = int(tally.fill.get(id,0))+1)
	GS.money_changed.connect(func(_balance: int, delta: int, reason: String) -> void: tally.found += delta if reason=="find" else 0)
	m.swarm.coins.picked.connect(func(_value: int, by_friend: bool, _at: Vector3) -> void: tally.friend += int(by_friend))
	for id: String in machines:
		GS._tanks[id] = GS.tank_size(id)/2+1       # 곧 반으로 줄어든다
	var was := {}
	var since := {}                               # 일을 시작한 때
	for i in int(75*FPS):
		if i%90==0 and m.swarm.coins.items.size()<30:       # 가까운 데와 먼 데에 동전을 놓는다
			for spot: Vector3 in [Vector3(-3.4,0,3.4),Vector3(2.6,0,-3.),Vector3(-1.6,0,-9.4),Vector3(2.,0,-13.6)]:
				var at := Ground.nearest(spot+Vector3(randf_range(-1.,1.),0,randf_range(-1.,1.)),.22)
				GS.ground_value += 100
				m.swarm.coins.drop(100,at,0.,at)
		await process_frame
		for id: String in rows:
			var row: Dictionary = rows[id]
			if row.state=="work" and was.get(id,"")!="work":
				tally.start[id] = int(tally.start.get(id,0))+1
				since[id] = i
			elif row.state=="work" and i-int(since.get(id,i))>35*FPS:
				tally.nap[id] = row.task.get("step","?")
			was[id] = row.state
			if not row.bag.is_empty():
				tally.carried[id] = maxi(int(tally.carried.get(id,0)),row.bag.size())
			var p: Vector3 = row.actor.position
			if row.state!="peek" and not row.actor.flying() and p.y<1.2 and not Ground.open(p.x,p.z):
				tally.off[id] = int(tally.off.get(id,0))+1
	for id: String in jobs:
		_check(int(tally.start.get(id,0))>=(1 if jobs[id]!="search" else 4),"%s(%s)가 일을 한다 (75초에 %d번)"%[id,jobs[id],int(tally.start.get(id,0))])
	_check(tally.nap.is_empty(),"한 가지 일에 오래 붙잡혀 있지 않는다 %s"%tally.nap)
	_check(tally.off.values().all(func(n: int) -> bool: return n<FPS*1.5),"다닐 수 있는 곳에만 있다 %s"%tally.off)
	_check(tally.found>0,"뒤지는 동물 여섯이 동전을 찾아 온다 (₩%d)"%tally.found)
	_check(tally.gift.size()==5,"선물하는 다섯이 모두 선물을 준다 %s"%tally.gift)
	_check(tally.fill.size()==4 and machines.all(func(id: String) -> bool: return GS.tank_of(id)>GS.tank_size(id)*.4),"빵통 넷이 반으로 줄면 채워 준다 %s"%tally.fill)
	_check(tally.friend>=12 and int(tally.carried.get("cat",0))>=2 and int(tally.carried.get("dog",0))>=2,"고양이와 황구가 동전을 몇 개씩 이고 온다 (%d개, %s)"%[tally.friend,tally.carried])
	_check(tally.carried.values().max()<=8,"한 번에 여덟 개까지만 인다")
	_check(_on_ground_value()==GS.ground_value,"동물이 나르는 동안에도 셈이 맞다 (₩%d / ₩%d)"%[_on_ground_value(),GS.ground_value])
	# 래서판다: 흩어진 동전이 한가운데에 가지런히 모인다
	GS.dispensers = {}                            # 그사이 새 동전이 떨어지지 않게 나머지는 모두 쉰다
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
	# 이어하기: 나르던 동전도 바닥에 남는다
	await _until(func() -> bool: return rows.cat.bag.size()+rows.dog.bag.size()>=1,20.)
	var value: int = GS.ground_value
	m._on_title_dismissed()
	await _seconds(2.)
	_check(GS.ground_value==_on_ground_value() and _on_ground_value()>=mini(value,100),"일하던 도중에 이어해도 돈이 그대로다 (₩%d → ₩%d)"%[value,_on_ground_value()])
	var lost: Array = m.friends.rows.values().filter(func(row: Dictionary) -> bool: return row.state=="stay" and row.job!="fetch" and row.actor.position.distance_to(row.home)>2.6)
	_check(jobs.keys().all(func(id: String) -> bool: return m.friends.rows.has(id)) and lost.is_empty(),"저마다 제자리에서 다시 시작한다 %s"%[lost.map(func(row: Dictionary) -> String: return "%s %.1f"%[row.id,row.actor.position.distance_to(row.home)])])

# ---------------------------------------------------------------------------
# 손 도구 7종: 표의 숫자대로 나가고, 손과 도구가 제때 보이고, 먹이를 잃지 않는다
# ---------------------------------------------------------------------------
func _part_tools() -> void:
	await _open(func() -> void:
		_flock(60_000)
		GS.stage = 8
		GS.money = 2_000_000_000_000)
	m.looks.stage = 8
	var given := {"n":0}               # 그사이 동물이 선물한 먹이
	m.friends.gifted.connect(func(_id: String, what: Dictionary) -> void: given.n += int(what.get("n",0)))
	var own := func() -> int: return GS.stock_total()-given.n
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
	# 폰에서 사면, 닫고 나서 이름과 쓰는 법을 한 줄로 알린다
	_stand(Vector3(0,0,7.4),Vector3(0,.4,0))
	GS.stock = {"bread_soboro":900}
	GS.selected_bait = "bread_soboro"
	GS.stock_changed.emit()
	m.hud.open_phone()
	_check(GS.buy_tool(list[0].id),"폰을 보며 첫 도구를 산다")
	await _seconds(.5)
	_check(t.id==list[0].id and not t.hold.visible and not hands.rig.visible and not hands.left_rig.visible,"폰을 보는 동안에는 손도 도구도 안 보인다")
	_check(t._loaves.all(func(loaf: Node3D) -> bool: return not loaf.visible),"도구에 담긴 먹이도 안 보인다")
	m.hud.close_phone()
	_check(await _until(func() -> bool: return m.hud._banner.visible,2.)>=0.,"폰을 닫으면 알림이 뜬다")
	var words: String = m.hud._banner.find_children("*","Label",true,false).reduce(func(a: String, b: Label) -> String: return a+b.text+"|","")
	_check(list[0].name in words and t.TIPS[list[0].id] in words,"무엇을 샀고 어떻게 쓰는지 알려 준다 (%s)"%words)
	await _seconds(.5)
	_check(t.hold.visible and hands.rig.visible,"폰을 닫으면 도구를 들고 있다")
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
		var stock: int = own.call()
		var pieces := [0,0,0]              # 정산하는 먹이, 닿을 수 없는 자리에 떨어진 먹이, 보이기만 하는 조각
		_check(await _throw_once(),id+": 눌러서 쏜다")
		await _until(func() -> bool:
			for fb: Dictionary in m.swarm._flying:
				if is_same(fb.ctx,got.ctx) and not fb.has("tested"):
					fb.tested = true
					pieces[2 if fb.has("cosmetic") else 0] += 1
					pieces[1] += int(not Ground.open(fb.end.x,fb.end.z))
			return false,3.35 if id=="tool_08_orbital" else 2.4)
		_check(own.call()==stock-1,id+": 먹이를 한 개만 쓴다")
		_check(got.shots==1 and got.birds>0,"%s: 한 번에 한 번만 정산한다 (%d번, %d마리)"%[id,got.shots,got.birds])
		var flew: int = pieces[0]+(pieces[2] if tool.mode=="hold_minigun" else 0)     # 송풍기는 한 조각이 정산하고 나머지가 뒤따라 나간다
		_check((flew>=int(got.ctx.pieces) if tool.mode=="hold_minigun" else flew==int(got.ctx.pieces)) and got.ctx.pieces>=tool.pieces,"%s: 표에 적힌 만큼 나간다 (%d / %d조각)"%[id,flew,got.ctx.pieces])
		_check(pieces[1]==0,"%s: 다닐 수 있는 바닥에만 떨어진다 (%d개가 벗어남)"%[id,pieces[1]])
		_check(not GS.throw_locked and hands.can_click(),id+": 다시 쏠 수 있다")
		# 누르고 있으면 정해진 빠르기로 이어서 나간다
		for snap in [0,8]:
			GS.upgrades["upg_bait_rate"] = snap
			await _seconds(.3)
			stock = own.call()
			m._holding = true
			await _seconds(4.)
			m._holding = false
			m._wanted = 0.
			var want: float = 4.*GS.throw_speed()/t.BEAT
			_check(absf(stock-own.call()-want)<=1.05,"%s: 손목 스냅 %d단계에서 4초에 %.1f번 (%d번)"%[id,snap,want,stock-own.call()])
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
	# 먹이가 떨어지면 도구가 비고, 다시 사면 채워진다
	GS.stock = {"bread_soboro":1}
	GS.stock_changed.emit()
	await _throw_once()
	await _seconds(2.)
	_check(GS.stock_total()==0 and t.hold.visible and not t._loaves[0].visible,"먹이가 떨어지면 빈 도구만 들고 있다")
	GS.stock = {"feed_cheese":2}
	GS.selected_bait = "feed_cheese"
	GS.stock_changed.emit()
	await _seconds(.2)
	_check(t._loaves[0].visible and t._food=="feed_cheese","먹이를 사면 그 먹이가 담긴다")
	# 던지는 도중에 바꿔 쥐어도 먹이를 잃지 않고 손이 묶이지 않는다
	for pair: Array in [["tool_02_basket","tool_01_hand"],["tool_01_hand","tool_04_racket"]]:
		GS.equip_tool(pair[0])
		await _seconds(.8)
		GS.stock = {"bread_soboro":2}
		GS.selected_bait = "bread_soboro"
		GS.stock_changed.emit()
		await _seconds(.4)
		got.shots = 0
		await _throw_once()
		await _seconds(.05)
		GS.equip_tool(pair[1])
		_check(await _until(func() -> bool: return got.shots==1,4.)>=0.,"%s로 던지다 바꿔도 새가 온다"%pair[0])
		_check(await _until(func() -> bool: return hands.can_click() and t.id==("" if pair[1]=="tool_01_hand" else pair[1]),2.)>=0.,"곧바로 %s(으)로 바꿔 쥔다"%pair[1])
	_check(not hands.held.visible,"도구를 쥐면 맨손에 들던 먹이는 안 보인다")
	GS.equip_tool("tool_01_hand")
	GS.stock = {"feed_cheese":2}
	GS.selected_bait = "feed_cheese"
	GS.stock_changed.emit()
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
	GS.stock = {"bread_soboro":900}
	GS.selected_bait = "bread_soboro"
	GS.stock_changed.emit()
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
	# 호출기: 투명 덮개를 닫아 두었다가 딸깍 열고, 누르고, 쉬면 닫는다
	var lid := func() -> Array: return [rad_to_deg((t.model.get_node("Move") as Node3D).rotation.x),_shape_of(t.model,"Press")]
	GS.equip_tool("tool_08_orbital")
	await _seconds(1.)
	_check(absf(lid.call()[0]-t.LID_SHUT)<.5,"호출기: 덮개를 닫은 채 든다 (%.0f도)"%lid.call()[0])
	var phases := {"beam":false,"fall":false,"hit":false}
	rows = await _film("tool_08_orbital",3.4,func() -> Array:
		for node in t.get_children():
			if node.get_script()==t.Strike:
				if absf(t._since-1.2)<.02:
					phases.beam = node._beam.visible and not node._loaf.visible
				if absf(t._since-2.)<.02:
					phases.fall = node._loaf.visible and not node._hit
				if absf(t._since-2.5)<.02:
					phases.hit = node._hit and node._coins.is_inside_tree()
		return lid.call())
	_check(phases.beam and phases.fall and phases.hit,"호출기: 조준 → 낙하 → 착탄 후 동전 분수 %s"%[phases])
	_check(between.call(rows,.32,.47).all(func(v: Array) -> bool: return v[0]<t.LID_OPEN+12.),"호출기: 누르기 전에 덮개가 열린다 %s"%[between.call(rows,.32,.47)])
	_check(between.call(rows,.60,.72).all(func(v: Array) -> bool: return v[1]>.9 and v[0]<t.LID_OPEN+12.),"호출기: 열린 덮개 아래로 단추를 누른다")
	_check(absf(rows[-1][1][0]-t.LID_SHUT)<.5 and between.call(rows,1.2,1.5).all(func(v: Array) -> bool: return v[0]<t.LID_OPEN+5.),"호출기: 쉬면 덮개가 도로 닫힌다 (%.0f도)"%rows[-1][1][0])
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
	var pace := [[],[]]            # 여느 비둘기와 황금 제왕이 거니는 빠르기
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
			elif flock._st[k]==flock.B.WANDER and _at_ease(flock,k):
				(pace[int(flock._tier[k]==flock.EMPEROR)] as Array).append(Vector2(flock._vel[k].x,flock._vel[k].z).length())
	_check(low>.81 and low<.86,"뛰었다 내려앉은 새가 납작해진다 (%.2f)"%low)
	_check(nods>30 and pecks>10 and turned[0]<-.2 and turned[1]>.2,"서 있을 때 까딱이고, 두리번거리고, 바닥을 쫀다 (%d, %d, %s)"%[nods,pecks,turned])
	for list: Array in pace:
		list.sort()
	var usual: float = pace[0][pace[0].size()*3/4] if pace[0].size()>50 else 0.
	var proud: float = pace[1][pace[1].size()*3/4] if pace[1].size()>50 else 9.
	_check(proud<usual*.75 and proud>.1,"황금 제왕은 거만하게 천천히 걷는다 (%.2f, 여느 비둘기 %.2fm/초)"%[proud,usual])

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
	# 사는 동안에는 폰을 보고 있다. 닫으면 떨어진다.
	var fired := {}
	var settled := {}
	var born := {}                    # 살포기마다 쏘고 나서 정산될 때까지 걸린 가장 긴 시간
	GS.dispenser_fired.connect(func(id: String, _n: int) -> void:
		if f.rows.has(id) and f.rows[id].state=="work" and not f.resting:
			fired[id] = int(fired.get(id,0))+1)
	GS.throw_resolved.connect(func(ctx: Dictionary, r: Dictionary) -> void:
		settled[ctx.helper] = int(settled.get(ctx.helper,0))+1
		born[ctx.helper] = int(born.get(ctx.helper,0))+int(r.birds))
	_stand(Vector3(0,0,7.4),Vector3(0,1.,0))
	m.hud.open_phone()
	_check(GS.buy_dispenser(ids[0]),"폰을 보며 첫 살포기를 산다")
	await _seconds(1.)
	_check(f.rows.is_empty(),"폰을 보는 동안에는 떨어지지 않는다")
	m.hud.close_phone()
	_check(await _until(func() -> bool: return f.rows.has(ids[0]) and f.rows[ids[0]].state=="work",2.)>=0.,"폰을 닫으면 자리에 내려앉는다")
	var first: Vector3 = slots[ids[0]].at
	_check(not Ground.open(first.x,first.z),"선 자리는 지나갈 수 없다")
	_check(m.hud._banner.visible and IncData.get_dispenser(ids[0]).name in m.hud._banner_queue.reduce(func(a: String, b: Array) -> String: return a+b[0],m.hud._banner.find_children("*","Label",true,false).reduce(func(a: String, b: Label) -> String: return a+b.text,"")),
		"무엇이 왔는지 한 줄로 알린다")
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
	# 움직임과 뿌리기
	_stand(Vector3(0,0,7.4),Vector3(0,1.,0))
	await _seconds(2.6)
	for id: String in ids:
		GS.fill_tank(id)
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
		var drawer: Array = f.rows[ids[2]].shapes.Open
		seen.open[0] = minf(seen.open[0],drawer[0].get_blend_shape_value(drawer[1]))
		seen.open[1] = maxf(seen.open[1],drawer[0].get_blend_shape_value(drawer[1]))
		for k in 2:
			var barrel: Array = f.rows[ids[3]].shapes[["KickL","KickR"][k]]
			seen.kick[k] = maxf(seen.kick[k],barrel[0].get_blend_shape_value(barrel[1]))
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
	_check(seen.kick[0]>.6 and seen.kick[1]>.6,"포신이 번갈아 밀린다 %s"%[seen.kick])
	_check(seen.back>.04 and seen.back<.1,"쏠 때마다 포탑의 윗몸이 뒤로 밀린다 (%.3fm)"%seen.back)
	_check(seen.quick<f.SCAN*1.05,"포탑은 천천히 돈다 (%.2frad/초)"%seen.quick)
	_check(seen.pieces>60 and seen.off==0,"먹이는 다닐 수 있는 바닥에만 떨어진다 (%d개 가운데 %d개)"%[seen.pieces,seen.off])
	_check(seen.left==0,"먹이가 살포기에서 나온다")
	_check(seen.near>1.,"사람 발밑에는 떨어지지 않는다 (%.2fm)"%seen.near)
	for id: String in ids:
		var every: float = IncData.get_dispenser(id).every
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
		_check(int(fired[id])>=int(10./IncData.get_dispenser(id).every) and absi(int(fired[id])-int(settled[id]))<=2,"%s: 느린 화면에서도 거르지 않는다 (%d/%d)"%[id,int(settled[id]),int(fired[id])])
	# 빵통: 다 쓰면 멈추고 말풍선이 뜬다. 가까이 가서 눌러 채운다. 돈도 먹이도 들지 않는다
	var dry: String = ids[2]                   # 배급기를 채워 줄 다람쥐는 아직 오지 않았다
	var booth: Dictionary = f.rows[dry]
	_check(not GS.has_companion("chipmunk") and not booth.cry.visible,"빵이 있으면 말풍선이 없다")
	GS._tanks[dry] = 1
	GS._auto_wait[dry] = .1
	_stand(Ground.nearest(slots[dry].at+Vector3(1.2,0,1.9),.32),slots[dry].at+Vector3.UP*.8)
	await _seconds(1.8)
	_check(GS.tank_of(dry)==0 and booth.cry.visible and booth.tired>.5,"빵통이 비면 축 처지고 알려 준다")
	fired.clear()
	await _seconds(6.)
	_check(not fired.has(dry) and fired.size()>=2,"빈 살포기만 쉰다 %s"%fired)
	_stand(Ground.nearest(slots[dry].at+Vector3(1.2,0,1.9),.32),slots[dry].at+Vector3.UP*.8)
	await process_frame
	await process_frame
	_check(m._aim.get("label","")=="빵통 채우기","다가가면 채울 수 있다 (%s)"%m._aim.get("label",""))
	var purse: int = GS.money
	var food: int = GS.stock_total()
	_click()
	_click()                                   # 두 번 눌러도 한 번만 채운다
	_check(booth.meals.size()==3,"빵 세 조각이 날아간다")
	_check(await _until(func() -> bool: return GS.tank_of(dry)>=GS.tank_size(dry)-1,2.)>=0. and GS.money>=purse and GS.stock_total()==food,"누르면 공짜로 가득 찬다 (%d / %d)"%[GS.tank_of(dry),GS.tank_size(dry)])
	fired.clear()
	await _seconds(6.)
	_check(fired.has(dry) and not booth.cry.visible and booth.tired<.01,"다시 뿌린다")
	var plain: int = GS.tank_size(dry)
	GS._join("hedgehog")
	_check(GS.tank_size(dry)==plain*2,"고슴도치가 오면 빵통이 두 배다 (%d → %d)"%[plain,GS.tank_size(dry)])
	GS.companions.erase("hedgehog")
	# 키우면 커진다
	var small: float = f.rows[ids[0]].root.scale.x
	for k in 9:
		GS.buy_dispenser(ids[0])
	_check(GS.dispenser_maxed(ids[0]) and not GS.buy_dispenser(ids[0]),"열 단계까지 키운다")
	await _seconds(1.2)
	_check(f.rows[ids[0]].root.scale.x>small*1.1 and f.rows.size()==4,"키울수록 몸집이 커진다 (%.2f → %.2f)"%[small,f.rows[ids[0]].root.scale.x])
	# 메뉴를 열면 멈춘다
	GS.paused = true
	var held: float = f.rows[ids[0]].turn
	fired.clear()
	await _seconds(3.)
	_check(is_equal_approx(held,f.rows[ids[0]].turn) and fired.is_empty(),"멈춤 화면에서는 쉰다")
	GS.paused = false
	# 이어하기: 말없이 제자리에 있다
	m._on_title_dismissed()
	_check(f.rows.size()==4 and f.rows.values().all(func(row: Dictionary) -> bool: return row.state=="work" and row.model.position.is_zero_approx()),"이어하면 처음부터 서 있다")
	for id: String in ids:
		_check(not Ground.open(slots[id].at.x,slots[id].at.z),id+": 이어해도 지나갈 수 없다")
		_check(is_equal_approx(f.rows[id].root.scale.x,f.size_at(GS.dispenser_level(id))),id+": 키운 만큼 크다")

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
# 하늘과 색: 마릿수의 날씨, 휘파람 피버의 팝아트와 무지개, 10억 뒤의 축제
# ---------------------------------------------------------------------------
func _part_sky() -> void:
	await _open(func() -> void: GS.ending_seen = false)
	var sky: Node3D = m.sky
	var env: Environment = sky.environment
	_check(env.adjustment_enabled and not sky.clear,"광장에 들어오면 마릿수의 날씨가 된다")
	for row: Array in [[0,.68,.85,"흐림"],[600,.68,.85,"흐림"],[50_000,.85,1.,"구름 사이로 갬"],[7_000_000,1.02,1.12,"맑음"]]:
		GS.pigeons = row[0]
		sky.snap()
		_check(absf(env.adjustment_saturation-row[1])<.005 and absf(sky.sun.light_energy-row[2])<.005,
			"%d마리는 %s: 채도 %.2f, 햇빛 %.2f (%.2f, %.2f)"%[row[0],row[3],row[1],row[2],env.adjustment_saturation,sky.sun.light_energy])
		_check(is_equal_approx(env.adjustment_contrast,1.) and not sky._rainbow.visible and not sky._dots.visible,"여느 때에는 무지개도 망점도 없다")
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
		_check(top.y/-top.z>roof.y/-roof.z+.05,"z %.0f에서도 무지개가 구청 지붕 위로 보인다"%z)
	_check(await _until(func() -> bool: return GS.fever_left<=0.,3.)>=0.,"피버가 끝난다")
	await process_frame
	_check(m.hud.goal._fever_left<=0.,"피버 표시도 함께 사라진다")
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
	GS.pigeons = IncData.GOAL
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
	m._on_title_dismissed()
	await _seconds(1.)
	_check(m.friends.rows.size()==all,"다시 불러와도 그대로 있다")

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
	m._on_title_dismissed()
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
	var gauge: Control = m.hud.whistle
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
	return "%s %s %.4f %.4f %.4f %s %s %.4f"%[GS.pigeons,GS.money,GS.play_seconds,GS.whistle_cooldown_remaining,birds,m.player.at,GS.count("throws"),m._clock]

func _part_toast() -> void:
	await _open(func() -> void: _flock(15))
	var toast: Control = m.hud.toast
	var meet := func(id: String) -> bool:
		GS._welcome(id)
		return await _until(func() -> bool: return toast.holding() and toast.row.id==id,8.)>=0.
	# 걸으면서 던지던 중에 온다
	m.whistle()
	m.press()
	m.bot_way = Vector2.LEFT
	await _seconds(.4)
	GS.add_pigeons(10)
	_check(GS.has_companion("sparrow") and await _until(func() -> bool: return toast.holding(),.2)>=0.,"스무 마리가 모이면 참새를 바로 소개한다")
	_check(toast.row.id=="sparrow" and toast.row.count==" (1 / 28)" and toast.row.photo!=null and not toast.row.rare,"참새의 카드 %s"%toast.row)
	_check(GS.paused and not m.can_act() and m.hud.blocking(),"소개하는 동안 광장이 멈춘다")
	await process_frame
	var frozen := _still_life()
	for button in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_WHEEL_DOWN]:
		_mouse(true,button)
	_key(KEY_2)
	_key(KEY_SPACE)
	_key(KEY_TAB)
	await _seconds(.35)
	_check(toast.holding() and _still_life()==frozen and not m.hud.phone_open,"0.5초 안에 마구 눌러도 닫히지 않고, 아무것도 움직이지 않는다\n  %s\n  %s"%[frozen,_still_life()])
	_check(m._holding,"던지려고 누르고 있던 손은 그대로다")
	_mouse(false)
	_check(not m._holding,"소개하는 동안 손을 떼면 던지기를 멈춘다")
	var box: Rect2 = toast.card.get_global_rect()
	var screen := root.get_visible_rect().size
	_check(absf(box.get_center().x-screen.x*.5)<2. and absf(box.get_center().y-screen.y*.5)<24. and box.size.x>screen.x*.5,"화면 한가운데에 크게 뜬다 %s"%box)
	await _seconds(.2)
	var throws: int = GS.count("throws")
	_mouse(true)
	_check(not toast.holding() and not GS.paused and m.can_act(),"그다음부터는 클릭하면 바로 닫히고 광장이 다시 움직인다")
	_mouse(false)
	await _seconds(.5)
	m.bot_way = Vector2.ZERO
	_check(GS.count("throws")==throws and not toast.visible and _still_life()!=frozen,"닫는 클릭으로 먹이를 던지지 않는다 (%d번 → %d번)"%[throws,GS.count("throws")])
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
	var aloft: int = m.swarm._flying.size()
	took = await _until(func() -> bool: return not toast.holding() or GS.pigeons!=had,9.)
	_check(aloft>0 and absf(took-6.)<.2 and GS.pigeons==had and m.swarm._flying.size()==aloft and GS._pending.size()==1,"둘을 이어서 소개하는 동안 날아가던 먹이도 멈춰 있다 (%.2f초, %d마리 → %d마리)"%[took,had,GS.pigeons])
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
	# 글: 이름 · 한마디 · 하는 일이 칸 안에 읽을 만한 크기로 들어가고, 글꼴에 없는 글자가 없다
	var small := []
	var missing := []
	for def in IncData.companions()+IncData.tiers():
		var does: String = toast.DOES.get(def.get("kind",""),"비둘기 종류 8 / 8") if def.has("kind") else "비둘기 종류 8 / 8"
		if def.has("kind") and not toast.DOES.has(def.kind):
			missing.append([def.name,"하는 일",def.kind])
		var sizes := [toast._fit(toast.NAME,def.name,38,toast.NAME_WIDE),toast._fit(toast.TEXT,def.quip,20,toast.TEXT_WIDE),toast._fit(toast.HEAD,does,18,toast.TEXT_WIDE-28.)]
		if sizes[0]<30 or sizes[1]<16 or sizes[2]<17:
			small.append([def.name,sizes])
		for pair: Array in [[toast.NAME,def.name],[toast.TEXT,def.quip],[toast.HEAD,does]]:
			for letter: String in pair[1]:
				if letter!=" " and not (pair[0] as Font).has_char(letter.unicode_at(0)):
					missing.append([def.name,letter])
	_check(small.is_empty(),"이름과 한마디, 하는 일이 읽을 만한 크기로 들어간다 %s"%[small])
	_check(missing.is_empty(),"하는 일이 모두 적혀 있고 글꼴에 없는 글자가 없다 %s"%[missing])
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
	# 소개하는 동안 Tab을 누르면 그 동물의 도감이 열린다
	await _until(func() -> bool: return m._party.is_empty() and m.hud._banner_queue.is_empty(),20.)
	_check(await meet.call("fox") and toast.row.rare,"여우는 희귀한 손님이다")
	await _seconds(.55)
	_key(KEY_TAB)
	await process_frame
	_check(m.hud.phone_open and m.hud.market.tab=="dex" and m.hud.market.pick.friend=="fox" and not toast.visible and not GS.paused,"Tab을 누르면 여우의 도감이 바로 열린다")
	await _seconds(.5)
	_check(m.hud.market._about_card.name.text=="여우","펼친 칸은 여우다 (%s)"%m.hud.market._about_card.name.text)
	# 폰을 보는 동안 온 동물은 폰을 닫은 뒤에 소개한다
	GS._welcome("otter")
	await _seconds(1.2)
	_check(not toast.visible and toast.waiting()==1 and not GS.paused,"폰을 보는 동안은 기다린다")
	_key(KEY_TAB)
	_check(await _until(func() -> bool: return toast.holding() and toast.row.id=="otter",2.)>=0.,"닫으면 소개한다")
	# 막 소개하려던 참에 단계 카드가 나오면 자리를 비켜 준다
	GS._welcome("penguin")
	m.hud.milestone(3)
	_check(not toast.visible and not GS.paused,"단계 카드가 먼저다")
	shown = await _watch_toasts(30.,func() -> bool: return toast.waiting()==0 and not toast.visible)
	_check(shown==["otter","penguin"],"카드가 물러난 뒤 이어서 소개한다 %s"%[shown])
	# 새로 시작하면 남은 소개를 지우고 광장은 움직인다
	GS._welcome("dog")
	await _until(func() -> bool: return toast.holding(),8.)
	GS._welcome("raccoon")
	GS.title_dismissed.emit()
	_check(toast.waiting()==0 and not toast.visible and not GS.paused,"다시 불러오면 지난 소개는 없고 광장이 멈춰 있지 않다")
	await _seconds(.5)
	_check(not toast.visible and not GS.paused and m.can_act(),"그대로 놀 수 있다")
	# 10억에 닿으면, 소개할 손님이 남아 있어도 엔딩이 먼저다
	GS.add_pigeons(IncData.GOAL-GS.pigeons)
	_check(toast.waiting()>=10 and await _until(func() -> bool: return m.ending!=null,1.)>=0. and not GS.paused,"남은 소개 %d장이 엔딩을 막지 않는다"%toast.waiting())
	await _until(func() -> bool: return m.ending._t>=1.,3.)
	_check(not toast.visible and not GS.paused,"엔딩을 보는 동안에는 소개하지 않는다")
	m.ending.skip()
	m.ending.leave()
	await _until(func() -> bool: return m.ending==null and m.can_act(),6.)
	_check(await _until(func() -> bool: return toast.holding(),20.)>=0.,"엔딩을 본 뒤에 이어서 소개한다")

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
	_check(m.looks.mayor!=null and m.looks.made.has("statue"),"구청장과 동상이 있다")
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
	var statue: Vector3 = m.looks.STATUE
	_stand(Ground.nearest(statue+Vector3(0,0,2.2),.32),statue+Vector3.UP*2.2)
	await process_frame
	await process_frame
	_check(m._aim.get("label","")=="동상 쓰다듬기","동상을 쓰다듬을 수 있다 (%s)"%m._aim.get("label",""))
	_click()
	await _seconds(1.5)
	# 눈높이에 있는 것: 황금 동상의 꼬리 (받침보다 뒤로 나온다)
	var gold: MeshInstance3D = m.looks.made.statue.find_children("Statue","MeshInstance3D",true,false)[0]
	var tail: float = statue.z-(gold.global_transform*gold.get_aabb()).position.z
	var stop: float = await _charge(statue,Vector3(-.2,0,-3.4))
	_check(tail>1.5 and stop>tail+.1 and stop<tail+.8,"동상 꼬리 밑으로 눈이 들어가지 않는다 (꼬리 %.2fm, 멈춘 곳 %.2fm)"%[tail,stop])
	# 단계마다 저장을 불러와도 같은 모습
	for stage in range(0,9):
		_flock(0 if stage==0 else IncData.MILESTONES[stage-1].at)
		m._on_title_dismissed()
		await _seconds(.4)
		_check(m.looks.stage==stage and m._party.is_empty(),"%d단계 저장을 불러온다"%stage)
		_check((m.looks.mayor!=null)==(stage>=8),"%d단계 구청장"%stage)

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
		GS.money = 90_000_000_000_000
		GS.upgrades.upg_bait_bag_bonus = 10        # 모든 먹이를 담을 수 있게
		for id in ["rat","hamster","cat","sparrow","crow"]:
			GS._join(id))
	_key(KEY_TAB)
	await _seconds(.6)
	_check(m.hud.phone_open and not m.can_act(),"Tab으로 폰을 열면 광장 조작이 멈춘다")
	var market: Control = m.hud.market
	_check(market.TABS.map(func(t: Dictionary) -> String: return t.label)==["먹이 마트","장비 거래","구구도감","동네생활","내 스펙"],"탭이 다섯이다")
	_check(market.tab=="mart","처음 꺼내면 먹이 마트가 보인다")
	var bought := 0
	for stage in [3,8]:
		GS.stage = stage
		m.looks.stage = stage
		market._mark()
		for t: Dictionary in market.TABS:
			for c: Array in t.chips:
				market.show_tab(t.id,c[0])
				await _seconds(.1)
				_check(market.cards.size()>0 or t.id in ["dex","comm"],"%s·%s에 카드가 있다"%[t.id,c[0]])
				_check(market._list.size.x<=market._scroll.size.x+.5,"%s·%s의 카드가 화면보다 넓지 않다 (%.0f)"%[t.id,c[0],market._list.size.x])
				_check(market.cells.size()=={"friend":28,"color":8}.get(c[0],0),"%s·%s의 도감 %d칸"%[t.id,c[0],market.cells.size()])
				for id: String in market.cells:
					var title: String = market._entry(c[0],id).name
					_check(market._fit(title,market.cells[id].size.x-8.)>=10,"도감 칸에 이름이 읽을 만한 크기로 들어간다: "+title)
				for id: String in market.cards.keys():
					if not market.cards.has(id):
						continue
					var button: Button = market.cards[id].button
					var words: String = market.cards[id].text.text
					_check(words!="" and not words.contains("%d") and not words.contains("%s"),id+": 글에 빈칸이 없다 "+words)
					if button.disabled or not button.visible:
						continue
					var purse: int = GS.money
					_press(button)
					await process_frame
					if GS.money<purse:
						bought += 1
	_check(bought>=40,"살 수 있는 것을 모두 샀다 (%d가지)"%bought)
	await _phone_gear(market)
	await _phone_spec(market)
	await _phone_bag(market)
	await _phone_dots(market)
	# 도감: 온 친구는 이름과 좋은 점, 아직이면 ???와 조건
	for which: String in ["friend","color"]:
		market.show_tab("dex",which)
		await process_frame
		var odd := []
		for id: String in market.cells.keys():
			_press(market.cells[id])
			await process_frame
			await process_frame
			var here: bool = GS.has_companion(id) if which=="friend" else GS.pigeons>=market._tier(id).at
			var about: Dictionary = market._about_card
			if market.pick[which]!=id or (about.name.text=="???")==here or about.line.text=="" or about.bar.visible==here:
				odd.append(id)
		_check(odd.is_empty(),"도감의 %s 칸을 누르면 설명이 바뀐다 %s"%[which,odd])
	# 산타 스킨: 십만 마리 전에는 조건만, 모이면 폰에서 씌우고 벗긴다
	market.show_tab("dex","skin")
	await process_frame
	_check(market.cards.santa.button.disabled and market.cards.santa.text.text.replace("\u2060","").contains("10만"),"스킨은 십만 마리가 모이면 열린다고 알려 준다 (%s)"%market.cards.santa.text.text)
	GS.pigeons = 100_000
	market._mark()
	await _seconds(.1)
	for on: bool in [true,false]:
		_press(market.cards.santa.button)
		await _seconds(.1)
		_check(GS.skin_on("santa")==on and market.cards.santa.face==("벗기기" if on else "씌우기"),"스킨을 %s"%("씌운다" if on else "벗긴다"))
	_check(GS.stock_list().size()>=15,"먹이를 골고루 샀다 (%d종)"%GS.stock_list().size())
	# 누르고 있으면 이어서 산다
	GS.stock = {"bread_white":10,"bread_soboro":5}
	market.show_tab("mart","food")
	await process_frame
	var white: Button = market.cards.bread_white.button
	var had: int = GS.stock_of("bread_white")
	white.button_down.emit()
	await _seconds(2.)
	white.button_up.emit()
	_check(GS.stock_of("bread_white")>=had+80,"누르고 있으면 연달아 산다 (+%d번)"%(GS.stock_of("bread_white")-had))
	var held: int = GS.stock_of("bread_white")
	await _seconds(.6)
	_check(GS.stock_of("bread_white")==held,"손을 떼면 멈춘다")
	market.show_tab("dex","friend")
	market._fresh["cat"] = "friend"
	_key(KEY_TAB)
	await _seconds(.5)
	_check(not m.hud.phone_open and m.can_act() and not m.hud.phone.visible,"닫으면 바로 광장이다")
	_check(market._fresh.is_empty(),"도감을 펼친 채 닫아도 본 것으로 친다")
	market._mark()
	await _seconds(.2)
	_check(market._dirty,"닫아 둔 폰은 뒤에서 다시 그리지 않는다")
	_key(KEY_TAB)
	var drawn := await _until(func() -> bool: return m.hud.phone_open and not market._dirty,.5)
	_check(drawn>=0. and market.tab=="dex","다시 꺼내면 보던 화면이 새로 그려진다")
	_key(KEY_TAB)
	await _seconds(.5)
	_key(KEY_ESCAPE)
	await process_frame
	_check(m.hud.menu_open() and GS.paused,"Esc로 메뉴를 열면 멈춘다")
	_key(KEY_ESCAPE)
	await process_frame
	_check(not m.hud.menu_open() and not GS.paused,"다시 누르면 이어진다")
	# 숫자와 휠로 먹이 고르기
	_key(KEY_2)
	await process_frame
	_check(GS.selected_bait==GS.stock_list()[1],"숫자 글쇠로 먹이를 고른다")
	_check(await _throw_once(),"고른 먹이를 던진다")

func _press(button: Button) -> void:
	button.button_down.emit()
	button.button_up.emit()
	button.pressed.emit()

## 장비 거래: 도구는 산 것을 언제든 다시 들고, 살포기는 단계마다 적힌 만큼 더 데려온다.
func _phone_gear(market: Control) -> void:
	_check(GS.tools.size()==7 and GS.dispensers.size()==4,"손 도구 일곱과 살포기 넷을 모두 샀다 (%d, %d)"%[GS.tools.size(),GS.dispensers.size()])
	market.show_tab("home","hand")
	await _frames(3)
	_check(market.cards.size()==8 and market.cards.values().all(func(c: Dictionary) -> bool: return c.photo.texture!=null),"손 도구 여덟에 모두 그림이 있다")
	var purse: int = GS.money
	for tool in IncData.tools():
		GS.equip_tool("tool_01_hand" if tool.tier>1 else "tool_02_basket")
		market.refresh()
		var card: Dictionary = market.cards[tool.id]
		_check(card.face=="들기" and card.big.text=="들기" and not card.button.disabled,"%s: 산 도구는 들기 단추가 있다"%tool.name)
		_press(card.button)
		market.refresh()
		_check(GS.equipped_tool_id==tool.id and card.face=="사용 중" and card.button.disabled,"%s: 누르면 바로 든다"%tool.name)
		market.show_tab("home","hand")
		await _frames(3)
		var at: float = market.cards[tool.id].root.position.y-market._scroll.scroll_vertical
		_check(at>=-1. and at+market.cards[tool.id].root.size.y<=market._scroll.size.y+1.,"%s: 탭을 열면 지금 든 도구가 보인다 (%.0f)"%[tool.name,at])
	_check(GS.money>=purse,"산 도구를 다시 드는 데는 돈이 들지 않는다")
	# 살포기: 카드의 "→" 뒤에 적힌 수가 키운 뒤의 수다. 능력을 다 키워 수가 커져도 카드가 넘치지 않는다
	var keep: Dictionary = GS.upgrades
	GS.upgrades = {}
	for up in IncData.upgrades():
		GS.upgrades[up.id] = up.max
	market.show_tab("home","auto")
	await _frames(3)
	_check(market.cards.size()==4,"자동 살포기 넷")
	for machine in IncData.dispensers():
		var card: Dictionary = market.cards[machine.id]
		var lies := []
		var plain := func(words: String) -> String: return words.trim_prefix("→ ").trim_suffix("마리").strip_edges()
		while not GS.dispenser_maxed(machine.id):
			var promise: String = plain.call(card.next.text)
			var price: int = GS.dispenser_price(machine.id)
			var had: int = GS.money
			_press(card.button)
			market.refresh()
			if had-GS.money!=price or plain.call(card.now.text)!=promise or card.badge.text!="Lv.%d"%GS.dispenser_level(machine.id):
				lies.append([GS.dispenser_level(machine.id),promise,card.now.text,card.badge.text,had-GS.money,price])
				if had==GS.money:
					break
			await process_frame
			if market._list.size.x>market._scroll.size.x+.5:
				lies.append([GS.dispenser_level(machine.id),"너비",market._list.size.x])
		_check(lies.is_empty() and card.face=="완성" and card.button.disabled,"%s: 적힌 대로 크고 적힌 만큼 낸다 %s"%[machine.name,lies])
	GS.upgrades = keep

func _frames(n: int) -> void:
	for i in n:
		await process_frame

## 내 스펙: 열세 능력을 끝까지 산다. 카드에 적힌 다음 값이 산 뒤의 값이고, 적힌 값만큼 돈이 나간다.
func _phone_spec(market: Control) -> void:
	var seen := []
	for group: String in ["stat","bait","whistle"]:
		market.show_tab("upgrade",group)
		await process_frame
		_check(market.cards.size()==(5 if group=="whistle" else 4),"내 스펙·%s에 능력이 모두 있다 (%d)"%[group,market.cards.size()])
		for id: String in market.cards.keys():
			var up := IncData.get_upgrade(id)
			GS.upgrades.erase(id)
			market.refresh()
			var card: Dictionary = market.cards[id]
			var say: Array = market.SPEC[up.stat]
			seen.append(id)
			_check(card.photo.texture==load("res://assets/ui/icons/ico_%s.png"%id.replace("_stat_","_")),"%s의 그림이 있다"%up.name)
			var lies := []
			while GS.upgrade_level(id)<up.max:
				var level: int = GS.upgrade_level(id)
				var words: String = card.text.text.replace("\u2060","").replace(" ","")
				var now: String = market.spec_value(up.stat,level)
				var next: String = market.spec_value(up.stat,level+1)
				var price: int = GS.upgrade_price(id)
				var purse: int = GS.money
				if now==next or words!=String(say[0]).replace(" ","")+now.trim_suffix(say[2])+"→"+next.trim_prefix("+") and words!=String(say[0]).replace(" ","")+now.trim_suffix(say[2])+"→"+next \
						or card.level.text!="Lv.%d/%d"%[level,up.max] or card.face!=IncData.fmt_won_short(price):
					lies.append([level,words,now,next,card.level.text,card.face])
				_press(card.button)
				market.refresh()
				if purse-GS.money!=price or GS.upgrade_level(id)!=level+1:
					lies.append([level,purse-GS.money,price])
					break
			_check(lies.is_empty(),"%s: 적힌 대로 오르고 적힌 만큼 낸다 %s"%[up.name,lies])
			_check(card.button.disabled and card.face=="완성" and card.text.text.replace("\u2060","").replace(" ","").contains(market.spec_value(up.stat,up.max)),"%s: 끝까지 올리면 완성이다 (%s)"%[up.name,card.text.text])
	_check(seen.size()==13 and seen==IncData.upgrades().map(func(u: Dictionary) -> String: return u.id),"능력 열셋이 모두 폰에 있다")

## 먹이 마트 맨 위의 가방: 든 수와 담을 수 있는 수, 가득 찼을 때의 안내, 자동 재주문 단추
func _phone_bag(market: Control) -> void:
	var keep: Array = [GS.upgrades.duplicate(),GS.stock.duplicate(),GS.selected_bait,GS.companions.duplicate()]
	var bag: Dictionary = market._bag_card
	GS.upgrades.erase("upg_bait_bag_bonus")
	GS.stock = {"bread_white":30}
	GS.selected_bait = "bread_white"
	GS.companions.erase("elephant_shrew")
	market.show_tab("mart","food")
	await _frames(2)
	_check(market._bag.visible and bag.count.text=="가방 30 / 50개" and bag.gauge.visible and not bag.grow.visible,"가방에 든 수가 맨 위에 보인다 (%s)"%bag.count.text)
	_check(not bag.side.visible,"코끼리 땃쥐가 오기 전에는 자동 재주문이 없다")
	var white: Dictionary = market.cards.bread_white
	_press(white.button)
	await _frames(2)
	_check(GS.stock_total()==40 and bag.count.text=="가방 40 / 50개","담은 만큼 는다 (%s)"%bag.count.text)
	_press(white.button)
	await _frames(2)
	_check(GS.stock_total()==50 and white.button.disabled and white.face=="가방 가득","가득 차면 더 담지 못한다 (%s)"%white.face)
	_check(bag.count.text=="가방 50 / 50개" and bag.grow.visible and not bag.gauge.visible,"가득 찼다고 알려 준다")
	var purse: int = GS.money
	_press(white.button)
	_check(GS.stock_total()==50 and GS.money==purse,"가득 찬 가방에는 팔지 않는다")
	bag.grow.pressed.emit()
	await _frames(4)
	var eco: Dictionary = market.cards.get("upg_bait_bag_bonus",{})
	_check(market.tab=="upgrade" and market.chip.upgrade=="bait" and not eco.is_empty(),"에코백 키우는 곳으로 데려다준다")
	if not eco.is_empty():
		var top: float = eco.root.position.y-market._scroll.scroll_vertical
		_check(top>=-1. and top+eco.root.size.y<=market._scroll.size.y+1.,"에코백 카드가 바로 보인다 (%.0f)"%top)
		_press(eco.button)
	market.show_tab("mart","food")
	await _frames(2)
	_check(GS.bag_size()==90 and bag.count.text=="가방 50 / 90개" and not market.cards.bread_white.button.disabled,"에코백을 키우면 더 담는다 (%s)"%bag.count.text)
	# 자리가 모자란 큰 묶음
	GS.stock = {"bread_white":88}
	GS.stock_changed.emit()
	await _frames(2)
	_check(market.cards.bread_white.face=="자리 부족" and market.cards.bread_white.small.text=="2칸 남음","한 묶음이 들어가지 않으면 남은 자리를 적는다 (%s, %s)"%[market.cards.bread_white.face,market.cards.bread_white.small.text])
	# 자동 재주문: 단추를 켜고 끈다
	GS._join("elephant_shrew")
	market._mark()
	await _frames(2)
	_check(bag.side.visible and GS.auto_reorder,"코끼리 땃쥐가 오면 자동 재주문이 켜진 채로 생긴다")
	bag.toggle.pressed.emit()
	_check(not GS.auto_reorder,"누르면 꺼진다")
	bag.toggle.pressed.emit()
	_check(GS.auto_reorder,"다시 누르면 켜진다")
	GS.upgrades = keep[0]
	GS.stock = keep[1]
	GS.selected_bait = keep[2]
	GS.companions = keep[3]
	GS.stock_changed.emit()
	await _frames(2)

## 빨간 점: 지금 살 수 있거나 새로 온 것이 있는 탭과 칩에만 켜진다. 눌러 들어가면 그것이 바로 보인다.
func _phone_dots(market: Control) -> void:
	var purse: int = GS.money
	var dots := func(on: Dictionary) -> Array:
		return on.keys().filter(func(id: String) -> bool: return on[id].get_node("Dot").visible)
	market._fresh.clear()
	market.show_tab("mart","food")
	GS.money = 0
	market.refresh()
	_check(dots.call(market.nav)==[],"살 돈이 없으면 점이 없다 %s"%[dots.call(market.nav)])
	GS.upgrades.erase("upg_whistle_range")
	GS.money = GS.upgrade_price("upg_whistle_range")
	market.refresh()
	_check(dots.call(market.nav)==["upgrade"],"휘파람 능력을 살 수 있으면 내 스펙에 점이 켜진다 %s"%[dots.call(market.nav)])
	market.chip.upgrade = "stat"
	market.nav.upgrade.pressed.emit()
	await process_frame
	_check(market.tab=="upgrade" and market.chip.upgrade=="whistle" and market.cards.has("upg_whistle_range"),"점을 보고 누르면 살 수 있는 칸이 펼쳐진다 (%s)"%market.chip.upgrade)
	market.show_tab("upgrade","stat")
	_check(dots.call(market.chips)==["whistle"],"다른 칸에 있으면 그 칩에 점이 켜진다 %s"%[dots.call(market.chips)])
	market.show_tab("dex","color")
	market.show_tab("mart","food")
	GS.upgrades.upg_whistle_range = 8
	GS.money = 0
	GS._welcome("fox")
	market.refresh()
	_check(dots.call(market.nav)==["dex"],"새 친구가 오면 구구도감에 점이 켜진다")
	market.nav.dex.pressed.emit()
	await process_frame
	_check(market.pick.friend=="fox","들어가면 새 친구가 바로 보인다 (%s)"%market.pick.friend)
	market.show_tab("mart","food")
	_check(dots.call(market.nav)==[],"보고 나면 점이 꺼진다 %s"%[dots.call(market.nav)])
	GS.money = purse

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
			_tap(m.hud._title.get_node("Tickets").get_child(0))
			_key(KEY_ESCAPE)
		await process_frame
	_check(not is_instance_valid(boot) and m!=null and m.scene_file_path=="res://scenes/main.tscn","다 불러오면 본 게임으로 넘어간다")
	_check(marks.size()>=30 and marks.has("100%") and not backward,"막대는 조금씩 차오르고 뒤로 가지 않는다 (숫자 %d가지)"%marks.size())
	_check(goals.size()>=20,"막대는 불러온 파일을 따라간다 (%d걸음)"%goals.size())
	_check(GS.title_active and not GS.title_opening_sms and not m.hud.menu_open(),"불러오는 동안 누른 것은 듣지 않는다")
	_check(m.find_children("*","GeometryInstance3D",true,false).all(func(n: GeometryInstance3D) -> bool: return n.layers!=0),"나눠 그리려고 감춘 물건을 모두 돌려놓는다")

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
	var menu: Control = m.hud._title
	var art: TextureRect = menu.wordmark.get_node("Logo")
	var spot := art.get_global_rect()
	_check(art.texture.resource_path.get_file()=="ui_title_logo.png" and art.texture.get_image().has_mipmaps() \
		and Rect2(0,0,1280,720).encloses(spot) and not spot.intersects(menu.get_node("Tickets").get_global_rect()),"로고 그림이 단추와 겹치지 않게 보인다")
	# 빈 광장을 누르면 던진 빵 조각마다 비둘기가 한 마리씩 온다
	var show: Node3D = m._title
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = Vector2(420,560)
		event.global_position = event.position
		event.pressed = down
		root.push_input(event,true)
	await _until(func() -> bool: return show.elapsed>=show.peck_at+show.LATE*(show.CREW.size()-1)+.1,5.)
	var eaters: Array = show.birds.filter(func(bird: Node3D) -> bool:
		var at: Vector2 = m.camera.unproject_position(bird.global_position)
		return bird.visible and at.x>330. and at.x<860. and at.y>420. and at.y<640.)      # 두 무릎 사이
	_check(eaters.size()==5,"빵 조각에 비둘기 다섯 마리가 와서 먹는다 (%d마리)"%eaters.size())
	_check(await _until(func() -> bool: return show.elapsed<0.,4.)>=0. and show.birds.all(func(bird: Node3D) -> bool: return not bird.visible),"다 먹으면 날아가고 다시 던질 수 있다")
	_check(menu._save_label.text=="저장 기록 없음","저장한 판이 없으면 없다고 쓴다")
	var broken := FileAccess.open(GS.SAVE_PATH,FileAccess.WRITE)
	broken.store_string("{깨진 저장")
	broken.close()
	_check(menu._save_caption()=="저장 기록 없음","읽을 수 없는 저장도 없다고 쓴다")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.SAVE_PATH))
	menu.settings_requested.emit()
	var tucked: bool = m.hud.menu_open() and not art.is_visible_in_tree()
	m.hud.close_menu()
	_check(tucked and art.is_visible_in_tree(),"설정 창이 열린 동안만 로고를 치운다")
	_tap(menu.get_node("Tickets").get_child(0))
	await _seconds(2.)
	_check(m.hud._sms.visible and m.hud._subtitle.text.contains("47번째 탈락"),"불합격 문자와 속마음")
	var took: float = await _until(func() -> bool: return not GS.title_active,6.)
	_check(took>=0.,"문자를 읽고 나면 광장이다 (%.1f초)"%(took+2.))
	await _seconds(1.)
	_check(m.can_act() and GS.stock_of("bread_white")==10 and not m.hud.phone.visible,"식빵 10번으로 시작한다")
	for i in 3:
		await _throw_once()
		await _until(func() -> bool: return m.hands.can_click() and GS._pending.is_empty(),4.)
	await _throw_once()                # 날아가는 중에 끈다: 먹이가 돌아온다
	var birds: int = GS.pigeons
	var left: int = GS.stock_total()+1
	_check(birds>=15 and GS._pending.size()==1,"세 번 던져 %d마리"%birds)
	_key(KEY_ESCAPE)
	await process_frame
	m.hud.settings_panel.title_requested.emit()
	await _seconds(.5)
	m = current_scene
	m.bot = true
	_check(GS.title_active,"메뉴에서 타이틀로 돌아간다")
	_check(m.hud._title._save_label.text==IncData.fmt_birds(birds),"이어하기에 저장한 마릿수가 보인다 (%s)"%m.hud._title._save_label.text)
	await _seconds(.6)
	GS.continue_game_from_title()
	took = await _until(func() -> bool: return not GS.title_active,3.)
	await _seconds(1.2)
	_check(took>=0. and took<1. and m.can_act(),"이어하기는 문자 없이 바로 광장이다")
	_check(GS.pigeons==birds and GS.stock_total()==left,"새와 먹이가 그대로다 (%d마리, %d번)"%[GS.pigeons,GS.stock_total()])
	_check(m.swarm.flock.count.x>0,"새들이 이미 광장에 있다")
	# 문자 장면 건너뛰기
	_key(KEY_ESCAPE)
	await process_frame
	m.hud.settings_panel.title_requested.emit()
	await _seconds(.6)
	m = current_scene
	m.bot = true
	GS.start_new_game_from_title()
	await _seconds(.4)
	_key(KEY_SPACE)
	took = await _until(func() -> bool: return not GS.title_active,2.)
	_check(took>=0.,"문자 장면은 건너뛸 수 있다")
	_check(GS.pigeons==0,"새 게임은 처음부터")

# ---------------------------------------------------------------------------
# 10억 마리 엔딩
# ---------------------------------------------------------------------------
func _near_goal() -> void:
	_flock(999_999_996)
	if part=="ending":                # 포탑이 먼저 쏴서 10억을 넘기지 않게 기다리게 한다
		GS.dispensers = {"auto_04_bread_turret":1}
		GS._auto_wait = {"auto_04_bread_turret":30.}
	GS.stock = {"bread_white":20}
	GS.upgrades = {}

func _part_ending() -> void:
	await _open(_near_goal)
	var reached := {"n":0}
	GS.goal_reached.connect(func() -> void: reached.n += 1)
	_check(m.looks.stage==8 and m.ending==null,"9.9억에서는 아직 엔딩이 아니다")
	_check(await _throw_once(),"마지막 한 번을 던진다")
	_check(await _until(func() -> bool: return m.ending!=null,6.)>=0.,"10억에 닿으면 엔딩이 시작된다")
	_check(reached.n==1 and GS.pigeons>=IncData.GOAL,"10억 마리 (%d)"%GS.pigeons)
	_check(m.hud.cinematic and not m.can_act() and not GS.ending_seen,"보는 동안 화면 정보와 조작을 치운다")
	var ending: Node3D = m.ending
	var spot: Vector3 = ending.SPOT
	var said := []                     # [말, 나온 때]
	var starts := {}                   # 장면이 시작된 때
	var stretch := [1.,1.]             # 몸이 가장 눌린 때와 늘어난 때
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
	_check(m.feeders.rows.size()==1 and m.feeders.resting,"살포기도 쉰다")
	_check(starts.keys()==["cover","enter","shock","bury","yield","final"],"장면이 차례로 흐른다 %s"%[starts])
	_check(absf(starts.shock-3.)<.1 and absf(starts.bury-6.)<.3 and absf(starts["yield"]-10.)<.1 and starts.final>12. and starts.final<13.,"3초, 6초, 10초에 장면이 바뀌고 13초 안에 끝난다")
	_check(said.size()==2 and said[0][0]=="아니, 구포구청 광장이 왜 이래?!" and said[0][1]<3. and said[1][0]=="구?" and absf(said[1][1]-seen.perch)<.05,"구청장의 한마디, 첫 새가 머리에 앉자마자 '구?' %s %.2f"%[said,seen.perch])
	_check(range(1,ending._cues.size()).all(func(k: int) -> bool: return ending._cues[k][0]>=ending._cues[k-1][0]),"장면의 일들은 때의 차례대로 적혀 있다")
	_check(seen.walk>2. and Rect2(420,62,440,458).encloses(seen.frame),"걸어 들어와 화면 가운데에 선다 (%.1fm, %s)"%[seen.walk,seen.frame])
	_check(stretch[1]>1.2 and stretch[0]<.92,"화들짝 놀라 몸이 늘었다 줄어든다 %s"%[stretch])
	_check(seen.near<4. and seen.far>8. and seen.gloom>.95 and seen.cover>.95,"멀리 물러나면 하늘이 비둘기로 덮여 어둡다 (%.1f→%.1fm)"%[seen.near,seen.far])
	_check(absf(rad_to_deg(seen.roll)-22.)<1.5,"버둥거리며 좌우로 %.0f도씩 구른다"%rad_to_deg(seen.roll))
	_check(seen.feathers>=30,"깃털이 폭발한다 (%d장)"%seen.feathers)
	var heap := {}
	for b in ending.pile._birds:
		heap[b.tier] = heap.get(b.tier,0)+1
	_check(heap.size()==8 and heap.values().min()>=20,"여덟 종이 고루 쌓인다 %s"%[heap])
	_check(ending.final() and GS.ending_seen,"도장이 찍히면 엔딩을 봤다고 적는다")
	var card: Control = ending.card
	_check(" ".join(card._stamp)=="구포구청 항복! 클리어!","붉은 도장의 글")
	var flag: Node3D = m.looks.mayor
	_check(flag.surrender>.95 and flag.limp>.95 and flag.sprout>.4 and flag.flag_size>1.4 and not flag.armed,"더미 위로 백기가 나와 힘없이 펄럭인다")
	await _seconds(1.5)
	_check(m.ending==ending and is_zero_approx(m.sky.gloom) and m.sky.party>.5,"단추를 누를 때까지 맑은 하늘과 무지개가 기다린다")
	var stay: Button = card._panel.get_node("Stay")
	var home: Button = card._panel.get_node("Title")
	var screen := Rect2(0,0,1280,720)
	_check(stay.text=="무한 모드 계속하기" and home.text=="타이틀로" and screen.encloses(stay.get_global_rect()) and screen.encloses(home.get_global_rect()) and stay.size.y>home.size.y,"단추 둘, 계속하기가 더 크다")
	_check(Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED,"마우스로 누를 수 있다")
	_key(KEY_ENTER)
	await _seconds(.1)
	var back := Vector2(m.player.at.x-spot.x,m.player.at.z-spot.z).length()
	_check(back>3. and back<5.5 and m.player.look().dot((spot+Vector3.UP-m.player.at-Vector3.UP*1.5).normalized())>.9,"장면을 보던 자리에서 다시 걷는다 (더미에서 %.1fm)"%back)
	await _until(func() -> bool: return m.ending==null,5.)
	_check(m.ending==null and m.can_act() and not m.hud.cinematic,"광장에 계속 있기")
	_check(m.looks.stage==9 and m.looks.made.has("king"),"구청 지붕에 비둘기상이 앉는다")
	_check(m.friends.visible and m.swarm.coins.process_mode==Node.PROCESS_MODE_INHERIT,"동료와 동전이 돌아온다")
	_check(not m.feeders.resting,"살포기가 다시 돈다")
	var birds: int = GS.pigeons
	await _seconds(1.)
	_check(await _throw_once(),"엔딩 뒤에도 던질 수 있다")
	await _seconds(3.)
	_check(GS.pigeons>birds,"새는 계속 늘어난다")
	await _seconds(6.)
	_check(m.ending==null and reached.n==1,"엔딩은 한 번만 나온다")
	# 항복한 구청장과 인사
	var mayor: Node3D = m.looks.mayor
	await _until(func() -> bool: return not mayor.moving(),12.)
	_check(mayor.glad>.9 and mayor.panic<.1 and mayor.surrender>.9,"항복한 구청장은 웃으며 백기를 흔든다")
	_stand(Ground.nearest(mayor.position+Vector3(0,0,1.8),.32),mayor.position+Vector3.UP*.95)
	await process_frame
	await process_frame
	_check(m._aim.get("label","")=="구청장과 인사하기","구청장과 인사할 수 있다 (%s)"%m._aim.get("label",""))
	_click()
	await _seconds(1.)
	var stop: float = await _charge(mayor.position,Vector3(.8,0,2.2))
	_check(stop>.75 and stop<1.2,"구청장 얼굴 앞에서 멈춘다 (%.2fm)"%stop)

## 폰을 열어 둔 채로 닿고, 중간에 건너뛴다
func _part_skip() -> void:
	await _open(_near_goal)
	current_scene = m                 # [타이틀로]가 이 장면을 다시 연다
	m.hud.open_phone()
	await _seconds(.5)
	GS.add_pigeons(50)
	_check(await _until(func() -> bool: return m.ending!=null,2.)>=0.,"폰을 보는 중에도 엔딩이 시작된다")
	_check(not m.hud.phone_open,"폰은 알아서 접힌다")
	await _seconds(.5)
	_key(KEY_SPACE)
	await process_frame
	_check(not m.ending.final(),"시작하자마자는 건너뛰지 않는다")
	await _seconds(6.5)
	_key(KEY_ESCAPE)
	await _seconds(.2)
	_check(m.ending.phase=="final" and m.ending.final() and GS.ending_seen,"건너뛰면 바로 마지막 장면이고 기록도 남는다")
	_check(not m.hud.menu_open(),"엔딩 중에는 메뉴가 열리지 않는다")
	var mayor: Node3D = m.looks.mayor
	_check(is_zero_approx(m.sky.gloom) and m.looks.stage==9 and mayor.sprout>.4 and mayor.struggle==0. and mayor.panic==0.,"하늘이 개고 백기가 올라와 있다")
	_check(m.ending.pile._birds.all(func(b) -> bool: return b.settled>0. or b.gone),"쏟아지던 새는 모두 내려앉았다")
	await _seconds(1.)
	# 두 번째 단추는 저장하고 첫 화면으로 간다
	var before: int = m.get_instance_id()
	m.ending.card._panel.get_node("Title").pressed.emit()
	await _until(func() -> bool: return current_scene!=null and current_scene.get_instance_id()!=before and current_scene.is_node_ready(),6.)
	m = current_scene
	m.bot = true
	await _seconds(.6)
	_check(GS.title_active and m.ending==null and m.hud._title.is_visible_in_tree(),"[타이틀로]를 누르면 첫 화면이다")
	GS.continue_game_from_title()
	await _until(func() -> bool: return not GS.title_active,3.)
	_check(GS.ending_seen and GS.pigeons>=IncData.GOAL,"본 엔딩이 저장에 남아 있다")
	await _seconds(2.)
	_check(m.ending==null and m.can_act() and m.looks.stage==9 and m.sky.party>.95 and is_zero_approx(m.sky.gloom),"이어 하면 엔딩 없이 맑은 광장이다")

## 저장: 엔딩 직전에 끈 것, 엔딩을 본 것
func _part_load() -> void:
	await _open(_near_goal)
	GS.add_pigeons(100)
	GS.save_game()                    # 10억을 넘기고 엔딩을 보기 전에 껐다
	_check(GS.load_game() and GS.pigeons>=IncData.GOAL and not GS.ending_seen,"엔딩 전 저장을 읽는다")
	m._on_title_dismissed()
	_check(await _until(func() -> bool: return m.ending!=null,3.)>=0.,"다시 켜면 못 본 엔딩을 보여 준다")
	await _until(func() -> bool: return m.ending._t>=1.,4.)
	m.ending.skip()
	_check(m.ending.final(),"1초가 지나면 건너뛸 수 있다")
	m.ending.leave()
	await _until(func() -> bool: return m.ending==null,5.)
	GS.save_game()
	_check(GS.load_game() and GS.ending_seen,"엔딩을 본 저장을 읽는다")
	m._on_title_dismissed()
	await _seconds(3.)
	_check(m.ending==null and m.can_act(),"엔딩을 본 저장은 바로 광장이다")
	_check(m.looks.stage==9 and m.looks.made.has("king") and m.looks.made.has("banner"),"구구구청의 모습 그대로다")
	_check(m.looks.mayor!=null and m.looks.mayor.surrender>.9,"구청장은 백기를 들고 서 있다")
	var stop: float = await _charge(m.looks.mayor.position,Vector3(-2.2,0,.9))
	_check(stop>.75 and stop<1.2,"불러온 광장에서도 구청장 얼굴 앞에서 멈춘다 (%.2fm)"%stop)
	_check(await _throw_once(),"무한 모드에서 던진다")
