extends Node3D
## 광장의 하늘과 색.
##  날씨   비둘기가 모일수록 흐린 평일 오후가 조금씩 갠다 (GameState.pigeons)
##  피버   휘파람을 불면 .35초 만에 온 세상이 팝아트로 물들고 구청 너머로 큰 무지개가 뜬다. 끝나면 .8초에 걸쳐 돌아온다
##  교향곡 "장기전 교향곡"을 골랐으면 피버 때 무지개가 두 겹으로 뜨고 음표가 훨씬 많이 피어오른다
##  금빛   "잔향 빵가루 오오라"를 골라 꽂힌 바게트가 빛나는 동안 하늘과 땅에 금빛이 돈다 (gold)
##  축제   10억 마리 뒤에는 맑은 하늘에 무지개가 늘 떠 있다
##  그늘   엔딩에서 비둘기 떼가 하늘을 덮는 동안 온 세상이 어두워진다 (gloom)
## 바닥과 건물은 빛을 받지 않으므로 채도와 대비는 화면 보정으로, 밝기는 칠 색(tint)으로 바꾼다.

const FEVER_IN := .35
const FEVER_OUT := .80
const SETTLE := 4.5                # 피버가 이어지면 이만큼 뒤부터 눈이 쉬도록 조금 옅어진다
const CALM := .68
const FEVER_SATURATION := 1.35
const FEVER_CONTRAST := 1.12
const GRADUAL := 1.1               # 날씨가 바뀌는 빠르기 (1초에 이만큼 다가간다)

enum {TOP, HORIZON, LAND, LIT, SHADE, TINT, AMBIENT_COLOR, SUN_COLOR}
enum {COVER, SATURATION, SUN, AMBIENT, BRIGHT, GLOW}
## 날씨가 가장 또렷한 마릿수: 표의 구간(0~5천 · 5천~50만 · 50만~1억)의 가운데
const DAYS := [
	{"at":600.,"name":"흐림",
		"color":["#8297ad","#abbccc","#a6b4b1","#a3b5c8","#8598ae","#e9eef4","#e9eff8","#eaeff6"],
		"value":[1.04,.68,.85,.88,.97,.0]},
	{"at":50000.,"name":"구름 사이로 갬",
		"color":["#62acdd","#cfe6f3","#b8d9c6","#e9f0f6","#b7c8d8","#f7fafc","#f5f4ee","#f9f3e6"],
		"value":[.50,.85,1.0,.80,1.,.35]},
	{"at":7000000.,"name":"맑음",
		"color":["#48a9e6","#d8f3ff","#b7e4c7","#ffffff","#bad7ec","#ffffff","#fff6e8","#fff5df"],
		"value":[.15,1.02,1.12,.76,1.,1.]},
	{"at":1000000000.,"name":"아주 맑음",
		"color":["#43acee","#def5ff","#b7e8c9","#ffffff","#bedaef","#ffffff","#fff6e8","#fff5df"],
		"value":[.12,1.08,1.16,.76,1.,1.]}]
const PARTY := {"name":"축제",
	"color":["#40b0f5","#e6f7ff","#b9ecc9","#ffffff","#c6e0f4","#ffffff","#fff8ec","#fff3d8"],
	"value":[.14,1.18,1.22,.78,1.01,1.]}
const FEVER := {"color":["#3fbcff","#ffd9ee","#c9f3d6","#ffffff","#ffc4e3","#ffffff","#fff4f4","#fff0d8"],"cover":.22}

const DUSK := Color("#4a5470")     # 새떼에 가린 하늘빛
const GOLDEN := {"horizon":Color("#ffdf86"),"top":Color("#7fc3e6"),"tint":Color("#ffeabb"),"sun":Color("#ffd27a")}
const GOLD_IN := .7
const GOLD_OUT := 1.4
const SECOND := 1.27               # 교향곡의 바깥 무지개: 크기와 진하기
const SECOND_PALE := .55

const FAIR := .30                  # 구름이 이보다 적으면 흐린 날에만 보이는 면은 그리지 않는다 (tools/build_clouds.py)
const CLOUDY := 2.1                # 구름을 펼치는 넓이. 이 밖은 지평선에 묻혀 흐려진다

const FEET := 33.                  # 무지개 바깥 반지름 (m)
const WIDE := 5.6
const HEART := Vector3(0,-3.5,-40) # 무지개 원의 한가운데. 구청 바로 뒤라 다가가도 지붕 위로 보인다
const RAINBOW_ALWAYS := .74        # 축제 뒤 늘 떠 있는 무지개의 진하기

var environment := Environment.new()
var sun := DirectionalLight3D.new()
var fx: Node3D
var confetti: Node3D
var eye: Camera3D
var props: Node3D                  # 광장의 칠을 맡은 ParkProps
var clear := true                  # 타이틀: 저장과 상관없이 맑은 날
var party := 0.0                   # 0 여느 날 … 1 항복한 뒤의 축제
var gloom := 0.0                   # 새떼가 하늘을 덮은 그늘
var still := false                 # 엔딩: 남은 피버의 색을 거둔다
var fever := 0.0                   # 지금 피버의 진하기 0~1
var gold := 0.0                    # 황금빛 오오라의 진하기 0~1
var _raw := 0.0
var _since := 0.0
var _on := false
var _count := 0.0                  # 지금 하늘이 보여 주는 마릿수 (상용로그)
var _paint := ShaderMaterial.new()
var _clouds := ShaderMaterial.new()
var _rainbow := MeshInstance3D.new()
var _band := ShaderMaterial.new()
var _outer := MeshInstance3D.new() # 교향곡의 둘째 무지개
var _outer_band := ShaderMaterial.new()
var _dots := ColorRect.new()
var _dot_paint := ShaderMaterial.new()
var _shown := []
var _note_wait := 0.0
var _mote_wait := 0.0

func _init() -> void:
	name = "Sky"
	_paint.shader = preload("res://scripts/plaza_sky.gdshader")
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.sky.sky_material = _paint
	# 하늘빛은 동물에 비치는 옅은 반사에만 쓴다. 날씨가 바뀌는 동안 한꺼번에 굽지 않게 작게 나눠 굽는다.
	environment.sky.radiance_size = Sky.RADIANCE_SIZE_32
	environment.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.adjustment_enabled = true

func _ready() -> void:
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	# 바닥과 건물은 빛을 받지 않고(그늘은 색에 굽거나 soft_shadow로 깐다) 햇빛은 동물과 동전만 비춘다.
	# 그림자를 켜면 같은 동물을 여러 번 더 그리고 밝은 털이 하얗게 날아가므로 켜지 않는다.
	sun.rotation_degrees = Vector3(-42,-28,0)
	add_child(sun)
	_paint.set_shader_parameter("sun",sun.basis.z)
	_paint.set_shader_parameter("depth",Color("#6ba368"))
	_spread_clouds()
	for row: Array in [[_rainbow,_band],[_outer,_outer_band]]:
		row[1].shader = preload("res://scripts/rainbow.gdshader")
		row[1].render_priority = -20
		row[0].material_override = row[1]
		row[0].position = HEART
		row[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		row[0].hide()
		add_child(row[0])
	_rainbow.mesh = _arch()
	_outer.mesh = _rainbow.mesh
	var layer := CanvasLayer.new()       # 화면 글씨와 단추 뒤에 깔린다
	layer.layer = 0
	add_child(layer)
	_dot_paint.shader = preload("res://scripts/halftone.gdshader")
	_dots.material = _dot_paint
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dots.resized.connect(func() -> void: _dot_paint.set_shader_parameter("shape",_dots.size))
	_dots.hide()
	layer.add_child(_dots)
	GameState.fever_changed.connect(_on_fever)
	snap()

## 머리 위의 구름. 사방으로 이어지는 조각 하나를 여러 장 깔고, clouds.gdshader가 하늘에 펼쳐 천천히 흘려보낸다.
func _spread_clouds() -> void:
	_clouds.shader = preload("res://scripts/clouds.gdshader")
	_clouds.render_priority = -21                                  # 무지개보다 뒤
	var spots := PackedVector3Array()
	for x in range(-3,4):
		for z in range(-3,4):                                      # 흐르는 동안 한 칸까지 밀린다
			if Vector2(maxi(0,absi(x)-1),maxi(0,absi(z)-1)).length()<CLOUDY:
				spots.append(Vector3(x,0,z))
	var sheet: Node = preload("res://assets/models/park/sky_clouds.glb").instantiate()
	for part: MeshInstance3D in sheet.find_children("*","MeshInstance3D",true,false):
		var tiles := MultiMesh.new()
		tiles.transform_format = MultiMesh.TRANSFORM_3D
		tiles.mesh = part.mesh
		tiles.instance_count = spots.size()
		for i in spots.size():
			tiles.set_instance_transform(i,Transform3D(Basis(),spots[i]))
		var layer := MultiMeshInstance3D.new()
		layer.name = part.name
		layer.multimesh = tiles
		layer.material_override = _clouds
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layer.custom_aabb = AABB(Vector3.ONE*-300.,Vector3.ONE*600.)      # 어디를 보아도 머리 위에 있다
		add_child(layer)
	sheet.free()

## 반원 띠. 발 쪽은 먼 산과 건물 뒤로 숨는다.
static func _arch() -> ArrayMesh:
	const STEPS := 72
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var faces := PackedInt32Array()
	for i in STEPS+1:
		var u := i/float(STEPS)
		var a := PI*(1.-u)
		for k in 2:
			var r := FEET-WIDE*(1-k)
			points.append(Vector3(cos(a)*r,sin(a)*r,0))
			uvs.append(Vector2(u,k))
		if i<STEPS:
			faces.append_array([i*2,i*2+1,i*2+2,i*2+1,i*2+3,i*2+2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

static func _scale(total: float) -> float:
	return log(maxf(total,1.))/log(10.)

func _target() -> float:
	return _scale(DAYS[2].at if clear else float(GameState.pigeons))

## 기다리지 않고 지금 마릿수의 날씨로 (시작할 때 · 저장을 불러왔을 때)
func snap() -> void:
	_count = _target()
	party = 1. if GameState.ending_seen and not clear else 0.
	fever = 0.
	gold = 0.
	_raw = 0.
	_on = false
	_apply()

func _on_fever(mult: float, seconds: float) -> void:
	if mult<=1. or seconds<=0.:
		return
	_since = 0.
	if not _on:
		_on = true
		_raw = 1.-pow(1.-fever,1./3.)      # 돌아오던 중에 다시 불어도 색이 튀지 않게 이어서 오른다
	_note_wait = 0.

func advance(delta: float) -> void:
	_count = lerpf(_count,_target(),1.-exp(-delta*GRADUAL)) if absf(_count-_target())>.002 else _target()
	party = move_toward(party,1. if GameState.ending_seen and not clear else party,delta/2.)
	var now := GameState.fever_left>0. and not GameState.title_active and not still
	if now!=_on:
		_on = now
		_raw = 1.-pow(1.-fever,1./3.) if now else fever
	_since += delta
	_raw = move_toward(_raw,1. if _on else 0.,delta/(FEVER_IN if _on else FEVER_OUT))
	var level := lerpf(1.,CALM,smoothstep(SETTLE,SETTLE+2.5,_since))
	fever = (1.-pow(1.-_raw,3.))*level if _on else smoothstep(0.,1.,_raw)
	if _on:
		_sprinkle(delta,level)
	var lit := GameState.aura_left>0. and not GameState.title_active and not still
	gold = move_toward(gold,1. if lit else 0.,delta/(GOLD_IN if lit else GOLD_OUT))
	if lit:
		_glitter(delta)
	_apply()

## 휘파람을 부는 순간 앞쪽에서 색종이가 터진다.
func celebrate(from: Vector3, forward: Vector3) -> void:
	if confetti:
		confetti.burst(from+forward*6.+Vector3.UP*.4,6.,5.)

## 피버 동안 눈앞 가장자리에서 음표가 피어오른다.
func _sprinkle(delta: float, level: float) -> void:
	_note_wait -= delta
	if _note_wait>0. or fx==null or eye==null:
		return
	_note_wait = .22/maxf(level,.3)*(1. if level>.9 else 1.8)
	if GameState.has_mod("mod_whistle_symphony"):
		_note_wait = .10
	var side := -1. if randf()<.5 else 1.
	var far := randf_range(3.2,6.5)
	var at := eye.global_position-eye.global_basis.z*far+eye.global_basis.x*side*far*randf_range(.42,.86)+Vector3.UP*far*randf_range(-.28,.10)
	at.y = maxf(at.y,.35)
	fx.spawn(randi()%2,at,Vector3(-side*randf_range(0.,.3),randf_range(.6,1.1),0),randf_range(1.2,1.8),.045*far+.05,
		Color(fx.NOTE_COLORS[randi()%fx.NOTE_COLORS.size()]),{"drag":.4,"sway":.5})

## 금빛이 도는 동안 눈앞에서 빛 알갱이가 천천히 떠오른다.
func _glitter(delta: float) -> void:
	_mote_wait -= delta
	if _mote_wait>0. or fx==null or eye==null:
		return
	_mote_wait = .11
	var far := randf_range(2.4,7.)
	var at := eye.global_position-eye.global_basis.z*far+eye.global_basis.x*far*randf_range(-.85,.85)
	at.y = randf_range(.1,1.5)
	fx.spawn(fx.STAR,at,Vector3(0,randf_range(.35,.8),0),randf_range(1.2,1.9),.012*far+randf_range(.03,.07),Color("#ffdf6a") if randf()<.7 else Color("#fff6d2"),{"drag":.3,"sway":.4,"spin":1.5})

static func _mix(a: Array, b: Array, u: float) -> Array:
	var out := []
	for i in a.size():
		out.append((a[i] as Color).lerp(b[i],u) if a[i] is Color else lerpf(a[i],b[i],u))
	return out

static func _colors(row: Dictionary) -> Array:
	return row.color.map(func(c: String) -> Color: return Color(c))

## 지금 마릿수의 날씨: [색 8가지, 값 6가지]
static func weather(count_log: float) -> Array:
	var k := 0
	while k<DAYS.size()-2 and count_log>_scale(DAYS[k+1].at):
		k += 1
	var u := smoothstep(0.,1.,inverse_lerp(_scale(DAYS[k].at),_scale(DAYS[k+1].at),count_log))
	return [_mix(_colors(DAYS[k]),_colors(DAYS[k+1]),u),_mix(DAYS[k].value,DAYS[k+1].value,u)]

func _apply() -> void:
	var symphony := GameState.has_mod("mod_whistle_symphony")
	var state := [_count,party,gloom,fever,gold,symphony]
	if state==_shown:
		return
	_shown = state
	var now := weather(_count)
	var c: Array = _mix(now[0],_colors(PARTY),party)
	var v: Array = _mix(now[1],PARTY.value,party)
	c = _mix(c,_colors(FEVER),fever)
	v[COVER] = lerpf(v[COVER],FEVER.cover,fever)
	if gold>0.:
		for row: Array in [[HORIZON,"horizon",.80],[TOP,"top",.35],[TINT,"tint",.85],[SUN_COLOR,"sun",.80]]:
			c[row[0]] = (c[row[0]] as Color).lerp(GOLDEN[row[1]],row[2]*gold)
	for row: Array in [[_paint,"top",TOP],[_paint,"horizon",HORIZON],[_paint,"land",LAND],[_clouds,"lit",LIT],[_clouds,"shade",SHADE]]:
		row[0].set_shader_parameter(row[1],(c[row[2]] as Color).lerp(DUSK,.66*gloom))
	_clouds.set_shader_parameter("cover",v[COVER])
	get_node("Rest").visible = v[COVER]>FAIR
	_paint.set_shader_parameter("glow",maxf(v[GLOW],fever)*(1.-gloom))
	environment.ambient_light_color = c[AMBIENT_COLOR]
	environment.ambient_light_energy = v[AMBIENT]*(1.-.22*gloom)
	environment.adjustment_saturation = maxf(lerpf(v[SATURATION],FEVER_SATURATION,fever),lerpf(v[SATURATION],1.18,gold))
	environment.adjustment_contrast = lerpf(1.,FEVER_CONTRAST,fever)
	environment.adjustment_brightness = v[BRIGHT]
	sun.light_color = c[SUN_COLOR]
	sun.light_energy = lerpf(v[SUN],PARTY.value[SUN],fever)*(1.-.45*gloom)
	if props:
		props.set_light((c[TINT] as Color).lerp(DUSK,.44*gloom))
	var arch := maxf(fever,party*RAINBOW_ALWAYS)
	_rainbow.visible = arch>.004
	if _rainbow.visible:
		_band.set_shader_parameter("amount",arch*.92*(1.-gloom))
		_band.set_shader_parameter("grow",maxf(clampf(fever/CALM,0.,1.),party))
		_rainbow.scale = Vector3.ONE*lerpf(.86,1.,maxf(clampf(fever/CALM,0.,1.),party))
	_outer.visible = symphony and fever>.004
	if _outer.visible:
		_outer_band.set_shader_parameter("amount",fever*SECOND_PALE*(1.-gloom))
		_outer_band.set_shader_parameter("grow",clampf(fever/CALM*1.25-.25,0.,1.))
		_outer.scale = Vector3.ONE*SECOND*lerpf(.80,1.,clampf(fever/CALM,0.,1.))
	_dots.visible = fever>.004
	if _dots.visible:
		_dot_paint.set_shader_parameter("amount",fever)
