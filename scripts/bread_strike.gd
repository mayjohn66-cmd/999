extends Node3D
## 필살기 "궤도 바게트"의 광장 쪽 (v6.9): 바닥의 황금 과녁 → 하늘에서 내리꽂히는 빛기둥 → 버스만 한 바게트 운석 →
## 광장 끝까지 퍼지는 빵가루 충격파와 동전 분수 → 부스러짐. 시간은 위성 호출부터 센다.
## 단추를 누르는 손과 카메라는 orbital_call.gd가 맡고, 비둘기와 동전의 수는 GameState가 정한다.

signal orbit_advanced(seconds: float)
signal struck                     # 바게트가 바닥에 꽂혔다

const Ground = preload("res://scripts/plaza_ground.gd")
const Money = preload("res://scripts/coin_mesh.gd")
const Orbit = preload("res://scripts/orbit_cut.gd")
const LOAD_SOUND := preload("res://assets/audio/sfx/orbit_load.wav")
const ARM_SOUND := preload("res://assets/audio/sfx/orbit_arm.wav")
const CHARGE_SOUND := preload("res://assets/audio/sfx/orbit_charge.wav")
const LAUNCH_SOUND := preload("res://assets/audio/sfx/orbit_launch.wav")
const IMPACT_SOUND := preload("res://assets/audio/sfx/orbit_impact.wav")
const ARRIVAL_PAUSE := .70        # 광장 복귀 후 과녁만 보이는 한 박자
const WHISTLE := Orbit.LENGTH+ARRIVAL_PAUSE
const SIGHT_ON := .34             # 버튼과 가드가 화면을 벗어난 뒤에만 레이저를 켠다.
const AIM := WHISTLE+.11          # 낙하음이 먼저 들리고 광장 상공에 바게트가 보인다
const FALL := .85                 # 떨어지는 시간
const HOLD := .14                 # 땅에 닿기 직전 낙하만 잠깐 멈춘다
const FLASH := .19
const HIT := AIM+FALL+HOLD
const STUCK := 1.88               # 박혀 있는 시간
const BREAK_FRONT := .90          # 윗부분부터 밑동까지 갈라지는 시간
const CRUMBLE := BREAK_FRONT+.82  # 떨어지는 조각과 마지막 빵가루까지
const SPAN := HIT+STUCK+CRUMBLE
const LONG := 7.6                 # 바게트의 길이(m). 손에 든 것의 8배, 버스만 하다
const FAT := 1.55                 # 멀리서도 보이게 통통하게
const SUNK := 1.5                 # 땅에 묻힌 깊이
const SKY := 19.                  # 떨어지기 시작하는 곳까지의 길이
const LEAN := 13.                 # 사람에게서 먼 쪽으로 기운 각도(도)
const BODY := 1.5                 # 박힌 바게트와 깨진 바닥 둘레로 비켜서는 거리
const COINS := 46                 # 분수처럼 솟는 금화 (보기만 하는 것. 줍는 동전은 따로 떨어진다)
const PULL := 15.                 # 금화가 떨어지는 빠르기(m/초²)
const RING := 5.6                 # 과녁의 반지름
const REACH := 25.                # 충격파가 퍼지는 거리
## 고른 개조 → [바게트의 몸집, 과녁과 충격파의 크기]
const KINDS := {"mod_orbital_heavy": [1.55,1.35], "mod_orbital_triple": [.70,.66]}
const DIM := 1.3                  # 황금빛이 스러지는 시간
const GOLD := Color("#ffd257")
const CREAM := Color("#fff1c9")

var fx: Node3D
var swarm: SwarmSim
var ctx := {}                     # 떨어지면 정산할 먹이 100개
var size := 1.                    # 단계가 오르면 과녁과 충격파도 커진다
var wave := preload("res://scripts/plaza_impact.gd").new()
var approach := preload("res://scripts/strike_approach.gd").new()
var bulk := 1.                    # 바게트의 몸집
var stay := STUCK                 # 박혀 있는 시간
var golden := false               # 박혀 있는 동안 황금빛을 뿜는다 (잔향 빵가루 오오라)
var t := 0.
var _up := Vector3.UP             # 바게트가 누운 쪽: 코에서 꼬리로
var _stand := Basis.IDENTITY      # 칼집 난 쪽이 사람을 보게 세운 방향
var _audio := AudioStreamPlayer.new()
var _relay := false
var _primary := true
var _hit := false
var _fled := false
var _spill := 0.
var _chunks: Node3D = preload("res://assets/models/baits/long/orbit_crumbs.scn").instantiate()
var _crust: Material
var _ink := ShaderMaterial.new()
var _flash := ColorRect.new()
var _gust: ColorRect
var _pressure := ShaderMaterial.new()
var recoil := 0.                 # 후폭풍이 플레이어에게 닿은 뒤의 짧은 반동
var _mark := MeshInstance3D.new()
var _beam := MeshInstance3D.new()
var _core := MeshInstance3D.new()
var _loaf := MeshInstance3D.new()
var _fire := MeshInstance3D.new()
var _wave := MeshInstance3D.new()
var _wake := MeshInstance3D.new()
var _wind := ShaderMaterial.new()
var _slabs := MeshInstance3D.new()
var _coins := MultiMeshInstance3D.new()
var _throws: Array[Array] = []    # 금화마다 [뜨는 때, 나가는 속도, 도는 축, 도는 빠르기]
var _steam := 0.
var _glow: ShaderMaterial         # 황금빛 겉옷
var _pulse := 0.
var _mote := 0.
var _seats: Array[Vector3] = []   # 새가 모이는 자리
var _shade: MeshInstance3D
var _ring := ShaderMaterial.new()
var _light := ShaderMaterial.new()
var _heart := ShaderMaterial.new()
var _flame := ShaderMaterial.new()
var _dust := ShaderMaterial.new()
var _scale := 1.
var _mid := Vector3.ZERO

## 불꽃과 바닥 조각의 모양을 미리 만들어 둔다. 처음 부르는 순간에 만들면 10ms쯤 멈칫한다.
static func warm() -> void:
	_sheath()
	_broken()
	Money.mesh("coin500")

## at에 부른다. away는 사람이 바라보는 쪽(평평하게), level은 필살기의 단계.
static func call_down(parent: Node, effects: Node3D, sim: SwarmSim, shot: Dictionary, at: Vector3, away: Vector3, relay := false) -> Node3D:
	var strike: Node3D = new()
	strike._relay = relay
	strike._primary = int(shot.get("shot",0))==0
	strike.fx = effects
	strike.swarm = sim
	strike.ctx = shot
	strike.size = 1.+.07*(int(shot.ultimate)-1)
	var mod := GameState.mod_in("orbital")
	if KINDS.has(mod):
		strike.bulk = KINDS[mod][0]
		strike.size *= KINDS[mod][1]
	elif mod=="mod_orbital_aura":
		strike.golden = true
		strike.stay = IncData.AURA_SECONDS
	strike.position = at
	strike._up = Vector3.UP.rotated(away.cross(Vector3.UP).normalized(),-deg_to_rad(LEAN))
	var down: Vector3 = -strike._up
	var front: Vector3 = (-away-down*down.dot(-away)).normalized()
	strike._stand = Basis(down,front,down.cross(front))
	parent.add_child(strike)
	return strike

func _ready() -> void:
	wave.center = position
	wave.reach = REACH*size
	_audio.bus = "SFX"
	add_child(_audio)
	_play_clip(LOAD_SOUND)
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	layer.add_child(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.material = ShaderMaterial.new()
	_flash.material.shader = preload("res://scripts/strike_flash.gdshader")
	# 3연타는 첫 파동만 렌즈를 스친다. HUD보다 아래에서 광장 화면을 한 번만 읽는다.
	if _primary:
		_gust = ColorRect.new()
		_gust.hide()
		add_child(_gust)
		_gust.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_gust.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pressure.shader = preload("res://scripts/strike_pressure.gdshader")
		_gust.material = _pressure
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*2.
	quad.orientation = PlaneMesh.FACE_Y
	_ring.shader = preload("res://scripts/strike_target.gdshader")
	_ring.set_shader_parameter("relay",_relay)
	_ring.render_priority = 1
	_mark.mesh = quad
	_mark.material_override = _ring
	_mark.position.y = .035
	_mark.scale = Vector3(RING*size,1.,RING*size)
	_light.shader = preload("res://scripts/bread_beam.gdshader")
	_heart.shader = _light.shader
	_heart.set_shader_parameter("tint",Color("#fff6d0"))
	for row: Array in [[_beam,_light,1.],[_core,_heart,.42]]:
		var pillar := CylinderMesh.new()
		pillar.top_radius = 1.3*float(row[2])
		pillar.bottom_radius = float(row[2])
		pillar.height = 60.
		pillar.radial_segments = 32
		pillar.rings = 1
		pillar.cap_top = false
		pillar.cap_bottom = false
		row[0].mesh = pillar
		row[0].material_override = row[1]
		row[0].position.y = 30.
	SwarmSim.dress_piece(_loaf,"bread_baguette",false)
	_crust = _loaf.material_override
	_chunks.hide()
	for chunk: MeshInstance3D in _chunks.get_children():
		chunk.set_surface_override_material(0,_loaf.get_active_material(0))
	add_child(_chunks)
	_ink.shader = preload("res://scripts/strike_ink.gdshader")
	var box := _loaf.mesh.get_aabb()
	_scale = LONG*bulk/box.get_longest_axis_size()
	_mid = box.get_center()
	if golden:
		_glow = ShaderMaterial.new()
		_glow.shader = preload("res://scripts/bread_glow.gdshader")
		_glow.render_priority = 1
		_glow.set_shader_parameter("mid",_mid)
		_loaf.material_overlay = _glow
	_flame.shader = preload("res://scripts/strike_fire.gdshader")
	_fire.mesh = _sheath()
	_fire.material_override = _flame
	_fire.basis = Basis(_stand.z,_up,_stand.z.cross(_up))
	var wall := CylinderMesh.new()
	wall.top_radius = 1.
	wall.bottom_radius = 1.
	wall.height = 1.
	wall.radial_segments = 72
	wall.rings = 1
	wall.cap_top = false
	wall.cap_bottom = false
	_dust.shader = preload("res://scripts/strike_wave.gdshader")
	_wave.mesh = wall
	_wave.material_override = _dust
	var rim := wall.duplicate() as CylinderMesh
	rim.radial_segments = 160
	rim.rings = 12
	_wind.shader = preload("res://scripts/strike_wake.gdshader")
	_wind.set_shader_parameter("size",clampf(bulk,.85,1.25))
	_wind.render_priority = 2
	_wake.mesh = rim
	_wake.material_override = _wind
	_wake.extra_cull_margin = 4.
	_slabs.mesh = _broken()
	_coins.multimesh = MultiMesh.new()
	_coins.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_coins.multimesh.mesh = Money.mesh("coin500")
	_coins.multimesh.instance_count = COINS
	_coins.multimesh.visible_instance_count = COINS/int(ctx.get("shots",1))
	_coins.multimesh.custom_aabb = AABB(Vector3(-9,-1,-9),Vector3(18,9,18))
	_coins.hide()
	for i in COINS:
		var a := i*2.4
		var up := lerpf(6.4,10.6,fposmod(i*.618,1.))
		_throws.append([.012*i*fposmod(i*.37,1.),Vector3(cos(a),0,sin(a))*lerpf(1.7,5.2,fposmod(i*.755,1.))+Vector3.UP*up,Vector3(sin(a),.4,cos(a)).normalized(),lerpf(7.,14.,fposmod(i*.29,1.))])
	for node: GeometryInstance3D in [_mark,_beam,_core,_loaf,_fire,_wave,_wake,_slabs,_coins]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	_shade = preload("res://scripts/soft_shadow.gd").add(self,Vector2(1,1),Vector3.UP*.02,.5)
	add_child(approach)
	_shape()

func _exit_tree() -> void:
	wave.clear()

func _sync_volume() -> void:
	# 중계되는 위성 소리는 광장 소리보다 한 발 물리고, 낙하음은 지상에서 그대로 받는다.
	var level := -6. if _relay and t<Orbit.LENGTH else 0.
	_audio.volume_db = -80. if Sfx.muted else level

# 각 단계의 첫 프레임에 효과음을 붙여 정지 구간을 비운다. 장면을 바꾸면 함께 정지한다.
func _play_clip(clip: AudioStream) -> void:
	# 3연타도 발사대 소리는 한 번만 내고, 지상 충격음은 각 착탄 시각에 낸다.
	if not _primary and clip!=IMPACT_SOUND:
		return
	_audio.stream = clip
	_sync_volume()
	if DisplayServer.get_name() != "headless":
		_audio.play()

func _process(delta: float) -> void:
	var before := t
	if not GameState.paused:
		t += delta
	if _primary and before<Orbit.LENGTH:
		orbit_advanced.emit(t)
	_sync_volume()
	# 발사음의 대기권 통과와 낙하 휘파람 사이, 소리가 잦아든 지점에서만 간격을 늘린다.
	var quiet := GameState.paused or (t>=Orbit.LENGTH and t<WHISTLE)
	if _audio.stream_paused != quiet:
		_audio.stream_paused = quiet
	if GameState.paused:
		_flash.hide()
		if _primary:
			_gust.hide()
		_loaf.material_override = _crust
		return
	if before<HIT-FLASH and t>=HIT-FLASH:
		_audio.stop()                     # 흑백 섬광이 뜨는 동안에는 낙하음을 끊는다
	elif before<Orbit.RELEASE and t>=Orbit.RELEASE:
		_play_clip(LAUNCH_SOUND)
	elif before<Orbit.CHARGE and t>=Orbit.CHARGE:
		_play_clip(CHARGE_SOUND)
	elif before<Orbit.PREPARE and t>=Orbit.PREPARE:
		_play_clip(ARM_SOUND)
	if not _fled and t>=AIM-.35:                # 그늘이 지면 과녁 안에 있던 새들이 비켜 난다
		_fled = true
		swarm.flock.startle(position,RING*size*.8,70)
	if not _hit and t>=HIT:
		_hit = true
		_land()
	if t>=HIT+stay+CRUMBLE:
		queue_free()
		return
	if golden and t>=HIT+.5 and t<HIT+stay-DIM:
		_shine()
	if t>=HIT+.35 and t<HIT+stay-.4 and t>=_steam:       # 갓 구운 빵이라 꼭대기에서 김이 모락모락 난다
		_steam = t+.13
		var side := _toward().cross(Vector3.UP)
		fx.spawn(fx.PUFF,position+_up*_tall()*randf_range(.84,1.)-_toward()*.75*bulk+side*randf_range(-.6,.6),side*randf_range(-.25,.25)+Vector3.UP*randf_range(.9,1.5),randf_range(.9,1.3),randf_range(.5,.85),Color(1.,1.,.97),{"drag":.4,"sway":.3})
	_shape()
	if t>=HIT+stay:
		if before<HIT+stay:
			Sfx.play_scatter("bread",2)
		_crumble(t-HIT-stay, t-before)

## 땅 위로 솟은 높이
func _tall() -> float:
	return (LONG-SUNK)*bulk

## 황금빛을 뿜는 동안 (잔향 빵가루 오오라): 금빛 고리가 숨 쉬듯 퍼지고, 빛 알갱이가 피어오르고, 새들이 둘레로 자꾸 모여든다.
func _shine() -> void:
	if t>=_pulse:
		_pulse = t+1.6
		fx.ring(position+Vector3.UP*.07,8.5,1.5,GOLD)
		fx.ring(position+Vector3.UP*.08,5.5,1.2,CREAM,.16)
		swarm.flock.attract(position,_seats,46,.10,11.)
	if t>=_mote:
		_mote = t+.10
		var a := randf()*TAU
		var out := Vector3(cos(a),0,sin(a))
		fx.spawn(fx.STAR,position+out*randf_range(1.1,3.6)+Vector3.UP*randf_range(.1,1.4),Vector3.UP*randf_range(.7,1.5),randf_range(1.1,1.7),randf_range(.12,.26),GOLD if randf()<.7 else CREAM,{"spin":2.,"sway":.35})
		swarm.sprinkle(position+_up*_tall()*randf_range(.1,1.)+out*.9*bulk,out*randf_range(.4,1.3)+Vector3.UP*randf_range(.4,1.6),CRUMBS[1],randf_range(.7,1.1),randf_range(1.,1.9))

## 바게트에서 사람 쪽으로 (평평하게)
func _toward() -> Vector3:
	var way: Vector3 = swarm.coins.player-position
	return Vector3(way.x,0,way.z).normalized()

func _fountain(after: float) -> void:
	for i in COINS:
		var c: Array = _throws[i]
		var s: float = after-c[0]
		var move: Vector3 = c[1]
		var way := Vector3(move.x,0,move.z).normalized()
		var p := way*.95*bulk+Vector3.UP*.35+move*s-Vector3.UP*PULL*.5*s*s
		var land: float = (move.y+sqrt(move.y*move.y+2.*PULL*.3))/PULL
		var big := 0. if s<=0. else minf(1.,s/.08)*(1.-smoothstep(land-.03,land+.10,s))*1.45
		p.y = maxf(p.y,.05)
		_coins.multimesh.set_instance_transform(i,Transform3D(Basis(c[2],s*float(c[3])+i)*maxf(.0001,big),p))

## 바게트를 비켜서야 하는 둘레. 위성이 조준을 마칠 때부터 부스러질 때까지.
func girth() -> float:
	var released := smoothstep(.36*BREAK_FRONT,BREAK_FRONT,t-HIT-stay)
	return BODY*bulk*smoothstep(Orbit.RELEASE-.35,Orbit.RELEASE+.15,t)*(1.-released)

func _shape() -> void:
	var after := t-HIT
	# 중계 중에는 표식이 먼저 광장에 고정된다. 대기권 영상이 끝나는 시각에 경고로 전환한다.
	var start := SIGHT_ON if _relay else Orbit.RETURN
	_mark.visible = t>=start and t<HIT+stay+CRUMBLE
	var spread := clampf((t-start)/.26,0.,1.)
	var alert := smoothstep(Orbit.RETURN,Orbit.RETURN+.32,t)
	if _relay:
		approach.warning(t-Orbit.RETURN,clampf(bulk,.88,1.2))
		_ring.set_shader_parameter("warning",alert)
	var stop_motion := not _relay and _primary
	approach.twinkle(-after,FLASH,stop_motion,bulk)
	_ring.set_shader_parameter("open",(1.+.22*sin(PI*spread))*(1.-pow(1.-spread,3.)))
	_ring.set_shader_parameter("close",clampf(t/HIT,0.,1.))
	_ring.set_shader_parameter("power",1. if after<0. else 1.-smoothstep(stay-.5,stay+CRUMBLE,after))
	_ring.set_shader_parameter("burst",0. if after<0. else minf(1.,after/.10))
	# 빛기둥: 넓게 내리꽂혔다가 가늘어지고, 바게트가 지나가면 꺼진다
	# 복귀 섬광이 걷히면 기둥이 가늘어지고 낙하 직전에 다시 밝아진다.
	var wait := smoothstep(Orbit.RETURN,Orbit.LENGTH+.19,t)*(1.-smoothstep(WHISTLE-.20,AIM,t))
	var on := smoothstep(Orbit.RETURN,Orbit.LENGTH,t)*(1.-smoothstep(AIM+.22,HIT-FLASH,t))*(1.-.62*wait)
	var wide := (lerpf(2.7,1.35,smoothstep(.10,AIM,t))+.10*sin(t*26.))*(1.-.58*wait)*size
	if _relay:
		on = smoothstep(SIGHT_ON,SIGHT_ON+.13,t)*(1.-smoothstep(AIM,AIM+.31,t))
		wide = (.045+.025*alert+.007*sin(t*12.))*clampf(bulk,.84,1.2)
		_light.set_shader_parameter("laser",after<0.)
		_heart.set_shader_parameter("laser",after<0.)
	for beam: MeshInstance3D in [_beam,_core]:
		beam.visible = on>.01
		beam.scale = Vector3(wide,1.,wide)
	_light.set_shader_parameter("power",on*(.80+.12*sin(t*31.)))
	_heart.set_shader_parameter("power",on*.95)
	if golden and after>0.:                        # 꽂힌 바게트에서 하늘로 뻗는 황금빛 기둥
		var bright := smoothstep(.25,1.,after)*(1.-smoothstep(stay-DIM,stay-.1,after))
		_glow.set_shader_parameter("power",bright*(.78+.22*sin(t*3.6)))
		_beam.visible = bright>.01
		_beam.scale = Vector3(2.5,1.,2.5)*(1.+.05*sin(t*3.6))
		_light.set_shader_parameter("behind",true)
		_light.set_shader_parameter("power",bright*(.62+.08*sin(t*3.6)))
	# 바게트
	_loaf.visible = t>=AIM and after<stay
	_flash.visible = stop_motion and after >= -FLASH and after < 0.
	if _flash.visible:
		_loaf.material_override = _ink
		var view := get_viewport()
		var cam := view.get_camera_3d()
		var focus := Vector2(.5,.6)
		if cam and not cam.is_position_behind(global_position):
			focus = cam.unproject_position(approach.glint.global_position)/view.get_visible_rect().size
		_flash.material.set_shader_parameter("center",focus.clamp(Vector2.ZERO,Vector2.ONE))
		_flash.material.set_shader_parameter("phase",1.+after/FLASH)
	elif _loaf.material_override == _ink:
		_loaf.material_override = _crust
	var held := clampf(after+FLASH,0.,HOLD) if stop_motion else 0.
	var u := clampf((t-AIM-held)/(FALL if stop_motion else FALL+HOLD),0.,1.)
	# 과녁 위 한 뼘을 남겨 흑백 프레임 동안 멈추고, 마지막 세 프레임에 지면을 뚫는다.
	var stop := 1.-(FLASH-HOLD)/FALL
	var back := lerpf(SKY,SUNK*bulk+1.25,pow(minf(u/stop,1.),1.26))
	if stop_motion:
		back *= 1.-clampf((u-stop)/(1.-stop),0.,1.)
	else:
		back = SKY*(1.-pow(u,1.45))
	var turn := -PI*.5-Orbit.LOAF_TURN*(1.-u)
	var shiver := 0. if after<0. else .085*exp(-4.2*after)*sin(after*27.)
	var squash := 1.06 if after<0. else 1.-.105*exp(-8.*after)*cos(after*26.)
	var basis := Basis(_stand.z,shiver)*_stand*Basis(Vector3.RIGHT,turn)
	# 무너지는 동안에도 원래 크기의 좌표계를 유지해 단면과 껍질이 이어지게 한다.
	var thick := _scale*FAT*(2.-squash)
	_loaf.basis = basis.scaled_local(Vector3(_scale*squash,thick,thick))
	_loaf.position = -basis.x*((LONG*.5*squash-SUNK)*bulk+back)-_loaf.basis*_mid
	var gone := 1.-smoothstep(.35*BREAK_FRONT,BREAK_FRONT+.38,after-stay)
	_shade.visible = u>0. and gone>.01
	_shade.scale = Vector3.ONE*lerpf(1.2,5.,u*u)*maxf(.02,gone)
	# 깨져서 들린 바닥 조각과 금화 분수
	_slabs.visible = after>=0. and gone>.01
	if _slabs.visible:
		var pop := minf(1.,after/.13)
		var out := (1.+.35*sin(PI*pop))*pop*gone
		_slabs.scale = Vector3(lerpf(.8,1.,pop),maxf(.01,out),lerpf(.8,1.,pop))*bulk
	_coins.visible = after>0. and after<2.
	if _coins.visible:
		_fountain(after)
	# 불꽃: 바게트를 감싸고 꼬리를 끈다
	_fire.visible = u>0. and after<.16 and not _flash.visible
	_fire.position = _up*(back-SUNK*bulk)
	var flare := 1.+1.1*smoothstep(0.,.16,after)
	_fire.scale = Vector3(flare*.84,1.-.55*smoothstep(0.,.16,after),flare*.84)*bulk
	_flame.set_shader_parameter("power",smoothstep(0.,.12,u)*(1.-smoothstep(.02,.16,after)))
	if u>0. and u<1. and t>=_spill and not _flash.visible:
		_spill = t+.016
		_trail(position+_up*(back+LONG*bulk*randf_range(.7,1.1)))
	# 빵가루 충격파: 광장 끝까지 퍼지며 낮아진다
	var far := clampf(after/wave.TRAVEL,0.,1.)
	var r := wave.radius(far)
	if after>=0.:
		wave.advance(after)
		if _primary:
			_backwash(after)
	_wake.visible = after>0. and after<.94
	if _wake.visible:
		_wake.scale = Vector3(r,1.,r)
		_wind.set_shader_parameter("age",after)
		_wind.set_shader_parameter("power",smoothstep(0.,.044,after)*(1.-smoothstep(.18,.94,after)))
	_wave.visible = after>0. and far<1.
	if _wave.visible:
		var tall := lerpf(2.5,.55,far)+.84*sin(PI*minf(after/.62,1.))*bulk
		var dust_radius := wave.radius(clampf((after-.067)/wave.TRAVEL,0.,1.))
		_wave.scale = Vector3(dust_radius,tall,dust_radius)
		_wave.position.y = tall*.5-.05
		_dust.set_shader_parameter("power",smoothstep(.032,.13,after)*pow(1.-far,.8))
		_dust.set_shader_parameter("lumps",roundf(28.*clampf(size,.78,1.3)))

## 파동이 실제로 카메라를 통과할 때만 굴절과 반동을 준다. 중계는 시점을 움직이지 않는다.
func _backwash(after: float) -> void:
	_gust.hide()
	recoil = 0.
	if after>=wave.TRAVEL+.38:
		return
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var delta := global_position-camera.global_position
	var distance := Vector2(delta.x,delta.z).length()
	var age := after-wave.arrival(distance)
	if age<-.045 or age>=.38 or distance>=wave.reach:
		return
	var strength := (1.-smoothstep(.53,1.,distance/wave.reach))*clampf(bulk,.75,1.25)
	if not _relay and age>0.:
		recoil = sin(age*21.)*exp(-age*9.)*strength
	var center := global_position+Vector3.UP*.87
	if camera.is_position_behind(center):
		return
	var uv := camera.unproject_position(center)/get_viewport().get_visible_rect().size
	var fade := 1.-smoothstep(.47,.8,(uv-Vector2(.5,.5)).length())
	var kick := smoothstep(-.045,.046,age)*(1.-smoothstep(.055,.32,age))
	var power := kick*strength*fade*(.52 if _relay else 1.)
	if power<.01:
		return
	_gust.show()
	_pressure.set_shader_parameter("origin",uv)
	_pressure.set_shader_parameter("power",minf(1.,power))
	_pressure.set_shader_parameter("age",age)

func _trail(at: Vector3) -> void:
	var side := Vector3(randf_range(-1,1),0,randf_range(-1,1))
	fx.spawn(fx.PUFF,at+side*.7,side*1.6+Vector3.UP*2.,.55,1.15,Color("#ffcf7a"),{"drag":2.5})
	fx.spawn(fx.STAR,at+side,side*3.+Vector3.UP*3.,.45,.55,GOLD,{"spin":8.})
	swarm.sprinkle(at,side*3.+Vector3.UP*2.,CRUMBS[randi()%2],.9,3.4)

const CRUMBS := [Color("#e9a63c"),Color("#ffd98a")]

func _land() -> void:
	# 새가 모일 자리: 박힌 바게트 둘레로 두 겹
	var points: Array[Vector3] = []
	for i in 14:
		var a := i*2.4
		points.append(Ground.nearest(position+Vector3(cos(a),0,sin(a))*lerpf(BODY*bulk+.75,maxf(BODY*bulk+1.9,5.2*size),i/13.),.12)+Vector3.UP*.045)
	_seats = points
	# 뭉쳐 있던 먹이가 사방으로 튀어 나간다
	var shots: Array[Dictionary] = []
	for i in 30:
		var a := i*2.4+.7
		var r := lerpf(BODY*bulk+.5,7.5*size,sqrt(i/29.))
		shots.append({"from":position+Vector3(cos(a),0,sin(a))*.9+Vector3.UP*randf_range(.3,1.4),"to":Ground.nearest(position+Vector3(cos(a),0,sin(a))*r,.12)+Vector3.UP*.045,
			"delay":randf_range(0.,.05),"dur":.45+.07*r,"arc":randf_range(1.2,2.6)+.12*r,"big":randf_range(.20,.34),"small":true,"cosmetic":true})
	swarm.spray(ctx,shots,points)
	swarm.settle(ctx,points)
	var floor := position+Vector3.UP*.06
	fx.ring(floor,REACH*size,1.25,CREAM)
	fx.ring(floor+Vector3.UP*.01,REACH*.72*size,1.05,GOLD,.06)
	fx.ring(floor+Vector3.UP*.02,REACH*.45*size,.80,Color("#ffe7a6"),.12)
	for i in 26:
		var a := TAU*i/26.+randf_range(-.1,.1)
		var way := Vector3(cos(a),0,sin(a))
		fx.spawn(fx.PUFF,position+way*1.3+Vector3.UP*.3,way*randf_range(4.,8.)+Vector3.UP*randf_range(.6,2.6),randf_range(.7,1.15),randf_range(.9,1.7),
			Color("#f6e3bd") if i%3 else Color("#ffd98a"),{"drag":3.2})
	for i in 14:
		var a := randf()*TAU
		fx.spawn(fx.STAR,position+Vector3.UP*1.2,Vector3(cos(a)*4.5,randf_range(3.,7.5),sin(a)*4.5),randf_range(.7,1.1),randf_range(.30,.5),GOLD,{"spin":6.,"fall":7.,"drag":.8})
	for i in 46:
		var a := randf()*TAU
		swarm.sprinkle(position+Vector3.UP*randf_range(.2,1.),Vector3(cos(a)*randf_range(2.,8.),randf_range(3.,9.),sin(a)*randf_range(2.,8.)),CRUMBS[i%2],randf_range(.8,1.3),randf_range(2.2,4.4))
	_play_clip(IMPACT_SOUND)
	struck.emit()

## 원본과 꼭 맞는 조각으로 교체한 뒤 위에서 아래로 균열이 진행된다.
## 각 조각은 자신의 중심을 축으로 돌며 떨어지다가 공중이나 바닥에서 빵가루가 된다.
func _crumble(elapsed: float, delta: float) -> void:
	_chunks.show()
	for piece: MeshInstance3D in _chunks.get_children():
		var pivot := piece.mesh.get_aabb().get_center()
		var start := _loaf.transform*pivot
		var i := piece.get_index()
		var seed := fposmod(.17+i*.618034,1.)
		var level := clampf(1.-start.y/_tall(),0.,1.)
		var age := elapsed-BREAK_FRONT*level-.105*seed
		var lift := .24+.69*seed
		var gravity := 17.+4.*fposmod(i*.37,1.)
		var landing := (lift+sqrt(lift*lift+2.*gravity*maxf(0.,start.y-.12)))/gravity
		var split := minf(landing,.35+.34*fposmod(.24+i*.43,1.))
		piece.visible = start.y>-.45 and age<split+.11
		if not piece.visible:
			continue
		if age<=0.:
			piece.transform = _loaf.transform
			continue
		var radial := _loaf.basis*Vector3(0.,pivot.y-_mid.y,pivot.z-_mid.z)
		var out := Vector3(radial.x,0.,radial.z).normalized()
		var speed := out*(.82+1.35*fposmod(.30+i*.71,1.))
		var fall := minf(age,landing)
		var center := start+speed*age+Vector3.UP*(lift-.5*gravity*fall)*fall
		var axis := (out.cross(Vector3.UP)+Vector3.UP*(seed-.5)).normalized()
		var spin := Basis(axis,(2.+3.*seed)*age)
		var break_up := smoothstep(maxf(.01,split-.19),split+.11,age)
		var scale_left := 1.-.055*smoothstep(0.,.085,age)-.945*break_up
		piece.basis = (spin*_loaf.basis).scaled(Vector3.ONE*maxf(.001,scale_left))
		piece.position = center-piece.basis*pivot
		if age-delta<0.:
			swarm.sprinkle(position+start+out*.18,speed,CRUMBS[i%2],.47,2.4)
		if age>=split and age-delta<split and center.y>0.:
			for j in 5:
				var angle := i*2.4+j*1.257
				var motion := Vector3(cos(angle),.25+fposmod(j*.38,1.),sin(angle))
				swarm.sprinkle(position+center,speed*.45+motion*1.42,CRUMBS[j%2],.43+seed*.22,2.1+seed*2.)
			if i%2==0:
				fx.spawn(fx.PUFF,position+center,speed*.5,.36,.34+.22*seed,Color("#ffe9c4"),{"drag":2.})

## 불꽃의 껍데기: 코(아래)에서 꼬리(위)로 가며 부풀었다가 가늘어진다. UV.y가 0이면 코, 1이면 꼬리 끝.
static var _shell: ArrayMesh

static func _sheath() -> ArrayMesh:
	if _shell!=null:
		return _shell
	var line := [Vector2(-.85,.04),Vector2(-.55,.62),Vector2(.2,1.16),Vector2(1.7,1.50),Vector2(4.6,1.46),Vector2(7.8,1.24),Vector2(11.,.86),Vector2(14.,.42),Vector2(16.,.03)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := 28
	for i in line.size():
		for k in around+1:
			var a := TAU*k/around
			st.set_uv(Vector2(float(k)/around,(line[i].x-line[0].x)/(line[-1].x-line[0].x)))
			st.add_vertex(Vector3(cos(a)*line[i].y,line[i].x,sin(a)*line[i].y))
	for i in line.size()-1:
		for k in around:
			var p := i*(around+1)+k
			for n: int in [p,p+1,p+around+1,p+1,p+around+2,p+around+1]:
				st.add_index(n)
	st.generate_normals()
	_shell = st.commit()
	return _shell

## 바게트가 뚫고 들어간 자리: 광장 타일이 깨져 꽃잎처럼 들려 있다.
static var _tiles: ArrayMesh

static func _broken() -> ArrayMesh:
	if _tiles!=null:
		return _tiles
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for i in 24:
		var outer := i%2==1
		var a := TAU*i/24.+rng.randf_range(-.08,.08)
		var far := rng.randf_range(1.42,1.62) if outer else rng.randf_range(.98,1.12)
		var half := Vector3(rng.randf_range(.17,.27),.055,rng.randf_range(.20,.34))*(.9 if outer else 1.15)
		var tilt := rng.randf_range(.25,.5) if outer else rng.randf_range(.75,1.15)
		var basis := Basis(Vector3.UP,PI*.5-a)*Basis(Vector3.RIGHT,tilt)*Basis(Vector3.UP,rng.randf_range(-.5,.5))
		var at := Vector3(cos(a)*far,half.z*sin(tilt)*.72,sin(a)*far)
		var top := (Color("#f7eada") if i%3 else Color("#f3bfa9")).srgb_to_linear()
		var side := (Color("#cdb096") if i%3 else Color("#c98c78")).srgb_to_linear()
		for axis in 3:
			for dir: float in [1.,-1.]:
				var n := Vector3.ZERO
				n[axis] = dir
				var u := Vector3.ZERO
				u[(axis+1)%3] = 1.
				var v := n.cross(u)
				st.set_normal((basis*n).normalized())
				st.set_color(top if axis==1 and dir>0. else side)
				var p: Array[Vector3] = []
				for k: Vector2 in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,1),Vector2(1,-1)]:
					p.append(at+basis*((n+u*k.x+v*k.y)*half))
				for k: int in [0,1,2,0,2,3]:
					st.add_vertex(p[k])
	_tiles = st.commit()
	_tiles.surface_set_material(0,Money.material())
	return _tiles
