extends RefCounted
## 1인칭 걷기. WASD나 방향키로 걷고 Shift로 달리고, 마우스로 둘러본다.

const Ground = preload("res://scripts/plaza_ground.gd")
const START := Vector3(0,.16,7.4)
const EYE := 1.55                  # 키 165cm인 사람의 눈
const RADIUS := .32
const FOV := 62.0
const PITCH := Vector2(-1.25,1.1)
const WALL := -20.45               # 구청 앞벽에서 손이 닿지 않을 만큼 떨어진다
const PORCH := 1.1                 # 현관은 차양이 머리 바로 위라 그만큼 더 앞에서 멈춘다

signal stepped(running: bool)

var at := START
var yaw := 0.0
var pitch := -.14
var velocity := Vector3.ZERO
var running := false
var stride := 0.0
var turning := Vector2.ZERO      # 시선이 도는 빠르기. 손이 살짝 늦게 따라온다
var floor_y := START.y
var _turned := Vector2.ZERO
var _lean := 0.0

func reset(place := START, facing := 0.0) -> void:
	at = place
	at.y = Ground.height(at.x,at.z)
	floor_y = at.y
	yaw = facing
	pitch = -.14
	velocity = Vector3.ZERO
	stride = 0.
	_turned = Vector2.ZERO
	turning = Vector2.ZERO

func turn(motion: Vector2) -> void:
	# 가운데(50)가 보통, 끝에서 끝까지 1/4배 ~ 4배
	var speed := .0023*pow(2.,(float(GameState.get_setting("look_speed",50))-50.)/25.)
	yaw = wrapf(yaw-motion.x*speed,-PI,PI)
	pitch = clampf(pitch-motion.y*speed,PITCH.x,PITCH.y)
	_turned += motion*speed

static func wish() -> Vector2:
	var way := Vector2.ZERO
	for key: Array in [[KEY_W,Vector2.UP],[KEY_UP,Vector2.UP],[KEY_S,Vector2.DOWN],[KEY_DOWN,Vector2.DOWN],
			[KEY_A,Vector2.LEFT],[KEY_LEFT,Vector2.LEFT],[KEY_D,Vector2.RIGHT],[KEY_RIGHT,Vector2.RIGHT]]:
		if Input.is_physical_key_pressed(key[0]):
			way += key[1]
	return way.limit_length(1.) if way.length()>1. else way

func advance(delta: float, way: Vector2, fast: bool) -> void:
	var pace := speed()
	running = fast and way.length()>.1
	var goal := Vector3(way.x,0,way.y).rotated(Vector3.UP,yaw)*pace_of(running)
	velocity = velocity.lerp(goal,1.-exp(-delta*(11. if way.length()>.1 else 14.)))
	if velocity.length()<.02:
		velocity = Vector3.ZERO
	var left := velocity*delta
	while left.length()>.0001:
		var part := left.limit_length(.12)
		left -= part
		var was := at
		at = Ground.push_out(at+part,RADIUS)
		if not Ground.open(at.x,at.z):
			at = was
			break
	at.z = maxf(at.z,WALL+PORCH*(1.-smoothstep(2.2,3.4,absf(at.x))))
	at.y = Ground.height(at.x,at.z)
	floor_y = lerpf(floor_y,at.y,1.-exp(-delta*13.))
	var before := stride
	# 빨라질수록 발이 바빠지기보다 보폭이 넓어진다.
	var usual := IncData.RUN if running else IncData.WALK
	stride += pace*delta*(1.55 if running else 1.75)*pow(minf(1.,usual/maxf(pace,.01)),.55)
	if pace>.6 and floorf(before/PI)!=floorf(stride/PI):
		stepped.emit(running)
	var rate := _turned/maxf(delta,.001)
	_turned = Vector2.ZERO
	turning = turning.lerp((rate/3.2).clamp(-Vector2.ONE,Vector2.ONE),1.-exp(-delta*10.))
	_lean = lerpf(_lean,way.x*.012,1.-exp(-delta*6.))

## 지금 낼 수 있는 속도 (내 스펙 "광장 러닝화"가 올려 준다)
static func pace_of(fast: bool) -> float:
	return GameState.ability("player_move_speed")+(IncData.RUN-IncData.WALK if fast else 0.)

func speed() -> float:
	return Vector2(velocity.x,velocity.z).length()

## 손과 화면이 걸음에 맞춰 흔들리는 양
func sway() -> Vector3:
	var k := clampf(speed()/IncData.WALK,0.,1.4)
	return Vector3(sin(stride)*.013,-absf(sin(stride))*.018+.009*k,0.)*k

func eye() -> Vector3:
	var k := clampf(speed()/IncData.WALK,0.,1.3)
	return Vector3(at.x,floor_y+EYE-absf(sin(stride))*.034*k,at.z)

func pose(camera: Camera3D, delta: float) -> void:
	camera.position = eye()
	camera.basis = Basis.from_euler(Vector3(pitch,yaw,-_lean+sin(stride)*.0025*clampf(speed()/IncData.WALK,0.,1.)))
	camera.fov = lerpf(camera.fov,FOV+(4. if running and speed()>IncData.WALK else 0.),1.-exp(-delta*7.))

func look() -> Vector3:
	return -Basis.from_euler(Vector3(pitch,yaw,0)).z

func facing() -> Vector3:
	return Vector3(-sin(yaw),0,-cos(yaw))
