extends SceneTree
## 광장 놀이 시험 (v5.5). 장면을 진짜로 켜고 걷고, 던지고, 줍고, 부르고, 엔딩까지 본다.
##   HOME=$(mktemp -d) godot --headless --fixed-fps 60 --path . -s res://tests/v5_plaza.gd -- walk
## 갈래: walk flock first throw bread snack coins helpers strays guests looks street phone title ending skip load
## 한꺼번에: bash tests/run_v5.sh   (마지막 줄이 V5_PLAZA_OK면 통과)

const Ground = preload("res://scripts/plaza_ground.gd")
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
	GS.save_enabled = part in ["title","load"]
	GS.title_transition_failsafe_sec = 8.      # 화면 없이 돌려도 연출이 정산하는지 본다
	GS.throw_failsafe_sec = 5.
	seed(11)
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

## 조건이 될 때까지 기다린다. 걸린 시간(초)을 돌려주고, 끝내 안 되면 -1.
func _until(ready: Callable, most: float) -> float:
	for i in ceili(most*FPS):
		if ready.call():
			return i/FPS
		await process_frame
	return -1.

func _open(prepare := Callable(), settle := .95) -> void:
	m = load("res://scenes/main.tscn").instantiate()
	m.bot = true
	root.add_child(m)
	await process_frame
	GS._rng.seed = 11
	GS.reset_run()
	if prepare.is_valid():
		prepare.call()
	GS.title_active = false
	GS.title_transitioning = false
	GS.title_dismissed.emit()
	await _seconds(settle)

func _flock(total: int) -> void:
	var by := {"pigeon":int(total*.55),"sparrow":int(total*.2),"crow":int(total*.12)}
	by["seagull"] = total-by.pigeon-by.sparrow-by.crow
	GS.birds = by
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

func _on_ground_value() -> int:
	var sum := 0
	for c: Dictionary in m.swarm.coins.items:
		if c.state!="gift":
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
		faults.loose += int(flock._ids[level][flock._sp[i]][flock._slot[i]]!=i)
		if level>0 and flock._drawn[level-1]<flock.REACH[level-1][2]:
			faults.coarse += int(q.length()<flock._reach[level-1]*.85-.4)
	for level in 4:
		var shown := 0
		for s in 4:
			shown += flock._meshes[level][s].visible_instance_count
		faults.loose += int(drawn[level]!=flock._drawn[level])+int(shown!=drawn[level])
		faults.crowded += int(level<3 and drawn[level]>flock.REACH[level][2])

## 지금 떼를 그리는 데 드는 삼각형 (외곽선까지)
func _flock_triangles() -> int:
	var sum := 0
	for node: MultiMeshInstance3D in m.swarm.flock.find_children("*","MultiMeshInstance3D",true,false):
		var mesh: Mesh = node.multimesh.mesh
		for k in mesh.get_surface_count():
			var twice := 2 if mesh.surface_get_material(k).next_pass else 1
			sum += mesh.surface_get_arrays(k)[Mesh.ARRAY_INDEX].size()/3*twice*node.multimesh.visible_instance_count
	return sum

func _part_flock() -> void:
	await _open(func() -> void: _flock(900_000_000))
	var flock: Node3D = m.swarm.flock
	_check(flock.count.x>600 and flock.count.y>300 and flock.count.z>400,"9억 마리의 광장 %s"%flock.count)
	# 가까운 새와 먼 새는 셰이더가 같다. 다른 것은 면의 수와 외곽선뿐이다
	var odd := []
	var near := func(s: int) -> ShaderMaterial: return flock._meshes[0][s].mesh.surface_get_material(0)
	for level in 4:
		for s in 4:
			var skin: ShaderMaterial = flock._meshes[level][s].mesh.surface_get_material(0)
			if skin.shader!=near.call(s).shader or (skin.next_pass!=null)!=(level<flock.Lod.FAR):
				odd.append([level,s])
	for mesh: Mesh in [flock._roof[0].mesh,flock._roof[1].mesh,flock._roof[2].mesh,flock._roof[3].mesh]+flock._sky_birds:
		if (mesh.surface_get_material(0) as ShaderMaterial).shader!=near.call(0).shader:
			odd.append(mesh)
	_check(odd.is_empty(),"모든 새가 같은 셰이더로 그려진다 %s"%[odd])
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
	_check(flock._sky.mesh==flock._sky_birds[1] and flock._roof[3].visible_instance_count==0,"고리를 돌 때 하늘과 지붕의 새")
	_check(flock._drawn[0]+flock._drawn[1]+flock._drawn[2]+flock._drawn[3]==flock.count.x,"고리를 돌 때 바닥의 새가 모두 난다")
	_check(await _until(func() -> bool: return flock.march<0.,5.)>=0.,"고리가 끝난다")
	await _seconds(.3)
	_check(flock._sky.mesh==flock._sky_birds[0] and flock._roof[3].visible_instance_count>0,"고리가 끝나면 멀리 있는 새로 돌아온다")
	faults = {lost=0,coarse=0,loose=0,crowded=0}
	_flock_faults(faults)
	_check(faults.values().max()==0,"고리가 끝난 뒤에도 거리에 맞는 모델이다 %s"%faults)
	print("떼의 삼각형은 많아야 ",most)
	_check(most<900_000,"떼를 그리는 데 드는 삼각형 %d"%most)
	# 스킨을 바꿔도 모델의 단계는 그대로다
	GS.set_skin("santa",true)
	await _seconds(.2)
	for level in 4:
		for s in 4:
			_check(flock._meshes[level][s].mesh.get_surface_count()==2,"모자를 쓴 새 %d-%d"%[level,s])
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
				least = minf(least,apart-m.swarm.flock.girth(guests[a].species)-m.swarm.flock.girth(guests[b].species))
		_check(guests.size()>=2 and least>-.03,"첫 빵 %d: 먹으러 온 새 %d마리가 겹치지 않는다 (사이 %.2fm)"%[n+1,guests.size(),least])
		var middle := Vector3.ZERO
		for v: Dictionary in guests:
			middle += v.stand/guests.size()
		for c: Dictionary in m.swarm.coins.items:
			var close: float = m.swarm._elbow(c.end)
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
		GS.stock = {bait.id:mini(4,int(bait.clicks))}
		GS.selected_bait = bait.id
		GS.stock_changed.emit()
		var had: int = GS.birds_total()
		var seen := {"coin":-1.,"done":-1.}
		var clock := {"t":0.}
		var done := func(_ctx: Dictionary, _result: Dictionary) -> void: seen.done = clock.t
		GS.throw_resolved.connect(done)
		var many: int = GS.stock_of(bait.id)
		for i in many:
			_check(await _throw_once(),"%s: %d번째 던지기"%[bait.id,i+1])
			seen.done = -1.
			seen.coin = -1.
			clock.t = 0.
			while clock.t<6. and (seen.done<0. or GS.throw_locked or not m.hands.can_click()):
				await process_frame
				clock.t += 1./FPS
			_check(seen.done>=0.,"%s: 정산이 끝난다"%bait.id)
		GS.throw_resolved.disconnect(done)
		_check(GS.birds_total()>had,bait.id+": 새가 늘었다")
		_check(GS.stock_total()==0,bait.id+": 다 던졌다")
		await _until(func() -> bool: return m.hands._throw.is_empty(),4.)
		await _seconds(.4)
		_check(not m.hands.held.is_visible_in_tree(),bait.id+": 빈손에 먹이가 남지 않는다 (오른손)")
		_check(m.hands._left_bait==null or not m.hands._left_bait.is_visible_in_tree(),bait.id+": 빈손에 먹이가 남지 않는다 (왼손)")
		for extra: MeshInstance3D in m.hands._right_extra:
			_check(not extra.is_visible_in_tree(),bait.id+": 봉지나 부스러기가 남지 않는다")
		m.swarm.coins.clear()
		GS.ground_value = 0
	await _seconds(4.)
	_check(m.swarm._flying.is_empty() and m.swarm._visitors.is_empty(),"날아가던 것과 손님이 모두 정리된다")
	_check(GS._pending.is_empty(),"정산을 기다리는 것이 없다")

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
		_click()
		clicks += 1
		_check(GS.money>=before+100 and GS.money<=before+500,"%s에서 ₩100~500이 나온다"%spot.kind)
		kinds[spot.kind] = true
		var again: int = GS.money
		await process_frame
		_click()
		_check(GS.money==again,"%s는 바로 다시 나오지 않는다"%spot.kind)
	_check(kinds.size()==4,"벤치·쓰레기통·수풀·자판기를 모두 뒤졌다 %s"%[kinds.keys()])
	_check(GS.money>=GS.bait_price("bread_white") and GS.buy_bait("bread_white") and GS.can_throw(),"뒤진 돈으로 식빵을 사서 다시 던진다 (%d곳, ₩%d)"%[clicks,GS.money])
	# 단추만 이어 눌러도 큰일이 나지 않는다
	for i in 200:
		m.player.yaw += .37
		_click()
		if i%7==0:
			m.whistle()
		if i%11==0:
			m.call_out()
		await process_frame

# ---------------------------------------------------------------------------
# 도우미
# ---------------------------------------------------------------------------
func _part_helpers() -> void:
	await _open(func() -> void:
		_flock(60_000)
		GS.money = 2_000_000_000)
	var throws := {}
	GS.throw_resolved.connect(func(ctx: Dictionary, _r: Dictionary) -> void: throws[ctx.helper] = int(throws.get(ctx.helper,0))+1)
	var by_cat := {"n":0,"won":0}
	m.swarm.coins.picked.connect(func(value: int, cat: bool, _at: Vector3) -> void:
		if cat:
			by_cat.n += 1
			by_cat.won += value)
	GS.stage = 9
	m.looks.stage = 8
	GS.ending_seen = true
	for def in IncData.HELPERS:
		_check(GS.buy_helper(def.id),def.id+": 데려온다")
	await _seconds(1.)
	_check(m.helpers.rows.size()==IncData.HELPERS.size(),"여덟 마리가 모두 광장에 있다")
	_stand(Vector3(0,0,8.),Vector3(0,.2,-2.))
	var off := 0
	var lost := {}
	for i in int(45*FPS):
		await process_frame
		for id: String in m.helpers.rows:
			var p: Vector3 = m.helpers.rows[id].actor.position
			if not Ground.open(p.x,p.z):
				off += 1
				lost[id] = int(lost.get(id,0))+1
	_check(off<FPS*2.,"도우미는 다닐 수 있는 곳에만 있다 %s"%lost)
	for id in ["rat_base","rat_hamster","rat_shrew","rat_chef"]:
		_check(int(throws.get(id,0))>=5,"%s가 먹이를 던진다 (45초에 %d번)"%[id,int(throws.get(id,0))])
	_check(int(throws.get("rat_hamster",0))>int(throws.get("rat_base",0)),"햄스터가 시궁쥐보다 자주 던진다")
	_check(by_cat.n>=10,"고등어가 동전을 주워 온다 (%d개, ₩%d)"%[by_cat.n,by_cat.won])
	_check(GS.count("coins")>0 and _on_ground_value()==GS.ground_value,"고양이가 주워도 셈이 맞다")
	var underfoot := 0
	var flock: Node3D = m.swarm.flock
	for i in flock.count.x:
		var p: Vector3 = flock.positions[i]
		underfoot += int(flock._air[i]==0 and Vector2(p.x-m.player.at.x,p.z-m.player.at.z).length()<1.5)
	_check(underfoot<=8,"가만히 서 있어도 새가 발밑에 쌓이지 않는다 (%d마리)"%underfoot)
	# 휘파람: 모두 곁으로
	_stand(Vector3(2.,0,2.),Vector3(2.,.2,-6.))
	m.whistle()
	await _seconds(4.5)
	var near := 0
	for id: String in m.helpers.rows:
		near += int(m.helpers.rows[id].actor.position.distance_to(m.player.at)<4.6)
	_check(near==m.helpers.rows.size(),"휘파람을 불면 %d마리가 모두 곁에 온다"%near)
	m.bot_way = Vector2.UP
	await _seconds(3.)
	m.bot_way = Vector2.ZERO
	await _seconds(7.)
	_check(m.helpers.rows.values().all(func(row: Dictionary) -> bool: return row.state!="follow"),"한참 뒤에는 다시 일하러 간다")
	var away := []
	for id: String in m.helpers.rows:
		var row: Dictionary = m.helpers.rows[id]
		if row.actor.position.distance_to(m.player.at)>16. and row.state!="fetch" and row.state!="bite":
			away.append("%s %.1f %s"%[id,row.actor.position.distance_to(m.player.at),row.state])
	_check(away.is_empty(),"너무 멀리 떨어지지 않는다 (사람 %s) %s"%[m.player.at,away])
	# 저장했다 불러오면 그대로 있다
	m.helpers.settle()
	_check(m.helpers.rows.size()==8,"다시 불러와도 여덟 마리")

# ---------------------------------------------------------------------------
# 길고양이와 길쥐
# ---------------------------------------------------------------------------
func _part_strays() -> void:
	await _open(func() -> void: _flock(80))
	_stand(Vector3(0,0,5.5),Vector3(-6.,.6,4.))
	var gifts := []
	m.strays.petted.connect(func(id: String, gift: Dictionary) -> void: gifts.append([id,gift]))
	var joined := {}
	for turn in 24:
		if joined.size()==2:
			break
		GS.call_wait = 0.
		m.call_out()
		_check(m.strays.state!="away","부르면 누군가 나온다 (%d번째)"%(turn+1))
		var took: float = await _until(func() -> bool: return m.strays.state=="wait",12.)
		_check(took>=0.,"앞까지 쪼르르 온다 (%.1f초)"%took)
		if took<0.:
			break
		var actor: Node3D = m.strays.actor
		_check(actor.position.distance_to(m.player.at)<2.6,"손 닿는 곳에 선다")
		await _until(func() -> bool: return actor.position.distance_to(m.player.at)<2.3,2.)
		_stand(m.player.at,actor.position+Vector3.UP*actor.size*(.9 if actor.kind=="cat" else .5))
		await process_frame
		await process_frame
		_check(String(m._aim.get("label","")).ends_with("쓰다듬기"),"쓰다듬을 수 있다 (%s)"%m._aim.get("label",""))
		var had := gifts.size()
		_click()
		_check(gifts.size()==had+1,"쓰다듬으면 선물을 준다")
		if gifts.size()>had and gifts[-1][1].joined:
			joined[gifts[-1][0]] = turn
		elif GS.helper_level(actor.id)==0:
			await _until(func() -> bool: return "하트" in m.hud._guide.text,.6)
			_check(m.hud._guide.visible and "하트" in m.hud._guide.text,"하트가 다 차면 어떻게 되는지 한 줄로 알려 준다")
			_check(not joined.is_empty() or not m.hud._banner.visible,"하트를 카드로 가리지 않는다")
		await _until(func() -> bool: return m.strays.state=="away",16.)
	_check(joined.size()==2,"정이 들면 동료가 된다 %s"%joined)
	for id: String in joined:
		_check(GS.helper_level(id)==1 and m.helpers.rows.has(id),id+": 광장에 눌러산다")
	_check(GS.fever_mult()>1. or GS.count("pets")>0,"쓰다듬은 횟수를 센다")
	# 부르지 않으면 한참 뒤 고개를 내밀었다가 숨는다
	await _until(func() -> bool: return m.strays.state=="away",10.)
	m.strays._next = .1
	_check(await _until(func() -> bool: return m.strays.state=="peek",12.)>=0.,"혼자서도 고개를 내민다")
	_check(await _until(func() -> bool: return m.strays.state=="away",16.)>=0.,"부르지 않으면 도로 숨는다")

# ---------------------------------------------------------------------------
# 도감 동물
# ---------------------------------------------------------------------------
func _part_guests() -> void:
	await _open(func() -> void: _flock(30_000_000))
	m.looks.stage = GS.stage
	GS.ending_seen = true
	var met := []
	m.guests.arrived.connect(func(id: String) -> void: met.append(id))
	GS.counts = {"bread":100,"snack":50,"coins":1000}
	GS.money_earned = 100_000
	for id in ["cat_base","cat_cheese","cat_raccoon","rat_base","rat_hamster","rat_shrew"]:
		GS._set_helper(id,1)
	GS._check_collectors()
	_check(GS.collectors.size()==9,"조건을 채우면 아홉 마리가 모두 온다 %s"%[GS.collectors.keys()])
	var took: float = await _until(func() -> bool: return met.size()==9,40.)
	_check(took>=0.,"모두 와서 인사한다 (%.1f초, %s)"%[took,met])
	took = await _until(func() -> bool:
		return m.guests.rows.values().all(func(row: Dictionary) -> bool: return row.state=="stay"),60.)
	_check(took>=0.,"제자리에 눌러산다 (%.1f초)"%took)
	for id: String in m.guests.rows:
		var row: Dictionary = m.guests.rows[id]
		var place: Dictionary = m.guests.HOMES[id]
		var gap: float = Vector2(row.actor.position.x-row.home.x,row.actor.position.z-row.home.z).length()
		_check(gap<=float(place.get("roam",0.))+.6,"%s가 제집 근처에 있다 (%.2f)"%[id,gap])
	# 겹쳐 서지 않는다
	var worst := {}
	for i in int(25*FPS):
		await process_frame
		var list: Array = m.helpers.bodies()+m.guests.bodies()
		for a in list.size():
			for b in range(a+1,list.size()):
				var d := Vector2(list[a][0].position.x-list[b][0].position.x,list[a][0].position.z-list[b][0].position.z).length()
				if d<(list[a][1]+list[b][1])*.6:
					var names := [String(list[a][0].name),String(list[b][0].name)]
					names.sort()
					worst["-".join(names)] = int(worst.get("-".join(names),0))+1
	var long := 0
	for n: int in worst.values():
		long = maxi(long,n)
	_check(long<FPS*1.2,"동물끼리 오래 겹쳐 있지 않는다 %s"%worst)
	# 가까이 가서 쓰다듬기
	for id in ["hen","bushtit","duck","penguin","capybara","lucky"]:
		var actor: Node3D = m.guests.rows[id].actor
		var feet := Ground.nearest(actor.position+Vector3(0,0,1.5),.32)
		_stand(feet,actor.position+Vector3.UP*actor.height()*.55)
		await process_frame
		await process_frame
		_stand(m.player.at,actor.position+Vector3.UP*actor.height()*.55)
		await process_frame
		_check(m._aim.get("label","")==IncData.get_collector(id).name+" 쓰다듬기","%s를 쓰다듬을 수 있다 (%s)"%[id,m._aim.get("label","")])
		_click()
		await _seconds(.3)
	# 눌러앉은 동물은 뚫고 지나가지 못한다
	for id in ["capybara","lucky"]:
		var at: Vector3 = m.guests.rows[id].actor.position
		_stand(Ground.nearest(at+Vector3(.12,0,3.),.32),at+Vector3.UP*1.9)
		m.bot_way = Vector2.UP
		var close := INF
		for i in 150:
			await process_frame
			close = minf(close,Vector2(m.player.at.x-at.x,m.player.at.z-at.z).length())
		m.bot_way = Vector2.ZERO
		_check(close>.6,"%s를 뚫고 가지 않는다 (%.2fm)"%[id,close])
	_check(GS.skin_open("santa"),"산타 스킨이 열린다")
	var hats := func(on: bool) -> Array:
		var odd := []
		for list: Dictionary in [m.guests.rows,m.helpers.rows]:
			for id: String in list:
				var hat: Node3D = list[id].actor.find_child("SantaHat",true,false)
				if hat==null or hat.is_visible_in_tree()!=(on or id=="santa"):
					odd.append(id)
		return odd
	GS.set_skin("santa",true)
	await _seconds(.5)
	_check(hats.call(true).is_empty(),"산타 스킨을 켜면 도감 동물과 도우미가 모두 모자를 쓴다 %s"%[hats.call(true)])
	GS.set_skin("santa",false)
	await _seconds(.1)
	_check(hats.call(false).is_empty(),"끄면 산타 비둘기만 쓴다 %s"%[hats.call(false)])
	m._on_title_dismissed()
	await _seconds(1.)
	_check(m.guests.rows.size()==9 and m.helpers.rows.size()==6,"불러와도 그대로 있다")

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
		_check(m.looks._staff.visible_instance_count==seated,"%d단계 로비 비둘기 %d마리"%[stage,seated])
	_check(m.looks._staff.visible_instance_count>=5,"8단계에는 로비가 북적인다")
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
		GS.money = 90_000_000_000)
	_key(KEY_TAB)
	await _seconds(.6)
	_check(m.hud.phone_open and not m.can_act(),"Tab으로 폰을 열면 광장 조작이 멈춘다")
	var market: Control = m.hud.market
	var bought := 0
	for stage in [3,8]:
		GS.stage = stage
		m.looks.stage = stage
		market._mark()
		for t: Dictionary in market.TABS:
			for c: Array in t.chips:
				if c[0]=="skin":
					continue
				market.show_tab(t.id,c[0])
				await _seconds(.1)
				_check(market.cards.size()>0 or t.id=="book","%s·%s에 카드가 있다"%[t.id,c[0]])
				for id: String in market.cards.keys():
					if not market.cards.has(id):
						continue
					var button: Button = market.cards[id].button
					var words: String = market.cards[id].text.text
					_check(not words.contains("%") or words.contains("% ") or words.contains("%↑") or not words.contains("%d"),id+": 글에 빈칸이 없다 "+words)
					if button.disabled or not button.visible:
						continue
					var purse: int = GS.money
					button.button_down.emit()
					button.button_up.emit()
					await process_frame
					if GS.money<purse:
						bought += 1
	_check(bought>=40,"살 수 있는 것을 모두 샀다 (%d가지)"%bought)
	_check(GS.equips.size()==20,"장비 20종을 모두 샀다 (%d)"%GS.equips.size())
	_check(GS.stock_list().size()>=15,"먹이를 골고루 샀다 (%d종)"%GS.stock_list().size())
	# 누르고 있으면 이어서 산다
	market.show_tab("mart","bait")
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
	_key(KEY_TAB)
	await _seconds(.5)
	_check(not m.hud.phone_open and m.can_act() and not m.hud.phone.visible,"닫으면 바로 광장이다")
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

# ---------------------------------------------------------------------------
# 타이틀 → 문자 → 광장 → 타이틀 → 이어하기
# ---------------------------------------------------------------------------
func _part_title() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.SAVE_PATH))
	change_scene_to_file("res://scenes/main.tscn")
	await _seconds(.3)
	m = current_scene
	m.bot = true
	_check(GS.title_active and not m.can_act(),"처음에는 타이틀")
	await _seconds(1.)
	GS.start_new_game_from_title()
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
	var birds: int = GS.birds_total()
	var left: int = GS.stock_total()+1
	_check(birds>=15 and GS._pending.size()==1,"세 번 던져 %d마리"%birds)
	_key(KEY_ESCAPE)
	await process_frame
	m.hud.settings_panel.title_requested.emit()
	await _seconds(.5)
	m = current_scene
	m.bot = true
	_check(GS.title_active,"메뉴에서 타이틀로 돌아간다")
	await _seconds(.6)
	GS.continue_game_from_title()
	took = await _until(func() -> bool: return not GS.title_active,3.)
	await _seconds(1.2)
	_check(took>=0. and took<1. and m.can_act(),"이어하기는 문자 없이 바로 광장이다")
	_check(GS.birds_total()==birds and GS.stock_total()==left,"새와 먹이가 그대로다 (%d마리, %d번)"%[GS.birds_total(),GS.stock_total()])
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
	_check(GS.birds_total()==0,"새 게임은 처음부터")

# ---------------------------------------------------------------------------
# 10억 마리 엔딩
# ---------------------------------------------------------------------------
func _near_goal() -> void:
	_flock(999_999_990)
	GS.stock = {"bread_white":20}
	GS.upgrades = {}

func _part_ending() -> void:
	await _open(_near_goal)
	var reached := {"n":0}
	GS.goal_reached.connect(func() -> void: reached.n += 1)
	_check(m.looks.stage==8 and m.ending==null,"9.9억에서는 아직 엔딩이 아니다")
	_check(await _throw_once(),"마지막 한 번을 던진다")
	_check(await _until(func() -> bool: return m.ending!=null,6.)>=0.,"10억에 닿으면 엔딩이 시작된다")
	_check(reached.n==1 and GS.birds_total()>=IncData.GOAL,"10억 마리 (%d)"%GS.birds_total())
	_check(m.hud.cinematic and not m.can_act() and not GS.ending_seen,"보는 동안 화면 정보와 조작을 치운다")
	var ending: Node3D = m.ending
	var phases := []
	for i in int(32*FPS):
		if ending.phase!="" and not ending.phase in phases:
			phases.append(ending.phase)
		if ending.final():
			break
		await process_frame
	_check(phases.size()>=6 and "rain" in phases and phases[-1]=="final","장면이 차례로 흐른다 %s"%[phases])
	_check(ending.final() and GS.ending_seen,"마지막 카드가 나오면 엔딩을 봤다고 적는다")
	_check(ending.pile.visible_count()>=150 if ending.pile.has_method("visible_count") else true,"더미가 쌓였다")
	await _seconds(1.5)
	_check(m.ending==ending,"카드를 누를 때까지 기다린다")
	_key(KEY_ENTER)
	await _until(func() -> bool: return m.ending==null,5.)
	_check(m.ending==null and m.can_act() and not m.hud.cinematic,"광장에 계속 있기")
	_check(m.looks.stage==9 and m.looks.made.has("king"),"구청 지붕에 비둘기상이 앉는다")
	_check(m.helpers.visible and m.guests.visible and m.swarm.coins.process_mode==Node.PROCESS_MODE_INHERIT,"도우미와 동전이 돌아온다")
	var birds: int = GS.birds_total()
	await _seconds(1.)
	_check(await _throw_once(),"엔딩 뒤에도 던질 수 있다")
	await _seconds(3.)
	_check(GS.birds_total()>birds,"새는 계속 늘어난다")
	await _seconds(6.)
	_check(m.ending==null and reached.n==1,"엔딩은 한 번만 나온다")
	# 항복한 구청장과 인사
	var mayor: Node3D = m.looks.mayor
	await _until(func() -> bool: return not mayor.moving(),12.)
	_stand(Ground.nearest(mayor.position+Vector3(0,0,1.8),.32),mayor.position+Vector3.UP*.95)
	await process_frame
	await process_frame
	_check(m._aim.get("label","")=="구청장과 인사하기","구청장과 인사할 수 있다 (%s)"%m._aim.get("label",""))
	_click()
	await _seconds(1.)

## 폰을 열어 둔 채로 닿고, 중간에 건너뛴다
func _part_skip() -> void:
	await _open(_near_goal)
	m.hud.open_phone()
	await _seconds(.5)
	GS.add_birds({"pigeon":50})
	_check(await _until(func() -> bool: return m.ending!=null,2.)>=0.,"폰을 보는 중에도 엔딩이 시작된다")
	_check(not m.hud.phone_open,"폰은 알아서 접힌다")
	await _seconds(.5)
	_key(KEY_SPACE)
	await process_frame
	_check(not m.ending.final(),"시작하자마자는 건너뛰지 않는다")
	await _seconds(11.5)
	_key(KEY_ESCAPE)
	await _seconds(.2)
	_check(m.ending.phase=="final","건너뛰면 마지막 장면이다")
	_check(not m.hud.menu_open(),"엔딩 중에는 메뉴가 열리지 않는다")
	await _until(func() -> bool: return m.ending.final(),6.)
	_check(m.ending.final() and GS.ending_seen,"건너뛰어도 기록이 남는다")
	m.ending.card.done.emit()
	await _until(func() -> bool: return m.ending==null,5.)
	_check(m.can_act(),"단추를 눌러 광장으로 돌아온다")
	_check(m.looks.stage==9 and is_equal_approx(m._gold,0.),"노을이 걷히고 낮으로 돌아온다")

## 저장: 엔딩 직전에 끈 것, 엔딩을 본 것
func _part_load() -> void:
	await _open(_near_goal)
	GS.add_birds({"pigeon":100})
	GS.save_game()                    # 10억을 넘기고 엔딩을 보기 전에 껐다
	_check(GS.load_game() and GS.birds_total()>=IncData.GOAL and not GS.ending_seen,"엔딩 전 저장을 읽는다")
	m._on_title_dismissed()
	_check(await _until(func() -> bool: return m.ending!=null,3.)>=0.,"다시 켜면 못 본 엔딩을 보여 준다")
	await _seconds(1.5)
	m.ending.skip()
	await _until(func() -> bool: return m.ending.final(),6.)
	m.ending.leave()
	await _until(func() -> bool: return m.ending==null,5.)
	GS.save_game()
	_check(GS.load_game() and GS.ending_seen,"엔딩을 본 저장을 읽는다")
	m._on_title_dismissed()
	await _seconds(3.)
	_check(m.ending==null and m.can_act(),"엔딩을 본 저장은 바로 광장이다")
	_check(m.looks.stage==9 and m.looks.made.has("king") and m.looks.made.has("banner"),"구구구청의 모습 그대로다")
	_check(m.looks.mayor!=null and m.looks.mayor.surrender>.9,"구청장은 백기를 들고 서 있다")
	_check(await _throw_once(),"무한 모드에서 던진다")
