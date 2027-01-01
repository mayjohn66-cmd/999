extends RefCounted
## 만화 컷에 세우는 소품 가운데 모델 파일이 따로 없는 것: 호루라기와 음표. 화면의 아이콘(ui_hud_whistle.png · ico_upg_whistle_fever.png)을 그대로 입체로 옮겼다.
## 가운데가 원점이고 가장 긴 변이 1이다. 호루라기는 입에 무는 쪽이 +Z를 본다.

const RED := Color("#e2564f")
const RED_DARK := Color("#b93a3c")
const GOLD := Color("#f2c04a")
const HOLE := Color("#4a1a22")
static var _made := {}
static var _mat: StandardMaterial3D

static func node(what: String) -> MeshInstance3D:
	if not _made.has(what):
		_made[what] = _whistle() if what=="whistle" else _note()
	var out := MeshInstance3D.new()
	out.name = what.capitalize()
	out.mesh = _made[what]
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out

static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)                      # 면마다 각지게
	return st

static func _done(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	if _mat==null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 1.
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var out := st.commit()
	# 가장 긴 변이 1이 되게
	var box := out.get_aabb()
	var to := Transform3D(Basis.from_scale(Vector3.ONE/box.get_longest_axis_size()),Vector3.ZERO)
	to.origin = -(to.basis*box.get_center())
	var neat := SurfaceTool.new()
	neat.append_from(out,0,to)
	var mesh := neat.commit()
	mesh.surface_set_material(0,_mat)
	return mesh

static func _face(st: SurfaceTool, color: Color, points: Array) -> void:
	for i in range(1,points.size()-1):
		for p: Vector3 in [points[0],points[i],points[i+1]]:
			st.set_color(color)
			st.add_vertex(p)

static func _box(st: SurfaceTool, color: Color, at: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
	var h := size*.5
	for axis in 3:
		for way: float in [-1.,1.]:
			var n := Vector3.ZERO
			var u := Vector3.ZERO
			var v := Vector3.ZERO
			n[axis] = h[axis]*way
			u[(axis+1)%3] = h[(axis+1)%3]
			v[(axis+2)%3] = h[(axis+2)%3]
			_face(st,color,[at+turn*(n-u-v),at+turn*(n+u-v),at+turn*(n+u+v),at+turn*(n-u+v)])

## 옆모습(앞 · 위)을 좌우로 늘인 덩어리. 모서리를 bevel만큼 깎는다.
static func _slice(st: SurfaceTool, color: Color, side: PackedVector2Array, half: float, bevel: float, cheek := Color.TRANSPARENT) -> void:
	var small := Geometry2D.offset_polygon(side,-bevel,Geometry2D.JOIN_MITER)[0]
	var flat := Geometry2D.triangulate_polygon(small)
	for way: float in [-1.,1.]:
		for i in range(0,flat.size(),3):
			_face(st,cheek if cheek.a>0. else color,[_on(small[flat[i]],way*half),_on(small[flat[i+1]],way*half),_on(small[flat[i+2]],way*half)])
	for i in side.size():
		var a := side[i]
		var b := side[(i+1)%side.size()]
		_face(st,color,[_on(a,-half+bevel),_on(b,-half+bevel),_on(b,half-bevel),_on(a,half-bevel)])
	if small.size()==side.size():
		var from := 0                                # 줄인 모양의 첫 점이 어느 점에서 왔는지
		for i in small.size():
			if small[i].distance_to(side[0])<small[from].distance_to(side[0]):
				from = i
		for i in side.size():
			for way: float in [-1.,1.]:
				_face(st,color.darkened(.08),[_on(side[i],way*(half-bevel)),_on(side[(i+1)%side.size()],way*(half-bevel)),
					_on(small[(from+i+1)%side.size()],way*half),_on(small[(from+i)%side.size()],way*half)])

static func _on(p: Vector2, x: float) -> Vector3:
	return Vector3(x,p.y,p.x)

static func _whistle() -> ArrayMesh:
	var st := _begin()
	var side := PackedVector2Array([Vector2(2.25,.34),Vector2(2.25,1.04),Vector2(.10,1.04)])      # 입에 무는 대롱
	for i in 9:                                                                              # 둥근 통
		var a := deg_to_rad(100.+i*28.5)
		side.append(Vector2(cos(a),sin(a)))
	side.append(Vector2(1.02,.34))
	_slice(st,RED,side,.56,.09)
	# 양옆의 둥근 뚜껑
	for way: float in [-1.,1.]:
		var rim := []
		var core := []
		for i in 12:
			var a := TAU*i/12.
			rim.append(Vector3(way*.575,sin(a)*.74,cos(a)*.74))
			core.append(Vector3(way*.60,sin(a)*.54,cos(a)*.54))
		_face(st,RED_DARK,rim)
		_face(st,RED,core)
	# 바람구멍
	_box(st,HOLE,Vector3(0,1.03,.98),Vector3(.72,.05,.52))
	_face(st,Color("#8c4a3c"),[Vector3(-.30,1.062,1.10),Vector3(.30,1.062,1.10),Vector3(.24,1.062,.86),Vector3(-.24,1.062,.86)])
	# 금빛 물부리
	_slice(st,GOLD,PackedVector2Array([Vector2(1.92,.26),Vector2(2.34,.26),Vector2(2.34,1.12),Vector2(1.92,1.12)]),.64,.06)
	_box(st,HOLE,Vector3(0,.69,2.345),Vector3(.86,.26,.03))
	# 고리
	_box(st,RED,Vector3(0,.98,-.52),Vector3(.26,.42,.46),Basis(Vector3.RIGHT,-.5))
	var hub := Vector3(0,1.06,-1.06)
	for i in 10:
		var a := TAU*i/10.
		var b := TAU*(i+1)/10.
		for k in 6:
			var u := TAU*k/6.
			var v := TAU*(k+1)/6.
			var at := func(big: float, tube: float) -> Vector3:
				return hub+Vector3(cos(tube)*.085,sin(big)*(.40+sin(tube)*.085),cos(big)*(.40+sin(tube)*.085))
			_face(st,GOLD,[at.call(a,u),at.call(b,u),at.call(b,v),at.call(a,v)])
	return _done(st)

## 이어진 음표 둘. 청록에서 보라로 물든다.
static func _note() -> ArrayMesh:
	var st := _begin()
	var tones := [Color("#4fc6c8"),Color("#8a6fd0")]
	for k in 2:
		var at := Vector3(-.62+1.24*k,-.82+.24*k,0)
		var tone: Color = tones[k]
		var rings := 5
		for j in rings:
			for i in 8:
				var p := []
				for c: Array in [[i,j],[i+1,j],[i+1,j+1],[i,j+1]]:
					var a: float = TAU*c[0]/8.
					var h: float = PI*c[1]/rings
					p.append(at+Basis(Vector3.BACK,.35)*(Vector3(sin(h)*cos(a),cos(h),sin(h)*sin(a))*Vector3(.44,.34,.36)))
				_face(st,tone,p)
		_box(st,tone,at+Vector3(.36,.92,0),Vector3(.15,1.72,.18))
	_box(st,tones[0].lerp(tones[1],.5),Vector3(.36,.98,0),Vector3(1.42,.42,.20),Basis(Vector3.BACK,.19))
	return _done(st)
