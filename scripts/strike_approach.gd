extends Node3D
## 착탄점의 경고와 하강 기류. 실제 충돌이 일어나면 광장 충격파에 자리를 넘긴다.

const FLECKS := 54
const LIFT := .68
const PALETTE := [Color("#fb7521"),Color("#ffefa1"),Color("#ffb617"),Color("#bb6124")]

var signpost := MeshInstance3D.new()
var flecks := MultiMeshInstance3D.new()
var _sign := ShaderMaterial.new()

func _ready() -> void:
	var plate := QuadMesh.new()
	plate.size = Vector2.ONE
	_sign.shader = preload("res://scripts/strike_warning.gdshader")
	_sign.render_priority = 4
	signpost.mesh = plate
	signpost.material_override = _sign
	signpost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	signpost.hide()
	add_child(signpost)

	# 흩어진 껍질과 길게 그어지는 불티를 한 번에 그린다.
	var grain := SphereMesh.new()
	grain.radius = .5
	grain.height = 1.
	grain.radial_segments = 4
	grain.rings = 1
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	grain.material = paint
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = grain
	batch.instance_count = FLECKS
	for i in FLECKS:
		batch.set_instance_color(i,PALETTE[i%PALETTE.size()])
	flecks.multimesh = batch
	flecks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flecks.hide()
	add_child(flecks)

func warning(seconds: float, scale_factor: float) -> void:
	signpost.visible = seconds>=0. and seconds<1.36
	if not signpost.visible:
		return
	var beat := .5-.5*cos(seconds*TAU*2.5)
	var pop := smoothstep(0.,.13,seconds)*(1.-smoothstep(1.12,1.36,seconds))
	_sign.set_shader_parameter("opacity",pop)
	_sign.set_shader_parameter("beat",beat)
	signpost.scale = Vector3.ONE*(1.12+.12*beat+.20*sin(PI*pop))*scale_factor
	signpost.position.y = 1.61+.08*beat+.32*(1.-pop)

# 거센 하강 기류에 바닥 먼지가 먼저 낮게 밀려난다.
func dust(fx: Node3D, center: Vector3, bulk: float) -> void:
	for i in 10:
		var ray := Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+.14)/10.)
		var at := center+ray*bulk*(.87+.16*cos(2.4*i))+Vector3.UP*.08
		var speed := ray*(3.6+1.3*sin(4.3*i))+Vector3.UP*(.52+.35*cos(5.*i))
		fx.spawn(fx.PUFF,at,speed,.34+.045*(i%3),(.50+.06*(i%4))*bulk,Color("#f4d2a7"),
			{"drag":1.9,"spin":sin(7.*i),"delay":.035*(i%4)})

func downdraft(before: float, bulk: float) -> void:
	flecks.visible = before>0. and before<LIFT
	if not flecks.visible:
		return
	var k := clampf(bulk,.78,1.28)
	for i in FLECKS:
		var f := fposmod(float(i)*.754878,1.)
		var s := fposmod(float(i)*.56984,1.)
		var streak := i%3==0
		var age := LIFT-before-(.15+.37*f if streak else .45*f)
		var u := clampf(age/(.28+.24*s),0.,1.)
		var a := i*2.4+.36*u
		var ray := Vector3(cos(a),0,sin(a))
		# 1차로 바닥의 부스러기가 들리고 그 사이를 빵 끝에서 갈라진 불티가 가른다.
		var r := (1.15+.95*s+1.15*u)*k
		var y := .07+(1.+.85*f)*u*(1.58-u)
		var axis := Vector3(sin(i*3.),.7,cos(i*3.)).normalized()
		var basis := Basis(axis,i+u*6.)
		var shape := Vector3(.15,.21,.11)
		if streak:
			r = (.85+1.25*u)*k
			y = .12+(1.-u)*(1.5+1.7*s)
			basis = Basis(Quaternion(Vector3.UP,(Vector3.UP*(1.5+1.7*s)-ray*1.25*k).normalized()))
			shape = Vector3(.070,.58+.38*s,.070)
		var extent := maxf(.0001,sin(PI*u))*(.74+.55*f)
		flecks.multimesh.set_instance_transform(i,Transform3D(basis.scaled_local(shape*extent),ray*r+Vector3.UP*y))
