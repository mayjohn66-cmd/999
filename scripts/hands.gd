extends Node
## 1인칭 두 손. 먹이 뜯기 → 휘둘러 뿌리기 → 남은 조각 먹기.
## 손동작과 시간은 JUICE-LOCAL의 것을 그대로 쓴다. 여기서는 언제 다음 먹이를 집는지만 정한다.
## 도구를 쥐고 있으면 두 손을 모두 tool_hands.gd에 맡긴다.

const PrepBait = preload("res://scripts/bait_prep_visual.gd")
const Bait = preload("res://scripts/bait_visual.gd")
const BASE := Vector3(0.56,-0.255,-1.05)
const TEAR_L_REST := Vector3(-.33, -.31, -.91)
const TEAR_L_ROT := Vector3(-6.0, 6.0, 12.0)
const TEAR_R_ROT := Vector3(72.0, -62.0, -8.0)
# First-person arm scale. Local X runs from the base to the opening.
const PACK_UNIT := .021
const PACK_T := {"pinch": .14, "tear": .30, "dip": .40, "grab": .46, "rel": .52, "end": .58}
## SB-02 v2.0 과자 2종: 개봉 파츠(Prep) · 클릭마다 방출 순간 왼손에 남는 파츠 · 왼손 파지 자세
## (칸수 = 클릭 수: 감자칩 캔 2 · 강냉이 3, 개봉은 첫 클릭에 한 번)
const PACKS := {
	"snack_chips": {"open": "Lid", "after": ["Half", "Half"], "cm": Vector3(23,7.5,7.5), "pos": Vector3(.078,.054,.048), "rot": Vector3(5,-14,66)},
	"snack_popcorn": {"open": "Strip", "after": ["TwoThird", "Third", "Third"], "cm": Vector3(55,18,18), "pos": Vector3(.082,.158,.028), "rot": Vector3(38,6,-17)},
}

var camera: Camera3D
var swarm: SwarmSim
var hidden := false               # 폰이나 메뉴가 화면을 덮었다
var look := Vector2.ZERO          # 시선이 도는 빠르기 (-1 ~ 1)
var step := Vector3.ZERO          # 걸을 때 손이 흔들리는 만큼
var rig: Node3D
var fingers: DioramaBuilder.Fingers
var held: MeshInstance3D
var prep := preload("res://scripts/bait_prep.gd").new()
var eating := preload("res://tests/bread_eating.gd").new()
var tools := preload("res://scripts/tool_hands.gd").new()
var pile := preload("res://scripts/charge_pile.gd").new()      # 꾹 눌러 모으는 먹이 더미
var charging := false             # 단추를 꾹 누르고 있다
var stowed := 0.                  # 궤도 호출기를 꺼내느라 들고 있던 것을 내린 만큼 (0 ~ 1)

var _throw: Dictionary = {}
var _swap := false                # 던지던 것을 마저 던지고 나서 도구를 바꿔 쥔다
var _elapsed := 0.0
var _quick := 1.0                 # 던지는 속도 배율 (내 스펙 "빠른 손목 스냅")
var _released := false
var _unlocked := false
var _reloaded := false
var _feed_follow := 0.0
var _hand_lag := Vector2.ZERO
var _next_crumb := 0
var _slice_targets: Array[Vector3] = []
var _time := 0.0
var left_rig: Node3D
var left_fingers: DioramaBuilder.Fingers
var _left_bait: MeshInstance3D
var _click := 0                   # 이 용기에서 몇 번째 움큼인지
var _clicks := 1
var _splits := 0
var _left_part := "Held"          # 왼손이 지금 쥔 파츠
var _right_extra: Array[MeshInstance3D] = []
var _tear_crumbs: Array[Dictionary] = []
var _ahead := ""                  # 꾹 누르는 동안 미리 뜯고 있는 빵
var _strain := 0.0                # 모은 정도 (0 ~ 1)
var _pile_lag := Vector2.ZERO

func setup(eye: Camera3D, sim: SwarmSim) -> void:
	camera = eye
	swarm = sim
	var right := DioramaBuilder.build_fp_hand_rig()
	rig = right["root"]
	fingers = right["fingers"]
	held = right["bait"]
	camera.add_child(rig)
	var left := DioramaBuilder.build_fp_left_hand_rig()
	left_rig = left["root"]
	left_fingers = left["fingers"]
	_left_bait = left["bait"]
	left_rig.visible = false
	camera.add_child(left_rig)
	for i in 2:
		var extra := MeshInstance3D.new()
		extra.visible = false
		rig.add_child(extra)
		_right_extra.append(extra)
	prep.setup(camera,right)
	add_child(eating)
	add_child(tools)
	tools.setup(camera,sim,right,left)
	pile.swarm = sim
	tools.pile = pile
	camera.add_child(pile)
	GameState.tool_changed.connect(func(_id: String) -> void:
		_swap = true
		_change_tool())
	GameState.bait_throw_started.connect(_start_swing)
	GameState.stock_changed.connect(_on_stock_changed)
	refresh()

func _on_stock_changed() -> void:
	if _throw.is_empty():
		refresh()
	elif eating_now() and _throw.bait_def.id!=GameState.selected_bait:
		reset()

## 던진 뒤 남은 빵을 먹는 중
func eating_now() -> bool:
	return not _throw.is_empty() and _throw.bait_def.family=="bread" and _elapsed>=PrepBait.SLICE_SWING+.22

## 지금 누르면 바로 다음 먹이를 던질 수 있는지
func can_click() -> bool:
	if hidden or GameState.throw_locked:
		return false
	if tools.id!="":
		return tools.ready_to_fire()
	if _throw.is_empty() or not _uses_prep(_throw.bait_def):
		return true
	return eating_now() or (_throw.bait_def.family!="bread" and _elapsed>=.55)

## 궤도 호출기를 꺼내도 되는지. 이미 휘두르기 시작한 먹이는 마저 날려 보내고, 아직 빵을 뜯는 중이면 뜯던 채로 들고 기다린다.
func can_stow() -> bool:
	if tools.id!="":
		return tools.ctx.is_empty()
	return _throw.is_empty() or eating_now() or _tearing() or _throw.bait_def.family!="bread" and _released

func _tearing() -> bool:
	return not _throw.is_empty() and _uses_prep(_throw.bait_def) and _elapsed<0.

## 손에 든 것을 이미 다 던졌으면 새 도구로 바꿔 쥔다. 던지는 중이면 끝날 때까지 기다린다.
func _change_tool() -> void:
	var idle: bool = tools.ctx.is_empty() if tools.id!="" else (
		_throw.is_empty() or eating_now() or _throw.bait_def.family!="bread" and _released)
	if _swap and idle:
		if not _throw.is_empty() and _throw.has("throw_id"):
			GameState.unlock_throw(_throw.throw_id)
		reset()

## 꾹 누르고 있는 동안 (v6.4): 도구가 쓰는 만큼보다 extra개 더 모았다. part는 다 모은 것에 견준 정도.
## 맨손이면 그동안 빵을 미리 뜯어 쥐고 기다린다. 놓으면 GameState.begin_throw()가 부르는 _start_swing()이 이어받는다.
func wind(extra: int, part: float) -> void:
	if not charging:
		pile.carry = 0.
	charging = true
	_strain = part
	pile.hold(extra,part,GameState.selected_bait)

## 던지지 않고 그만두었다. 모은 것은 도로 가방으로 떨어진다.
func unwind() -> void:
	charging = false
	_strain = 0.
	pile.hold(0,0.,"")

func reset() -> void:
	_swap = false
	_ahead = ""
	unwind()
	pile.clear()
	eating.reset(prep)
	prep.clear()
	_throw = {}
	_feed_follow = 0.0
	_reloaded = false
	_splits = 0
	for extra in _right_extra:
		extra.hide()
	tools.take("" if GameState.title_active else GameState.equipped_tool_id)
	pile.tool = tools.id
	refresh()

func refresh() -> void:
	if held==null or not _throw.is_empty():
		return
	if tools.id!="":
		held.visible = false
		_left_bait.visible = false
		return
	var food := GameState.selected_def()
	_show_food(food)
	held.visible = GameState.stock_total()>0 and not _half_eaten(food)

## 뜯어 쓰는 중인 빵은 다음에 던질 때 다시 꺼낸다.
func _half_eaten(food: Dictionary) -> bool:
	return food.family=="bread" and GameState.stock_of(food.id)>0 and GameState.portion_of(food.id)>0

func hide_all() -> void:
	rig.hide()
	left_rig.hide()
	prep.stage.hide()
	tools.hide_all()
	pile.clear()

func advance(delta: float) -> void:
	_time += delta
	step += Vector3(0,-.82,.10)*stowed
	_change_tool()
	_update_tear_crumbs(delta)
	_pile_lag = _pile_lag.lerp(look,1.-exp(-7.*delta))
	pile.sway = Vector3(_pile_lag.x-look.x,look.y-_pile_lag.y,0)*.09+step*1.2
	pile.hidden = hidden
	pile.advance(delta)
	if tools.id!="":
		tools.strain = lerpf(tools.strain,_strain if charging else 0.,1.-exp(-(10. if charging else 30.)*delta))
		tools.hidden = hidden
		tools.look = look
		tools.step = step
		tools.advance(delta)
		return
	# 빠른 손목 스냅: 뜯고 던지는 동작만 빨라지고, 남은 빵을 먹는 동작은 그대로다.
	_quick = 1. if eating_now() else float(_throw.get("speed",GameState.throw_speed()))
	if stowed>0. and _tearing():
		_quick = 0.
	_animate_throw(delta*_quick)

func _uses_prep(food: Dictionary) -> bool:
	return food.family == "bread" or food.id == "snack_shrimp"

func _pack_part(id: String, portion: int) -> String:
	if portion<=0:
		return "Held"
	var after: Array = PACKS[id].after
	return str(after[mini(portion-1,after.size()-1)])

func _start_swing(ctx: Dictionary) -> void:
	charging = false
	if tools.id!="":
		tools.fire(ctx)
		return
	var going: bool = _ahead!="" and _ahead==ctx.bait_def.id and prep.portion==ctx.portion     # 미리 뜯어 둔 빵이 있다
	_ahead = ""
	_throw = ctx
	_released = false
	_unlocked = false
	_reloaded = false
	_splits = 0
	for extra in _right_extra:
		extra.hide()
	if _uses_prep(ctx.bait_def):
		_next_crumb = 0
		if not going:
			_lay_out(ctx.bait_def,ctx.portion)
			if ctx.used>ctx.tool.breads and ctx.bait_def.id=="snack_shrimp":
				_elapsed = -.42            # 모아 던질 때는 봉지를 이미 열어 둔 셈이다
		return
	eating.reset(prep)
	prep.clear()
	_elapsed = 0.0
	_show_food(ctx.bait_def)
	held.visible = not _is_pack(ctx.bait_def)
	if _is_pack(ctx.bait_def):
		_click = ctx.portion
		_clicks = ctx.portions
		_left_part = _pack_part(ctx.bait_def.id,_click)
		if _click>0:
			Bait.apply_part(_left_bait,ctx.bait_def.id,_left_part)

## 두 손으로 뜯을 빵을 앞에 놓는다.
func _lay_out(food: Dictionary, portion: int) -> void:
	left_rig.hide()
	eating.reset(prep)
	prep.clear()
	prep.portion = portion
	_elapsed = -PrepBait.prep_duration(food.id,portion)
	_show_food(food)
	held.visible = portion==0

## 꾹 누르는 동안 빵을 미리 뜯어 손바닥에 모으고, 손을 뒤로 뺀 채 부들부들 기다린다.
const READY_AT := .925            # prep.animate()에서 뜯기를 마치고 손을 다 뺀 때

func _get_ready(food: Dictionary, delta: float, base: Vector3, rot: Vector3) -> void:
	var dur := PrepBait.prep_duration(food.id,prep.portion)
	_elapsed = minf(_elapsed+delta,-(1.-READY_AT)*dur)
	rig.visible = not hidden
	prep.animate(food,base,rot,1.+_elapsed/dur)
	_carry_pile(1.+_elapsed/dur)

## 빵을 다 뜯은 손바닥으로 더미를 옮겨 얹는다. t는 뜯기가 얼마나 끝났는지.
func _carry_pile(t: float) -> void:
	if pile._n>0:
		var weight := smoothstep(.79,READY_AT,t)*(1.-smoothstep(READY_AT,1.,t))*_strain
		rig.position += (Vector3(.012,-.033,.025)+Vector3(sin(_time*24.),sin(_time*31.),0)*.0018)*weight
	pile.attach_to_hand(rig.transform*prep.bits.position+Vector3(0,.075,0),smoothstep(.79,READY_AT,t))

## 품에 쌓아 둔 먹이도 함께 와르르
func _pour() -> void:
	if _throw.used>_throw.tool.breads:
		pile.fling(_throw,swarm.landing())

func _show_food(food: Dictionary) -> void:
	if _uses_prep(food):
		PrepBait.apply(held,food.id)
		var flat: bool = food.id in ["bread_white","snack_shrimp"]
		held.rotation_degrees = Vector3(27 if flat else 10,-15,-6)
		held.position = Vector3(0,.045 if flat else .07,.01)
		held.scale = Vector3.ONE * 1.12
		if food.id=="snack_shrimp":
			held.scale = Vector3(2.42,2.42,1.60)
			held.position = Vector3(-.136,.076,-.015)
			held.rotation_degrees = Vector3(13,-9,-6)
		if food.family == "bread":
			held.transform = prep.loaf_pose(food.id,int(food.size))
		return
	Bait.apply(held,food.id)
	var flat: bool = food.id in ["snack_chips","feed_cheese"]
	held.rotation_degrees = Vector3(27 if flat else 10,-15,-6)
	held.position = Vector3(0,.045 if flat else .07,.01)
	held.scale = Vector3.ONE * 1.12
	if _is_pack(food) and _left_bait != null:
		# SB-02 ①: 밀봉 봉지(Held)는 왼손이 세워 쥐고, 앞면(+Z)이 카메라를 본다
		Bait.apply_part(_left_bait,food.id,"Held")
		_left_part = "Held"
		_left_bait.visible = true
		_left_bait.rotation_degrees = PACKS[food.id].rot
		# Keep the sealed scale and grip through all subsequent fill states.
		var bounds := _left_bait.mesh.get_aabb()
		_left_bait.scale = PACKS[food.id].cm * PACK_UNIT / bounds.size
		var anchor := bounds.get_center()
		if food.id == "snack_popcorn":
			anchor.x -= bounds.size.x * .30
		_left_bait.position = PACKS[food.id].pos - _left_bait.basis * anchor

func _hand_over(id: String, part: String, node: MeshInstance3D) -> void:
	Bait.apply_part(node, id, part)
	node.visible = true
	node.transform = rig.global_transform.affine_inverse() * _left_bait.global_transform

func _right_nodes() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = [held]
	out.append_array(_right_extra)
	return out

func _animate_slice_sweep(delta: float, base: Vector3, rot: Vector3) -> void:
	var u := minf(_elapsed/PrepBait.SLICE_SWING,1)
	var recovery := clampf((_elapsed-PrepBait.SLICE_SWING)/.22,0,1)
	rig.visible = not hidden
	var kick := clampf((_elapsed-PrepBait.SLICE_HIT)/.18,0,1)
	camera.rotate_object_local(Vector3.RIGHT,deg_to_rad(-1.35*sin(PI*kick)*(1-kick)*1.7))
	camera.rotate_object_local(Vector3.BACK,deg_to_rad(.85*sin(TAU*u)))

	while _next_crumb < PrepBait.SLICE_COUNT:
		var at := PrepBait.SLICE_FIRST + _next_crumb*PrepBait.SLICE_STEP
		if _elapsed < at:
			break
		if _next_crumb == 0:
			_released = true
			Sfx.play_slice_sweep(PrepBait.SLICE_TAIL - PrepBait.SLICE_FIRST)
			_slice_targets = swarm.slice_targets(_throw)
		var origin := prep.drop_slice_piece(_next_crumb,at)
		if _next_crumb==0:
			_carry_pile(1.)
			_pour()
		# SwarmSim runs after us and will add this frame's delta.
		swarm.launch_slice_crumb(_throw,_next_crumb,origin,_slice_targets,(_elapsed-at-delta)/_quick)
		_next_crumb += 1
		if _next_crumb == PrepBait.SLICE_COUNT:
			prep.clear(false)
	prep.sweep_slice(u,recovery,base,rot,true)
	if not _released:
		_carry_pile(1.)
	_unlock_swing(int(_throw.bait_def.size)-1)
	if recovery >= 1:
		# 남은 조각은 한입 먹는다. 다시 누르면 먹다 말고 바로 던진다.
		# The sweep clears the loose crumbs. Keep the torn section and its grip.
		if not _reloaded:
			eating.begin(prep,_throw.bait_def.id,_throw.get("portion",0))
			_reloaded = true
		rig.hide()
		var age := _elapsed-PrepBait.SLICE_SWING-.22
		eating.sample(prep,camera,age)
		prep.stage.visible = not hidden
		if age >= 3.09:
			eating.reset(prep)
			_throw = {}
			refresh()

func _unlock_swing(k: int) -> void:
	if not _unlocked and _elapsed >= PrepBait.LOCK[k]:
		_unlocked = true
		if _throw.has("throw_id"):
			GameState.unlock_throw(_throw.throw_id)

func _is_pack(food: Dictionary) -> bool:
	var id := str(food.get("id",""))
	return PACKS.has(id) and Bait.has_part(id, "Open") and Bait.has_part(id, str(PACKS[id].open))

func _left_bait_point(p: Vector3) -> Vector3:
	return (rig.get_parent() as Node3D).to_local(_left_bait.to_global(p))

func _animate_pack(delta: float, food: Dictionary, k: int) -> void:
	var active := not _throw.is_empty()
	var id: String = food.id
	var spec: Dictionary = PACKS[id]
	var running := active
	var opening := _click == 0
	var final := not active or _click >= _clicks - 1
	var e := 0.0
	var previous := _elapsed
	if running:
		_elapsed += delta
		# 이미 열린 용기: 개봉 구간을 건너뛰고 입구로 바로 손을 뻗는다
		var skip: float = 0.0 if opening else PACK_T.tear - .07
		previous += skip
		e = _elapsed + skip
	_hand_lag = _hand_lag.lerp(look,1.0-exp(-9.0*delta))
	var offset := look - _hand_lag
	var sway := Vector3(-offset.x*.06, sin(_time*2.0)*.008 + offset.y*.05, 0) + step
	var T: Dictionary = PACK_T
	# --- 왼손: 파지 → 뜯길 때 반동 4° → 앞으로 기울여 입구를 연다 → 빈 용기 내리기 ---
	var bag := id == "snack_popcorn"
	var lpos := (Vector3(-.48,-.335,-.98) if bag else TEAR_L_REST) + sway
	var lrot := TEAR_L_ROT + Vector3(0,0,-look.x*3)
	if bag:
		lrot = Vector3(-38,0,11) + Vector3(0,0,-look.x*3)
	var tear := clampf((e-T.pinch)/(T.tear-T.pinch),0,1) if running and opening else 0.0
	var te := 1.0-pow(1.0-tear,3)
	lrot.z -= 4.0*sin(PI*tear)
	lpos.x -= .012*te
	var tilt := smoothstep(T.tear, T.dip, e) if running else 0.0
	var tilt_back := 1.0 - smoothstep(T.end, T.end + .2, e) if running and not final else 1.0
	if bag:
		lrot.z += 13.0*tilt*tilt_back
	else:
		lrot.x += 15.0*tilt*tilt_back
	lpos += Vector3(.02,.03,-.02)*tilt*tilt_back
	if running and final and _clicks > 1:
		# 마지막 클릭: 한 번 더 깊게 기울여 오른손 위로 탈탈 (감자칩 45° · 강냉이 뒤집기)
		var shake := smoothstep(T.tear - .07, T.dip, e) * (1.0 - smoothstep(T.grab, T.rel, e))
		lrot.z -= (45.0 if id == "snack_chips" else 30.0) * shake
		lrot.z += sin(e * 42.0) * 5.0 * shake
		lpos.y += .015 * absf(sin(e * 42.0)) * shake
	elif running and not opening:
		# 강냉이 2클릭: 남은 봉지를 한 뼘 앞으로 밀어 잡는다
		lpos += Vector3(.02, 0, -.03) * tilt * tilt_back
	left_rig.position = lpos
	left_rig.rotation_degrees = lrot
	# --- 오른손: 개봉 파츠 꼬집기 → 찌익/뻥 → 입구로 쏙 → 쥐고 휙 ---
	var corner: Vector3
	var mouth: Vector3
	var inside: Vector3
	# 가로 용기(+X 끝이 입구): 뚜껑/매듭 중심을 집고, 입구 → 안쪽으로 손끝을 넣는다
	var open_c := Bait.part_center(id, str(spec.open))
	corner = _left_bait_point(open_c)
	# The corn bag shortens from the opening, the left end stays supported.
	var lip := open_c
	if bag:
		lip = Vector3(_left_bait.mesh.get_aabb().end.x-.008,0,0)
	mouth = _left_bait_point(lip)
	inside = mouth - left_rig.basis * _left_bait.basis.x.normalized() * .085
	var hover := corner + Vector3(.27,-.41,.025)
	if bag:
		hover = _left_bait_point(lip + Vector3(-.074,.013,.041))
	var target := hover
	var rrot := TEAR_R_ROT + Vector3(0,0,-look.x*3)
	var ropen := .75
	var lifted := mouth + (Vector3(.10,.09,.025) if bag else Vector3(.03,.08,.0))
	if running:
		var torn_to := corner + Vector3(.15,.07,-.02)
		if opening:
			var reach := smoothstep(0, T.pinch, e)
			target = hover.lerp(corner, reach)
			ropen = lerpf(.75, .0, smoothstep(.5,1.0,reach))
			target = target.lerp(torn_to, te)
			rrot.z += 22.0*te
		var from := torn_to if opening else hover
		# 입구로: 뜯은 띠/뚜껑을 놓고(ropen↑) 손끝을 용기 안으로
		var to_mouth := smoothstep(T.tear, T.tear + .05, e)
		var dip := smoothstep(T.tear + .04, T.dip, e)
		var up := smoothstep(T.dip, T.grab, e)
		if to_mouth > 0:
			target = from.lerp(mouth + Vector3(.0,.04,.0), to_mouth)
			ropen = lerpf(ropen, .7, to_mouth*(1.0-dip))
			if opening:
				rrot.z -= 22.0*to_mouth
		if dip > 0:
			target = target.lerp(inside, dip*(1.0-up))
			ropen = lerpf(ropen, .0, dip)
		if up > 0:
			target = inside.lerp(lifted, up)
			rrot.x -= 26.0*up
		# 손목 스냅 부채꼴
		var snap := clampf((e-T.grab)/(T.end-T.grab),0,1)
		if snap > 0:
			var se := 1.0-pow(1.0-snap,3)
			target = lifted.lerp(lifted + Vector3(-.03,.11,-.28), se)
			rrot.x += lerpf(-26.0, 40.0, se)
			rrot.z -= 16.0*se
			ropen = smoothstep(.45,.75,snap)
		var back := smoothstep(T.end, T.end + .2, e)
		if back > 0:
			target = target.lerp(hover, back)
			rrot = rrot.lerp(TEAR_R_ROT, back)
			ropen = lerpf(ropen, .75, back)
	# 장전: 마지막 클릭 뒤 빈 용기를 아래로 쓱 → 다음 먹이
	var reload_t := clampf((e-T.end-.04)/.26,0,1) if running and final else 0.0
	if reload_t > 0:
		var last := bool(_throw.is_last) or not _is_pack(GameState.selected_def())
		var dip2 := sin(PI*reload_t) if not last else smoothstep(0,1,reload_t)
		var drop := Vector3(0,-(.65 if last else .32)*dip2,.05*dip2)
		left_rig.position += drop
		target += drop*.4
		if reload_t >= .5 and not _reloaded:
			_reloaded = true
			_show_food(GameState.selected_def())
	# Wrap around the cylinder or pinch the softer bag below its seam.
	var press := sin(PI*tear)*2.0 + tilt*tilt_back
	var can := not bag
	left_fingers.pose(0,Vector3(3,6,4) + Vector3.ONE*press, -3 if can else 2)
	for digit in range(1,5):
		var curl := float(([0,2,4,6] if can else [-9,-8,-6,-3])[digit-1]) + press
		left_fingers.pose(digit,Vector3(curl,1.25*curl,.65*curl),(digit-2.5)*1.5)
	var brace := 1.0 - smoothstep(0 if opening else T.tear-.07,T.pinch if opening else T.tear+.05,e) + smoothstep(T.end,T.end+.2,e)
	rrot = rrot.lerp(Vector3(15,-25,-26) if bag else Vector3(12,-10,-8),brace)
	ropen = lerpf(ropen,1.0,brace)
	fingers.pinch(ropen,1.0-.94*brace)
	rig.rotation_degrees = rrot
	var pinch_local := rig.to_local(fingers.pinch_point())
	rig.position = target - rig.basis*pinch_local
	# --- 개봉!: Open 스왑 + 띠/뚜껑은 오른손이 받아 들고 가다 날려 보낸다 ---
	var strip: MeshInstance3D = _right_extra[0] if not _right_extra.is_empty() else null
	var open_part := str(spec.open)
	if running and opening and _splits == 0 and tear >= .25:
		_splits = 1
		_left_part = "Open"
		Bait.apply_part(_left_bait, id, "Open")
		if strip != null:
			_hand_over(id, open_part, strip)
			strip.transform = rig.global_transform.affine_inverse() * _left_bait.global_transform
		if bag:
			Sfx.play_bag_open(true)
		else:
			Sfx.play_chip_lid()
		_spawn_tear_crumbs(id, corner, food.color)
	if running and opening and _splits == 1 and e >= T.tear + .02 and strip != null and strip.visible:
		# 다 뜯은 띠 / 딴 뚜껑: 손에서 놓여 우측 밖으로 포물선을 그리며 사라짐
		_splits = 2
		var fly := MeshInstance3D.new()
		Bait.apply_part(fly, id, open_part)
		camera.add_child(fly)
		fly.global_transform = strip.global_transform
		strip.visible = false
		var lid := open_part == "Lid"
		_tear_crumbs.append({"node":fly,"vel":Vector3(1.1,.75 if lid else .45,.05),"life":.3 if lid else .24,"spin":11.0 if lid else 7.0})
	# 한 움큼: 손끝에 과자 1개가 보이다가 방출 순간 사라진다
	if running and bag and previous < T.dip and e >= T.dip:
		Sfx.play_bag_reach(1.32)
	var grab_node: MeshInstance3D = _right_extra[1] if _right_extra.size() > 1 else null
	if grab_node != null:
		var showing: bool = running and e >= T.dip and not _released
		if showing and not grab_node.visible:
			Bait.apply_part(grab_node, id, "Bite")
			grab_node.transform = Transform3D(Basis.from_euler(Vector3(0, .4, .9)), pinch_local - Bait.part_center(id, "Bite"))
		grab_node.visible = showing
	# --- 방출 ---
	var release_now := false
	if running and not _released and e >= T.rel:
		release_now = true
		_released = true
		Sfx.play_scatter(food.family, k)
		var origin := rig.to_global(pinch_local)
		swarm.launch_bait_throw(_throw, origin)
		_pour()
		# 방출 프레임에 왼손 잔여량이 줄어든다 (Open → Half / TwoThird → Third)
		var after: Array = spec.after
		var left_after := str(after[mini(_click, after.size() - 1)])
		if left_after != _left_part and Bait.has_part(id, left_after):
			_left_part = left_after
			Bait.apply_part(_left_bait, id, left_after)
		var o_local := camera.to_local(origin)
		_spawn_tear_crumbs(id, o_local, food.color)
		_spawn_tear_crumbs(id, o_local, food.color)
	if running:
		var kick := clampf((e-T.rel)/.18,0,1)
		camera.rotate_object_local(Vector3.RIGHT,deg_to_rad(-Bait.PUNCH[k]*sin(PI*kick)*(1-kick)*1.3))
		if not _unlocked and _released and e >= T.rel + (Bait.LOCK[k] - T.rel) * (1.0 if opening else .0):
			_unlocked = true
			if _throw.has("throw_id"):
				GameState.unlock_throw(_throw.throw_id)
	var show := not hidden and (active or GameState.stock_total()>0)
	rig.visible = show
	left_rig.visible = show
	held.visible = false
	if not running and strip != null:
		strip.visible = false
	if not active:
		_splits = 0
		var rest := _pack_part(id,GameState.portion_of(id))
		if _left_part != rest:
			_left_part = rest
			Bait.apply_part(_left_bait, id, rest)
	_left_bait.visible = _left_part != "" and not (_reloaded and (not active or bool(_throw.is_last) or not _is_pack(GameState.selected_def())))
	if running and not release_now and (reload_t >= 1 if final else e >= T.end + .22):
		# 남은 용기는 다음 클릭까지 쥐고 있는다.
		_throw = {}
		_reloaded = false
		_splits = 0
		refresh()

func _spawn_tear_crumbs(id: String, at: Vector3, col: Color) -> void:
	for i in 4:
		var mi := MeshInstance3D.new()
		if not Bait.apply_part(mi, id, Bait.random_crumb(id)):
			mi.mesh = SphereMesh.new()
			(mi.mesh as SphereMesh).radius = .0045
			(mi.mesh as SphereMesh).height = .009
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = col.lightened(.3)
			mi.material_override = mat
		else:
			mi.scale = Vector3.ONE*randf_range(.35,.6)
		mi.position = at
		mi.rotation = Vector3(randf()*TAU, randf()*TAU, 0)
		camera.add_child(mi)
		_tear_crumbs.append({"node":mi,"vel":Vector3(randf_range(-.25,.3),randf_range(.1,.4),randf_range(-.15,.1)),"life":.42,"spin":randf_range(-9,9)})

func _update_tear_crumbs(delta: float) -> void:
	for i in range(_tear_crumbs.size()-1,-1,-1):
		var c: Dictionary = _tear_crumbs[i]
		c.life -= delta
		c.vel.y -= 2.6*delta
		c.node.position += c.vel*delta
		c.node.rotation.x += c.get("spin",0.0)*delta
		if c.life <= 0:
			c.node.queue_free()
			_tear_crumbs.remove_at(i)

func _animate_throw(delta: float) -> void:
	var pick := GameState.selected_def()
	var waiting: bool = charging and pick.family=="bread" and (_throw.is_empty() or eating_now())
	if waiting and _ahead!=pick.id:
		_ahead = pick.id
		_throw = {}
		_lay_out(pick,GameState.portion_of(pick.id))
	elif _ahead!="" and not waiting:       # 그만두었다
		_ahead = ""
		prep.clear()
		refresh()
	var active := not _throw.is_empty()
	var food: Dictionary = _throw.bait_def if active else GameState.selected_def()
	var family: String = food.family
	var k := int(food.size) - 1
	if _is_pack(food):
		_animate_pack(delta, food, k)
		return
	left_rig.visible = false
	var wind: float = Bait.WIND[k]
	var swing: float = Bait.SWING[k]
	var size_pitch := -8.0 if k == 2 else 0.0
	var bob := sin(_time*(1.6 if k == 2 else 2.2))*.01
	_hand_lag = _hand_lag.lerp(look,1.0-exp(-9.0*delta))
	var offset := look - _hand_lag
	var base := BASE + Vector3(-offset.x*.08,bob-k*.02+offset.y*.07,0) + step
	if family == "bread" and food.id in PrepBait.LONG_LOAVES:
		base += Vector3(-.205,.083,.125)
	var rot := Vector3(size_pitch,0,-look.x*4)
	if waiting:
		_get_ready(food,delta,base,rot)
		return
	if charging and not active:           # 봉지와 사료는 손을 뒤로 빼고 기다린다
		base += Vector3(.03,-.045,.08)*smoothstep(0.,1.,_strain)+Vector3(sin(_time*61.),sin(_time*73.),0)*.003*_strain
	var opened := 0.0
	var release_now := false
	if active:
		var previous := _elapsed
		_elapsed += delta
		if food.id=="snack_shrimp":
			rig.visible = not hidden
			prep.snack(base,rot,_elapsed)
			if previous < -.91 and _elapsed >= -.91:
				Sfx.play_bag_open()
			if previous < -.49 and _elapsed >= -.49:
				Sfx.play_bag_reach(1.16)
			if not _released and _elapsed >= prep.SNACK_RELEASE:
				_released = true
				Sfx.play_scatter(family,k)
				swarm.launch_bait_throw(_throw,prep.bits.global_position)
				_pour()
			_unlock_swing(k)
			for at in [.84,1.75]:
				if previous < at and _elapsed >= at:
					Sfx.play_bag_reach(1.08 if at < 1.0 else .98)
			for at in [1.21,2.13]:
				if previous < at and _elapsed >= at:
					Sfx.play_snack_crunch(at > 2.0)
			if _elapsed >= prep.SNACK_END:
				prep.clear()
				_throw = {}
				refresh()
			return
		if family == "bread" and previous < 0:
			rig.visible = not hidden
			prep.animate(food,base,rot,minf(1,1+_elapsed/PrepBait.prep_duration(food.id,prep.portion)))
			_carry_pile(1.+_elapsed/PrepBait.prep_duration(food.id,prep.portion))
			if _elapsed < 0:
				_feed_follow = maxf(0,_feed_follow-delta)
				return
		if food.family == "bread":
			_animate_slice_sweep(delta,base,rot)
			return
		var pull := 1.0-pow(1.0-minf(1.0,_elapsed/wind),2)
		var u := clampf((_elapsed-wind)/swing,0,1)
		var sweep := smoothstep(0,1,u)
		var end := wind+swing
		var reload_t := clampf((_elapsed-end)/.22,0,1)
		var last := bool(_throw.is_last)
		var snap := smoothstep(.28,.82,u)
		var reach := Vector3(-.20,.16,-.38)
		if family == "snack":
			reach = Vector3(-.33,.20,-.32)
		elif family == "feed":
			reach = Vector3(-.13,.065,-.24)
		var motion := Vector3(.07,-.09,.11)*pull*(1-sweep) + reach*sweep
		motion.y -= sin(PI*u)*.048
		var angle := Vector3(-22-5*k,0,-10)*pull*(1-snap)
		angle += Vector3(36+6*k,16,-8)*snap
		if family == "snack":
			angle.z += 32*snap
		elif family == "feed":
			angle.x -= 22*snap
		if food.id == "bread_baguette":
			angle.z += sin(PI*4*pull)*6*(1.0-sweep)
		opened = smoothstep(.30,.67,u)
		if reload_t > 0:
			var dip := smoothstep(.05,.52,reload_t)
			var back := clampf((reload_t-.5)*2,0,1)
			var return_t := 1.0+2.7*pow(back-1,3)+1.7*pow(back-1,2)
			motion *= (1.0+.08*sin(PI*minf(1,reload_t*5)))*(1-dip)
			angle *= 1-dip
			if last:
				angle.z += 12*sin(reload_t*TAU)
				motion.y -= .65*dip
			else:
				motion.y -= .27*dip*(1-return_t)
				opened *= 1-smoothstep(.35,.68,reload_t)
		base += motion
		rot += angle
		var since := _elapsed-wind-.55*swing
		if not _released and since >= 0:
			release_now = true
			_released = true
			Sfx.play_scatter(family,k)
			if family == "feed":
				_feed_follow = maxf(_feed_follow,.74) if _feed_follow>0.42 else 1.0
		var kick := clampf(since/.18,0,1)
		camera.rotate_object_local(Vector3.RIGHT,deg_to_rad(1.2*pull*(1-sweep)-Bait.PUNCH[k]*sin(PI*kick)*(1-kick)*1.7))
		camera.rotate_object_local(Vector3.BACK,deg_to_rad(.8*pull*(1-sweep)))
		if not _unlocked and _elapsed >= Bait.LOCK[k]:
			_unlocked = true
			if _throw.has("throw_id"):
				GameState.unlock_throw(_throw.throw_id)
		if reload_t >= 1 and not release_now:
			_throw = {}
			refresh()
	if _feed_follow > 0:
		_feed_follow = maxf(0,_feed_follow-delta)
		var follow := smoothstep(0,.26,1-_feed_follow)*smoothstep(0,.42,_feed_follow)
		camera.rotate_object_local(Vector3.RIGHT,deg_to_rad(-12*follow))
	rig.position = base
	rig.rotation_degrees = rot
	rig.visible = not hidden and (active or GameState.stock_total()>0) and not (_throw.is_empty() and _half_eaten(food))
	if family == "bread":
		if food.id in PrepBait.LONG_LOAVES:
			prep.hold_long_loaf(food.id)
		else:
			fingers.hold_bread(.68,food.id)
		return
	var pouring: bool = food.id in ["snack_popcorn","feed_kibble","feed_tuna"]
	fingers.hold_food(opened*(.23 if pouring else 1.0),k)
	if not _throw.is_empty():
		if pouring and not _reloaded:
			held.rotation_degrees.x = 10-106*smoothstep(wind,wind+swing,_elapsed)
		if release_now:
			var origin := held.to_global(Vector3(0,.065,-.035))
			swarm.launch_bait_throw(_throw,origin)
			_pour()
		if _released:
			if _elapsed < wind+swing+.105:
				held.visible = pouring and _elapsed < wind+swing+.08
			elif not _reloaded:
				_reloaded = true
				_show_food(GameState.selected_def())
				held.visible = not _throw.is_last and GameState.stock_total()>0
