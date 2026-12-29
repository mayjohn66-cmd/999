extends RefCounted
## juice-local 타이틀 광장(title_plaza) · bait_prep 전용 먹이 메쉬 헬퍼 — 공원 투척은 bait_visual.gd (SB-01/02 · ADR-029)

const MODELS := {
	"bread_white": preload("res://assets/models/baits/bread_white.glb"),
	"bread_salt": preload("res://assets/models/baits/bread_salt.glb"),
	"bread_baguette": preload("res://assets/models/baits/bread_baguette.glb"),
	"snack_shrimp": preload("res://assets/models/baits/snack_shrimp.glb"),
	"snack_chips": preload("res://assets/models/baits/snack_chips.glb"),
	"snack_popcorn": preload("res://assets/models/baits/snack_popcorn.glb"),
	"feed_kibble": preload("res://assets/models/baits/feed_kibble.glb"),
	"feed_cheese": preload("res://assets/models/baits/feed_cheese.glb"),
	"feed_tuna": preload("res://assets/models/baits/feed_tuna.glb"),
}
const BREADS := {
	"bread_white":"식빵", "bread_salt":"소금빵", "bread_baguette":"바게트",
	"bread_morning":"모닝빵", "bread_croissant":"크루아상", "bread_garlic":"마늘빵",
	"bread_soboro":"소보로", "bread_redbean":"단팥빵", "bread_twist":"꽈배기",
	"bread_castella":"카스테라", "bread_pizza":"피자빵", "bread_loaf":"통식빵"
}
const WIND := [.08, .11, .14]
const SWING := [.12, .15, .18]
const LOCK := [.24, .30, .36]
const ARC := [1.15, 1.45, 1.85]
const FLIGHT := [.28, .34, .40]
const SPREAD := [.45, .95, 1.55]
const PUNCH := [1.5, 2.2, 3.2]
const CRUMBS := [4, 8, 14]
# The centre piece resolves the throw.
const DROP_ORDER := [4,7,1,6,0,2,3,5,8]
# Long crusts are baked at their own proportions. Scale uniformly by length.
const LONG_LOAVES := {
	"bread_baguette": 57.5,
}

static func loaf_scale(id: String, bounds: Vector3) -> Vector3:
	var width := float([.39,.47,.565][bread_slots(id)-1])
	if LONG_LOAVES.has(id):
		width = float(LONG_LOAVES[id]) * .021
	return Vector3.ONE * (width / bounds.x)

const SLICE_COUNT := 9
const SLICE_MIDDLE := 4
const SLICE_SWING := .285
const SLICE_FIRST := .046
const SLICE_STEP := .022
const SLICE_HIT := SLICE_FIRST + SLICE_MIDDLE*SLICE_STEP
const SLICE_TAIL := SLICE_HIT + .12       # the sweep sound lasts until here

static var _mesh := {}
static var _mat: ShaderMaterial

static func apply(node: MeshInstance3D, id: String, piece := false) -> void:
	apply_part(node,id,"Bite" if piece else "Held")

static func handful(id: String) -> bool:
	return id.begins_with("bread_") or id == "feed_kibble"

static func bread_slots(id: String) -> int:
	if id in ["bread_salt","bread_soboro","bread_redbean","bread_twist"]:
		return 2
	if id in ["bread_baguette","bread_castella","bread_pizza","bread_loaf"]:
		return 3
	return 1

static func portion_part(slots: int, portion: int) -> String:
	return ["Third","Mid","Chunk"][portion] if slots==3 else ["Left","Right"][portion]

static func prep_duration(id: String, portion := 0) -> float:
	if portion>0:
		return 1.65
	if id in BREADS:
		return [2.1,2.1,2.2][bread_slots(id)-1]
	if id == "snack_shrimp":
		return 1.34
	if id == "feed_kibble":
		return 1.24
	if id == "feed_tuna":
		return .72
	return 0.0

# Use each model's local cuts and preserve its UV crust and interior materials.
static func part_mesh(id: String, part: String) -> Mesh:
	if not _mesh.has(id):
		var scene: PackedScene = MODELS.get(id)
		if not scene and id in BREADS:
			scene = load("res://assets/models/baits/%s.glb" % id)
		var model := scene.instantiate()
		_mesh[id] = {}
		for child in model.get_children():
			if child is MeshInstance3D:
				# A copy: bait_visual.gd shares the imported mesh, so leave the imported materials alone.
				var mesh: Mesh = child.mesh.duplicate()
				for i in mesh.get_surface_count():
					var source := mesh.surface_get_material(i) as BaseMaterial3D
					if source and not (mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR):
						var matte := source.duplicate() as BaseMaterial3D
						matte.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
						matte.cull_mode = BaseMaterial3D.CULL_DISABLED
						mesh.surface_set_material(i,matte)
				_mesh[id][child.name] = mesh
		model.free()
		if id in LONG_LOAVES:
			# All portions share continuous crust UVs and the original cut interior.
			var crust := ShaderMaterial.new()
			crust.shader = preload("res://scripts/baguette_crust.gdshader")
			var long_model := (load("res://assets/models/baits/long/%s.scn" % id) as PackedScene).instantiate()
			var baked: Image = long_model.get_node("Held").mesh.get_meta("crust")
			crust.set_shader_parameter("skin",ImageTexture.create_from_image(baked))
			for section: MeshInstance3D in long_model.get_children():
				var key := str(section.name)
				var original: Mesh = _mesh[id][key]
				for i in section.mesh.get_surface_count():
					section.mesh.surface_set_material(i,crust if i==0 else original.surface_get_material(i))
				_mesh[id][key] = section.mesh
			long_model.free()
	return _mesh[id][part]

# Cut pieces are authored in the parent portion's coordinates and reuse
# its texture atlas. Cache all cuts for one bread on first use.
static func tear_mesh(id: String, part: String, index: int) -> Mesh:
	var source := part_mesh(id,part)
	var key := part+str(index)
	if not _mesh[id].has(key):
		var scene := load("res://assets/models/baits/tears/%s.scn" % id) as PackedScene
		var model := scene.instantiate()
		var interior := StandardMaterial3D.new()
		interior.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		interior.cull_mode = BaseMaterial3D.CULL_DISABLED
		interior.albedo_color = Color("f3d59f")
		for child: MeshInstance3D in model.get_children():
			var mesh := child.mesh
			for surface in mesh.get_surface_count():
				mesh.surface_set_material(surface,source.surface_get_material(surface) if surface<source.get_surface_count() else interior)
			_mesh[id][child.name] = mesh
		model.free()
	return _mesh[id][key]

static func apply_crumb(node: MeshInstance3D, id: String, index: int) -> float:
	apply_part(node,id,"Crumb%d" % (1+index%3))
	var size := .036-.006*(index%3)
	var bounds := node.mesh.get_aabb().size
	var factor := size/maxf(.001,bounds[bounds.max_axis_index()])
	node.scale = Vector3.ONE*factor
	return factor

static func apply_part(node: MeshInstance3D, id: String, part: String) -> void:
	if not _mat:
		_mat = ShaderMaterial.new()
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
void vertex() {
	if (OUTPUT_IS_SRGB) COLOR.rgb = pow(COLOR.rgb,vec3(1./2.2));
}
void fragment() { ALBEDO = COLOR.rgb; }
"""
		_mat.shader = shader
	node.mesh = part_mesh(id,part)
	# bait_visual.gd sets per-surface overrides on the same hand and bag nodes. They outlive a
	# mesh change, so a soboro picked up after the chips wore the can's texture.
	for i in node.mesh.get_surface_count():
		node.set_surface_override_material(i,null)
	node.material_override = _mat if node.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR else null
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
