extends MultiMeshInstance3D
## 균열에서 뜯겨 나간 포장석. 한 묶음으로 그리며 착탄 시계만 사용한다.

const Ground = preload("res://scripts/plaza_ground.gd")
const GRAVITY := 29.
const BOUNCE := .21
class Chip:
	var start: Vector3
	var shift: Vector3
	var launch: float
	var span: float
	var size: Vector3
	var flat: Basis
	var axis: Vector3
	var spin: float
	var landed := false

static var _tile: ArrayMesh
var _chips: Array[Chip] = []
var _end := 0.

## 날아가는 돌은 정육면체에 가까운 덩어리, 들썩이는 포장석은 같은 단면의 얇은 판이다.
static func tile() -> ArrayMesh:
	if not _tile:
		_tile = block(false)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://scripts/facet.gdshader")
		mat.next_pass = ToonFactory._get_outline_pass(.007)
		_tile.surface_set_material(0,mat)
	return _tile

static func block(board: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var bevel := .025 if board else .065
	var rise := .14 if board else .068
	for i in 4:
		var turn := Basis(Vector3.UP,-PI*.5*i)
		var a := turn*Vector3(-.5+bevel,.5,-.5+bevel)
		var b := turn*Vector3(.5-bevel,.5,-.5+bevel)
		var c := turn*Vector3(-.5,.5-rise,-.5)
		var d := turn*Vector3(.5,.5-rise,-.5)
		var e := turn*Vector3(-.5,-.5,-.5)
		var f := turn*Vector3(.5,-.5,-.5)
		st.set_color(Color.WHITE if board else Color("#ffedd3").srgb_to_linear())
		for v: Vector3 in [Vector3.UP*.5,a,b]:
			st.add_vertex(v)
		st.set_color(Color("#f1d6b7").srgb_to_linear())
		for v: Vector3 in [c,d,b,c,b,a]:
			st.add_vertex(v)
		st.set_color(Color("#b59b85" if i%2 else "#d2b094").srgb_to_linear())
		for v: Vector3 in [e,f,d,e,d,c]:
			st.add_vertex(v)
		st.set_color(Color("#907563").srgb_to_linear())
		for v: Vector3 in [Vector3.DOWN*.5,f,e]:
			st.add_vertex(v)
		if board:
			# 밑판은 타일과 같은 한 번의 그리기로 처리하되, 그림자는 지면에 남긴다.
			st.set_color(Color(1.,1.,1.,0.))
			for v: Vector3 in [Vector3.ZERO,e,f]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()

func prepare(at: Vector3, player: Vector3, bulk: float, shot: int) -> void:
	hide()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rng := RandomNumberGenerator.new()
	rng.seed = 1301+shot*97
	var count := 22 if bulk<.9 else (54 if bulk>1. else 40)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = tile()
	multimesh.instance_count = count
	multimesh.custom_aabb = AABB(Vector3(-12,-1,-12),Vector3(24,9,24))
	var power := clampf(bulk,.82,1.22)
	var eye := (player-at).slide(Vector3.UP)
	for i in count:
		var chip := Chip.new()
		# 큰 돌 하나가 치솟고 그 방향으로 조금씩 늦게 두세 개의 작은 조각이 따라간다.
		var group := i>>2
		var rank := i%4
		var large := rank==0
		var angle := group*2.399963+shot*.71+.35+rank*rng.randf_range(-.14,.14)
		var out := Vector3(cos(angle),0,sin(angle))
		var size := power*(rng.randf_range(.63,.91) if large else .40*pow(.58,rank-1))*rng.randf_range(.84,1.08)
		chip.start = out*bulk*rng.randf_range(1.28,1.67)
		chip.launch = .008+.014*(group%4)+.026*rank
		chip.span = sqrt(power)*(1.16-.09*(group%4)-.058*rank+rng.randf_range(-.036,.055))
		var travel := rng.randf_range(3.8,5.9)*power*(1.+rank*.08)
		# 가까운 카메라를 향하는 조각은 플레이어 앞에서 먼저 내려앉는다.
		if out.dot(eye.normalized())>.76:
			travel = minf(travel,maxf(.6,eye.length()-chip.start.length()-2.))
		var land := at+chip.start+out*travel
		while travel>.95 and not Ground.clear(land.x,land.z,size*.42):
			travel -= .35
			land = at+chip.start+out*travel
		chip.shift = out*travel
		chip.shift.y = Ground.height(land.x,land.z)-at.y
		chip.size = Vector3(size,size*rng.randf_range(.83,1.07),size*rng.randf_range(.82,1.08))
		chip.flat = Basis(Vector3.UP,angle)
		chip.axis = (out.cross(Vector3.UP)+Vector3.UP*rng.randf_range(-.64,.64)).normalized()
		chip.spin = (TAU if large else 2.*TAU)*(1. if i%2 else -1.)
		_chips.append(chip)
		_end = maxf(_end,chip.launch+chip.span*(1.+BOUNCE)+.43)
		multimesh.set_instance_color(i,Color(1.,.64,.51) if group%3==1 else Color.WHITE)
	multimesh.visible_instance_count = 0

func advance(age: float, effects: Node3D) -> void:
	visible = age>=0. and age<_end
	if not visible:
		return
	multimesh.visible_instance_count = _chips.size()
	for i in _chips.size():
		var chip := _chips[i]
		var t := age-chip.launch
		var bounce := chip.span*BOUNCE
		var down := t-chip.span
		var fade := 1.-smoothstep(bounce+.08,bounce+.43,down)
		if t<0. or fade<=0.:
			multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY*.0001,Vector3.DOWN))
			continue
		var u := minf(t/chip.span,1.)
		var v := clampf(down/bounce,0.,1.)
		var p := chip.start+chip.shift*u
		p.y += .5*GRAVITY*(chip.span*chip.span*u*(1.-u)+bounce*bounce*v*(1.-v))
		p += chip.shift.slide(Vector3.UP)*.085*v*(2.-v)
		if down>=0. and not chip.landed:
			chip.landed = true
			if i%4==0:
				effects.puffs(global_position+chip.start+chip.shift,1,Color("#dac6ac"))
		# 착지 직전에도 같은 방향으로 돌다가 평평해진다.
		var angle := chip.spin*(1.-pow(1.-u,1.26))+.48*sin(PI*v)
		var turn := Basis(chip.axis,angle)*chip.flat
		var scale_now := chip.size*maxf(.001,fade*smoothstep(0.,.048,t))
		p.y += .5*scale_now.y
		multimesh.set_instance_transform(i,Transform3D(turn.scaled_local(scale_now),p))
