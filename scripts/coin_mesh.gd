extends RefCounted
## 바닥에 떨어지는 돈의 모양: 동전 2종, 지폐 4종, 돈다발, 금괴, 황금 지폐.
## 정점 색만 쓰는 메시라 종류마다 한 번에 그린다. 앞면은 +Z, 가운데가 원점.

const INK := Color("#2b2a33")
const LOOK := {
	"coin100": {"r": .125, "rim": "#eef2f8", "face": "#aeb8c9", "mark": "#f7f9fd", "edge": "#7f8aa0"},
	"coin500": {"r": .15, "rim": "#ffe071", "face": "#f2ab2b", "mark": "#fff2b0", "edge": "#b97414"},
	"bill1000": {"body": "#6fa8dc", "panel": "#cfe4f7", "mark": "#2f5f95"},
	"bill5000": {"body": "#e8956a", "panel": "#fbdcc6", "mark": "#9a4a22"},
	"bill10000": {"body": "#5fae73", "panel": "#cdebd2", "mark": "#23653a"},
	"bill50000": {"body": "#f0c247", "panel": "#fdf0bf", "mark": "#946309"},
	"bundle": {"body": "#5fae73", "panel": "#cdebd2", "mark": "#23653a"},
	"gold_bar": {},
	"gold_bill": {"body": "#ffc928", "panel": "#fff3a8", "mark": "#b26d00"},
}
static var _made := {}
static var _mat: ShaderMaterial
static var _star: ArrayMesh

static func kind_of(value: int) -> String:
	for step: Array in [[400, "coin100"], [1000, "coin500"], [4000, "bill1000"], [9000, "bill5000"], [40_000, "bill10000"],
			[200_000, "bill50000"], [5_000_000, "bundle"]]:
		if value < step[0]:
			return step[1]
	return "gold_bar"

static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://scripts/coin.gdshader")
		_mat.next_pass = ToonFactory._get_outline_pass(.007)
	return _mat

static func mesh(kind: String) -> ArrayMesh:
	if _made.has(kind):
		return _made[kind]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var look: Dictionary = LOOK[kind]
	if kind.begins_with("coin"):
		_coin(st, look)
	elif kind == "gold_bar":
		_bar(st)
	elif kind == "bundle":
		for i in 5:
			_bill(st, look, Vector3(.004 * sin(i * 2.1), 0, (i - 2) * .021), 0.0, i in [0, 4])
		for side: float in [-1.0, 1.0]:
			_box(st, Vector3(0, 0, side * .053), Vector3(.062, .172, .003), Color("#fff6df"))
		_box(st, Vector3(0, .0845, 0), Vector3(.062, .003, .106), Color("#fff6df"))
		_box(st, Vector3(0, -.0845, 0), Vector3(.062, .003, .106), Color("#fff6df"))
	else:
		_bill(st, look, Vector3.ZERO, .022, true)
	var out := st.commit()
	out.surface_set_material(0, material())
	_made[kind] = out
	return out

static func _coin(st: SurfaceTool, look: Dictionary) -> void:
	var r: float = look.r
	var t := r * .13
	var ring := [[r, -t, "edge"], [r, t, "edge"], [r * .96, t * 1.35, "rim"], [r * .82, t * 1.35, "rim"], [r * .80, t * .55, "face"], [0.0, t * .55, "face"]]
	var n := 26
	for flip: float in [1.0, -1.0]:
		for k in range(0 if flip > 0 else 1, ring.size() - 1):
			var a: Array = ring[k]
			var b: Array = ring[k + 1]
			var col := Color(str(look[b[2]]) if k > 0 else str(look.edge))
			for i in n:
				var u0 := TAU * i / n
				var u1 := TAU * (i + 1) / n
				var p := [Vector3(cos(u0) * a[0], sin(u0) * a[0], a[1] * flip), Vector3(cos(u1) * a[0], sin(u1) * a[0], a[1] * flip),
					Vector3(cos(u1) * b[0], sin(u1) * b[0], b[1] * flip), Vector3(cos(u0) * b[0], sin(u0) * b[0], b[1] * flip)]
				_quad(st, p, col, flip > 0)
		_won(st, r * .52, t * .9 * flip, Color(str(look.mark)), t * .8)

## ₩ 표시: 지그재그 네 획과 가로 두 줄
static func _won(st: SurfaceTool, s: float, z: float, col: Color, depth: float) -> void:
	var pts := [Vector2(-1, .8), Vector2(-.5, -.8), Vector2(0, .55), Vector2(.5, -.8), Vector2(1, .8)]
	for i in 4:
		var a: Vector2 = pts[i] * s
		var b: Vector2 = pts[i + 1] * s
		_bar_between(st, a, b, s * .13, z, depth, col)
	for y: float in [.22, -.12]:
		_bar_between(st, Vector2(-1.12, y) * s, Vector2(1.12, y) * s, s * .085, z, depth, col)

static func _bar_between(st: SurfaceTool, a: Vector2, b: Vector2, half: float, z: float, depth: float, col: Color) -> void:
	var d := (b - a).normalized()
	var basis := Basis(Vector3(d.x, d.y, 0), Vector3(-d.y, d.x, 0), Vector3(0, 0, 1))
	var mid := (a + b) * .5
	_box(st, Vector3(mid.x, mid.y, z), Vector3(a.distance_to(b) + half, half * 2.0, depth), col, basis)

static func _bill(st: SurfaceTool, look: Dictionary, at: Vector3, wave: float, marked: bool) -> void:
	var w := .34
	var h := .16
	var cols := 8
	var body := Color(str(look.body))
	var panel := Color(str(look.panel))
	for flip: float in [1.0, -1.0]:
		for layer in 2:
			var fx := 1.0 if layer == 0 else .86
			var fy := 1.0 if layer == 0 else .74
			var lift := (.0045 + layer * .0022) * flip
			for i in cols:
				var x0 := (float(i) / cols - .5) * w * fx
				var x1 := (float(i + 1) / cols - .5) * w * fx
				var z0 := wave * sin(x0 * 17.0)
				var z1 := wave * sin(x1 * 17.0)
				var y := h * fy * .5
				_quad(st, [at + Vector3(x0, -y, z0 + lift), at + Vector3(x1, -y, z1 + lift), at + Vector3(x1, y, z1 + lift), at + Vector3(x0, y, z0 + lift)],
					body if layer == 0 else panel, flip > 0)
		if marked:
			_won(st, .042, at.z + .008 * flip, Color(str(look.mark)), .004)
			for side: float in [-1.0, 1.0]:
				_box(st, at + Vector3(side * .112, 0, wave * sin(side * .112 * 17.0) + .0075 * flip), Vector3(.03, .06, .003), body)

static func _bar(st: SurfaceTool) -> void:
	# 위가 좁은 금괴
	var a := Vector3(.18, -.062, .078)
	var b := Vector3(.145, .062, .05)
	var top := Color("#fff0a0")
	var gold := Color("#ffc21f")
	var dark := Color("#d98c0c")
	_quad(st, [Vector3(-b.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, -b.z), Vector3(-b.x, b.y, -b.z)], top, true)
	_quad(st, [Vector3(-a.x, a.y, -a.z), Vector3(a.x, a.y, -a.z), Vector3(a.x, a.y, a.z), Vector3(-a.x, a.y, a.z)], dark, true)
	for flip: float in [1.0, -1.0]:
		_quad(st, [Vector3(-a.x * flip, a.y, a.z * flip), Vector3(a.x * flip, a.y, a.z * flip), Vector3(b.x * flip, b.y, b.z * flip), Vector3(-b.x * flip, b.y, b.z * flip)], gold, true)
		_quad(st, [Vector3(a.x * flip, a.y, a.z * flip), Vector3(a.x * flip, a.y, -a.z * flip), Vector3(b.x * flip, b.y, -b.z * flip), Vector3(b.x * flip, b.y, b.z * flip)], dark, true)
		_won(st, .042, .066 * flip, Color("#a86400"), .012)

static func _box(st: SurfaceTool, at: Vector3, size: Vector3, col: Color, basis := Basis.IDENTITY) -> void:
	var h := size * .5
	for axis in 3:
		for sign: float in [1.0, -1.0]:
			var u := Vector3.ZERO
			var v := Vector3.ZERO
			var n := Vector3.ZERO
			n[axis] = h[axis] * sign
			u[(axis + 1) % 3] = h[(axis + 1) % 3]
			v[(axis + 2) % 3] = h[(axis + 2) % 3]
			var p := [n - u - v, n + u - v, n + u + v, n - u + v]
			for k in 4:
				p[k] = at + basis * p[k]
			_quad(st, p, col, sign > 0)

static func _quad(st: SurfaceTool, p: Array, col: Color, front: bool) -> void:
	var order := [0, 2, 1, 0, 3, 2] if front else [0, 1, 2, 0, 2, 3]
	var normal: Vector3 = (p[1] - p[0]).cross(p[2] - p[0]).normalized() * (1.0 if front else -1.0)
	if normal.is_zero_approx():
		normal = (p[2] - p[0]).cross(p[3] - p[0]).normalized() * (1.0 if front else -1.0)
	for k: int in order:
		st.set_color(col.srgb_to_linear())
		st.set_normal(normal)
		st.add_vertex(p[k])

## 네 갈래 반짝이
static func star() -> ArrayMesh:
	if _star:
		return _star
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var a := TAU * i / 8.0
		var b := TAU * (i + 1) / 8.0
		var ra := .1 if i % 2 == 0 else .018
		var rb := .018 if i % 2 == 0 else .1
		for p: Vector3 in [Vector3.ZERO, Vector3(sin(a) * ra, cos(a) * ra, 0), Vector3(sin(b) * rb, cos(b) * rb, 0)]:
			st.add_vertex(p)
	_star = st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_color = Color("#fffbe0")
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_star.surface_set_material(0, mat)
	return _star
