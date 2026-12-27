extends Node3D
## 빵 바구니를 매단 배달 드론 (손 도구 7단계). 조종기를 쥔 동안 보는 곳 위를 따라다니며 빵을 쏟는다.

const Gear = preload("res://scripts/gear_models.gd")
const Shadow = preload("res://scripts/soft_shadow.gd")
const Ground = preload("res://scripts/plaza_ground.gd")
const HIGH := 3.25                # 바닥에서 떠 있는 높이
const HATCH := Vector3(0,-.42,0)  # 빵이 쏟아지는 자리

var _body := Node3D.new()
var _basket := Node3D.new()
var _blur: MeshInstance3D
var _shade: Node3D
var _speed := Vector3.ZERO
var _clock := 0.
var _tip := 0.                    # 쏟을 때 기우는 정도
var _here := false

func _ready() -> void:
	visible = false
	add_child(_body)
	var orange := Color("#f2872b")
	var cream := Color("#f7e8c9")
	var dark := Color("#3a3f45")
	var parts := [[_box(Vector3(.34,.13,.42)),Transform3D(Basis.IDENTITY,Vector3.ZERO),orange],
		[_box(Vector3(.26,.09,.32)),Transform3D(Basis.IDENTITY,Vector3(0,.10,.01)),cream],
		[_box(Vector3(.17,.05,.05)),Transform3D(Basis.IDENTITY,Vector3(0,.02,-.22)),dark],
		[_ball(.035),Transform3D(Basis.IDENTITY,Vector3(0,.02,-.25)),Color("#7fd3e6")]]
	var discs := []
	for x: float in [-1.,1.]:
		parts.append([_box(Vector3(.03,.03,.46)),Transform3D(Basis.IDENTITY,Vector3(x*.17,-.17,0)),dark])
		parts.append([_box(Vector3(.025,.14,.025)),Transform3D(Basis.IDENTITY,Vector3(x*.16,-.11,.10)),dark])
		parts.append([_box(Vector3(.025,.14,.025)),Transform3D(Basis.IDENTITY,Vector3(x*.16,-.11,-.10)),dark])
		for z: float in [-1.,1.]:
			var at := Vector3(x*.40,.05,z*.36)
			parts.append([_box(Vector3(.05,.04,.44)),Transform3D(Basis(Vector3.UP,atan2(at.x,at.z)),at*.55+Vector3.UP*.02),dark])
			parts.append([_tube(.055,.10),Transform3D(Basis.IDENTITY,at),orange if z<0. else cream])
			parts.append([_tube(.018,.05),Transform3D(Basis.IDENTITY,at+Vector3.UP*.07),dark])
			discs.append([_tube(.25,.004),Transform3D(Basis.IDENTITY,at+Vector3.UP*.095),Color.WHITE])
	var shell := MeshInstance3D.new()
	shell.mesh = _weld(parts)
	var paint := ShaderMaterial.new()
	paint.shader = Gear.PAINT
	paint.set_shader_parameter("plain",true)
	shell.material_override = paint
	_body.add_child(shell)
	_blur = MeshInstance3D.new()
	_blur.mesh = _weld(discs)
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(.32,.36,.40,.30)
	_blur.material_override = glass
	_body.add_child(_blur)
	_basket.position = Vector3(0,-.20,0)
	_body.add_child(_basket)
	var tub := Gear.make("tool_basket")
	tub.scale = Vector3.ONE*.46
	_basket.add_child(tub)
	for node: GeometryInstance3D in find_children("*","GeometryInstance3D",true,false):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shade = Shadow.add(self,Vector2(1.15,1.05),Vector3.ZERO,.30)
	_shade.top_level = true

## 바구니에 지금 고른 먹이를 담는다.
func load_food(food_id: String) -> void:
	for old in _basket.get_children().slice(1):
		old.queue_free()
	for i in 6:
		var loaf := MeshInstance3D.new()
		SwarmSim.dress_thrown(loaf,food_id)
		loaf.scale = Vector3.ONE*SwarmSim.thrown_scale(loaf.mesh.get_aabb(),.17)
		loaf.position = Vector3(cos(i*2.4)*.05*sqrt(i),-.07+.012*i,sin(i*2.4)*.05*sqrt(i))
		loaf.rotation = Vector3(.3*sin(i),i*1.3,.3*cos(i))
		loaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_basket.add_child(loaf)

## 먹이가 떨어지면 바구니도 빈다.
func fill(on: bool) -> void:
	for loaf: Node3D in _basket.get_children().slice(1):
		loaf.visible = on

func come(over: Vector3) -> void:
	if not _here:
		_here = true
		visible = true
		position = over+Vector3(-3.,HIGH+7.,2.)
		_speed = Vector3.ZERO

func leave() -> void:
	_here = false

func pour() -> void:
	_tip = 1.

func hatch() -> Vector3:
	return _body.global_transform*HATCH

## over 위로 미끄러지듯 따라간다.
func follow(over: Vector3, delta: float) -> void:
	if not visible:
		return
	_clock += delta
	var goal := over+Vector3(.05*sin(_clock*1.3),HIGH+.07*sin(_clock*2.1),.05*cos(_clock*1.7))
	if not _here:
		goal = position+Vector3(-2.,9.,1.5)
		if position.y>16.:
			visible = false
			return
	_speed = _speed.lerp((goal-position)*4.6,1.-exp(-7.*delta)).limit_length(15.)
	position += _speed*delta
	_tip = maxf(0.,_tip-delta*2.6)
	var tilt := Vector3(clampf(_speed.z*.06,-.42,.42),0,clampf(-_speed.x*.06,-.42,.42))
	_body.rotation = tilt+Vector3(0,.25*sin(_clock*.6),.02*sin(_clock*31.))
	_basket.rotation = Vector3(-tilt.x*.8+.55*sin(PI*_tip),0,-tilt.z*.8+.22*sin(_clock*46.)*_tip)
	_blur.rotation.y = sin(_clock*60.)*.02
	_shade.position = Vector3(position.x,Ground.height(position.x,position.z)+.02,position.z)
	_shade.visible = _here

static func _box(size: Vector3) -> Mesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh

static func _tube(radius: float, tall: float) -> Mesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = tall
	mesh.radial_segments = 14
	mesh.rings = 1
	return mesh

static func _ball(radius: float) -> Mesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius*2.
	mesh.radial_segments = 10
	mesh.rings = 6
	return mesh

## [모양, 자리, 색]들을 한 장으로 붙여 한 번에 그린다.
static func _weld(parts: Array) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var faces := PackedInt32Array()
	for part: Array in parts:
		var arrays := (part[0] as PrimitiveMesh).get_mesh_arrays()
		var base := points.size()
		for p: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			points.append(part[1]*p)
			colors.append(part[2])
		for n: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
			normals.append((part[1] as Transform3D).basis*n)
		for i: int in arrays[Mesh.ARRAY_INDEX]:
			faces.append(base+i)
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = points
	all[Mesh.ARRAY_NORMAL] = normals
	all[Mesh.ARRAY_COLOR] = colors
	all[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,all)
	return mesh
