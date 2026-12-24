extends Node3D
## ADR-040: 인간 NPC는 assets/portraits/npc_<id>_<표정>.png 를 오려 붙인 2.5D 종이 입간판이다.
## 그림이 아직 없는 인물(police · mayor)은 자리를 비워 두고, 파일이 들어오면 코드 수정 없이 나타난다.
## MODELS에 있는 인물은 입간판 대신 3D 모델로 선다(THREAD-032 시험 배치).

# 표정: 평소 / 먹이를 던졌을 때
const CAST := {
	"baker": ["neutral", "smug"], "rider": ["neutral", "wink"],
	"police": ["neutral", "surprised"], "mayor": ["neutral", "surprised"],
}
# 광장 가장자리: 비둘기 무리(가운데)와 벤치 앞 유일 동물 자리를 피한다.
const SPOTS := {
	"baker": Vector3(-6.0, .16, 1.8), "rider": Vector3(8.4, .42, -1.4),
	"police": Vector3(-8.6, .16, -7.5), "mayor": Vector3(8.4, .16, -7.5),
}
# 줄을 지우면 다시 입간판으로 선다.
const MODELS := {
	"baker": {"path": "res://assets/models/npcs/npc_baker_toon.glb", "at": Vector3(-5.9, .16, 3.5)},
}
const MODEL_SCALE := 1.85   # 선 사람의 눈이 벤치에 앉은 플레이어의 눈높이(2.85m)에 온다
const EVENING := Color("#ffb795")   # 노을 때 광장 소품과 같은 빛
const HEIGHT := 2.5
const FOOT := .30
const CHEER := 1.6

static var _shader: Shader
var _boards := {}      # id -> {pivot, mat, faces, phase, cheer}
var _actors := {}      # id -> {player, mats}
var _hello := 0.0
var _time := 0.0

## 초상화는 대화창용이라 밉맵이 없다. 멀리 선 입간판이 자글거리지 않게 여기서 만들어 쓴다.
static func portrait(id: String, face: String) -> Texture2D:
	var path := "res://assets/portraits/npc_%s_%s.png" % [id, face]
	if not ResourceLoader.exists(path):
		return null
	var image: Image = (load(path) as Texture2D).get_image()
	if image.is_compressed():
		image.decompress()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _ready() -> void:
	name = "NpcStandees"
	for id: String in CAST:
		if MODELS.has(id) and ResourceLoader.exists(MODELS[id].path):
			_build_model(id)
		elif ResourceLoader.exists("res://assets/portraits/npc_%s_%s.png" % [id, CAST[id][0]]):
			_build(id)
	GameState.bait_throw_resolved.connect(func(_bait, _events): cheer())
	GameState.phase_changed.connect(func(_p): _show_for_phase())
	GameState.title_dismissed.connect(_show_for_phase)
	_show_for_phase()

## 타이틀 화면은 기존 구도를 그대로 둔다.
func _show_for_phase() -> void:
	visible = not GameState.title_active and GameState.phase in [GameState.Phase.PARK_DAY, GameState.Phase.PHONE_MARKET]
	set_process(visible)
	for actor: Dictionary in _actors.values():
		actor.player.active = visible
		for mat: ShaderMaterial in actor.mats:
			mat.set_shader_parameter("tint", EVENING if GameState.phase == GameState.Phase.PHONE_MARKET else Color.WHITE)
	_hello = .9 if visible and GameState.phase == GameState.Phase.PARK_DAY else 0.0

func ids() -> Array:
	return _boards.keys() + _actors.keys()

func _build_model(id: String) -> void:
	var root := Node3D.new()
	root.name = id
	root.position = MODELS[id].at
	root.rotation.y = atan2(-root.position.x * .6, 11.75 - root.position.z)   # 벤치와 광장 가운데 사이를 본다
	add_child(root)
	var body: Node3D = load(MODELS[id].path).instantiate()
	body.scale = Vector3.ONE * MODEL_SCALE
	root.add_child(body)
	var mats: Array[ShaderMaterial] = []
	for shader: Shader in [preload("res://scripts/npc_toon.gdshader"), preload("res://scripts/npc_toon_line.gdshader")]:
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mats.append(mat)
	var art: Texture2D
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if art == null:
			var image: Image = (mesh.get_active_material(0) as BaseMaterial3D).albedo_texture.get_image()
			image.generate_mipmaps()
			art = ImageTexture.create_from_image(image)
		mesh.material_override = mats[1 if mesh.name.ends_with("_Line") else 0]
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mat in mats:
		mat.set_shader_parameter("art", art)
	preload("res://scripts/home_prop.gd").shadow(root, Vector3.ZERO, Vector2(1.15, .85))
	var player: AnimationPlayer = body.get_node("AnimationPlayer")
	player.set_blend_time("Idle", "Greet", .25)
	player.set_blend_time("Greet", "Idle", .35)
	player.play("Idle")
	_actors[id] = {"player": player, "mats": mats}

## 손을 흔들고 다시 쉬는 동작으로 돌아간다. 인사하는 중이면 그대로 둔다.
func greet() -> void:
	for actor: Dictionary in _actors.values():
		var player: AnimationPlayer = actor.player
		if player.current_animation != "Greet":
			player.play("Greet")
			player.queue("Idle")

func _build(id: String) -> void:
	if _shader == null:
		_shader = Shader.new()
		# 흰 재단 여백 + 가는 먹선. 알파는 잘라내기만 해서 정렬 문제가 없다.
		_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://scripts/true_color.gdshaderinc"
uniform sampler2D art : source_color, filter_linear_mipmap, repeat_disable;
float near(vec2 uv, float r) {
	float a = 0.0;
	for (int i = 0; i < 16; i++) {
		float t = float(i) * 0.3926991;
		vec2 at = uv + vec2(cos(t), sin(t)) * r;
		a = max(a, texture(art, at).a * step(0.0, at.y));
	}
	return a;
}
void fragment() {
	vec2 uv = (UV - vec2(0.5, 1.0)) * 1.06 + vec2(0.5, 1.0);
	vec4 c = texture(art, uv);
	c.a *= step(0.0, uv.y);
	float white = near(uv, 0.020);
	float ink = near(uv, 0.028);
	if (max(ink, c.a) < 0.5) discard;
	vec3 paper = mix(vec3(0.02, 0.02, 0.03), vec3(0.90, 0.88, 0.82), smoothstep(0.3, 0.7, white));
	vec3 col = mix(paper, c.rgb, c.a);
	ALBEDO = true_color(FRONT_FACING ? col : vec3(0.55, 0.38, 0.22));
}
"""
	var root := Node3D.new()
	root.name = id
	root.position = SPOTS[id]
	add_child(root)
	root.rotation.y = atan2(-root.position.x * .75, 11.75 - root.position.z)   # 벤치에 앉은 플레이어 쪽
	var pivot := Node3D.new()
	root.add_child(pivot)
	var faces := {}
	for face: String in CAST[id]:
		var art := portrait(id, face)
		if art:
			faces[face] = art
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("art", faces[CAST[id][0]])
	var board := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(HEIGHT, HEIGHT)
	board.mesh = quad
	board.material_override = mat
	board.position.y = FOOT + HEIGHT * .5
	board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(board)
	# 골판지 받침: 앞뒤 십자 다리
	var card_shader := Shader.new()
	card_shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "res://scripts/true_color.gdshaderinc"
void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	ALBEDO = true_color(vec3(0.79, 0.60, 0.38) * (n.y > 0.6 ? 1.08 : (abs(n.x) > abs(n.z) ? 0.74 : 0.92)));
}
"""
	var card := ShaderMaterial.new()
	card.shader = card_shader
	for part in [[Vector3(1.5, FOOT, .07), Vector3(0, FOOT * .5, -.02)], [Vector3(.07, FOOT * .8, .8), Vector3(-.45, FOOT * .4, 0)], [Vector3(.07, FOOT * .8, .8), Vector3(.45, FOOT * .4, 0)]]:
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[0]
		m.mesh = box
		m.material_override = card
		m.position = part[1]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(m)
	preload("res://scripts/home_prop.gd").shadow(root, Vector3.ZERO, Vector2(2.0, 1.1))
	_boards[id] = {"pivot": pivot, "mat": mat, "faces": faces, "phase": _boards.size() * 2.1, "cheer": 0.0}

## 먹이를 던지면 톡톡 튀며 표정을 바꾼다. 3D 모델은 손을 흔든다.
func cheer() -> void:
	greet()
	for id in _boards:
		_boards[id].cheer = CHEER + .12 * float(_boards[id].phase)
		_face(id, CAST[id][1])

func _face(id: String, face: String) -> void:
	var b: Dictionary = _boards[id]
	if b.faces.has(face):
		b.mat.set_shader_parameter("art", b.faces[face])

func _process(delta: float) -> void:
	_time += delta
	if _hello > 0.0:
		_hello -= delta
		if _hello <= 0.0:
			greet()
	for id in _boards:
		var b: Dictionary = _boards[id]
		var pivot: Node3D = b.pivot
		var t: float = _time + b.phase
		pivot.rotation.z = sin(t * 1.5) * .022
		pivot.position.y = 0.0
		if b.cheer <= 0.0:
			continue
		b.cheer = maxf(0.0, b.cheer - delta)
		var k: float = minf(1.0, b.cheer)
		var hop := absf(sin(t * 9.0))
		pivot.position.y = hop * .16 * k
		pivot.rotation.z += sin(t * 9.0) * .05 * k
		if b.cheer == 0.0:
			_face(id, CAST[id][0])
