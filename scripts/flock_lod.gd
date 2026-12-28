extends RefCounted
## 비둘기 떼의 모델. 가까운 새와 먼 새는 면 수만 다른 같은 새다: 원래 모델에서 면을 줄인 것이라 멀어져도
## 윤곽, 색, 그림이 그대로다(tools/build_flock_lod.py). 품종마다 제 모델이 있고, 아직 없는 종은 길비둘기를 그 색으로 칠한다(ToonFactory.PLUMAGE).
## 발밑 그림자와 산타 모자도 여기서 만든다.

const LEVELS := 5                 # 0 원래 모델, 1~4 멀수록 면이 적다
const FAR := 3                    # 외곽선이 화소보다 가늘어지는 거리에서 쓴다. 여기부터는 외곽선도 없다
const SPECK := 4                  # 키가 16화소도 안 되는 새 (먼 지붕, 하늘)

## 무리(MultiMesh) 하나에 넣을 비둘기. 새마다 COLOR에 dress()를 적어 색을 정한다.
## contact를 주면 발밑 그림자를 면 하나로 더해 같은 자리에 그린다.
static func bird(level: int, hat := false, contact: Material = null, tier := 0) -> ArrayMesh:
	var breed := ToonFactory.breed(tier)
	var data := ToonFactory.flock_mesh(breed if breed else "pigeon",hat,level)
	var mesh := data.mesh.duplicate() as ArrayMesh
	var line := ToonFactory.BIRD_LINE if level<FAR else 0.
	if breed:
		mesh.surface_set_material(0,ToonFactory.breed_material(tier,line,-1. if level>0 else -.5))
	else:
		mesh.surface_set_material(0,ToonFactory.create_pigeon_flap_material(data.albedo_tex,line,-1. if level>0 else 0.))
	if contact:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,footprint().get_mesh_arrays())
		mesh.surface_set_material(1,contact)
	return mesh

## 새 한 마리의 COLOR: [색 번호, 밝기, 씨앗, 고개를 돌린 정도(.5 정면)]
static func dress(tier: int, seed_value: float, look := .5, shade := 1.) -> Color:
	return Color(tier,shade*(.92+.08*seed_value),seed_value,look)

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	st.set_normal((b-a).cross(c-a).normalized())
	st.set_color(color)
	st.set_uv(Vector2.ZERO)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

static func _shape(st: SurfaceTool, rings: Array, colors: Array, n: int, offsets: Array) -> void:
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
			a.x += offsets[j]
			b.x += offsets[j]
			c.x += offsets[j+1]
			d.x += offsets[j+1]
			if a!=b:
				_tri(st,a,c,b,colors[j])
			if c!=d:
				_tri(st,a,d,c,colors[j])

# The soft footprint under a bird. A flock draws it as another surface of the same instance.
static func contact_material(flock := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/ground_contact.gdshader")
	mat.set_shader_parameter("flock",flock)
	return mat

static func footprint() -> PlaneMesh:
	var plane := PlaneMesh.new()
	plane.size = Vector2(.80,1.02)
	return plane

static func attach_contact(actor: Node3D, floor_height := .16) -> void:
	var disc := MeshInstance3D.new()
	disc.mesh = footprint()
	disc.material_override = contact_material()
	disc.material_override.set_shader_parameter("floor_height",floor_height+.011)
	disc.name = "GroundContact"
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	actor.add_child(disc)

# Share the same silhouette across batches. Negative UV.x identifies the trim in
# the textured flock.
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

const HAT_AT := Vector3(0,.92,-.21)     # 산타 모자가 얹히는 자리

## 비둘기의 산타 모자. UV.x가 -3이면 빨강, -4이면 흰 털로 칠한다(toon_factory의 셰이더).
static func hat_arrays(sides: int, at := HAT_AT, size := 1.) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_santa(st,at,size,sides)
	var arrays := st.commit_to_arrays()
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for i in colors.size():
		uv[i] = Vector2(-3 if colors[i].g<.5 else -4,0)
	arrays[Mesh.ARRAY_TEX_UV] = uv
	return arrays
