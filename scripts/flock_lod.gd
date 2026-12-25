extends RefCounted

# A single vertex-coloured surface for distant pigeons. Silhouette, teal collar,
# slate flights and two wing bars follow the close-up pigeon2 rig. UV.x stores
# the feather extension weight, so folded wings can stretch during flight.
static var _skies := {}

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color, weight := Vector3.ZERO) -> void:
	var normal := (b-a).cross(c-a).normalized()
	st.set_normal(normal)
	st.set_color(color)
	st.set_uv(Vector2(weight.x,0))
	st.add_vertex(a)
	st.set_uv(Vector2(weight.y,0))
	st.add_vertex(b)
	st.set_uv(Vector2(weight.z,0))
	st.add_vertex(c)

static func _shape(st: SurfaceTool, rings: Array, colors: Array, n: int, offsets: Array = [], back: Array = []) -> void:
	for j in rings.size()-1:
		var bottom: Vector4 = rings[j]
		var top: Vector4 = rings[j+1]
		for k in n:
			var x := TAU*k/n
			var y := TAU*(k+1)/n
			var a := Vector3(bottom.z*cos(x),bottom.y,bottom.x+bottom.w*sin(x))
			var b := Vector3(bottom.z*cos(y),bottom.y,bottom.x+bottom.w*sin(y))
			var c := Vector3(top.z*cos(y),top.y,top.x+top.w*sin(y))
			var d := Vector3(top.z*cos(x),top.y,top.x+top.w*sin(x))
			if not offsets.is_empty():
				a.x += offsets[j]
				b.x += offsets[j]
				c.x += offsets[j+1]
				d.x += offsets[j+1]
			var col: Color = colors[j] if back.is_empty() or sin((x+y)*.5)<-.2 else back[j]
			if a!=b:
				_tri(st,a,c,b,col)
			if c!=d:
				_tri(st,a,d,c,col)

## 멀리 있는 새: 종마다 몸의 비율과 색만 다르고 자리(다리 .12 아래, 머리 .55 위)는 같다.
## body는 (z, y, 가로 절반, 세로 절반) 고리, tones는 고리 사이의 색.
const SHAPES := {
	"pigeon": {
		"body": [Vector4(.05,.12,0,0),Vector4(.035,.22,.205,.30),Vector4(.045,.43,.269,.40),Vector4(-.06,.58,.206,.295),
			Vector4(-.16,.63,.18,.177),Vector4(-.17,.708,.17,.16),Vector4(-.19,.875,.155,.15),Vector4(-.18,.959,.095,.10),Vector4(-.18,.991,0,0)],
		"tones": ["#546484","#90a7c4","#a8bed6","#687f9b","#62c8b2","#637fa6","#7994b1","#90a8c6"],
		"eye": Vector3(.114,.835,-.303), "iris": .029, "beak": Vector3(0,.731,-.468), "beak_w": .065, "beak_h": .10,
		"beak_tones": ["#ffad3f","#e67a25"], "cere": "#f6ecdb", "legs": ["#c55a4c","#d3645c","#eb7865"], "leg_z": -.02,
		"wing": ["#819abc","#9fbad2","#3b4e6c","#526986","#718bad"], "tail": "#435774", "tail_z": .534, "wide": 1.0, "hat": Vector3(0,.921,-.18),
	},
	"sparrow": {
		"body": [Vector4(.03,.12,0,0),Vector4(.01,.20,.225,.31),Vector4(.0,.40,.315,.43),Vector4(-.10,.56,.285,.35),
			Vector4(-.25,.64,.255,.245),Vector4(-.33,.735,.262,.243),Vector4(-.35,.88,.215,.205),Vector4(-.34,.965,.12,.125),Vector4(-.34,.997,0,0)],
		"tones": ["#e4c99c","#f0d7a8","#f2dcb0","#f3e0bb","#f6ead2","#c0692b","#a95620","#a95620"],
		"back": ["#d8b27c","#c48a4c","#b26a30","#a65f29","#b7682d","#b8642a","#a95620","#a95620"],
		"eye": Vector3(.172,.80,-.505), "iris": .031, "beak": Vector3(0,.70,-.636), "beak_w": .06, "beak_h": .085,
		"beak_tones": ["#4b4038","#352c27"], "cere": "", "legs": ["#b5715a","#c4836a","#d99a80"], "leg_z": -.12,
		"wing": ["#8a4a20","#9b5626","#4a2a16","#6b3a1a","#d9a466"], "tail": "#6a3c1e", "tail_z": .585, "wide": 1.13, "hat": Vector3(0,.925,-.34),
	},
	"crow": {
		"body": [Vector4(.04,.12,0,0),Vector4(.02,.22,.19,.31),Vector4(.02,.42,.262,.43),Vector4(-.11,.58,.225,.33),
			Vector4(-.27,.665,.19,.20),Vector4(-.34,.755,.195,.19),Vector4(-.37,.88,.17,.17),Vector4(-.36,.965,.10,.105),Vector4(-.36,.998,0,0)],
		"tones": ["#20232f","#2d3243","#363d52","#3d4761","#343b50","#3b4359","#2f3548","#2f3548"],
		"eye": Vector3(.133,.835,-.488), "iris": .030, "beak": Vector3(0,.70,-.67), "beak_w": .062, "beak_h": .125,
		"beak_tones": ["#565c6c","#3b404d"], "cere": "", "legs": ["#3a3c46","#454854","#555966"], "leg_z": -.12,
		"wing": ["#343b50","#414a64","#171a24","#232838","#2c3244"], "tail": "#1c202b", "tail_z": .565, "wide": 1.02, "hat": Vector3(0,.925,-.355),
	},
	"seagull": {
		"body": [Vector4(.03,.12,0,0),Vector4(.01,.22,.205,.32),Vector4(.01,.42,.285,.45),Vector4(-.11,.57,.24,.34),
			Vector4(-.27,.655,.205,.21),Vector4(-.34,.75,.205,.20),Vector4(-.365,.88,.178,.175),Vector4(-.355,.965,.10,.105),Vector4(-.355,.998,0,0)],
		"tones": ["#cdd5de","#e6ebf0","#f3f6f9","#f7f9fb","#f7f9fb","#fbfcfd","#f7f9fb","#f7f9fb"],
		"eye": Vector3(.142,.835,-.485), "iris": .029, "beak": Vector3(0,.712,-.645), "beak_w": .055, "beak_h": .105,
		"beak_tones": ["#ffbf3c","#f09a28"], "cere": "", "legs": ["#d98a35","#e59a40","#f3ad4e"], "leg_z": -.12,
		"wing": ["#a9b7c7","#bccad8","#20252f","#6c7a8b","#97a6b7"], "tail": "#eef2f6", "tail_z": .60, "wide": 1.06, "hat": Vector3(0,.93,-.35),
	},
}
static var _grounds := {}

static func ground(species := "pigeon", hat := false) -> ArrayMesh:
	var key := species + ("+" if hat else "")
	if _grounds.has(key):
		return _grounds[key]
	var look: Dictionary = SHAPES[species]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tones: Array = look.tones.map(func(hex: String) -> Color: return Color(hex))
	var back: Array = look.get("back",[]).map(func(hex: String) -> Color: return Color(hex))
	_shape(st,look.body,tones,8,[],back)
	var wide: float = look.wide
	var wing: Array = look.wing.map(func(hex: String) -> Color: return Color(hex))
	var legs: Array = look.legs.map(func(hex: String) -> Color: return Color(hex))
	var beak: Array = look.beak_tones.map(func(hex: String) -> Color: return Color(hex))
	var tail_z: float = look.tail_z
	for s in [-1,1]:
		# The far mesh keeps the protruding eyes and the beak of the close-up
		# rig even when the entire flock switches to the lightweight material.
		var eye: Vector3 = look.eye*Vector3(s,1,1)
		var side := Vector3(.74*s,0,.67)
		var normal := Vector3(.67*s,0,-.74)
		var iris := eye+normal*.026+Vector3(0,.009,-.005)
		for i in 7:
			var t := i*TAU/7
			var u := (i+1)*TAU/7
			var p := side*cos(t)+Vector3.UP*sin(t)
			var q := side*cos(u)+Vector3.UP*sin(u)
			_tri(st,eye+p*.064,eye+q*.064,eye+normal*.024,Color.WHITE)
			_tri(st,iris+p*look.iris,iris+q*look.iris,iris+normal*.009,Color("#191e28"))
		var tip: Vector3 = look.beak
		var root := tip.z+.155
		var cheek := Vector3(look.beak_w*s,tip.y+.014,root+.005)
		_tri(st,Vector3(0,tip.y+look.beak_h*.68,root-.005),tip,cheek,beak[0])
		_tri(st,Vector3(0,tip.y-look.beak_h*.34,root+.007),tip,cheek,beak[1])
		if not look.cere.is_empty():
			var cere := Color(look.cere)
			var brow := Vector3(0,.813,-.316)
			var ridge := Vector3(.026*s,.816,-.34)
			var edge := Vector3(.044*s,.774,-.328)
			var front := Vector3(0,.777,-.38)
			_tri(st,brow,ridge,front,cere)
			_tri(st,ridge,edge,front,cere)
			_tri(st,brow,edge,ridge,cere)
		var ankle := Vector3(.108*s*wide,0,look.leg_z)
		_tri(st,ankle,ankle+Vector3(.04,.22,0),ankle+Vector3(-.04,.22,0),legs[0])
		_tri(st,ankle,ankle+Vector3(0,.22,.032),ankle+Vector3(0,.22,-.039),legs[1])
		for toe in [-1,0,1]:
			_tri(st,ankle+Vector3(0,.043,.03),ankle+Vector3(.05*toe+.031,0,-.109),ankle+Vector3(.05*toe-.031,0,-.109),legs[2])
		_tri(st,Vector3(.17*s,.38,.19),Vector3(.145*s,.352,tail_z),Vector3(-.08*s,.39,.39),Color(look.tail))
		var a := Vector3(.154*s*wide,.562,-.145)
		var b := Vector3(.247*s*wide,.322,-.11)
		var c := Vector3(.289*s*wide,.428,.17)
		var d := Vector3(.225*s*wide,.543,.153)
		var e := Vector3(.164*s*wide,.361,.442)
		_tri(st,a,b,c,wing[0],Vector3(0,.25,.36))
		_tri(st,a,c,d,wing[1],Vector3(0,.36,.23))
		_tri(st,b,c,e,wing[2],Vector3(.25,.36,1))
		_tri(st,d,c,e,wing[3],Vector3(.23,.36,1))
		_tri(st,d,a,e,wing[4],Vector3(.23,0,1))
	if hat:
		_santa(st,look.hat,1.12 if species=="sparrow" else 1.,6)
	_grounds[key] = st.commit()
	return _grounds[key]

static func sky(hat := false) -> ArrayMesh:
	if _skies.has(hat):
		return _skies[hat]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [-1,1]:
		_tri(st,Vector3(0,0,-.29),Vector3(.84*s,.04,.12),Vector3(0,-.14,.20),Color("#253952"),Vector3(0,1,0))
	_tri(st,Vector3(-.14,-.06,.37),Vector3(0,0,-.40),Vector3(.14,-.06,.37),Color("#364b61"))
	if hat:
		_santa(st,Vector3(0,-.008,-.278),.63,4)
	_skies[hat] = st.commit()
	return _skies[hat]


# Add a soft contact footprint as another surface in the ground batch. Keep the
# cached input meshes intact so the perches and visitors can share their geometry.
static func contact_material(flock := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/ground_contact.gdshader")
	mat.set_shader_parameter("flock",flock)
	return mat

static func footprint() -> PlaneMesh:
	var plane := PlaneMesh.new()
	plane.size = Vector2(.80,1.02)
	return plane

static func grounded(source: Mesh, body: Material, contact: Material) -> ArrayMesh:
	var result := source.duplicate() as ArrayMesh
	for i in result.get_surface_count():
		result.surface_set_material(i,body)
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,footprint().get_mesh_arrays())
	result.surface_set_material(result.get_surface_count()-1,contact)
	return result

static func attach_contact(actor: Node3D, floor_height := .16) -> void:
	var disc := MeshInstance3D.new()
	disc.mesh = footprint()
	disc.material_override = contact_material()
	disc.material_override.set_shader_parameter("floor_height",floor_height+.011)
	disc.name = "GroundContact"
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	actor.add_child(disc)

# Share the same silhouette across batches. Negative UV.x identifies the trim in
# the textured flock; Wing weight stays zero so wings never pull the hat apart.
static func _santa(st: SurfaceTool, center: Vector3, size: float, sides: int) -> void:
	var snow := Color("#fff5df")
	var scarlet := Color("#e42431")
	var parts := [
		[[Vector4(0,-.03,0,0),Vector4(0,-.03,.18,.17),Vector4(.005,.05,.185,.175),
			Vector4(.02,.19,.118,.11),Vector4(.04,.265,.068,.066),Vector4(.04,.21,0,0)],
			[snow,snow,scarlet,scarlet,scarlet], [0.,0.,0.,-.034,-.115,-.215]],
		[[Vector4(.04,.126,0,0),Vector4(.04,.193,.066,.063),Vector4(.04,.258,0,0)],
			[snow,snow],[-.21,-.21,-.21]],
	]
	for part in parts:
		var rings: Array = []
		var offsets: Array = []
		for j in part[0].size():
			var ring: Vector4 = part[0][j] * size
			rings.append(ring+Vector4(center.z,center.y,0,0))
			offsets.append(center.x+size*part[2][j])
		_shape(st,rings,part[1],sides,offsets)

## 가까운 새의 산타 모자. UV.x가 -3이면 빨강, -4이면 흰 털로 칠한다(toon_factory의 셰이더).
static func hat_arrays(species: String) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_santa(st,SHAPES[species].hat+Vector3(0,-.001,-.03),1.12 if species=="sparrow" else 1.,9)
	var arrays := st.commit_to_arrays()
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for i in colors.size():
		uv[i] = Vector2(-3 if colors[i].g<.5 else -4,0)
	arrays[Mesh.ARRAY_TEX_UV] = uv
	return arrays
