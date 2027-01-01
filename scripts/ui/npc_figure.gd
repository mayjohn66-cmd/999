extends RefCounted
## 만화 컷에 서는 3D 이웃 (ADR-050). assets/models/npcs에 npc_<이름>_toon.glb나 npc_<이름>.glb가 있으면 그 사람을 세운다.
## 아직 납품되지 않은 이웃(순경 · 라이더)은 저마다의 물건을 대신 세운다. 파일이 들어오면 코드를 고치지 않아도 사람으로 바뀐다.

const Props = preload("res://scripts/ui/skill_props.gd")
const Gear = preload("res://scripts/gear_models.gd")
const TOON := preload("res://scripts/npc_toon.gdshader")
const LINE := preload("res://scripts/npc_toon_line.gdshader")
const DIR := "res://assets/models/npcs/npc_%s%s.glb"

var root := Node3D.new()
var person := false               # 사람 모델이 있다
var tall := 1.
var _player: AnimationPlayer
var _hello := ""
var _rest := ""
var _smile: Array = []            # [메시, 표정 번호]
var _t := 0.0

static func file(id: String) -> String:
	for tail: String in ["_toon",""]:
		if ResourceLoader.exists(DIR%[id,tail]):
			return DIR%[id,tail]
	return ""

func _init(id: String) -> void:
	root.name = "Npc"
	var path := file(id)
	if path=="":
		_stand_in(id)
		return
	person = true
	var body: Node3D = (load(path) as PackedScene).instantiate()
	root.add_child(body)
	var box := AABB()
	var art: Texture2D
	var skins := {}
	for mesh: MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
		box = mesh.get_aabb() if box.size==Vector3.ZERO else box.merge(mesh.get_aabb())
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var smile := mesh.find_blend_shape_by_name("Smile")
		if smile>=0:
			_smile = [mesh,smile]
		if not path.ends_with("_toon.glb"):
			continue
		if art==null:                          # 툰 모델은 겉면과 먹선이 그림 한 장을 나눠 쓴다
			var image := (mesh.get_active_material(0) as BaseMaterial3D).albedo_texture.get_image()
			if image.is_compressed():
				image.decompress()
			image.generate_mipmaps()
			art = ImageTexture.create_from_image(image)
		var line := String(mesh.name).ends_with("_Line")
		if not skins.has(line):
			skins[line] = ShaderMaterial.new()
			skins[line].shader = LINE if line else TOON
			skins[line].set_shader_parameter("art",art)
		mesh.material_override = skins[line]
	tall = box.end.y
	var players := body.find_children("*","AnimationPlayer",true,false)
	if players.is_empty():
		return
	_player = players[0]
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip in _player.get_animation_list():
		if "greet" in clip.to_lower():
			_hello = clip
		else:
			_rest = clip
	if _rest!="" and _hello!="":
		_player.set_blend_time(_rest,_hello,.20)
		_player.set_blend_time(_hello,_rest,.35)
	hello()

## 손을 흔들고, 쉬는 몸짓으로 돌아간다.
func hello() -> void:
	if _player and _hello!="":
		_player.play(_hello)
		if _rest!="":
			_player.queue(_rest)

func advance(delta: float) -> void:
	_t += delta
	if _player:
		_player.advance(delta)
		if not _smile.is_empty():            # 권하러 온 사람이니 늘 웃는 낯이다
			(_smile[0] as MeshInstance3D).set_blend_shape_value(_smile[1],1.)
	if person:
		return
	var thing: Node3D = root.get_child(0)
	thing.rotation = Vector3(.34+.05*sin(_t*2.1),thing.get_meta("turn")+.10*sin(_t*1.3),-.12+.06*sin(_t*1.7))
	thing.position.y = .03*sin(_t*2.6)

## 사람이 오기 전까지: 순경은 호루라기, 라이더는 살포기
func _stand_in(id: String) -> void:
	var thing := Node3D.new()
	thing.set_meta("turn",-.62 if id=="police" else .0)
	root.add_child(thing)
	if id=="police":
		thing.add_child(Props.node("whistle"))
		return
	var body := Gear.photo_model("auto_04_bread_turret")
	var box := AABB()
	for mesh: MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
		var to := Transform3D.IDENTITY
		var up: Node = mesh
		while up!=body:
			to = (up as Node3D).transform*to
			up = up.get_parent()
		box = to*mesh.get_aabb() if box.size==Vector3.ZERO else box.merge(to*mesh.get_aabb())
	var k := 1./box.get_longest_axis_size()
	body.transform = Transform3D(Basis.from_scale(Vector3.ONE*k),-box.get_center()*k)
	thing.add_child(body)
