extends MultiMeshInstance3D
## 균열에서 뜯겨 나간 포장석. 한 묶음으로 그리며 착탄 시계만 사용한다.

const Ground = preload("res://scripts/plaza_ground.gd")
const GRAVITY := 21.
const BOUNCE := .21
const EDGE := [Vector2(-.5,-.29),Vector2(.14,-.52),Vector2(.5,-.17),
	Vector2(.32,.48),Vector2(-.26,.37),Vector2(-.55,.06)]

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

## 밝은 윗면, 깨진 모서리, 어두운 시멘트 단면. 금화나 빵가루와 다른 실루엣을 낸다.
static func tile() -> ArrayMesh:
	if _tile:
		return _tile
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in EDGE.size():
		var p: Vector2 = EDGE[i]
		var q: Vector2 = EDGE[(i+1)%EDGE.size()]
		var a := Vector3(p.x,.045,p.y)
		var b := Vector3(q.x,.045,q.y)
		var c := Vector3(.86*p.x,.11,.86*p.y)
		var d := Vector3(.86*q.x,.11,.86*q.y)
		var e := Vector3(.91*p.x,-.11,.91*p.y)
		var f := Vector3(.91*q.x,-.11,.91*q.y)
		st.set_color(Color("#ffefdb").srgb_to_linear())
		for v: Vector3 in [Vector3.UP*.11,c,d]:
			st.add_vertex(v)
		st.set_color(Color("#ddc4ac").srgb_to_linear())
		for v: Vector3 in [c,a,b,c,b,d]:
			st.add_vertex(v)
		st.set_color(Color("#bda48e").srgb_to_linear())
		for v: Vector3 in [a,e,f,a,f,b]:
			st.add_vertex(v)
		st.set_color(Color("#a08976").srgb_to_linear())
		for v: Vector3 in [Vector3.DOWN*.15,f,e]:
			st.add_vertex(v)
	st.generate_normals()
	_tile = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.
	mat.next_pass = ToonFactory._get_outline_pass(.008)
	_tile.surface_set_material(0,mat)
	return _tile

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
		var large := i%3==0
		var angle := i*2.399963+shot*.71+rng.randf_range(-.15,.15)
		var out := Vector3(cos(angle),0,sin(angle))
		var size := power*(rng.randf_range(.44,.71) if large else rng.randf_range(.12,.30))
		chip.start = out*bulk*rng.randf_range(1.04,1.68)
		chip.launch = rng.randf_range(.015,.15) if large else rng.randf_range(.0,.075)
		chip.span = sqrt(power)*rng.randf_range(.79 if large else .53,1.24)
		var travel := rng.randf_range(4.6 if large else 2.4,6.8)*power
		# 가까운 카메라를 향하는 조각은 플레이어 앞에서 먼저 내려앉는다.
		if out.dot(eye.normalized())>.76:
			travel = minf(travel,maxf(.6,eye.length()-chip.start.length()-2.))
		var land := at+chip.start+out*travel
		while travel>.95 and not Ground.clear(land.x,land.z,size*.42):
			travel -= .35
			land = at+chip.start+out*travel
		chip.shift = out*travel
		chip.shift.y = Ground.height(land.x,land.z)-at.y
		chip.size = Vector3(size,size*rng.randf_range(.85,1.43),size*rng.randf_range(.52,1.16))
		chip.flat = Basis(Vector3.UP,angle)
		chip.axis = (out.cross(Vector3.UP)+Vector3.UP*rng.randf_range(-.64,.64)).normalized()
		chip.spin = TAU*roundf(rng.randf_range(1.,2.3))*(1. if i%2 else -1.)
		_chips.append(chip)
		_end = maxf(_end,chip.launch+chip.span*(1.+BOUNCE)+.43)
		multimesh.set_instance_color(i,Color(1.,.64,.51) if i%3==1 else Color.WHITE)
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
			if i%3==0:
				effects.puffs(global_position+chip.start+chip.shift,1,Color("#dac6ac"))
		# 착지 직전에도 같은 방향으로 돌다가 평평해진다.
		var angle := chip.spin*(1.-pow(1.-u,1.26))+.48*sin(PI*v)
		var turn := Basis(chip.axis,angle)*chip.flat
		var scale_now := chip.size*maxf(.001,fade*smoothstep(0.,.048,t))
		p.y += .11*scale_now.y
		multimesh.set_instance_transform(i,Transform3D(turn.scaled_local(scale_now),p))
