extends SceneTree
## 군집(비둘기 MultiMesh) 프레임 비용 측정 도구 — ADR-021 성능 예산 확인용
## 실행(실제 렌더러 필요): xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . -s res://tools/flock_bench.gd
## 출력: 비둘기 메시 삼각형 수 · 현재 swarm_sim._update_flock 비용(활성 수별) · 단일 메시 프로토타입 비용(A 개별 호출 / B 버퍼 일괄)
## ※ swarm_sim 구조(_active_count, _update_flock)가 바뀌면 "현재 코드" 부분만 맞춰 고치면 됩니다.
const FRAMES := 240

func _initialize() -> void:
	call_deferred("_run")

func _ms(t0: int) -> float:
	return float(Time.get_ticks_usec() - t0) / 1000.0 / FRAMES

func _run() -> void:
	var GS = root.get_node("GameState")
	GS.title_active = false
	GS.title_transitioning = false
	GS.phase = GS.Phase.PARK_DAY
	var sim: Node3D = load("res://scripts/swarm_sim.gd").new()
	root.add_child(sim)
	await process_frame
	print("custom_flock=", sim._use_custom_flock, " MAX=", sim.MAX_PIGEONS)
	var pd: Dictionary = load("res://scripts/toon_factory.gd").extract_custom_pigeon_mesh_data()
	if not pd.is_empty():
		var arr: Array = (pd["mesh"] as Mesh).surface_get_arrays(0)
		print("비둘기 메시 삼각형: %d" % (arr[Mesh.ARRAY_INDEX].size() / 3))
	for n in [4, 50, 300, 900]:
		sim._active_count = n
		var t0 := Time.get_ticks_usec()
		for f in FRAMES:
			sim._update_flock(1.0 / 60.0)
		print("현재 코드  active=%4d : %.3f ms/frame" % [n, _ms(t0)])
	# --- 프로토타입: 단일 메시 MultiMesh, 활성만 · 버퍼 일괄 ---
	for n in [50, 300, 900, 2600]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = BoxMesh.new()
		mm.instance_count = n
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		root.add_child(mmi)
		var pos := PackedVector3Array(); pos.resize(n)
		var vel := PackedVector3Array(); vel.resize(n)
		var ph := PackedFloat32Array(); ph.resize(n)
		for i in range(n):
			pos[i] = Vector3(randf_range(-12, 12), 0.15, randf_range(-11, 5)); ph[i] = randf() * TAU
		# (A) 활성만 루프 + set_instance_transform/custom_data 개별 호출 (현재 방식에서 비활성 루프만 제거)
		var t0 := Time.get_ticks_usec()
		var time := 0.0
		for f in FRAMES:
			time += 1.0 / 60.0
			for i in range(n):
				var target: Vector3 = Vector3(sin(time * 0.45 + ph[i]) * 9.2, 0.15, -3.0 + cos(time * 0.38 + ph[i] * 1.3) * 5.6)
				var d: Vector3 = target - pos[i]
				vel[i] = vel[i].lerp(d.normalized() * 2.6, 0.075)
				pos[i] += vel[i] / 60.0
				mm.set_instance_custom_data(i, Color(0.5, 0.5, 0.0, 0.0))
				mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, atan2(-vel[i].x, -vel[i].z)), pos[i]))
		var a_ms := _ms(t0)
		# (B) 같은 계산 + 버퍼 일괄 쓰기 (16 float/인스턴스: 3x4 행렬 12 + custom 4)
		var buf := PackedFloat32Array(); buf.resize(n * 16)
		t0 = Time.get_ticks_usec()
		for f in FRAMES:
			time += 1.0 / 60.0
			for i in range(n):
				var target: Vector3 = Vector3(sin(time * 0.45 + ph[i]) * 9.2, 0.15, -3.0 + cos(time * 0.38 + ph[i] * 1.3) * 5.6)
				var d: Vector3 = target - pos[i]
				vel[i] = vel[i].lerp(d.normalized() * 2.6, 0.075)
				var p: Vector3 = pos[i] + vel[i] / 60.0
				pos[i] = p
				var yaw: float = atan2(-vel[i].x, -vel[i].z)
				var c: float = cos(yaw)
				var s: float = sin(yaw)
				var o: int = i * 16
				buf[o] = c;    buf[o+1] = 0.0; buf[o+2] = s;   buf[o+3] = p.x
				buf[o+4] = 0.0; buf[o+5] = 1.0; buf[o+6] = 0.0; buf[o+7] = p.y
				buf[o+8] = -s; buf[o+9] = 0.0; buf[o+10] = c;  buf[o+11] = p.z
				buf[o+12] = 0.5; buf[o+13] = 0.5; buf[o+14] = 0.0; buf[o+15] = 0.0
			mm.buffer = buf
		var b_ms := _ms(t0)
		# (C) 정적 레이어 (옥상 착석): 한 번만 쓰고 매 프레임 아무것도 안 함
		print("프로토타입 n=%4d : (A)활성만 개별호출 %.3f ms · (B)버퍼 일괄 %.3f ms · (C)정적 0 ms" % [n, a_ms, b_ms])
		mmi.queue_free()
	quit()
