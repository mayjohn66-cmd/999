extends Node3D
class_name SwarmSim

## ============================================================================
## 구구단 v4.0 — 노-조준 먹이 투척 → 3D 생물 몰려와 식사 → 효과 팝업 + 900마리 군집
## ============================================================================

signal intro_bread_landed
signal throw_sequence_finished

const MAX_PIGEONS: int = 900
const LAWN_X_MIN: float = -10.2
const LAWN_X_MAX: float = 10.2
const LAWN_Z_MIN: float = -9.4
const LAWN_Z_MAX: float = 3.6

var _mm_body: MultiMeshInstance3D
var _mm_head: MultiMeshInstance3D
var _mm_beak: MultiMeshInstance3D
var _mm_custom: MultiMeshInstance3D = null
var _custom_flap_mat: ShaderMaterial = null
var _use_custom_flock: bool = false

var _pos: PackedVector3Array = PackedVector3Array()
var _vel: PackedVector3Array = PackedVector3Array()
var _cycles := PackedFloat32Array()
var _yaw := PackedFloat32Array()
var _phase: PackedFloat32Array = PackedFloat32Array()
var _scale_f: PackedFloat32Array = PackedFloat32Array()
var _active_count: int = 10

var _attract_point: Vector3 = Vector3(0, 0.2, -2.5)
var _attract_timer: float = 0.0
var _protest_march_timer: float = 0.0
var _time: float = 0.0

var _fx_parent: Node3D
var _flying_baits: Array[Dictionary] = []
var _held_pieces: Array[Dictionary] = []
var _landed := {}      # throw_id → {piece_idx: true}
var _deferred := {}    # throw_id → {piece_idx: [visitor spawn args]}
var _resolving_tid := -1
var _crumbs: Array[Dictionary] = []
var _visitors: Array[Dictionary] = []   # 먹이 먹으러 달려오는 3D 생물 액터들!
var _popups: Array[Dictionary] = []     # 3D 머리 위 효과 배너 팝업!
var _pending_auto_finish_timer: float = -1.0

func _ready() -> void:
	_fx_parent = Node3D.new()
	_fx_parent.name = "BaitAndVisitorFX"
	add_child(_fx_parent)

	_init_multimesh_flock()

	GameState.state_changed.connect(_sync_flock_size)
	GameState.bait_throw_resolved.connect(_on_bait_throw_resolved)
	GameState.morning_cat_gift.connect(_on_morning_cat_gift)
	_sync_flock_size()

func _init_multimesh_flock() -> void:
	_pos.resize(MAX_PIGEONS)
	_vel.resize(MAX_PIGEONS)
	_phase.resize(MAX_PIGEONS)
	_cycles.resize(MAX_PIGEONS)
	_yaw.resize(MAX_PIGEONS)
	_scale_f.resize(MAX_PIGEONS)

	var custom_data: Dictionary = ToonFactory.extract_custom_pigeon_mesh_data()
	if not custom_data.is_empty():
		var c_mesh: Mesh = custom_data["mesh"]
		var c_tex: Texture2D = custom_data["albedo_tex"]
		_custom_flap_mat = ToonFactory.create_pigeon_flap_material(c_tex, 0.016, true)
		_mm_custom = _create_mm(c_mesh, _custom_flap_mat, true)
		_use_custom_flock = true

		var tints: Array[Color] = [
			Color("#ffffff"), Color("#f2f6ff"), Color("#eef2f7"),
			Color("#e4ecf5"), Color("#fff8e8"), Color("#ffd97d"),
		]
		for i in range(MAX_PIGEONS):
			_pos[i] = Vector3(randf_range(LAWN_X_MIN, LAWN_X_MAX), 0.16, randf_range(LAWN_Z_MIN, LAWN_Z_MAX))
			_vel[i] = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
			_phase[i] = randf() * TAU
			_scale_f[i] = randf_range(0.68, 0.96)
			var c: Color = tints[5] if (i % 23 == 0) else tints[i % 5]
			_mm_custom.multimesh.set_instance_color(i, c)
		return

	var body_mesh := SphereMesh.new()
	body_mesh.radius = 0.24
	body_mesh.height = 0.44
	body_mesh.radial_segments = 8
	body_mesh.rings = 6
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.14
	head_mesh.height = 0.28
	var beak_mesh := CylinderMesh.new()
	beak_mesh.top_radius = 0.005
	beak_mesh.bottom_radius = 0.055
	beak_mesh.height = 0.16

	var body_mat := ToonFactory.make_toon_mat(Color.WHITE, 0.02).duplicate() as StandardMaterial3D
	body_mat.vertex_color_use_as_albedo = true
	var head_mat := ToonFactory.make_toon_mat(Color.WHITE, 0.015).duplicate() as StandardMaterial3D
	head_mat.vertex_color_use_as_albedo = true
	var beak_mat := ToonFactory.make_toon_mat(Color("#ff9f1c"), 0.01)

	_mm_body = _create_mm(body_mesh, body_mat, true)
	_mm_head = _create_mm(head_mesh, head_mat, true)
	_mm_beak = _create_mm(beak_mesh, beak_mat, false)

	var palette: Array[Color] = [
		Color("#8ec0e4"), Color("#9fb7c9"), Color("#7da5c4"),
		Color("#b0bec5"), Color("#c7d3dd"), Color("#ffd166"),
	]
	for i in range(MAX_PIGEONS):
		_pos[i] = Vector3(randf_range(LAWN_X_MIN, LAWN_X_MAX), 0.22, randf_range(LAWN_Z_MIN, LAWN_Z_MAX))
		_vel[i] = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
		_phase[i] = randf() * TAU
		_scale_f[i] = randf_range(0.85, 1.22)
		var c: Color = palette[5] if (i % 19 == 0) else palette[i % 5]
		_mm_body.multimesh.set_instance_color(i, c)
		_mm_head.multimesh.set_instance_color(i, c.lightened(0.08))

func _create_mm(mesh: Mesh, mat: Material, use_col: bool) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = use_col
	mm.use_custom_data = mat is ShaderMaterial
	mm.mesh = mesh
	mm.instance_count = MAX_PIGEONS
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)
	return mmi

func _sync_flock_size() -> void:
	var p: float = maxf(1.0, GameState.get_total_army())
	var log_v: float = log(p) / log(10.0)
	_active_count = clampi(int(round(6.0 + pow(log_v, 1.9) * 19.0)), 4, MAX_PIGEONS)

## ============================================================================
## 인트로 첫 빵 투척 (외로운 비둘기에게!)
## ============================================================================
const Bait = preload("res://scripts/bait_visual.gd")
var _landing_points: Array[Vector3] = []

func launch_intro_throw(start_pos: Vector3, per_click := false) -> void:
	launch_bait_throw({"bait_def":IncData.BAITS[0],"pieces":1,"intro":true},start_pos,per_click)

## ADR-029 · SB-01 §1.1 — 빵은 칸수만큼 클릭: per_click이면 0번 조각만 바로 날고
## 나머지 조각은 왼손에 남아 _held_pieces에서 기다리다 클릭마다 release_next()로 1개씩 난다.
## 1칸 빵(1조각)은 왼손 Remainder가 휙 따라가는 정산 없는 연출용 조각을 하나 더 든다.
## 정산은 그대로 0번 조각 착지 1회(IMPL 계약 불변); 조각별 방문 동물만 그 조각이 착지할 때 나타난다.
func release_next(start_pos: Vector3) -> bool:
	if _held_pieces.is_empty():
		return false
	var fb: Dictionary = _held_pieces.pop_front()
	_launch_held(fb,start_pos)
	return true

func release_held(start_pos: Vector3) -> void:
	while not _held_pieces.is_empty():
		_launch_held(_held_pieces.pop_front(),start_pos)

func has_held() -> bool:
	return not _held_pieces.is_empty()

func held_count() -> int:
	return _held_pieces.size()

func _launch_held(fb: Dictionary, start_pos: Vector3) -> void:
	fb.start = start_pos
	fb.t = 0.0
	fb.node.position = start_pos
	_flying_baits.append(fb)
	_spawn_crumb_flyers(fb)

## Bite와 함께 Crumb1~3 부스러기가 부채꼴로 흩어진다 (정산 없음, 착지 시 작은 톡).
func _spawn_crumb_flyers(fb: Dictionary) -> void:
	var food: Dictionary = fb.ctx.bait_def
	if food.family != "bread" or not Bait.has_part(food.id,"Crumb1"):
		return
	var k := int(food.size)-1
	for i in 2+k:
		var node := MeshInstance3D.new()
		Bait.apply_part(node,food.id,Bait.CRUMBS_PARTS[i%3])
		node.position = fb.start
		node.visible = false
		_fx_parent.add_child(node)
		var end: Vector3 = fb.end + Vector3(randf_range(-.75,.75),0,randf_range(-.35,.55))
		_flying_baits.append({
			"node":node,"start":fb.start,"end":end,"t":-randf_range(0,.07),
			"dur":fb.dur*randf_range(.82,1.0),"arc":fb.arc*randf_range(.6,1.05),
			"index":2+i,"ctx":fb.ctx,"points":fb.points,"landed":false,"trail":0.0,
			"gold":false,"cosmetic":true,"crumb":true,
		})

func launch_bait_throw(ctx: Dictionary, start_pos: Vector3, per_click := false) -> void:
	var food: Dictionary = ctx.bait_def
	var family: String = food.family
	var k := int(food.size)-1
	var intro := bool(ctx.get("intro",false))
	var spread: float = Bait.SPREAD[k]
	var center := Vector3(randf_range(-1.3,1.3),.205,randf_range(-2.8,-1.2))
	if intro:
		center = Vector3(0,.205,-2.2)
	elif family == "snack":
		spread *= 1.25
		center.z += 1.2
	elif family == "feed":
		# Bench front is z=8.41. Keep food on the path beyond the seat.
		center = Vector3(randf_range(-.38,.38),.205,5.14)
	var points: Array[Vector3] = []
	var count: int = ctx.pieces
	var tid := int(ctx.get("throw_id",-1))
	_landed[tid] = {}
	for i in count:
		var fan := (float(i)/(count-1)-.5)*2 if count>1 else 0.0
		var end := center + Vector3(fan*spread,0,absf(fan)*.45)
		if family == "feed":
			end.x *= .73
			end.z += randf_range(0,.36)
		points.append(end)
		var node := MeshInstance3D.new()
		Bait.apply(node,food.id,true)
		node.position = start_pos
		node.visible = i == 0
		_fx_parent.add_child(node)
		var delay := i*.05
		if ctx.get("clip",false) and i==count-1:
			delay = (i-1)*.05+.12
		var held := per_click and i > 0
		var fb := {
			"node":node,"start":start_pos,"end":end,"t":0.0 if held else -delay,
			"dur":Bait.FLIGHT[k],"arc":Bait.ARC[k]*(.36 if family=="feed" else 1.0),
			"index":i,"ctx":ctx,"points":points,"landed":false,"trail":0.0,
			"gold":i==3 and ctx.get("tank",false),
		}
		if held:
			node.visible = false
			_held_pieces.append(fb)
		else:
			_flying_baits.append(fb)
			if per_click:
				_spawn_crumb_flyers(fb)
	if per_click and count == 1:
		# 1칸 빵: 왼손 Remainder도 0.14s 뒤 휙! — 정산 없는 연출용 조각
		var half := MeshInstance3D.new()
		Bait.apply(half,food.id,true)
		half.visible = false
		_fx_parent.add_child(half)
		_held_pieces.append({
			"node":half,"start":start_pos,"end":points[0]+Vector3(randf_range(-.5,.5),0,randf_range(.2,.5)),"t":0.0,
			"dur":Bait.FLIGHT[k]*.92,"arc":Bait.ARC[k]*.8,
			"index":1,"ctx":ctx,"points":points,"landed":false,"trail":0.0,"gold":false,"cosmetic":true,
		})

func _on_piece_landed(tid: int, idx: int) -> void:
	if not _landed.has(tid):
		return
	_landed[tid][idx] = true
	if _deferred.has(tid) and _deferred[tid].has(idx):
		for args in _deferred[tid][idx]:
			_spawn_visitor_animal.callv(args)
		_deferred[tid].erase(idx)
	if not _deferred.has(tid) or _deferred[tid].is_empty():
		_deferred.erase(tid)
	for old in _landed.keys():
		if old < tid - 4:
			_landed.erase(old)

func _advance_bait(fb: Dictionary, delta: float) -> bool:
	var node: MeshInstance3D = fb.node
	var ctx: Dictionary = fb.ctx
	var food: Dictionary = ctx.bait_def
	var k := int(food.size)-1
	var feed: bool = food.family=="feed"
	fb.t += delta
	var age: float = fb.t
	if age < 0:
		return false
	node.visible = true
	var u := minf(1,age/fb.dur)
	var dst: Vector3 = fb.end
	var start: Vector3 = fb.start
	var scale_end := 1.95 if feed else (2.6 if fb.get("crumb",false) else 3.65)
	node.scale = Vector3.ONE*lerpf(1.0,scale_end,smoothstep(0,.7,u))
	node.rotation = Vector3(u*TAU*(.75 if feed else 1.65),u*TAU,fb.index+u*3)
	if u < 1:
		node.position = start.lerp(dst,u) + Vector3.UP*(4*u*(1-u)*fb.arc)
		if (fb.gold or food.family=="bread") and age>=fb.trail and not fb.get("crumb",false):
			fb.trail = age+.035
			_spawn_impact_burst(node.position,Color("#ffba17") if fb.gold else Color("#ffe5a1"),2 if fb.gold else 1,true)
		return false
	if not fb.landed:
		fb.landed = true
		if fb.get("crumb",false):
			_spawn_impact_burst(dst,food.color,1)
		else:
			_spawn_impact_burst(dst,Color("#ffd144") if fb.gold else food.color,Bait.CRUMBS[k] if fb.index==0 else 3)
			Sfx.play_bait_land(food.family,k)
		if not fb.get("cosmetic",false):
			_on_piece_landed(int(ctx.get("throw_id",-1)),fb.index)
		if fb.index == 0:
			_attract_point = dst
			_attract_timer = 0.0 if feed else 2.6
			if ctx.get("intro",false):
				intro_bread_landed.emit()
			else:
				_landing_points = fb.points
				_resolving_tid = int(ctx.get("throw_id",-1))
				GameState.resolve_park_throw(ctx)
				_resolving_tid = -1
				_landing_points = []
	var ground: float = age-fb.dur
	var bounces := 2 if food.family=="snack" or k==1 else 1
	var beat := ground/.112
	node.position = dst
	if beat < bounces:
		node.position.y += absf(sin(beat*PI))*(.09 if feed else .21)/(1+floorf(beat))
	node.scale *= 1-smoothstep(.31,.43,ground)
	if ground >= .43:
		node.queue_free()
		return true
	return false



func _make_bait_chunk_mesh(col: Color, sz: float) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = Vector3(sz, sz * 0.56, sz)
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = ToonFactory.make_toon_mat(col, 0.022)
	return mi

func _on_bait_throw_resolved(_bait_def: Dictionary, events: Array) -> void:
	# The HUD ribbon owns reward text. Place visitors at their own piece.
	for i in range(events.size()):
		var ev: Dictionary = events[i]
		var cid: String = str(ev["creature_id"])
		var is_dbl: bool = bool(ev.get("is_double", false))
		var angle: float = (float(i) / maxf(1.0, float(events.size()))) * TAU + randf_range(-0.3, 0.3)
		var idx := int(ev.get("piece_idx",-1))
		var target := _landing_points[idx] if idx >= 0 and idx < _landing_points.size() else _attract_point
		var offset := Vector3(cos(angle),0,sin(angle))
		var eat_pos := target + offset*.41
		eat_pos.y = .16
		var args := [cid,eat_pos,"",is_dbl,i*.2,target,ev.get("source_id","")=="acc_cheese"]
		# 클릭 분할 빵: 아직 왼손에 남은 조각 몫의 손님은 그 조각이 착지할 때 온다
		var tid := _resolving_tid
		if idx > 0 and _landed.has(tid) and not _landed[tid].has(idx):
			if not _deferred.has(tid):
				_deferred[tid] = {}
			if not _deferred[tid].has(idx):
				_deferred[tid][idx] = []
			args[4] = (_deferred[tid][idx] as Array).size()*.2
			_deferred[tid][idx].append(args)
			continue
		_spawn_visitor_animal.callv(args)


	# 마지막 먹이였다면 식사 & 효과 팝업을 충분히 보여준 뒤 자동으로 스마트폰 중고마켓 전환!
	if not GameState.throw_in_flight and GameState.get_remaining_baits_count() == 0:
		_pending_auto_finish_timer = minf(3.85,2.0+maxi(0,events.size()-1)*.2)

func _on_morning_cat_gift(summary_lines: Array, _total_added: float) -> void:
	# 어제 먹인 고양이가 아침 벤치 앞에서 비둘기를 물고 인사하는 3D 연출!
	var pos := Vector3(0.0, 0.16, -2.0)
	_spawn_visitor_animal("cat_calico", pos, str(summary_lines[0]) if not summary_lines.is_empty() else "고양이의 보은!", true, 0.0)
	_attract_point = pos
	_attract_timer = 3.0

func _spawn_visitor_animal(cid: String, eat_pos: Vector3, headline: String, is_rare_pop: bool, delay: float, target := Vector3.INF, rat_bonus := false) -> void:
	var visual: Node3D = ToonFactory.build_variant_creature_visual(cid)
	var side_x: float = -12.5 if randf() < 0.5 else 12.5
	var start_pos := Vector3(side_x, 0.16, eat_pos.z + randf_range(-2.5, 2.5))
	if target == Vector3.INF:
		target = _attract_point
	if target.z > 4.0:
		visual.scale *= .49
		start_pos.z = minf(6.3,start_pos.z)
	if rat_bonus:
		start_pos = Vector3(1.1,.15,8.0)
	if visual.has_meta("gait"):
		var gait: Vector4 = visual.get_meta("gait")
		visual.set_meta("stride_scale", visual.scale.x)
		var outward := (eat_pos - target).slide(Vector3.UP).normalized()
		if outward.is_zero_approx():
			outward = Vector3.RIGHT
		var reach := float(ToonFactory.ACTIONS[visual.get_meta("species")][1]) * 1.30
		eat_pos = Vector3(target.x, 0.15, target.z) + outward * reach * visual.scale.x
		start_pos = eat_pos + outward * gait.x * 1.30 * visual.scale.x * 1.5
		var morsel := _make_bait_chunk_mesh(Color("#ffc35a"), 0.106)
		visual.add_child(morsel)
		morsel.top_level = true
		morsel.position = Vector3(target.x, 0.19, target.z)
		morsel.visible = false
		visual.set_meta("morsel", morsel)
	visual.position = start_pos
	_fx_parent.add_child(visual)

	_visitors.append({
		"node": visual, "scale": visual.scale, "start": start_pos, "eat_pos": eat_pos,
		"t": -delay, "popped": false, "headline": headline,
		"is_rare": is_rare_pop, "color": IncData.get_creature(cid)["color"],
	})

func _spawn_popup_label(pos: Vector3, text: String, col: Color, is_big: bool) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.position = pos + Vector3(0, 1.9, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 56 if is_big else 42
	lbl.outline_size = 14
	lbl.modulate = Color("#ffd166") if is_big else col.lightened(0.32)
	lbl.pixel_size = 0.015 if is_big else 0.013
	ToonFactory.apply_kr_label3d(lbl)
	_fx_parent.add_child(lbl)
	_popups.append({"node": lbl, "life": 1.65 if is_big else 1.25})

func _spawn_impact_burst(pos: Vector3, col: Color, count: int, trail := false) -> void:
	var mat := ToonFactory.make_toon_mat(col, 0.01)
	var sm := SphereMesh.new()
	sm.radius = .052 if trail else .06
	sm.height = sm.radius*2
	sm.radial_segments = 6
	sm.rings = 3
	for _i in range(count):
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = mat
		mi.position = pos
		_fx_parent.add_child(mi)
		_crumbs.append({
			"node": mi,
			"vel": Vector3.ZERO if trail else Vector3(randf_range(-4.0, 4.0), randf_range(2.8, 6.2), randf_range(-4.0, 4.0)),
			"life": .22 if trail else .55,
		})

func play_protest_march() -> void:
	_protest_march_timer = 3.2
	_attract_point = Vector3(0.0, 1.6, -23.0)
	_attract_timer = 3.2
	Sfx.play_charge()

func clear_park_fx() -> void:
	for list in [_flying_baits,_crumbs,_held_pieces]:
		for fx in list:
			fx.node.queue_free()
		list.clear()
	_landed.clear()
	_deferred.clear()
	for v in _visitors:
		var n: Node3D = v["node"]
		if is_instance_valid(n):
			n.queue_free()
	_visitors.clear()
	for p in _popups:
		var l: Label3D = p["node"]
		if is_instance_valid(l):
			l.queue_free()
	_popups.clear()
	_pending_auto_finish_timer = -1.0

## ============================================================================
## 60fps 업데이트
## ============================================================================
func _process(delta: float) -> void:
	_time += delta

	# 1. 비행 중인 먹이
	for i in range(_flying_baits.size() - 1, -1, -1):
		if _advance_bait(_flying_baits[i],delta):
			_flying_baits.remove_at(i)

	# 2. 부스러기 파편
	for i in range(_crumbs.size() - 1, -1, -1):
		var c: Dictionary = _crumbs[i]
		var life: float = float(c["life"]) - delta
		c["life"] = life
		var node: MeshInstance3D = c["node"]
		if life <= 0.0:
			if is_instance_valid(node):
				node.queue_free()
			_crumbs.remove_at(i)
		elif is_instance_valid(node):
			var v: Vector3 = c["vel"]
			v.y -= 13.0 * delta
			c["vel"] = v
			node.position += v * delta
			node.scale = Vector3.ONE * clampf(life * 2.5, 0.05, 1.0)

	# 3. 먹이 먹으러 달려오는 3D 도심 생물들! (달려옴 0~0.42s → 콕콕 식사 & 효과 발동 0.42~1.35s → 퇴장 1.35~1.95s)
	for i in range(_visitors.size() - 1, -1, -1):
		var v: Dictionary = _visitors[i]
		var t: float = float(v["t"]) + delta
		v["t"] = t
		var node: Node3D = v["node"]
		if not is_instance_valid(node):
			_visitors.remove_at(i)
			continue
		if t < 0.0:
			node.visible = false
			continue
		node.visible = true
		var start_p: Vector3 = v["start"]
		var eat_p: Vector3 = v["eat_pos"]
		var bird := node.has_meta("gait")
		if bird and t < 0.42:
			node.get_meta("morsel").visible = true
			var progress := t / 0.42
			node.position = start_p.lerp(eat_p, progress)
			var facing := eat_p - start_p
			node.rotation.y = atan2(-facing.x, -facing.z)
			node.scale = v["scale"] * maxf(0.001, smoothstep(0.0, 0.18, progress))
			if node.has_meta("rig_player"):
				if progress < 0.24:
					var player: AnimationPlayer = node.get_meta("rig_player")
					var flight_length := player.get_animation(&"Flight").length
					ToonFactory.sample_rigged_bird(node, &"Flight", flight_length - minf(0.25, flight_length) * (1.0 - progress / 0.24))
				else:
					ToonFactory.sample_rigged_bird(node, &"Landing", (progress - 0.24) * 0.5 / 0.76)
			else:
				ToonFactory.pose_bird(node, start_p.distance_to(node.position), 1.0 - smoothstep(0.85, 1.0, progress))
		elif t < 0.42:
			var p: float = smoothstep(0.0, 1.0, t / 0.42)
			node.position = start_p.lerp(eat_p, p)
			node.position.y = 0.16 + absf(sin(t * 22.0)) * 0.24
			var d: Vector3 = eat_p - start_p
			node.rotation.y = atan2(-d.x, -d.z)
		elif t < 1.35:
			# 콕콕 쪼아 먹는 모션 + 효과 팝업 발동!
			if not bool(v["popped"]) and (not bird or t >= 0.795):
				v["popped"] = true
				if not str(v.headline).is_empty():
					_spawn_popup_label(eat_p, str(v["headline"]), v["color"], bool(v["is_rare"]))
				var hit: Vector3 = node.get_meta("morsel").position if bird else eat_p
				_spawn_impact_burst(hit, v["color"], 12 if bool(v["is_rare"]) else 6)
				Sfx.play_coo()
			if bird:
				node.position = eat_p
				node.scale = v["scale"]
				var forward := eat_p - start_p
				node.rotation.y = atan2(-forward.x, -forward.z)
				var morsel: MeshInstance3D = node.get_meta("morsel")
				morsel.visible = t < 0.795
				morsel.scale = Vector3.ONE * (0.55 if t >= 0.525 else 1.0)
				ToonFactory.feed_bird(node, t - 0.42, bool(v["is_rare"]))
				continue
			node.position = eat_p + Vector3(0, absf(sin((t - 0.42) * 18.0)) * 0.18, 0)
			node.rotation_degrees.x = sin((t - 0.42) * 24.0) * 16.0
		elif t < 1.95:
			var p: float = smoothstep(0.0, 1.0, (t - 1.35) / 0.60)
			if bird:
				var direction := (start_p - eat_p).normalized()
				node.rotation.y = atan2(direction.x, direction.z) + PI * smoothstep(0.0, 0.15, t - 1.35)
				p = smoothstep(1.47, 1.95, t)
				node.get_meta("morsel").visible = false
				node.position = eat_p + direction * start_p.distance_to(eat_p) * 1.5 * p
				if node.has_meta("rig_player"):
					if t < 1.73:
						ToonFactory.sample_rigged_bird(node, &"Takeoff", (t - 1.35) * 0.48 / 0.38)
					else:
						ToonFactory.sample_rigged_bird(node, &"Flight", t - 1.73)
				else:
					ToonFactory.pose_bird(node, node.position.distance_to(eat_p), smoothstep(0.0, 0.1, p))
				node.scale = v["scale"] * maxf(0.001, 1.0 - smoothstep(0.75, 1.0, p))
				continue
			var exit_p := eat_p + Vector3((1.0 if eat_p.x >= 0.0 else -1.0) * 10.0, 0.0, -4.0)
			node.position = eat_p.lerp(exit_p, p)
			node.position.y = 0.16 + absf(sin(t * 20.0)) * 0.22
			node.rotation_degrees.x = 0.0
		else:
			node.queue_free()
			_visitors.remove_at(i)

	# 4. 3D 효과 배너 팝업
	for i in range(_popups.size() - 1, -1, -1):
		var pop: Dictionary = _popups[i]
		var life: float = float(pop["life"]) - delta
		pop["life"] = life
		var lbl: Label3D = pop["node"]
		if life <= 0.0 or not is_instance_valid(lbl):
			if is_instance_valid(lbl):
				lbl.queue_free()
			_popups.remove_at(i)
		else:
			lbl.position.y += delta * 1.15
			lbl.modulate.a = clampf(life * 1.4, 0.0, 1.0)

	# 5. 마지막 먹이 자동 종료 타이머
	if _pending_auto_finish_timer > 0.0 and GameState.day_finish_pending and _held_pieces.is_empty() and _deferred.is_empty():
		_pending_auto_finish_timer -= delta
		if _pending_auto_finish_timer <= 0.0:
			_pending_auto_finish_timer = -1.0
			throw_sequence_finished.emit()
			# ADR-008: 연출 종료 회신 → IMPL이 마켓 전환 (회신이 없어도 IMPL 4.0s 페일세이프)
			GameState.notify_throw_sequence_finished()

	# 6. 900마리 비둘기 군집
	if _attract_timer > 0.0:
		_attract_timer = maxf(0.0, _attract_timer - delta)
	if _protest_march_timer > 0.0:
		_protest_march_timer = maxf(0.0, _protest_march_timer - delta)
	_update_flock(delta)

func _update_flock(delta: float) -> void:
	var show_flock: bool = (
		not GameState.title_active
		and not GameState.intro_throw_pending
		and GameState.phase != GameState.Phase.HOME_PREP
	)
	if _use_custom_flock:
		_mm_custom.visible = show_flock
	else:
		_mm_body.visible = show_flock
		_mm_head.visible = show_flock
		_mm_beak.visible = show_flock
	if not show_flock:
		return

	var zero_xform := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0))
	var marching: bool = _protest_march_timer > 0.0

	for i in range(MAX_PIGEONS):
		if i >= _active_count:
			if _use_custom_flock:
				_mm_custom.multimesh.set_instance_transform(i, zero_xform)
			else:
				_mm_body.multimesh.set_instance_transform(i, zero_xform)
				_mm_head.multimesh.set_instance_transform(i, zero_xform)
				_mm_beak.multimesh.set_instance_transform(i, zero_xform)
			continue

		var p: Vector3 = _pos[i]
		var v: Vector3 = _vel[i]
		var ph: float = _phase[i]
		var sc: float = _scale_f[i]

		var target: Vector3
		if marching:
			var angle: float = ph + _time * 1.2
			target = Vector3(cos(angle) * 7.5, 1.5 + sin(angle * 2.0) * 1.8, -22.5 + sin(angle) * 3.0)
		elif _attract_timer > 0.0:
			var ring_r: float = 0.8 + fmod(ph * 1.7, 3.4)
			target = _attract_point + Vector3(cos(ph * 3.0) * ring_r, 0.16, sin(ph * 3.0) * ring_r)
		else:
			target = Vector3(sin(_time * 0.45 + ph) * 9.2, 0.16, -3.0 + cos(_time * 0.38 + ph * 1.3) * 5.6)

		var dir: Vector3 = target - p
		var dist: float = dir.length()
		var speed: float = 12.5 if marching else (8.8 if _attract_timer > 0.0 else 2.6)
		if dist > 0.25:
			v = v.lerp(dir.normalized() * speed, clampf(delta * 4.5, 0.0, 1.0))
		else:
			v = v.lerp(Vector3.ZERO, clampf(delta * 6.0, 0.0, 1.0))

		var previous := p
		p += v * delta
		if not marching:
			p.x = clampf(p.x, LAWN_X_MIN - 2.0, LAWN_X_MAX + 2.0)
			p.z = clampf(p.z, LAWN_Z_MIN - 4.0, LAWN_Z_MAX + 1.2)
			if _use_custom_flock:
				p.y = 0.15
			else:
				p.y = 0.22 + absf(sin(_time * (10.5 if _attract_timer > 0.0 else 5.8) + ph)) * 0.20
		else:
			p.y = maxf(0.4, p.y + sin(_time * 14.0 + ph) * 0.14)

		_pos[i] = p
		_vel[i] = v

		if _use_custom_flock:
			var travel := Vector2(p.x - previous.x, p.z - previous.z)
			var pace := travel.length() / maxf(delta, 0.00001)
			if pace > 0.03:
				_yaw[i] = atan2(-travel.x, -travel.y)
			if not marching:
				_cycles[i] = fposmod(_cycles[i] + travel.length() / (sc * ToonFactory.GAITS.pigeon.x), 1.0)
			var weight := 0.0 if marching else smoothstep(0.02, 0.35, pace)
			var peck := 0.0
			if not marching and _attract_timer > 0.0 and pace < 0.35:
				peck = ToonFactory.peck_pulse(fposmod(_time + ph, 0.72)) * (1.0 - weight)
			var stroke := 0.0
			if marching or pace > 3.0:
				stroke = 0.5 + 0.5 * sin(_time * 24.0 + ph)
			_mm_custom.multimesh.set_instance_custom_data(i, Color(_cycles[i], weight, peck, stroke))
			var b_c := Basis(Vector3.UP, _yaw[i])
			b_c = b_c.scaled(Vector3.ONE * sc)
			_mm_custom.multimesh.set_instance_transform(i, Transform3D(b_c, p))
		else:
			var yaw: float = atan2(v.x, v.z) if v.length_squared() > 0.04 else ph
			var basis: Basis = Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc)
			var fwd: Vector3 = basis.z.normalized()
			_mm_body.multimesh.set_instance_transform(i, Transform3D(basis, p))
			_mm_head.multimesh.set_instance_transform(i, Transform3D(basis, p + Vector3(0, 0.22 * sc, 0) + fwd * (0.18 * sc)))
			var beak_basis: Basis = basis * Basis(Vector3.RIGHT, PI * 0.5)
			_mm_beak.multimesh.set_instance_transform(i, Transform3D(beak_basis, p + Vector3(0, 0.20 * sc, 0) + fwd * (0.33 * sc)))
