extends SceneTree
## 비둘기 겹침 방지(FlockSeparation) 비용·효과 측정 — 렌더러 불필요
## 실행: godot --headless --path . -s res://tools/flock_sep_bench.gd
## 시나리오: 잔디 1,200마리가 빵 한 점으로 몰려드는 최악 상황을 120프레임 돌려
##   A) 없음  B) 밀어내기만  C) 해바라기 자리배정만  D/E) 자리배정+밀어내기(프레임당 400/200마리) 를 비교한다.
const N := 1200
const FRAMES := 480   # 8초: 먼 새까지 도착한 뒤 상태를 본다
const AREA := Rect2(-14.0, -16.0, 28.0, 24.0)
const BREAD := Vector3(0.0, 0.0, -3.0)

func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261215
	var start := PackedVector3Array()
	start.resize(N)
	for i in N:
		start[i] = Vector3(rng.randf_range(-10.0, 10.0), 0.0, rng.randf_range(-9.0, 3.5))
	print("== 겹침 방지 측정: %d마리, %d프레임(3m/s), 빵 한 점으로 몰림 ==" % [N, FRAMES])
	for mode in ["A 없음", "B 밀어내기만(400/f)", "C 자리배정만", "D 자리배정+밀어내기(400/f)", "E 자리배정+밀어내기(200/f)", "F 자리배정+밀어내기(100/f)"]:
		_run(mode, start)
	# 흩어진 평상시 비용
	var sep := FlockSeparation.new(AREA)
	var pos := start.duplicate()
	var tg := Time.get_ticks_usec()
	for f in FRAMES:
		sep.rebuild_grid(pos, N)
	print("격자 재구성만: %.3f ms/회" % (float(Time.get_ticks_usec() - tg) / 1000.0 / FRAMES))
	for b in [100, 200, 400]:
		sep.budget = b
		var tb := Time.get_ticks_usec()
		for f in FRAMES:
			sep.solve(pos, N, f)
		print("평상시(흩어짐, %d/f) solve 비용: %.3f ms/frame" % [b, float(Time.get_ticks_usec() - tb) / 1000.0 / FRAMES])
	quit()

func _run(mode: String, start: PackedVector3Array) -> void:
	var pos := start.duplicate()
	var sep := FlockSeparation.new(AREA)
	sep.budget = {"E": 200, "F": 100}.get(mode[0], 400)
	var use_sep := mode[0] in ["B", "D", "E", "F"]
	var slots := mode[0] in ["C", "D", "E", "F"]
	var speed := 3.0 / 60.0
	var us := 0
	# 자리 배정: 빵에 가까운 새부터 안쪽 자리 (게임에선 "도착 순번"이 자연히 이 역할)
	var order: Array = range(N)
	order.sort_custom(func(a, b): return start[a].distance_squared_to(BREAD) < start[b].distance_squared_to(BREAD))
	var slot_of := PackedVector3Array()
	slot_of.resize(N)
	for rank in N:
		slot_of[order[rank]] = FlockSeparation.spiral_slot(rank)
	for f in FRAMES:
		for i in N:
			var tgt := BREAD + (slot_of[i] if slots else Vector3.ZERO)
			var d := tgt - pos[i]
			d.y = 0.0
			var l := d.length()
			if l > 0.001:
				pos[i] += d / l * minf(speed, l)
		if use_sep:
			var t0 := Time.get_ticks_usec()
			sep.solve(pos, N, f)
			us += Time.get_ticks_usec() - t0
	# 결과: 0.30m 미만으로 붙은 쌍(눈에 띄는 겹침) 수, 최소 거리, 무리 반경
	var chk := FlockSeparation.new(AREA)
	var md := chk.min_pair_distance(pos, N)
	var bad := _count_close(pos, 0.30)
	var rmax := 0.0
	for i in N:
		rmax = maxf(rmax, Vector2(pos[i].x - BREAD.x, pos[i].z - BREAD.z).length())
	print("%-28s 비용 %.3f ms/f · 최소간격 %.2fm · 0.30m 미만 쌍 %d · 무리 반경 %.1fm" % [mode, float(us) / 1000.0 / FRAMES, md, bad, rmax])

func _count_close(pos: PackedVector3Array, lim: float) -> int:
	var c := 0
	var l2 := lim * lim
	for i in N:
		for j in range(i + 1, N):
			var dx := pos[i].x - pos[j].x
			if absf(dx) >= lim:
				continue
			var dz := pos[i].z - pos[j].z
			if dx * dx + dz * dz < l2:
				c += 1
	return c
