extends Node3D
class_name SwarmSim

## ============================================================================
## 🕊️ 구구단 v4.0 — 노-조준 먹이 투척 → 3D 생물 몰려와 식사 → 효과 팝업 + 3층 군집
## ============================================================================

signal throw_sequence_finished

# Reference lengths in cm, divided by each idle rig's beak-to-tail span.
# Uniform scaling keeps the walk, peck reach and flight silhouette together.
const BASE_BIRD_RATIO := {
	"pigeon_base": 1.0,
	"sparrow_base": (14.5 / 32.5) * (.925496 / 1.221568),
	"crow_base": (47.5 / 32.5) * (.925496 / 1.237210),
	"seagull_base": (55.0 / 32.5) * (.925496 / 1.335067),
}
const PIGEON_SCALE := preload("res://scripts/plaza_layout.gd").PIGEON_SCALE

var residents := preload("res://scripts/plaza_residents.gd").new()
var flock := preload("res://scripts/plaza_flock.gd").new()
var _attract_point := Vector3(0,.2,-2.5)
var _arrival := 0
var _fx_parent: Node3D
var _flying_baits: Array[Dictionary] = []
var _swept_crumbs: Array[Dictionary] = []
var _crumbs: Array[Dictionary] = []
var _visitors: Array[Dictionary] = []   # 먹이 먹으러 달려오는 3D 생물 액터들!
var _popups: Array[Dictionary] = []     # 3D 머리 위 효과 배너 팝업!
var _pending_auto_finish_timer: float = -1.0

func _ready() -> void:
	_fx_parent = Node3D.new()
	_fx_parent.name = "BaitAndVisitorFX"
	add_child(_fx_parent)

	flock.name = "PlazaFlock"
	add_child(flock)
	residents.name = "Residents"
	add_child(residents)

	GameState.bait_throw_resolved.connect(_on_bait_throw_resolved)
	GameState.morning_cat_gift.connect(_on_morning_cat_gift)
const Bait = preload("res://scripts/bait_visual.gd")
var _landing_points: Array[Vector3] = []

# World-space offsets along the lawn. Vary depth so the crumbs do not
# land in a row. The flock uses the same points as the rendered crumbs.
const SLICE_FAN := [
	Vector3(-6.35,0,2.90), Vector3(-4.62,0,1.25), Vector3(-3.35,0,2.28),
	Vector3(-1.74,0,-.31), Vector3.ZERO, Vector3(1.44,0,1.36),
	Vector3(3.08,0,.34), Vector3(4.78,0,1.84), Vector3(6.28,0,2.71)
]

# Lane 4 always settles the throw. Other scored lanes carry the original
# piece indices, so cosmetic fragments never create additional rewards.
const REWARD_LANES := [Bait.SLICE_MIDDLE,2,6,7]

func slice_targets(ctx: Dictionary) -> Array[Vector3]:
	var center := Vector3(randf_range(-.65,.65),.205,randf_range(-2.5,-1.45))
	var targets: Array[Vector3] = []
	for slot in (int(ctx.pieces)-int(ctx.get("clip",false))):
		var lane: int = REWARD_LANES[slot]
		targets.append(center+SLICE_FAN[lane])
	if ctx.get("clip",false):
		targets.append(center + Vector3(3.9,0,1.25))
	return targets

func launch_slice_crumb(ctx: Dictionary, index: int, origin: Vector3, targets: Array[Vector3], age: float) -> void:
	var slot := REWARD_LANES.find(index)
	if slot >= int(ctx.pieces)-int(ctx.get("clip",false)):
		slot = -1
	if index == Bait.SLICE_COUNT:
		slot = targets.size()-1
	var bit := MeshInstance3D.new()
	var size := Bait.apply_crumb(bit,ctx.bait_def.id,Bait.DROP_ORDER[index])
	_fx_parent.add_child(bit)
	bit.position = origin
	var k := int(ctx.bait_def.size)-1
	var lane := float(index-Bait.SLICE_MIDDLE)/Bait.SLICE_MIDDLE
	var flight := {
		"node":bit,"start":origin,"t":age,"ctx":ctx,"landed":false,"crumb_scale":size,
		"dur":.42+.03*k,"arc":.83+.11*k,"index":slot,"points":targets,"trail":0.0,
		"gold":slot==targets.size()-1-int(ctx.get("clip",false)) and ctx.get("tank",false),
	}
	if slot>=0:
		flight.end = targets[slot]
		_flying_baits.append(flight)
	else:
		flight.index = index
		flight.end = targets[0]+SLICE_FAN[index]
		flight.dur += .007-.042*absf(lane)+.012*sin(index*2.4)
		flight.arc *= .81+.23*sin(index*2.4)
		_swept_crumbs.append(flight)

func launch_bait_throw(ctx: Dictionary, start_pos: Vector3) -> void:
	var food: Dictionary = ctx.bait_def
	var family: String = food.family
	var k := int(food.size)-1
	var spread: float = Bait.SPREAD[k]
	var center := Vector3(randf_range(-1.3,1.3),.205,randf_range(-2.8,-1.2))
	if family == "snack":
		spread *= 1.25
		center.z += 1.2
	elif family == "feed":
		# Bench front is z=8.41. Keep food on the path beyond the seat.
		center = Vector3(randf_range(-.38,.38),.205,5.14)
	var points: Array[Vector3] = []
	var count: int = ctx.pieces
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
		# Visual crumbs share the parent lifetime and never resolve extra rewards.
		var scatter: bool = Bait.handful(food.id) or (food.id=="snack_shrimp" and i==0)
		if scatter:
			var extra := 5 if family=="feed" else 3
			for j in extra:
				var bit := MeshInstance3D.new()
				Bait.apply(bit,food.id,true)
				node.add_child(bit)
				bit.top_level = true
		var delay := 0.0 if scatter else i*.05
		if ctx.get("clip",false) and i==count-1:
			delay = .12 if scatter else (i-1)*.05+.12
		_flying_baits.append({
			"node":node,"start":start_pos,"end":end,"t":-delay,
			"dur":Bait.FLIGHT[k],"arc":Bait.ARC[k]*(.36 if family=="feed" else 1.0),
			"index":i,"ctx":ctx,"points":points,"landed":false,"trail":0.0,
			"gold":i==3 and ctx.get("tank",false),
		})

func _advance_bait(fb: Dictionary, delta: float, visual := false) -> bool:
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
	var scale_end := 1.95 if feed else 3.65
	if fb.has("crumb_scale"):
		scale_end = 6.0
	node.scale = Vector3.ONE*float(fb.get("crumb_scale",1.0))*lerpf(1.0,scale_end,smoothstep(0,.7,u))
	node.rotation = Vector3(u*TAU*(.75 if feed else 1.65),u*TAU,fb.index+u*3)
	node.position = start.lerp(dst,u) + Vector3.UP*(4*u*(1-u)*fb.arc)
	if visual:
		var j: int = fb.index
		node.scale *= lerpf(1.0,.72+.057*(j%4),smoothstep(0,.4,u))
		node.rotation *= 1+.09*j
		var ground: float = age-fb.dur
		if ground >= 0:
			if not fb.landed:
				fb.landed = true
				_spawn_impact_burst(dst,food.color,2)
			node.position.y += sin(PI*minf(1,ground/(.10+.016*(j%4))))*(.09+.021*(j%4))
			node.scale *= 1-smoothstep(.26,.41,ground)
			if ground >= .41:
				node.queue_free()
				return true
		return false

	if node.get_child_count() > 0:
		node.scale *= .48 if feed else .65
		for bit: MeshInstance3D in node.get_children():
			var j := bit.get_index()
			var a: float = 2.4*j + fb.index*1.7
			var radius := (.32 if feed else .57) * (.6+.18*j)
			var offset := Vector3(cos(a),sin(a*3)*.5*(1-u),sin(a))*radius
			bit.global_position = node.global_position+offset*u
			bit.rotation = Vector3(a,u*TAU*(1+j*.23),a+u*4)
			bit.scale = node.scale*(.68+.08*(j%5))*(1-smoothstep(.26,.41,age-fb.dur))
	if u < 1:
		if (fb.gold or (food.family=="bread" and not fb.has("crumb_scale"))) and age>=fb.trail and u>.26:
			fb.trail = age+.035
			_spawn_impact_burst(node.position,Color("#ffba17") if fb.gold else Color("#ffe5a1"),2 if fb.gold else 1,true)
		return false
	if not fb.landed:
		fb.landed = true
		_spawn_impact_burst(dst,Color("#ffd144") if fb.gold else food.color,Bait.CRUMBS[k] if fb.index==0 else 3)
		Sfx.play_bait_land(food.family,k)
		if fb.index == 0:
			_attract_point = dst
			if not feed:
				var fan: Array[Vector3] = []
				if fb.has("crumb_scale"):
					for offset in SLICE_FAN:
						fan.append(dst+offset)
				flock.attract(dst,fan)
			_landing_points = fb.points
			GameState.resolve_park_throw(ctx)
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
		_spawn_visitor_animal(cid,eat_pos,"",is_dbl,i*.2,target,ev.get("source_id","")=="acc_cheese")


	# 마지막 먹이였다면 식사 & 효과 팝업을 충분히 보여준 뒤 자동으로 스마트폰 중고마켓 전환!
	if not GameState.throw_in_flight and GameState.get_remaining_baits_count() == 0:
		_pending_auto_finish_timer = minf(3.85,3.55+maxi(0,events.size()-1)*.2)

func _on_morning_cat_gift(summary_lines: Array, _total_added: float) -> void:
	# 어제 먹인 고양이가 아침 벤치 앞에서 비둘기를 물고 인사하는 3D 연출!
	var pos := Vector3(0.0, 0.16, -2.0)
	_spawn_visitor_animal("cat_calico", pos, str(summary_lines[0]) if not summary_lines.is_empty() else "고양이의 보은!", true, 0.0)
	_attract_point = pos
	flock.attract(pos,[])

func _spawn_visitor_animal(cid: String, eat_pos: Vector3, headline: String, is_rare_pop: bool, delay: float, target := Vector3.INF, rat_bonus := false) -> void:
	var visual: Node3D = residents.actors.get(cid)
	if visual:
		# A resident owns one rig and one morsel until it returns to its perch.
		if visual.get_meta("visiting", false):
			if not headline.is_empty():
				_spawn_popup_label(visual.global_position, headline, Color("#ffd166"), true)
			return
		visual.set_meta("visiting",true)
		visual.scale = Vector3.ONE*float(IncData.get_creature(cid).scale)
		is_rare_pop = true
	else:
		visual = ToonFactory.build_variant_creature_visual(cid)
		preload("res://scripts/flock_lod.gd").attach_contact(visual)
	if target == Vector3.INF:
		target = eat_pos
	if BASE_BIRD_RATIO.has(cid):
		visual.scale = Vector3.ONE * (PIGEON_SCALE * float(BASE_BIRD_RATIO[cid]))
	if target.z>4.:
		visual.scale *= .49
	var camera := get_viewport().get_camera_3d()
	var start_pos := ToonFactory.outside_view(camera,-1,.16,3.1 if not rat_bonus else 5.0)
	start_pos.x = minf(start_pos.x,eat_pos.x-10.5)
	visual.hide()
	if visual.has_meta("gait"):
		_arrival += 1
		visual.set_meta("stride_scale", visual.scale.x)
		var outward := (eat_pos - target).slide(Vector3.UP).normalized()
		if outward.is_zero_approx():
			outward = Vector3.RIGHT
		var reach := float(ToonFactory.ACTIONS[visual.get_meta("species")][1]) * 1.30
		eat_pos = Vector3(target.x, 0.15, target.z) + outward * reach * visual.scale.x
		var side := -1.0 if outward.x<0 else 1.0
		var run := cid=="seagull_penguin" or ((_arrival-1)*7)%20>=13
		if run:
			side = -1.0
		var z := 3.5 if run else 4.5
		start_pos = ToonFactory.outside_view(camera,side,.16 if run else 9.5,z)
		start_pos.x = side*maxf(absf(start_pos.x),10.5 if run else 15.)
		if run and cid=="seagull_penguin":
			visual.set_meta("flightless",true)
		visual.set_meta("run_in",run)
		visual.set_meta("arrival_yaw",atan2(outward.x,outward.z))
		visual.hide()
		var morsel := _make_bait_chunk_mesh(Color("#ffc35a"), 0.106)
		visual.add_child(morsel)
		morsel.top_level = true
		morsel.position = Vector3(target.x, 0.19, target.z)
		morsel.visible = false
		visual.set_meta("morsel", morsel)
	visual.position = start_pos
	if not visual.get_parent():
		_fx_parent.add_child(visual)

	_visitors.append({
		"node": visual, "scale": visual.scale, "start": start_pos, "eat_pos": eat_pos,
		"t": -delay, "popped": false, "headline": headline,
		"is_rare": is_rare_pop, "color": IncData.get_creature(cid)["color"],
	})

func _spawn_popup_label(pos: Vector3, text: String, col: Color, is_big: bool) -> void:
	var lbl := Label3D.new()
	lbl.text = preload("res://scripts/ui_skin.gd").plain(text)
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
	flock.launch()

func clear_park_fx() -> void:
	for list in [_flying_baits,_swept_crumbs,_crumbs]:
		for fx in list:
			fx.node.queue_free()
		list.clear()
	for v in _visitors:
		var n: Node3D = v["node"]
		if is_instance_valid(n):
			if n.has_meta("perch"):
				residents.rest(n)
			else:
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

	# 1. 비행 중인 먹이
	for i in range(_flying_baits.size() - 1, -1, -1):
		if _advance_bait(_flying_baits[i],delta):
			_flying_baits.remove_at(i)

	for i in range(_swept_crumbs.size()-1,-1,-1):
		if _advance_bait(_swept_crumbs[i],delta,true):
			_swept_crumbs.remove_at(i)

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

	# 3. 먹이 먹으러 달려오는 3D 도심 생물들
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
		if bird:
			var running: bool = node.get_meta("run_in")
			var duration := 1.74 if running else 1.10
			if t < duration:
				node.get_meta("morsel").visible = true
				ToonFactory.approach_bird(node,start_p,eat_p,node.get_meta("arrival_yaw"),t/duration,running)
				continue
			# Eat and exit timestamps are relative to the original contact at .42.
			t = t-duration+.42
		else:
			# Ground-only species come around the open end of the benches.
			if t<1.36:
				var f := t/1.36
				var corner := Vector3(-4.,.16,start_p.z)
				var before := node.position
				node.position = start_p.lerp(corner,f).lerp(corner.lerp(eat_p,f),f)
				node.position.y = .16+absf(sin(t*25.))* .11
				var travel := node.position-before
				node.rotation.y = atan2(-travel.x,-travel.z)
				continue
			t -= .94
		if t < 1.35:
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
				node.rotation.y = node.get_meta("arrival_yaw")
				var morsel: MeshInstance3D = node.get_meta("morsel")
				morsel.visible = t < 0.795
				morsel.scale = Vector3.ONE * (0.55 if t >= 0.525 else 1.0)
				ToonFactory.feed_bird(node, t - 0.42, bool(v["is_rare"]))
				continue
			node.position = eat_p + Vector3(0, absf(sin((t - 0.42) * 18.0)) * 0.18, 0)
			node.rotation_degrees.x = sin((t - 0.42) * 24.0) * 16.0
		elif node.has_meta("perch"):
			var back := (t-1.35)/.92
			if back < 1:
				residents.return_to_place(node,eat_p,v.scale,back)
			else:
				residents.rest(node)
				_visitors.remove_at(i)
		elif t < (2.22 if bird else 2.45):
			var p: float = smoothstep(0.0, 1.0, (t - 1.35) / 0.60)
			if bird:
				var departure := smoothstep(1.38,2.22,t)
				var direction := start_p-eat_p
				var yaw: float = node.get_meta("arrival_yaw")
				node.rotation.y = lerp_angle(yaw,atan2(-direction.x,-direction.z),smoothstep(1.35,1.60,t))
				node.get_meta("morsel").visible = false
				node.position = eat_p.lerp(start_p,departure)
				node.position.y = .15+6.0*departure
				if node.has_meta("flightless"):
					node.position.y = .16
					ToonFactory.pose_bird(node,node.position.distance_to(eat_p),1)
				else:
					ToonFactory.depart_bird(node,t-1.35)
				continue
			p = smoothstep(1.35,2.45,t)
			node.position = eat_p.lerp(start_p,p)
			node.rotation.y = atan2(eat_p.x-start_p.x,eat_p.z-start_p.z)
			node.position.y = .16 + absf(sin(t*24.0))*.11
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
	if _pending_auto_finish_timer > 0.0 and GameState.day_finish_pending:
		_pending_auto_finish_timer -= delta
		if _pending_auto_finish_timer <= 0.0:
			_pending_auto_finish_timer = -1.0
			throw_sequence_finished.emit()
			# ADR-008: 연출 종료 회신 → IMPL이 마켓 전환 (회신이 없어도 IMPL 4.0s 페일세이프)
			GameState.notify_throw_sequence_finished()
