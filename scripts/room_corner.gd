extends RefCounted
## THREAD-029: 302호 오른쪽 벽 살림 — 미니냉장고 + 전자레인지, 현관 매트의 신발.
## 전용 모델이 오기 전까지 쓰는 로우폴리. 원점은 바닥 가운데, 앞면은 +Z.

## 방의 다른 소품처럼 조명을 받지 않고 면 방향으로만 명암을 준다 (햇빛 그림자가 지지 않게).
static var _flat: Shader
static func _mat(code: String, outline := .0) -> Material:
	if _flat == null:
		_flat = Shader.new()
		_flat.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec3 tint : source_color;
void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float shade = 0.80 + 0.17 * n.y - 0.05 * n.z + 0.03 * abs(n.x);
	ALBEDO = tint * shade * vec3(1.0, 0.965, 0.90);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = _flat
	mat.set_shader_parameter("tint", Color(code))
	mat.next_pass = ToonFactory.make_toon_mat(Color(code), outline).next_pass
	return mat

static func _add(parent: Node3D, mesh: Mesh, mat: Material, at: Vector3, turn := Vector3.ZERO, stretch := Vector3.ONE) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	m.rotation_degrees = turn
	m.scale = stretch
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

## 모서리를 깎은 상자.
static func soft_box(size: Vector3, cut: float) -> ArrayMesh:
	var h := size * .5
	var k := h - Vector3.ONE * cut
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pt := func(axis: int, s: Vector3) -> Vector3:
		var v := s * k
		v[axis] = s[axis] * h[axis]
		return v
	var add := func(points: Array) -> void:
		var n: Vector3 = (points[1] - points[0]).cross(points[2] - points[0])
		var mid := Vector3.ZERO
		for p in points:
			mid += p
		if n.dot(mid) > 0.:           # Godot: 시계 방향이 앞면
			points.reverse()
		var out: Vector3 = mid.normalized() if n.is_zero_approx() else n.normalized() * signf(n.dot(mid))
		for i in range(1, points.size() - 1):
			for p in [points[0], points[i], points[i + 1]]:
				st.set_normal(out)
				st.add_vertex(p)
	for a in 3:
		var b := (a + 1) % 3
		var c := (a + 2) % 3
		for s in [-1., 1.]:
			var face := []
			for q in [[-1., -1.], [1., -1.], [1., 1.], [-1., 1.]]:
				var v := Vector3.ZERO
				v[a] = s
				v[b] = q[0]
				v[c] = q[1]
				face.append(pt.call(a, v))
			add.call(face)
			for t in [-1., 1.]:       # a-b 모서리 (c 방향으로 길다)
				var lo := Vector3.ZERO
				lo[a] = s
				lo[b] = t
				lo[c] = -1.
				var hi := lo
				hi[c] = 1.
				add.call([pt.call(a, lo), pt.call(a, hi), pt.call(b, hi), pt.call(b, lo)])
	for x in [-1., 1.]:
		for y in [-1., 1.]:
			for z in [-1., 1.]:
				var v := Vector3(x, y, z)
				add.call([pt.call(0, v), pt.call(1, v), pt.call(2, v)])
	return st.commit()

static func _box(parent: Node3D, size: Vector3, mat: Material, at: Vector3, cut := 0.) -> MeshInstance3D:
	if cut > 0.:
		return _add(parent, soft_box(size, cut), mat, at)
	var m := BoxMesh.new()
	m.size = size
	return _add(parent, m, mat, at)

static func fridge() -> Node3D:
	var n := Node3D.new()
	n.name = "MiniFridge"
	var shell := _mat("#b9bfc4", .012)
	var door := _mat("#d3d8db", .008)
	var dark := _mat("#4a4f57")
	for x in [-.38, .38]:
		_box(n, Vector3(.12, .07, .7), dark, Vector3(x, .035, -.02))
	_box(n, Vector3(.98, 1.44, .80), shell, Vector3(0, .79, -.05), .03)
	_box(n, Vector3(.97, .46, .10), door, Vector3(0, 1.265, .40), .028)      # 냉동칸
	_box(n, Vector3(.97, .93, .10), door, Vector3(0, .55, .40), .028)
	for part in [[1.10, .17], [.90, .24]]:
		_box(n, Vector3(.045, part[1], .05), dark, Vector3(-.38, part[0], .47), .012)
	# 배달 전단지 자석과 메모
	_box(n, Vector3(.20, .25, .006), _mat("#f6d85c"), Vector3(.16, .73, .454)).rotation_degrees.z = -5
	_box(n, Vector3(.15, .11, .006), _mat("#f4f1e6"), Vector3(.25, .48, .454)).rotation_degrees.z = 7
	for m in [[Vector3(.16, .83, .462), "#e0503f"], [Vector3(.25, .52, .462), "#3b8ed0"]]:
		_box(n, Vector3(.045, .045, .02), _mat(m[1]), m[0], .01)
	var micro := Node3D.new()
	micro.name = "Microwave"
	micro.position = Vector3(.02, 1.515, -.03)
	micro.rotation_degrees.y = 4
	n.add_child(micro)
	_box(micro, Vector3(.86, .47, .62), _mat("#e9e7e0", .010), Vector3(0, .255, 0), .025)
	_box(micro, Vector3(.58, .37, .03), _mat("#cfcfca"), Vector3(-.10, .255, .312), .012)
	_box(micro, Vector3(.47, .26, .02), _mat("#2a2f38"), Vector3(-.115, .255, .326), .008)
	var glint := _box(micro, Vector3(.035, .23, .004), _mat("#5b6675"), Vector3(-.20, .255, .338))
	glint.rotation_degrees.z = -24
	_box(micro, Vector3(.028, .30, .035), _mat("#8d9298"), Vector3(.175, .255, .34), .008)
	_box(micro, Vector3(.13, .055, .012), _mat("#173a33"), Vector3(.31, .39, .314))
	_box(micro, Vector3(.07, .018, .004), _mat("#5df0b4"), Vector3(.31, .39, .322))
	for row in 3:
		for col in 2:
			_box(micro, Vector3(.045, .035, .012), _mat("#9aa0a6"), Vector3(.28 + col * .06, .31 - row * .055, .314))
	var dial := CylinderMesh.new()
	dial.top_radius = .038
	dial.bottom_radius = .042
	dial.height = .03
	dial.radial_segments = 14
	_add(micro, dial, _mat("#71777e"), Vector3(.31, .105, .322), Vector3(90, 0, 0))
	return n

static func _oval(radius: float, height: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = 16
	return c

## 발끝이 +Z. 길이 약 .46 (침대 기준 26cm)
static func sneaker(side: float) -> Node3D:
	var n := Node3D.new()
	var cloth := _mat("#e8e6df", .006)
	_add(n, _oval(.1, .055), _mat("#c9c5ba", .004), Vector3(0, .028, 0), Vector3.ZERO, Vector3(.92, 1, 2.3))
	var dome := SphereMesh.new()
	dome.radius = .1
	dome.height = .2
	dome.radial_segments = 14
	dome.rings = 8
	_add(n, dome, cloth, Vector3(0, .06, .07), Vector3.ZERO, Vector3(.86, .78, 1.5))
	_add(n, _oval(.083, .10), cloth, Vector3(0, .105, -.10), Vector3.ZERO, Vector3(.92, 1, 1.38))
	_add(n, _oval(.062, .012), _mat("#5d6470"), Vector3(0, .156, -.10), Vector3.ZERO, Vector3(.92, 1, 1.42))
	for i in 3:
		_box(n, Vector3(.085, .012, .018), _mat("#ffffff"), Vector3(0, .145 - i * .011, .005 + i * .042)).rotation_degrees.x = 16
	_box(n, Vector3(.008, .045, .11), _mat("#6b7f99"), Vector3(side * .086, .075, -.02))
	return n

static func slide(_side: float) -> Node3D:
	var n := Node3D.new()
	_add(n, _oval(.1, .045), _mat("#3a332d", .006), Vector3(0, .022, 0), Vector3.ZERO, Vector3(.95, 1, 2.25))
	_add(n, _oval(.083, .01), _mat("#6b5a49"), Vector3(0, .046, 0), Vector3.ZERO, Vector3(.95, 1, 2.3))
	var strap := SphereMesh.new()
	strap.radius = .1
	strap.height = .2
	strap.radial_segments = 14
	strap.rings = 8
	_add(n, strap, _mat("#4b423a", .006), Vector3(0, .035, .07), Vector3.ZERO, Vector3(.98, .82, 1.22))
	return n

static func door_mat() -> Node3D:
	var n := Node3D.new()
	n.name = "EntryMat"
	_box(n, Vector3(.72, .018, 1.16), _mat("#8a6a48", .004), Vector3(0, .009, 0))
	_box(n, Vector3(.64, .008, 1.08), _mat("#c3a677"), Vector3(0, .021, 0))
	for pair in [[sneaker(-1), sneaker(1), .28, 84.], [slide(-1), slide(1), -.26, 97.]]:
		for i in 2:
			var shoe: Node3D = pair[i]
			shoe.position = Vector3(-.01 + i * .03, .025, pair[2] + (i - .5) * .235)
			shoe.rotation_degrees.y = -pair[3] - i * 5.
			n.add_child(shoe)
	return n
