extends RefCounted
class_name ToonFactory

## ============================================================================
## C 스타일 로우폴리 3D + 굵은 검정 카툰 외곽선(Inverted-Hull) 빌더
## 외부 3D 모델 파일 없이도 귀엽고 찰진 카툰 도시 새와 소품을 즉시 생성합니다!
## ============================================================================

const OUTLINE_COLOR := Color("#1e1e24")
const CUSTOM_MODEL_DIR := "res://assets/models/"
static var _cached_kr_font: SystemFont = null
static var _mat_cache: Dictionary = {}
static var _outline_pass_cache: Dictionary = {}

# Local units: one bird height. Cycle length, toe clearance, head thrust, sway.
const PIGEON_TINT := Color("#c8d4ea")
const GAITS := {
	"pigeon": Vector4(0.61, 0.085, 0.062, 0.035),
	"sparrow": Vector4(0.46, 0.069, 0.035, 0.021),
	"crow": Vector4(0.72, 0.095, 0.045, 0.028),
	"seagull": Vector4(0.68, 0.077, 0.025, 0.053),
}

# Both passes must deform the same vertices, including during foot contact.
# 무리의 모든 거리(원래 모델과 줄인 모델)가 이 한 코드를 쓴다. 그래서 멀어져도 자세와 색이 같다.
const BIRD_VERTEX := """
uniform sampler2D albedo_tex : source_color;
uniform vec4 gait = vec4(0.61, 0.085, 0.062, 0.035);
uniform vec2 step_state = vec2(0.0);
uniform float peck = 0.0;
uniform float beak_angle = 1.02;
uniform float outline_grow = 0.0;
uniform bool flock = false;
uniform vec2 rim = vec2(9.0, 14.0);    // 외곽선이 옅어지기 시작하는 거리와 다 사라지는 거리
// 무리가 셰이더로 움직이는 장면: 지붕에 내려앉기(layer 1), 하늘 띠(layer 2), 10억 마리가 도는 고리(march)
uniform int layer = 0;
uniform float clock = 0.0;
uniform float march = -1.0;
uniform float ring_up = 0.0;
varying vec3 tint;

// 하늘 띠: 세 줄이 서로 엇갈려 돈다. 새가 늘어도 번호가 그대로라 자리가 튀지 않는다.
vec3 ribbon(float id, float time, vec2 noise) {
	float band = mod(id, 3.0);
	float t = fract((id + 1.0) * 0.61803399) * TAU + time * (0.28 + band * 0.046) + band * 1.27;
	float r = 20.0 + 2.6 * sin(t * 3.0 + time * 0.63) + 3.2 * noise.y;
	return vec3(r * cos(t), 12.55 + 2.2 * sin(2.0 * t + band * 1.84 + time * 0.21) + 1.1 * band + 1.27 * noise.x,
		-27.0 + 6.5 * sin(t) + 3.25 * band + noise.y * 1.8);
}

// 파도처럼 떠올라 앞줄의 머리 위를 지나, 구청 앞에서 기울어진 고리를 돈다.
vec3 ring(vec3 spot, float f, float seed) {
	float a = seed * TAU + f * (1.08 + 0.23 * float(layer));
	float stripe = fract(seed * 613.7);
	float radius = 7.75 + stripe * 5.8 + 1.45 * sin(3.0 * a + stripe * 18.0 + f);
	vec3 round = vec3(radius * cos(a),
		7.6 + ring_up + 5.85 * sin(a + 0.39 * stripe) + 2.15 * stripe + 1.25 * cos(a * 4.0 + 7.0 * stripe + f),
		-18.8 + 2.1 * sin(3.0 * a) + 3.25 * stripe);
	float charge = smoothstep(0.12, 2.3, f);
	spot.y += (layer == 2 ? 0.0 : 3.4 + 1.8 * stripe) * smoothstep(0.0, 0.45, f);
	spot = mix(spot, round, charge);
	spot.x += sin(PI * charge) * sin(seed * TAU + stripe * 23.0) * 5.0;
	spot.y += 1.6 * sin(PI * charge) * cos(seed * TAU * 3.0);
	return spot;
}

// 부리(-Z)가 가는 쪽을 보게 세운다.
mat3 heading(vec3 way) {
	vec3 back = -normalize(way * vec3(1.0, 0.45, 1.0));
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), back));
	return mat3(right, cross(back, right), back);
}

void vertex() {
	vec2 state = flock ? INSTANCE_CUSTOM.xy : step_state;
	// ADR-032 군집: COLOR.a = 고개 좌우(0.5 정면). 고리를 돌 때는 새마다 다른 씨앗이 들어온다.
	float look = flock && march < 0.0 ? COLOR.a * 2.0 - 1.0 : 0.0;
	float dip = flock ? INSTANCE_CUSTOM.z : peck;
	float fly = flock ? INSTANCE_CUSTOM.w : 0.0;
	float bob = 0.0;
	mat4 place = MODEL_MATRIX;
	if (flock && (layer > 0 || march >= 0.0)) {
		float id = float(INSTANCE_ID);
		float seed = layer == 0 ? COLOR.a : layer == 1 ? INSTANCE_CUSTOM.x : fract((id + 1.0) * 0.61803399);
		float size = length(place[0].xyz);
		vec3 spot = place[3].xyz;
		mat3 turn = mat3(place) / size;
		if (layer == 1) {
			float u = smoothstep(0.0, 1.0, (clock - INSTANCE_CUSTOM.w) / (1.42 + seed * 0.75));
			fly = 1.0 - smoothstep(0.74, 1.0, u);
			spot += (1.0 - u) * vec3(9.0 * sin(seed * TAU), 19.0 + 4.0 * seed, 10.0);
			bob = 0.039 * sin(2.4 * clock + seed * TAU);
		} else if (layer == 2) {
			fly = 1.0;
			spot = ribbon(id, clock, INSTANCE_CUSTOM.xy);
			turn = heading(ribbon(id, clock + 0.05, INSTANCE_CUSTOM.xy) - spot);
			spot.y += (1.0 - smoothstep(0.0, 2.0, clock - INSTANCE_CUSTOM.w)) * 20.0;
		}
		float lift = 0.0;
		if (march >= 0.0) {
			float f = max(0.0, march - 0.25 * seed);
			lift = smoothstep(0.0, 0.45, f);
			vec3 next = ring(spot, f + 0.05, seed);
			vec3 now = ring(spot, f, seed);
			turn = heading(mix(-turn[2], normalize(next - now), smoothstep(0.1, 0.7, f)));
			spot = now;
			fly = max(fly, lift);
		}
		state = vec2(fract(clock * 3.66 + seed * 7.0), layer == 0 ? state.y * (1.0 - lift) : 0.0);
		dip = layer == 0 ? dip * (1.0 - lift) : 0.0;
		place = mat4(vec4(turn[0] * size, 0.0), vec4(turn[1] * size, 0.0), vec4(turn[2] * size, 0.0), vec4(spot, 1.0));
		MODELVIEW_MATRIX = VIEW_MATRIX * place;
		MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX) * turn;
	}
	float cycle = state.x;
	// ADR-032 군집: weight 음수 = 웅크림(낮잠)
	float weight = max(state.y, 0.0);
	float crouch = flock ? clamp(-state.y, 0.0, 1.0) : 0.0;
	vec3 p = VERTEX;
	float leg = (1.0 - smoothstep(0.085, 0.235, p.y)) * (1.0 - smoothstep(0.29, 0.45, p.z));
	float head = smoothstep(0.54, 0.82, p.y);
	float phase = fract(cycle + (p.x < 0.0 ? 0.5 : 0.0));
	// Stance travels backward at ground speed. Swing returns over a raised arc.
	float swing = clamp((phase - 0.55) / 0.45, 0.0, 1.0);
	float stride = phase - 0.275 - smoothstep(0.0, 1.0, swing);
	float lift = sin(PI * swing);
	p.z += stride * gait.x * leg * weight;
	p.y += lift * lift * gait.y * leg * weight;
	float body = (1.0 - leg) * weight;
	p.x += sin(TAU * cycle) * gait.w * body;
	p.y += (0.5 - 0.5 * cos(2.0 * TAU * cycle)) * 0.032 * body;
	p.z -= sin(2.0 * TAU * cycle) * gait.z * head * weight;
	p.y += bob * smoothstep(0.55, 0.82, p.y);
	// 나는 새: Flight 동작의 든 자세(CUSTOM0) · 편 자세(CUSTOM2) · 내린 자세(CUSTOM1)를 곡선으로 잇는다.
	float beat = sin(TAU * cycle);
	p += fly * (CUSTOM2.xyz + beat * 0.5 * (CUSTOM0.xyz - CUSTOM1.xyz) + beat * beat * (0.5 * (CUSTOM0.xyz + CUSTOM1.xyz) - CUSTOM2.xyz));
	float neck = smoothstep(0.32, 0.66, p.y);
	float angle = -dip * mix(0.27 * smoothstep(0.10, 0.30, p.y), beak_angle, neck);
	mat2 pitch = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
	vec2 pivot = vec2(0.24, 0.0);
	p.yz = pivot + pitch * (p.yz - pivot);
	NORMAL.yz = pitch * NORMAL.yz;
	// 두리번 · 깃털 고르기: 목부터 위를 세로축으로 비튼다 (등 뒤까지 ~150°). 날개(UV2.x)는 따라 돌지 않는다.
	float twist = look * 2.6 * smoothstep(0.44, 0.66, VERTEX.y) * (1.0 - UV2.x);
	mat2 yawm = mat2(vec2(cos(twist), -sin(twist)), vec2(sin(twist), cos(twist)));
	p.xz = yawm * p.xz;
	NORMAL.xz = yawm * NORMAL.xz;
	// 웅크려 졸기: 다리를 몸 속으로 접고 고개를 묻는다
	p.y = p.y * (1.0 - 0.32 * crouch) - crouch * 0.05 * smoothstep(0.44, 0.7, VERTEX.y);
	if (outline_grow > 0.0) {
		vec3 eye = CAMERA_POSITION_WORLD - place[3].xyz;
		// 멀리서는 선이 화소보다 가늘다. 선이 없는 먼 모델로 바뀌기 전에 서서히 지운다.
		float fade = flock ? smoothstep(rim.x, rim.y, length(eye)) : 0.0;
		p += NORMAL * outline_grow * (1.0 - fade);
		// 나는 새의 날개는 법선이 선 자세 그대로라 선이 얇은 깃을 덮는다. 카메라에서 조금 뒤로 물린다.
		eye = eye * mat3(place) / dot(place[0].xyz, place[0].xyz);
		p += normalize(p - eye) * max(0.03 * fly, 0.012 * fade);
	}
	VERTEX = p;
	tint = flock ? COLOR.rgb : vec3(1.0);
}
"""

static var _flap_shaders := {}

## 무리의 새 재질. 관절 모델처럼 비둘기는 부드러운 음영, 나머지는 툰 음영을 쓴다.
static func create_pigeon_flap_material(albedo_tex: Texture2D, outline_grow: float = 0.015, use_instance_tint: bool = false, soft := true) -> ShaderMaterial:
	if not _flap_shaders.has(soft):
		var body := Shader.new()
		body.code = "shader_type spatial; render_mode %s, specular_disabled;" % ("diffuse_lambert" if soft else "diffuse_toon") + BIRD_VERTEX + """
uniform float sharp = 0.0;    // 줄인 모델은 그림을 한 단계 선명하게 읽는다. 눈동자가 원래 모델처럼 검게 남는다
void fragment() {
	if (UV.x < -2.5) {
		ALBEDO = UV.x < -3.5 ? vec3(1.,.91,.75) : vec3(.83,.018,.027);
	} else {
		ALBEDO = (UV.x < -1.5 ? vec3(1.) : texture(albedo_tex, UV, sharp).rgb) * tint;
	}
}
"""
		_flap_shaders[soft] = body
	if not _flap_shaders.has("outline"):
		var line := Shader.new()
		line.code = "shader_type spatial; render_mode cull_front, unshaded;" + BIRD_VERTEX + """
void fragment() {
	ALBEDO = vec3(0.013, 0.013, 0.018);
}
"""
		_flap_shaders["outline"] = line
	var mat := ShaderMaterial.new()
	mat.shader = _flap_shaders[soft]
	mat.set_shader_parameter("albedo_tex", albedo_tex)
	mat.set_shader_parameter("flock", use_instance_tint)
	if outline_grow > 0.0:
		var outline := ShaderMaterial.new()
		outline.shader = _flap_shaders["outline"]
		outline.set_shader_parameter("outline_grow", outline_grow)
		outline.set_shader_parameter("flock", use_instance_tint)
		mat.next_pass = outline
	return mat

# Beak pitch at ground contact, reach, wing length and feather color per GLB.
const ACTIONS := {
	"pigeon": [1.02, 0.715, 1.0, Color("#8293af")],
	"sparrow": [0.94, 0.749, 0.85, Color("#a46235")],
	"crow": [0.91, 0.771, 1.10, Color("#34394c")],
	"seagull": [0.88, 0.760, 1.23, Color("#b5c0ce")],
}
static var _wing_mesh: ArrayMesh

static func _add_wings(bird: Node3D, species: String) -> void:
	# Bake overlapping flight feathers once. One draw per side, no nodes per feather.
	if _wing_mesh == null:
		var builder := SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		var feather := SphereMesh.new()
		feather.radial_segments = 8
		feather.rings = 5
		for i in range(7):
			var u := i / 6.0
			var tip := Vector3(0.95 - 0.53 * u * u, 0.08 * sin(PI * u), -0.10 + u * 0.65)
			var basis := Basis(Vector3.UP, -atan2(tip.z, tip.x))
			basis *= Basis.from_scale(Vector3(tip.length() + 0.12, 0.095, 0.235))
			builder.append_from(feather, 0, Transform3D(basis, tip * 0.48))
		_wing_mesh = builder.commit()
	var wings: Array[MeshInstance3D] = []
	for side in [-1, 1]:
		var wing := _add_mesh(bird, _wing_mesh, make_toon_mat(ACTIONS[species][3], 0.012), Vector3(side * 0.23, 0.68, -0.14))
		wing.visible = false
		wings.append(wing)
	bird.set_meta("wings", wings)
	bird.set_meta("species", species)

static func peck_pulse(t: float) -> float:
	# Short strike, tiny contact hold and a slower recovery.
	return smoothstep(0.0, 0.105, t) * (1.0 - smoothstep(0.13, 0.265, t))

const Santa := preload("res://scripts/santa.gd")
const RIGS := {
	"seagull": preload("res://assets/models/seagull2_rig.glb"),
	"pigeon": preload("res://assets/models/pigeon2_rig.glb"),
	"sparrow": preload("res://assets/models/sparrow2_rig.glb"),
	"crow": preload("res://assets/models/crow2_rig.glb"),
}

# Each visitor gets its own player, sampled on the gameplay clock.
static func _rigged_bird(species: String, golden: bool) -> Node3D:
	var root := Node3D.new()
	var scene: PackedScene = RIGS[species]
	var model := scene.instantiate() as Node3D
	root.add_child(model)
	model.scale = Vector3.ONE * 1.30
	var mesh := model.get_node("Skeleton3D/" + species.capitalize() + "2") as MeshInstance3D
	mesh.extra_cull_margin = 1.0
	for surface in mesh.mesh.get_surface_count():
		var mat := mesh.get_active_material(surface).duplicate() as StandardMaterial3D
		if golden:
			mat.albedo_color = Color("#ffce60")
		if mesh.mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR:
			mat.vertex_color_use_as_albedo = true
		mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		if species == "pigeon" and not golden:
			mat.albedo_color = PIGEON_TINT
			mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
		mat.next_pass = _get_outline_pass(0.009)
		mesh.set_surface_override_material(surface, mat)
	Santa.attach(model.get_node("Skeleton3D"),species)
	root.set_meta("rig_player", model.get_node("AnimationPlayer"))
	root.set_meta("species", species)
	root.set_meta("gait", GAITS[species])
	sample_rigged_bird(root, &"Idle", 0.0)
	return root

static func sample_rigged_bird(bird: Node3D, clip: StringName, seconds: float) -> void:
	var player: AnimationPlayer = bird.get_meta("rig_player")
	if player.assigned_animation != clip:
		player.play(clip)
		player.pause()
	player.seek(clampf(seconds, 0.0, player.get_animation(clip).length), true)

static func feed_bird(bird: Node3D, t: float, rare := false) -> void:
	if bird.has_meta("rig_player"):
		if t < 0.51:
			sample_rigged_bird(bird, &"Peck", t if t < 0.27 else t - 0.27)
		else:
			sample_rigged_bird(bird, &"FlapFast" if rare else &"Flap", t - 0.51)
		return
	var dip := peck_pulse(t) + peck_pulse(t - 0.27)
	var spread := smoothstep(0.51, 0.61, t) * (1.0 - smoothstep(0.83, 0.93, t))
	var beat := (t - 0.56) * (3.0 if rare else 2.0) / 0.36
	pose_bird(bird, 0.0, 0.0, dip, spread, beat)

static func pose_bird(bird: Node3D, distance: float, weight: float, peck := 0.0, spread := 0.0, beat := 0.0) -> void:
	if not bird.has_meta("gait"):
		return
	var gait: Vector4 = bird.get_meta("gait")
	var stride_scale: float = bird.get_meta("stride_scale", bird.scale.x)
	var cycle := fposmod(distance / (gait.x * 1.30 * stride_scale), 1.0)
	if bird.has_meta("rig_player"):
		var player: AnimationPlayer = bird.get_meta("rig_player")
		sample_rigged_bird(bird, &"Walk" if weight > 0.01 else &"Idle", cycle * player.get_animation(&"Walk").length)
		return
	var mat: ShaderMaterial = bird.get_meta("bird_material")
	for layer in [mat, mat.next_pass]:
		layer.set_shader_parameter("step_state", Vector2(cycle, weight))
		layer.set_shader_parameter("peck", peck)
	var action: Array = ACTIONS[bird.get_meta("species")]
	var wings: Array = bird.get_meta("wings")
	for i in range(2):
		var wing: MeshInstance3D = wings[i]
		wing.visible = spread > 0.015
		if wing.visible:
			var side := -1.0 if i == 0 else 1.0
			var stroke := 0.38 + 0.77 * sin(TAU * beat)
			var sweep := 1.25 * (1.0 - spread) + 0.14 * cos(TAU * beat)
			wing.basis = Basis(Vector3.BACK, side * stroke) * Basis(Vector3.UP, -side * sweep) * Basis.from_scale(Vector3(side * float(action[2]) * spread, spread, spread))


# Bake the folded Idle pose once per species. The nearest birds of the crowd use
# this mesh with the instanced walk shader: no skeleton, no AnimationPlayer.
# Feathers, eyes and legs become vertex colours, so one surface draws the bird.
# CUSTOM0 / 1 / 2 = how far each point moves to the raised / lowered / spread wing pose of "Flight".
static var _flock_data: Dictionary = {}

static func _bone_poses(bird: Node, src: MeshInstance3D, clip: StringName, seconds: float) -> Array[Transform3D]:
	# 트리 밖의 AnimationPlayer와 Skeleton3D는 갱신되지 않으므로 동작 자료를 직접 읽어 곱한다.
	var skeleton := bird.get_node("Skeleton3D") as Skeleton3D
	var action := (bird.get_node("AnimationPlayer") as AnimationPlayer).get_animation(clip)
	for t in action.get_track_count():
		var joint := skeleton.find_bone(action.track_get_path(t).get_concatenated_subnames())
		if joint<0:
			continue
		match action.track_get_type(t):
			Animation.TYPE_POSITION_3D:
				skeleton.set_bone_pose_position(joint,action.position_track_interpolate(t,seconds))
			Animation.TYPE_ROTATION_3D:
				skeleton.set_bone_pose_rotation(joint,action.rotation_track_interpolate(t,seconds))
			Animation.TYPE_SCALE_3D:
				skeleton.set_bone_pose_scale(joint,action.scale_track_interpolate(t,seconds))
	var world: Array[Transform3D] = []
	for bone in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(bone)
		var pose := skeleton.get_bone_pose(bone)
		world.append(pose if parent<0 else world[parent]*pose)
	var out: Array[Transform3D] = []
	for i in src.skin.get_bind_count():
		var bone := src.skin.get_bind_bone(i)
		if bone<0:
			bone = skeleton.find_bone(src.skin.get_bind_name(i))
		out.append(world[bone]*src.skin.get_bind_pose(i))
	return out

static func _skinned(from: PackedVector3Array, joints: PackedInt32Array, weights: PackedFloat32Array, poses: Array[Transform3D], only := -1) -> PackedVector3Array:
	var influences := weights.size()/from.size()
	var out := PackedVector3Array()
	for i in (range(from.size()) if only<0 else [only]):
		var p := Vector3.ZERO
		for k in range(i*influences,(i+1)*influences):
			if weights[k]>0.:
				p += (poses[joints[k]]*from[i])*weights[k]
		out.append(p)
	return out

## "Flight" 동작에서 날개 끝이 가장 높은 때, 가장 낮은 때, 가장 넓게 편 때의 뼈 자세
static func _wing_strokes(bird: Node, src: MeshInstance3D) -> Array:
	var length := (bird.get_node("AnimationPlayer") as AnimationPlayer).get_animation(&"Flight").length
	var tip := Vector3i(-1,-1,0)
	var widest := 0.
	var first := _bone_poses(bird,src,&"Flight",0.)
	for surface in src.mesh.get_surface_count():
		var a := src.mesh.surface_get_arrays(surface)
		var moved := _skinned(a[Mesh.ARRAY_VERTEX],a[Mesh.ARRAY_BONES],a[Mesh.ARRAY_WEIGHTS],first)
		for i in moved.size():
			if absf(moved[i].x)>widest:
				widest = absf(moved[i].x)
				tip = Vector3i(surface,i,0)
	var a := src.mesh.surface_get_arrays(tip.x)
	var best := [null,null,null]
	var high := -INF
	var low := INF
	var wide := 0.
	for k in 10:
		var poses := _bone_poses(bird,src,&"Flight",length*k/10.)
		var end := _skinned(a[Mesh.ARRAY_VERTEX],a[Mesh.ARRAY_BONES],a[Mesh.ARRAY_WEIGHTS],poses,tip.y)[0]
		if end.y>high:
			high = end.y
			best[0] = poses
		if end.y<low:
			low = end.y
			best[1] = poses
		if absf(end.x)>wide:
			wide = absf(end.x)
			best[2] = poses
	return best

const FLOCK_DIR := "res://assets/models/flock/"

## 무리에 쓰는 새 한 종. level 0은 관절 모델을 선 자세로 굳힌 원래 모델이고, 1~4는 거기서 면만 줄인 모델이다
## (tools/build_flock_lod.py). 어느 단계든 점마다 나는 자세 셋(CUSTOM0~2)과 날개 뼈에 붙은 정도(UV2.x)가
## 들어 있어 같은 셰이더로 움직인다.
static func flock_mesh(species: String, hat := false, level := 0) -> Dictionary:
	var key := "%s%d%s" % [species,level,"+" if hat else ""]
	if _flock_data.has(key):
		return _flock_data[key]
	var data := {}
	if level==0:
		data = _close_bird(species)
	else:
		data = {"arrays":(load(FLOCK_DIR+species+".res") as ArrayMesh).surface_get_arrays(level-1),"albedo_tex":load(FLOCK_DIR+species+".png")}
	if hat:
		_put_hat(data.arrays,preload("res://scripts/flock_lod.gd").hat_arrays(species,[9,8,6,5,4][level]))
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data.arrays,[],{},
		(Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)|(Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
		|(Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT))
	_flock_data[key] = {"mesh":mesh,"albedo_tex":data.albedo_tex}
	return _flock_data[key]

## 모자는 정수리의 점을 따라 움직인다.
static func _put_hat(arrays: Array, extra: Array) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var base := points.size()
	var more: int = extra[Mesh.ARRAY_VERTEX].size()
	var crown := 0
	for i in base:
		if points[i].y>points[crown].y:
			crown = i
	for slot: int in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV]:
		arrays[slot].append_array(extra[slot])
	var fixed := PackedVector2Array()
	fixed.resize(more)
	arrays[Mesh.ARRAY_TEX_UV2].append_array(fixed)
	arrays[Mesh.ARRAY_TANGENT] = null     # 불러온 메시에는 접선이 붙어 온다. 쓰지 않으므로 비운다
	for slot: int in [Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM1,Mesh.ARRAY_CUSTOM2]:
		var move: PackedFloat32Array = arrays[slot].slice(crown*3,crown*3+3)
		for i in more:
			arrays[slot].append_array(move)
	for i in more:
		arrays[Mesh.ARRAY_COLOR].append(Color.WHITE)
		arrays[Mesh.ARRAY_INDEX].append(base+i+2-2*(i%3))

static func _close_bird(species: String) -> Dictionary:
	var bird: Node = RIGS[species].instantiate()
	var src := bird.get_node("Skeleton3D/"+species.capitalize()+"2") as MeshInstance3D
	var transforms := _bone_poses(bird,src,&"Idle",0.)
	var strokes := _wing_strokes(bird,src)
	var wings: Array[PackedFloat32Array] = [PackedFloat32Array(),PackedFloat32Array(),PackedFloat32Array()]
	var winged := PackedByteArray()       # 날개 뼈인가 (WingL, ElbowL, WristL, …)
	for i in src.skin.get_bind_count():
		var bone := src.skin.get_bind_bone(i)
		var id := String(src.skin.get_bind_name(i) if bone<0 else bird.get_node("Skeleton3D").get_bone_name(bone))
		winged.append(int(id.begins_with("Wing") or id.begins_with("Elbow") or id.begins_with("Wrist")))
	var attached := PackedVector2Array()
	var tex: Texture2D
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var index := PackedInt32Array()
	for surface in src.mesh.get_surface_count():
		var a := src.mesh.surface_get_arrays(surface)
		var from: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var facing: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var joints: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var influences := weights.size()/from.size()
		var mat := src.get_active_material(surface) as StandardMaterial3D
		var picture: Image
		if mat.albedo_texture and tex == null:
			tex = mat.albedo_texture
		elif mat.albedo_texture:
			picture = mat.albedo_texture.get_image()
			if picture.is_compressed():
				picture.decompress()
		var base := points.size()
		for i in from.size():
			var p := Vector3.ZERO
			var n := Vector3.ZERO
			var wing := 0.
			for j in influences:
				var k := i*influences+j
				var tr := transforms[joints[k]]
				p += (tr*from[i])*weights[k]
				n += (tr.basis*facing[i])*weights[k]
				wing += weights[k]*winged[joints[k]]
			points.append(p)
			normals.append(n.normalized())
			attached.append(Vector2(wing,0))
			# Vertex colours are linear; material colours and pictures are sRGB.
			var tone := mat.albedo_color.srgb_to_linear()
			if mat.albedo_texture == null:
				if a[Mesh.ARRAY_COLOR] != null:
					tone *= a[Mesh.ARRAY_COLOR][i]
				uvs.append(Vector2(-2,0))
			elif picture:
				var at: Vector2 = a[Mesh.ARRAY_TEX_UV][i]
				tone *= picture.get_pixel(clampi(int(fposmod(at.x,1.)*picture.get_width()),0,picture.get_width()-1),
					clampi(int(fposmod(at.y,1.)*picture.get_height()),0,picture.get_height()-1)).srgb_to_linear()
				uvs.append(Vector2(-2,0))
			else:
				uvs.append(a[Mesh.ARRAY_TEX_UV][i])
			colors.append(Color(tone,1))
		for w in 3:
			var moved := _skinned(from,joints,weights,strokes[w])
			for i in from.size():
				var d := moved[i]-points[base+i]
				wings[w].append_array([d.x,d.y,d.z])
		var order: Variant = a[Mesh.ARRAY_INDEX]
		if order == null or order.is_empty():
			for i in from.size():
				index.append(base+i)
		else:
			for i: int in order:
				index.append(base+i)
	bird.free()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = attached
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = index
	arrays[Mesh.ARRAY_CUSTOM0] = wings[0]
	arrays[Mesh.ARRAY_CUSTOM1] = wings[1]
	arrays[Mesh.ARRAY_CUSTOM2] = wings[2]
	return {"arrays":arrays,"albedo_tex":tex}

# Intersect a horizontal line with the side plane at the requested depth.
# Extra clearance covers the extended wings and the first frame of motion.
static func outside_view(camera: Camera3D, side: float, y: float, z: float) -> Vector3:
	if not camera:
		return Vector3(side*32,y,z)
	var plane := camera.get_frustum()[2 if side<0 else 4]
	var point := Vector3(0,y,z)
	point.x = -plane.distance_to(point)/plane.normal.x + side*3.2
	return point

static func depart_bird(bird: Node3D, seconds: float) -> void:
	if seconds < .28:
		sample_rigged_bird(bird,&"Takeoff",.48*seconds/.28)
	else:
		sample_rigged_bird(bird,&"Flight",fmod(seconds-.28,.25))

static func approach_bird(bird: Node3D, start: Vector3, stop: Vector3, yaw: float, f: float, running: bool) -> void:
	var delta := stop-start
	var travel := f*(1.32-.32*f) if running else 1.0-pow(1.0-f,1.55)
	bird.position = start.lerp(stop,travel)
	bird.rotation.y = lerp_angle(atan2(-delta.x,-delta.z),yaw,smoothstep(.68,1,f))
	if running:
		pose_bird(bird,delta.length()*travel,1.0-smoothstep(.94,1,f))
	else:
		bird.position.y = lerpf(start.y,stop.y,smoothstep(.04,.91,f))
		if f<.70:
			sample_rigged_bird(bird,&"Flight",fmod(f * .75 / .70,.25))
		else:
			sample_rigged_bird(bird,&"Landing",.5*(f-.70)/.30)

## 드롭인 커스텀 로우폴리 3D (.glb / .tscn) 자동 로더!
## res://assets/models/<model_name>.glb 를 넣으면 자동으로 키 정규화·지면 정렬·카툰 외곽선 적용!
static func try_load_custom_glb(model_name: String, target_height: float, outline_grow: float = 0.018, flip_z_front: bool = true) -> Node3D:
	var candidates: Array[String] = [
		CUSTOM_MODEL_DIR + model_name + ".tscn",
		CUSTOM_MODEL_DIR + model_name + ".glb",
		CUSTOM_MODEL_DIR + model_name + ".gltf",
	]
	for path in candidates:
		if ResourceLoader.exists(path):
			var packed: Resource = load(path)
			if packed is PackedScene:
				var inst: Node = (packed as PackedScene).instantiate()
				if inst is Node3D:
					var wrapper := Node3D.new()
					wrapper.name = "Custom_" + model_name
					var model_node: Node3D = inst as Node3D
					wrapper.add_child(model_node)
					_normalize_and_toonify_glb(model_node, target_height, outline_grow, flip_z_front)
					return wrapper
	return null

static func _normalize_and_toonify_glb(model_node: Node3D, target_height: float, outline_grow: float, flip_z_front: bool) -> void:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(model_node, meshes)
	if meshes.is_empty():
		return

	# 1) 결합 AABB 계산 → 자동 높이 정규화 & 중앙·지면(Y=0) 정렬 & glTF(+Z 앞)→Godot(-Z 앞) 180도 보정!
	var combined := AABB()
	var has_aabb: bool = false
	for mi in meshes:
		if mi.mesh == null:
			continue
		var local_box: AABB = mi.mesh.get_aabb()
		if not has_aabb:
			combined = local_box
			has_aabb = true
		else:
			combined = combined.merge(local_box)

	var scale_f: float = 1.0
	if has_aabb and combined.size.y > 0.001:
		scale_f = target_height / combined.size.y
		model_node.scale = Vector3.ONE * scale_f
		var center_x: float = combined.position.x + combined.size.x * 0.5
		var center_z: float = combined.position.z + combined.size.z * 0.5
		if flip_z_front:
			model_node.rotation_degrees.y = 180.0
			model_node.position = Vector3(center_x * scale_f, -combined.position.y * scale_f, center_z * scale_f)
		else:
			model_node.position = Vector3(-center_x * scale_f, -combined.position.y * scale_f, -center_z * scale_f)

	# 2) 월드 기준 일정한 굵기의 플랫 툰 + 카툰 외곽선 자동 부여!
	if outline_grow > 0.0:
		var local_grow: float = outline_grow / maxf(0.1, scale_f)
		var outline: StandardMaterial3D = _get_outline_pass(local_grow)
		for mi in meshes:
			var mesh_res: Mesh = mi.mesh
			if mesh_res == null:
				continue
			for s_idx in range(mesh_res.get_surface_count()):
				var orig: Material = mi.get_active_material(s_idx)
				if orig is StandardMaterial3D:
					var dup: StandardMaterial3D = (orig as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
					dup.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
					dup.next_pass = outline
					mi.set_surface_override_material(s_idx, dup)
				elif orig == null:
					mi.set_surface_override_material(s_idx, make_toon_mat(Color("#cccccc"), outline_grow))

static func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, out)

static func _get_outline_pass(grow_amt: float) -> StandardMaterial3D:
	var key: String = "%.3f" % grow_amt
	if _outline_pass_cache.has(key):
		return _outline_pass_cache[key]
	var outline := StandardMaterial3D.new()
	outline.albedo_color = OUTLINE_COLOR
	outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outline.cull_mode = BaseMaterial3D.CULL_FRONT
	outline.grow = true
	outline.grow_amount = grow_amt
	_outline_pass_cache[key] = outline
	return outline

static func get_kr_font() -> SystemFont:
	if _cached_kr_font == null:
		_cached_kr_font = SystemFont.new()
		_cached_kr_font.font_names = PackedStringArray(["Malgun Gothic", "NanumGothic", "Apple SD Gothic Neo", "Noto Sans KR", "sans-serif"])
	return _cached_kr_font

static func apply_kr_label3d(lbl: Label3D) -> void:
	lbl.font = get_kr_font()

## 모든 도시 생물 통합 빌더 (새 + 하수구 쥐 + 길고양이 + 부하용 붉은 조직 리본!)
static func build_creature_visual(species_id: String, is_boss: bool = false, is_ally: bool = false) -> Node3D:
	var v: Node3D
	if species_id == "rat":
		v = build_rat_visual()
	elif species_id == "cat":
		v = build_cat_visual()
	else:
		v = build_bird_visual(species_id, is_boss, false)

	# 굴복시켜 부하가 된 동물은 선글라스(구구단 조직원 인증!) 착용!
	if is_ally and not is_boss:
		var shade_mat := make_toon_mat(Color("#111317"), 0.01)
		var bar := BoxMesh.new()
		bar.size = Vector3(0.46, 0.13, 0.16)
		var y_pos := 1.21
		var z_pos := -0.52
		if v.has_meta("skull"):
			var rat := species_id == "rat"
			bar.size = Vector3(.46 if rat else .37,.10,.105)
			_add_mesh(v.get_meta("skull"),bar,shade_mat,Vector3(-.02,.13,-.32 if rat else -.245))
		else:
			_add_mesh(v, bar, shade_mat, Vector3(0.0, y_pos, z_pos))
	return v

## Accessories go by creature id: tiers shifted when the roster grew from 18 to 30.
## 구구단 v4.0 — 18종 도심 생물 변종(닭둘기·메카비둘기·재벌 까마귀·요리사 쥐·삼색냥 등) 3D 빌더!
## Real body length in cm. Every animal in the plaza is sized from this one table, so a rare
## sparrow stays sparrow-sized next to the flock. Uniques are only a little larger than life.
const BODY_CM := {
	"pigeon_base": 32.5, "pigeon_chicken": 36.0, "pigeon_hen": 42.0, "pigeon_mecha": 38.0, "pigeon_emperor": 46.0,
	"sparrow_base": 14.5, "sparrow_chick": 14.5, "sparrow_bushtit": 14.0, "sparrow_parrot": 17.0, "sparrow_owl": 22.0,
	"crow_base": 47.5, "crow_magpie": 45.0, "crow_kestrel": 36.0, "crow_chaebol": 52.0, "crow_eagle": 66.0,
	"seagull_base": 55.0, "seagull_duck": 57.0, "seagull_gang": 60.0, "seagull_squad": 62.0, "seagull_penguin": 66.0,
	"rat_base": 20.0, "rat_hamster": 16.0, "rat_shrew": 14.0, "rat_chef": 22.0, "rat_capybara": 60.0,
	"cat_base": 48.0, "cat_cheese": 52.0, "cat_raccoon": 54.0, "cat_calico": 54.0, "cat_lucky": 56.0,
}
# Body length of each model at scale 1 (without tail feathers or a raised tail).
const MODEL_LENGTH := {"pigeon": .925496, "sparrow": 1.221568, "crow": 1.237210, "seagull": 1.335067, "rat": .80, "cat": 2.10}
const PROCEDURAL_BIRD_LENGTH := 1.50

static func species_of(creature_id: String) -> String:
	return creature_id.get_slice("_", 0)

## Uniform scale for a creature standing among pigeons drawn at `pigeon_scale`.
static func world_scale(creature_id: String, pigeon_scale: float) -> float:
	var species := species_of(creature_id)
	var length: float = PROCEDURAL_BIRD_LENGTH if creature_id in ["pigeon_chicken", "pigeon_mecha"] else float(MODEL_LENGTH[species])
	var cm: float = BODY_CM.get(creature_id, BODY_CM[species + "_base"])
	return pigeon_scale * cm / float(BODY_CM.pigeon_base) * float(MODEL_LENGTH.pigeon) / length

## 광장의 크기는 world_scale()로 정한다.
static func build_variant_creature_visual(creature_id: String) -> Node3D:
	var species := species_of(creature_id)
	if species in ["rat", "cat"]:
		var actor := _mammal(species)
		preload("res://scripts/critter.gd").dress(actor, creature_id)
		return actor
	return build_bird_visual(species, false, false)

## 주인공: 쉬었음 청년 김구구 (오버핏 회색 후드티 + 츄리닝 + 삼선 슬리퍼 + 편의점 폐기 빵 봉투 + 어깨 위 단짝 비둘기!)
static func build_youth_hero_visual() -> Node3D:
	var custom: Node3D = try_load_custom_glb("hero_gugu", 2.25, 0.016, true)
	if custom != null:
		# 오른쪽 어깨 위 단짝 비둘기도 함께 얹어주기!
		var buddy: Node3D = build_bird_visual("pigeon", false, false)
		buddy.scale = Vector3.ONE * 0.34
		buddy.position = Vector3(0.42, 1.62, -0.02)
		custom.add_child(buddy)
		return custom
	var root := Node3D.new()
	var hoodie_mat := make_toon_mat(Color("#5c6b73"), 0.04)
	var pants_mat := make_toon_mat(Color("#2b2d42"), 0.035)
	var skin_mat := make_toon_mat(Color("#ffd6ba"), 0.03)
	var hair_mat := make_toon_mat(Color("#222228"), 0.035)
	var slipper_mat := make_toon_mat(Color("#ff9f1c"), 0.025)
	var bag_mat := make_toon_mat(Color("#f4a261"), 0.03)
	var eye_mat := make_toon_mat(Color("#111317"), 0.01)

	# 츄리닝 다리 & 주황 삼선 슬리퍼
	for lx in [-0.22, 0.22]:
		var leg := CylinderMesh.new()
		leg.top_radius = 0.14
		leg.bottom_radius = 0.13
		leg.height = 0.62
		_add_mesh(root, leg, pants_mat, Vector3(lx, 0.36, 0.0))
		var foot := BoxMesh.new()
		foot.size = Vector3(0.24, 0.12, 0.42)
		_add_mesh(root, foot, slipper_mat, Vector3(lx, 0.07, -0.06))

	# 오버핏 후드티 몸통 + 양팔
	var torso := BoxMesh.new()
	torso.size = Vector3(0.86, 0.88, 0.56)
	_add_mesh(root, torso, hoodie_mat, Vector3(0.0, 1.06, 0.0))
	for ax in [-0.54, 0.54]:
		var arm := CylinderMesh.new()
		arm.top_radius = 0.12
		arm.bottom_radius = 0.11
		arm.height = 0.68
		_add_mesh(root, arm, hoodie_mat, Vector3(ax, 1.02, -0.06), Vector3(16.0, 0.0, 0.0))

	# 왼손에 든 편의점 폐기 식빵 봉투!
	var bag := BoxMesh.new()
	bag.size = Vector3(0.36, 0.46, 0.26)
	_add_mesh(root, bag, bag_mat, Vector3(-0.60, 0.72, -0.22))

	# 얼굴 + 덥수룩 머리 + 피곤한 점 눈 2개
	var head := SphereMesh.new()
	head.radius = 0.38
	head.height = 0.76
	_add_mesh(root, head, skin_mat, Vector3(0.0, 1.82, -0.02))
	var hair := SphereMesh.new()
	hair.radius = 0.41
	hair.height = 0.50
	_add_mesh(root, hair, hair_mat, Vector3(0.0, 2.02, 0.04))
	for ex in [-0.14, 0.14]:
		var eye := SphereMesh.new()
		eye.radius = 0.055
		eye.height = 0.11
		_add_mesh(root, eye, eye_mat, Vector3(ex, 1.84, -0.36))

	# 오른쪽 어깨 위 단짝 비둘기!
	var buddy := build_bird_visual("pigeon", false, false)
	buddy.scale = Vector3.ONE * 0.34
	buddy.position = Vector3(0.42, 1.54, -0.02)
	root.add_child(buddy)
	return root

static func make_toon_mat(color: Color, outline_grow: float = 0.045) -> StandardMaterial3D:
	var key := "%s_%.3f" % [color.to_html(false), outline_grow]
	if _mat_cache.has(key):
		return _mat_cache[key]

	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.roughness = 0.9

	if outline_grow > 0.0:
		var outline := StandardMaterial3D.new()
		outline.albedo_color = OUTLINE_COLOR
		outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		outline.cull_mode = BaseMaterial3D.CULL_FRONT
		outline.grow = true
		outline.grow_amount = outline_grow
		mat.next_pass = outline
	_mat_cache[key] = mat
	return mat

static func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, scale_v: Vector3 = Vector3.ONE, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale_v
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

## 도시 새 & 이색 변종 3D 카툰 모델 생성기 (앞 방향: -Z)
static func build_bird_visual(species_id: String, is_boss: bool = false, is_golden: bool = false) -> Node3D:
	if not is_boss and RIGS.has(species_id) and (not is_golden or species_id == "sparrow"):
		return _rigged_bird(species_id, is_golden)
	if not is_boss and not is_golden:
		var custom := try_load_custom_glb(species_id, 1.30, 0.016, not GAITS.has(species_id))
		if custom != null:
			if GAITS.has(species_id):
				var meshes: Array[MeshInstance3D] = []
				_collect_meshes(custom, meshes)
				for mi in meshes:
					var orig := mi.get_active_material(0) as StandardMaterial3D
					if orig == null or orig.albedo_texture == null:
						continue
					var skin := create_pigeon_flap_material(orig.albedo_texture, 0.013)
					for layer in [skin, skin.next_pass]:
						layer.set_shader_parameter("gait", GAITS[species_id])
						layer.set_shader_parameter("beak_angle", ACTIONS[species_id][0])
					mi.set_surface_override_material(0, skin)
					mi.extra_cull_margin = 0.35
					custom.set_meta("bird_material", skin)
					custom.set_meta("gait", GAITS[species_id])
					_add_wings(custom, species_id)
			return custom
	var root := Node3D.new()
	root.name = "Visual"

	# 종별 색상 팔레트 설정
	var body_col := Color("#8ec0e4")
	var wing_col := Color("#6199c4")
	var neck_col := Color("#6ee0a8")
	var beak_col := Color("#ff9f1c")
	var feet_col := Color("#ff595e")
	var head_col := body_col
	var belly_scale := Vector3(1.0, 0.85, 1.2)
	var tail_len := 0.55

	match species_id:
		"sparrow":
			body_col = Color("#c88a55")
			wing_col = Color("#8f5932")
			neck_col = Color("#f6efe4")
			head_col = Color("#9b5d33")
			beak_col = Color("#4a3b32")
			belly_scale = Vector3(0.95, 0.95, 1.0)
		"turtle_dove":
			body_col = Color("#b88664")
			wing_col = Color("#8c5e3c")
			neck_col = Color("#2f2f38")
			head_col = Color("#c49777")
			beak_col = Color("#403a3a")
		"chicken_pigeon", "king_chicken_pigeon":
			body_col = Color("#a8b5c2")
			wing_col = Color("#7d8b99")
			neck_col = Color("#6ee0a8")
			beak_col = Color("#ff9f1c")
			belly_scale = Vector3(1.38, 1.25, 1.42) # 압도적 닭둘기 뚱뚱함!
			if species_id == "king_chicken_pigeon":
				body_col = Color("#ffd166")
				wing_col = Color("#f4a261")
				neck_col = Color("#e63946")
		"magpie":
			body_col = Color("#1f2229")
			wing_col = Color("#f8f9fa")
			neck_col = Color("#3a86ff")
			head_col = Color("#1f2229")
			beak_col = Color("#343a40")
			tail_len = 1.05 # 긴 까치 꼬리!
		"crow":
			body_col = Color("#24262e")
			wing_col = Color("#16181f")
			neck_col = Color("#353947")
			head_col = Color("#1d1f26")
			beak_col = Color("#495057")
			feet_col = Color("#343a40")
			belly_scale = Vector3(1.06, 0.92, 1.24)
		"mecha_pigeon":
			body_col = Color("#94d2bd")
			wing_col = Color("#4cc9f0")
			neck_col = Color("#ff006e")
			head_col = Color("#ced4da")
			beak_col = Color("#ffbe0b")
			feet_col = Color("#495057")
			belly_scale = Vector3(1.12, 0.96, 1.22)
		"seagull":
			body_col = Color("#f8f9fa")
			wing_col = Color("#adb5bd")
			neck_col = Color("#e9ecef")
			head_col = Color("#ffffff")
			beak_col = Color("#ffbe0b")
			feet_col = Color("#fb8500")
			belly_scale = Vector3(1.05, 0.85, 1.35)
		"thief_pigeon":
			body_col = Color("#7a8c9e")
			wing_col = Color("#546475")
			neck_col = Color("#2b2d42")
			head_col = Color("#2b2d42") # 검정 복면!
		"airforce_pigeon":
			body_col = Color("#8ec0e4")
			wing_col = Color("#4e84ad")
			neck_col = Color("#e63946") # 빨간 조종사 목도리!

	if is_golden:
		body_col = Color("#ffca3a")
		wing_col = Color("#f77f00")

	var body_mat := make_toon_mat(body_col, 0.042)
	var wing_mat := make_toon_mat(wing_col, 0.036)
	var neck_mat := make_toon_mat(neck_col, 0.025)
	var head_mat := make_toon_mat(head_col, 0.042)
	var beak_mat := make_toon_mat(beak_col, 0.03)
	var feet_mat := make_toon_mat(feet_col, 0.022)
	var white_mat := make_toon_mat(Color.WHITE, 0.02)
	var black_mat := make_toon_mat(OUTLINE_COLOR, 0.0)

	# 발 (2개)
	var foot_mesh := CylinderMesh.new()
	foot_mesh.top_radius = 0.06
	foot_mesh.bottom_radius = 0.09
	foot_mesh.height = 0.28
	_add_mesh(root, foot_mesh, feet_mat, Vector3(-0.18, 0.14, 0.0))
	_add_mesh(root, foot_mesh, feet_mat, Vector3(0.18, 0.14, 0.0))

	# 몸통
	var sphere := SphereMesh.new()
	sphere.radius = 0.45
	sphere.height = 0.9
	sphere.radial_segments = 14
	sphere.rings = 10
	_add_mesh(root, sphere, body_mat, Vector3(0.0, 0.56, 0.06), belly_scale)

	# 좌우 날개
	var wing_mesh := SphereMesh.new()
	wing_mesh.radius = 0.32
	wing_mesh.height = 0.64
	wing_mesh.radial_segments = 10
	wing_mesh.rings = 8
	var wing_l := _add_mesh(root, wing_mesh, wing_mat, Vector3(-0.42 * belly_scale.x, 0.56, 0.1), Vector3(0.38, 0.68, 1.15), Vector3(0, 0, 12))
	wing_l.name = "WingL"
	var wing_r := _add_mesh(root, wing_mesh, wing_mat, Vector3(0.42 * belly_scale.x, 0.56, 0.1), Vector3(0.38, 0.68, 1.15), Vector3(0, 0, -12))
	wing_r.name = "WingR"

	# 꼬리
	var tail_mesh := BoxMesh.new()
	tail_mesh.size = Vector3(0.36, 0.12, tail_len)
	_add_mesh(root, tail_mesh, wing_mat, Vector3(0.0, 0.52, 0.48 * belly_scale.z + tail_len * 0.3), Vector3.ONE, Vector3(18, 0, 0))

	# 목 털 / 목도리
	var neck_mesh := CylinderMesh.new()
	neck_mesh.top_radius = 0.24
	neck_mesh.bottom_radius = 0.28
	neck_mesh.height = 0.18
	_add_mesh(root, neck_mesh, neck_mat, Vector3(0.0, 0.88, -0.26))

	# 머리
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.29
	head_mesh.height = 0.58
	head_mesh.radial_segments = 12
	head_mesh.rings = 9
	_add_mesh(root, head_mesh, head_mat, Vector3(0.0, 1.12, -0.32))

	# 부리 (-Z 앞 방향)
	var beak_mesh := CylinderMesh.new()
	beak_mesh.top_radius = 0.01
	beak_mesh.bottom_radius = 0.11
	beak_mesh.height = 0.32
	_add_mesh(root, beak_mesh, beak_mat, Vector3(0.0, 1.09, -0.66), Vector3.ONE, Vector3(-90, 0, 0))

	# 초점 없는 광기 카툰 눈 (양쪽)
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.095
	eye_mesh.height = 0.19
	var pupil_mesh := SphereMesh.new()
	pupil_mesh.radius = 0.045
	pupil_mesh.height = 0.09
	_add_mesh(root, eye_mesh, white_mat, Vector3(-0.17, 1.19, -0.50))
	_add_mesh(root, eye_mesh, white_mat, Vector3(0.17, 1.19, -0.50))
	_add_mesh(root, pupil_mesh, black_mat, Vector3(-0.19, 1.20, -0.58))
	_add_mesh(root, pupil_mesh, black_mat, Vector3(0.19, 1.20, -0.58))

	Santa.wear(root,"boss")
	if species_id == "airforce_pigeon":
		var goggle_mat := make_toon_mat(Color("#ffd166"), 0.02)
		var strap := BoxMesh.new()
		strap.size = Vector3(0.46, 0.12, 0.16)
		_add_mesh(root, strap, goggle_mat, Vector3(0.0, 1.28, -0.45))
	elif species_id == "thief_pigeon":
		var bag_mat := make_toon_mat(Color("#e9c46a"), 0.03)
		var bag := SphereMesh.new()
		bag.radius = 0.24
		bag.height = 0.48
		_add_mesh(root, bag, bag_mat, Vector3(0.0, 0.84, 0.35))

	return root

## 현실 비율 카툰 3D 시민 모델 (키 약 2.8m — 비둘기의 약 5배! 다리·신발·몸통·팔·머리·바게트!)
static func build_citizen_visual() -> Node3D:
	var custom: Node3D = try_load_custom_glb("citizen", 2.80, 0.025)
	if custom != null:
		return custom
	var root := Node3D.new()
	var shirt_colors := [Color("#ff6b6b"), Color("#4ea8de"), Color("#f4a261"), Color("#9b5de5"), Color("#2ec4b6"), Color("#e9c46a")]
	var pants_colors := [Color("#2b2d42"), Color("#3d5a80"), Color("#495057"), Color("#5c4742")]
	var shirt_mat := make_toon_mat(shirt_colors[randi() % shirt_colors.size()], 0.05)
	var pants_mat := make_toon_mat(pants_colors[randi() % pants_colors.size()], 0.045)
	var shoe_mat := make_toon_mat(Color("#1e1e24"), 0.025)
	var skin_mat := make_toon_mat(Color("#f7d5b5"), 0.045)
	var hair_mat := make_toon_mat(Color("#2b2d42"), 0.045)
	var bread_mat := make_toon_mat(Color("#f4b942"), 0.035)

	# 양쪽 긴 다리 + 신발 (비둘기가 발밑으로 쏙 지나가는 압도적 스케일감!)
	var leg := CylinderMesh.new()
	leg.top_radius = 0.16
	leg.bottom_radius = 0.14
	leg.height = 1.15
	_add_mesh(root, leg, pants_mat, Vector3(-0.22, 0.65, 0))
	_add_mesh(root, leg, pants_mat, Vector3(0.22, 0.65, 0))

	var shoe := BoxMesh.new()
	shoe.size = Vector3(0.26, 0.16, 0.44)
	_add_mesh(root, shoe, shoe_mat, Vector3(-0.22, 0.08, -0.08))
	_add_mesh(root, shoe, shoe_mat, Vector3(0.22, 0.08, -0.08))

	# 상체
	var torso := CapsuleMesh.new()
	torso.radius = 0.40
	torso.height = 1.25
	_add_mesh(root, torso, shirt_mat, Vector3(0, 1.68, 0))

	# 양팔
	var arm := CapsuleMesh.new()
	arm.radius = 0.12
	arm.height = 0.85
	_add_mesh(root, arm, shirt_mat, Vector3(-0.50, 1.62, 0), Vector3.ONE, Vector3(0, 0, 10))
	_add_mesh(root, arm, shirt_mat, Vector3(0.50, 1.62, -0.1), Vector3.ONE, Vector3(25, 0, -10))

	# 머리 + 머리카락 (키 ~2.85m)
	var head := SphereMesh.new()
	head.radius = 0.35
	head.height = 0.72
	_add_mesh(root, head, skin_mat, Vector3(0, 2.52, 0))

	var hair := SphereMesh.new()
	hair.radius = 0.37
	hair.height = 0.42
	_add_mesh(root, hair, hair_mat, Vector3(0, 2.72, 0.03))

	# 손에 든 커다란 바게트 빵
	var baguette := CapsuleMesh.new()
	baguette.radius = 0.13
	baguette.height = 0.78
	_add_mesh(root, baguette, bread_mat, Vector3(0.58, 1.48, -0.35), Vector3.ONE, Vector3(30, 0, -18))
	return root

const MAMMALS := {
	"rat": preload("res://assets/models/rat_rig.glb"),
	"cat": preload("res://assets/models/cat_rig.glb"),
}

static func build_rat_visual() -> Node3D:
	return _mammal("rat")

static func build_cat_visual() -> Node3D:
	return _mammal("cat")

static func _mammal(kind: String) -> Node3D:
	var actor := Node3D.new()
	var model: Node3D = MAMMALS[kind].instantiate()
	actor.add_child(model)
	# Preserve the existing thumbnail and world length contract, excluding the tail.
	model.scale = Vector3.ONE * float(MODEL_LENGTH[kind]) / (1.28 if kind == "rat" else 1.05)
	var skeleton: Skeleton3D = model.find_children("*","Skeleton3D",true,false)[0]
	var socket := BoneAttachment3D.new()
	skeleton.add_child(socket)
	socket.bone_name = "Head"
	# ModelPhoto measures bounds before the character enters the tree.
	socket.transform = skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
	Santa.wear(socket,kind)
	actor.set_meta("skull",socket)
	var player: AnimationPlayer = model.find_children("*","AnimationPlayer",true,false)[0]
	actor.set_meta("mammal",player)
	for clip in [&"Idle",&"Run"]:
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	player.play(&"Idle")
	return actor

static func mammal_motion(actor: Node3D, clip: StringName) -> void:
	var player: AnimationPlayer = actor.get_meta("mammal")
	if player.assigned_animation != clip:
		player.play(clip,.085)
