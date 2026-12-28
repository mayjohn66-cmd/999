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
const GAITS := {
	"pigeon": Vector4(0.61, 0.085, 0.062, 0.035),
	"sparrow": Vector4(0.46, 0.069, 0.035, 0.021),
	"crow": Vector4(0.72, 0.095, 0.045, 0.028),
	"seagull": Vector4(0.68, 0.077, 0.025, 0.053),
}

# 광장이 멈추면 같이 멈추는 시계 (main.gd가 돌린다)
const CLOCK := " global uniform float plaza_time; "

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
// 무리가 아닌 한 마리(손님, 사진): 나는 정도, 고개를 돌리는 정도, [종 번호, 밝기, 씨앗]
uniform float flight = 0.0;
uniform float glance = 0.0;
uniform vec3 dress = vec3(0.0, 1.0, 0.0);
// 전용 모델이 있는 품종: 관절에 붙은 정도가 점마다 CUSTOM3에 있다 [다리, 숙이는 몸통, 머리, 돌리는 고개]
uniform bool jointed = false;
uniform vec4 joint = vec4(0.2, -0.02, 0.6, -0.2);    // 몸통을 숙이는 자리와 고개를 끄덕이는 자리 (y, z)
uniform vec3 bend = vec3(0.4, 0.2, 0.08);            // 쪼을 때 고개와 꽁지의 각도, 졸 때 내려앉는 깊이
// 종마다의 버릇 (animation_spec 3장): 1 부채 꼬리 살랑, 4 제자리에서 박자 타기, 6 가슴 펴고 걷기, 7 떠다니기와 도는 고리
uniform int habit = 0;
uniform vec2 rim = vec2(9.0, 14.0);    // 외곽선이 옅어지기 시작하는 거리와 다 사라지는 거리
// 무리가 셰이더로 움직이는 장면: 지붕에 내려앉기(layer 1), 하늘 띠(layer 2), 10억 마리의 소용돌이(march)
uniform int layer = 0;
uniform float clock = 0.0;
uniform float march = -1.0;
uniform vec3 storm = vec3(0.0, 0.0, -8.5);           // 소용돌이의 눈 아래 땅
varying flat vec3 coat;       // [비둘기 색 번호, 밝기, 새마다 다른 씨앗]
varying flat vec3 feather;    // 그림이 없는 깃의 색 (UV2.y에 접어 넣은 것)
varying vec3 skin_at;         // 몸에서의 자리: 반짝임과 무지개가 흐르는 길
varying float shine;          // 품종의 반짝이는 깃 1, 천사의 고리 2
const vec3 HALO = vec3(-0.025, 0.963, -0.184);       // 고리의 가운데

// 하늘 띠: 세 줄이 서로 엇갈려 돈다. 새가 늘어도 번호가 그대로라 자리가 튀지 않는다.
vec3 ribbon(float id, float time, vec2 noise) {
	float band = mod(id, 3.0);
	float t = fract((id + 1.0) * 0.61803399) * TAU + time * (0.28 + band * 0.046) + band * 1.27;
	float r = 20.0 + 2.6 * sin(t * 3.0 + time * 0.63) + 3.2 * noise.y;
	return vec3(r * cos(t), 12.55 + 2.2 * sin(2.0 * t + band * 1.84 + time * 0.21) + 1.1 * band + 1.27 * noise.x,
		-27.0 + 6.5 * sin(t) + 3.25 * band + noise.y * 1.8);
}

// 파도처럼 떠올라, 한 사람의 머리 위에서 깔때기 모양의 큰 소용돌이를 그린다. 안쪽은 낮고 빠르게, 바깥은 높고 느리게 돈다.
vec3 ring(vec3 spot, float f, float seed) {
	float stripe = fract(seed * 613.7);
	float rim_ = pow(stripe, 0.62);              // 0 소용돌이의 눈 … 1 바깥
	float a = seed * TAU + 0.28 * sin(3.0 * seed * TAU) + 2.6 * rim_ + f * mix(2.0, 0.5, rim_);
	float radius = mix(1.6, 16.0, rim_) * (1.0 + 0.06 * sin(5.0 * a + stripe * 18.0));
	float high = mix(5.2, 11.5, pow(rim_, 0.75)) + 1.5 * sin(seed * 211.0 + f * 1.1);
	vec3 round = storm + vec3(radius * cos(a), high, radius * sin(a));
	float charge = smoothstep(0.12, 2.3, f);
	spot.y += (layer == 2 ? 0.0 : 3.4 + 1.8 * stripe) * smoothstep(0.0, 0.45, f);
	spot = mix(spot, round, charge);
	spot.x += sin(PI * charge) * sin(seed * TAU + stripe * 23.0) * 5.0;
	spot.y += 1.6 * sin(PI * charge) * cos(seed * TAU * 3.0);
	return spot;
}

mat2 rotor(float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
}

// 부리(-Z)가 가는 쪽을 보게 세운다.
mat3 heading(vec3 way) {
	vec3 back = -normalize(way * vec3(1.0, 0.45, 1.0));
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), back));
	return mat3(right, cross(back, right), back);
}

void vertex() {
	vec2 state = flock ? INSTANCE_CUSTOM.xy : step_state;
	// ADR-032 군집: COLOR.a = 고개 좌우(0.5 정면). 소용돌이칠 때는 새마다 다른 씨앗이 들어온다.
	float look = !flock ? glance : march < 0.0 ? COLOR.a * 2.0 - 1.0 : 0.0;
	float dip = flock ? INSTANCE_CUSTOM.z : peck;
	float fly = flock ? INSTANCE_CUSTOM.w : flight;
	float bob = 0.0;
	mat4 place = MODEL_MATRIX;
	if (flock && (layer > 0 || march >= 0.0)) {
		float id = INSTANCE_CUSTOM.z;           // 하늘의 새는 종마다 따로 그려도 번호는 이어진다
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
	skin_at = VERTEX;
	float own = (flock ? COLOR.b : dress.z) * TAU;      // 새마다 버릇의 때가 다르다
	float calm = (1.0 - fly) * (1.0 - dip) * (1.0 - crouch);
	float pump = 0.0;
	float roll = 0.0;
	float proud = 0.0;
	if (habit == 7) {
		// 다리를 젓지 않고 땅에서 12cm까지 떠다닌다. 고리는 접시처럼 기우뚱거리며 돈다.
		weight *= fly;
		if (UV2.y > 1.5) {
			float spin = plaza_time * 2.6 + own;
			p.y += 0.22 * dot(p.xz - HALO.xz, vec2(cos(spin), sin(spin)));
			p.y += 0.012 * sin(plaza_time * 1.9 + own);
		}
	} else if (habit == 6) {
		proud = 0.17 * calm;
	} else if (habit == 4) {
		// 모두 한 박자(분당 105)에 맞춰 꾹 눌렸다 펴지고, 한 번은 왼쪽 한 번은 오른쪽으로 기운다.
		float still = calm * (1.0 - weight);
		pump = still * pow(abs(cos(PI * 1.75 * plaza_time)), 1.6);
		roll = 0.08 * still * sin(PI * 1.75 * plaza_time);
	}
	float leg = jointed ? CUSTOM3.x : (1.0 - smoothstep(0.085, 0.235, p.y)) * (1.0 - smoothstep(0.29, 0.45, p.z));
	float head = jointed ? CUSTOM3.z : smoothstep(0.54, 0.82, p.y);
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
	p.y += bob * (jointed ? head : smoothstep(0.55, 0.82, p.y));
	if (habit == 1) {
		// 부채 꼬리를 살랑살랑
		float fan = smoothstep(0.12, 0.36, VERTEX.z) * (1.0 - fly);
		float sway = sin(plaza_time * 5.4 + own) * fan;
		p.xy = vec2(0.0, 0.30) + rotor(sway * 0.21) * (p.xy - vec2(0.0, 0.30));
		p.x += sway * 0.035;
	}
	// 뒤뚱뒤뚱: 걸을 때 디딘 발 쪽으로 8도씩 기운다.
	roll -= sin(TAU * cycle) * 0.14 * weight;
	mat2 tip = rotor(roll * (1.0 - leg));
	p.xy = vec2(0.0, 0.12) + tip * (p.xy - vec2(0.0, 0.12));
	NORMAL.xy = tip * NORMAL.xy;
	if (jointed) {
		// 목을 축으로 두리번거리고(뒤로는 80도까지) 고개를 끄덕인다. 왕관, 고리, 안경도 머리와 함께 돈다.
		float way = look * 2.6;
		mat2 turn2 = rotor(-1.5 * sign(way) * (1.0 - exp(-abs(way))) * CUSTOM3.w);
		p.xz = vec2(0.0, joint.w) + turn2 * (p.xz - vec2(0.0, joint.w));
		NORMAL.xz = turn2 * NORMAL.xz;
		mat2 nod = rotor(-(dip * bend.x + 0.32 * pump + 0.12 * weight * sin(2.0 * TAU * cycle)) * head);
		p.yz = joint.zw + nod * (p.yz - joint.zw);
		NORMAL.yz = nod * NORMAL.yz;
	}
	// 나는 새: Flight 동작의 든 자세(CUSTOM0) · 편 자세(CUSTOM2) · 내린 자세(CUSTOM1)를 곡선으로 잇는다.
	float beat = sin(TAU * cycle);
	p += fly * (CUSTOM2.xyz + beat * 0.5 * (CUSTOM0.xyz - CUSTOM1.xyz) + beat * beat * (0.5 * (CUSTOM0.xyz + CUSTOM1.xyz) - CUSTOM2.xyz));
	p.y -= 0.05 * beat * fly;       // 날개를 내려치면 몸이 떠오른다
	float neck = jointed ? CUSTOM3.y : smoothstep(0.32, 0.66, p.y);
	float rump = jointed ? bend.y * (1.0 - leg) : 0.27 * smoothstep(0.10, 0.30, p.y);
	mat2 pitch = rotor(proud * (1.0 - leg) - dip * mix(rump, beak_angle, neck));
	vec2 pivot = jointed ? joint.xy : vec2(0.24, 0.0);
	p.yz = pivot + pitch * (p.yz - pivot);
	NORMAL.yz = pitch * NORMAL.yz;
	if (jointed) {
		// 웅크려 졸기: 배를 깔고 앉는다. 다리가 짧아 몸을 누르지 않고 내려앉기만 한다.
		p.y -= crouch * (bend.z * (1.0 - leg) + 0.05 * p.y);
	} else {
		// 두리번 · 깃털 고르기: 목부터 위를 세로축으로 비튼다 (등 뒤까지 ~150°). 날개(UV2.x)는 따라 돌지 않는다.
		float twist = look * 2.6 * smoothstep(0.44, 0.66, VERTEX.y) * (1.0 - UV2.x);
		mat2 yawm = mat2(vec2(cos(twist), -sin(twist)), vec2(sin(twist), cos(twist)));
		p.xz = yawm * p.xz;
		NORMAL.xz = yawm * NORMAL.xz;
		// 웅크려 졸기: 다리를 몸 속으로 접고 고개를 묻는다
		p.y = p.y * (1.0 - 0.32 * crouch) - crouch * 0.05 * smoothstep(0.44, 0.7, VERTEX.y);
	}
	p *= vec3(1.0 + 0.06 * pump * (1.0 - leg), 1.0 - 0.13 * pump, 1.0 + 0.06 * pump * (1.0 - leg));
	if (habit == 7) {
		p.y += calm * (0.075 + 0.045 * sin(plaza_time * 2.2 + own)) / length(place[1].xyz);
	}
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
	coat = flock ? COLOR.rgb : dress;
	shine = UV2.y;
	vec3 folded = mod(floor(vec3(UV2.y) / vec3(65536.0, 256.0, 1.0)), 256.0) / 255.0;
	feather = folded * folded;
}
"""

# 비둘기 8색 (ADR-046, pigeon_tiers.csv). 무리와 관절 모델이 이 한 코드로 칠해 같은 새로 보인다.
# 몸은 붉지 않은 곳이 모두 깃털이고(발은 붉다), 머리는 푸른 곳만 깃털이다(눈과 부리는 그대로 둔다).
const PLUMAGE := """
uniform vec3 coat_color[8];
uniform int coat_fx[8];
const vec3 SUN = vec3(-0.35, 0.67, 0.655);
const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

vec3 prism(float h) {
	return 0.5 + 0.5 * cos(TAU * (h + vec3(0.0, 0.33, 0.67)));
}

// 돌려주는 값은 빛을 받는 색, glow는 스스로 내는 빛
vec3 plumage(vec3 raw, int tier, float seed, vec3 at, vec3 normal, vec3 view, mat4 to_view, float now, out vec3 glow) {
	glow = vec3(0.0);
	float cool = smoothstep(0.10, 0.24, (raw.b - raw.r) / (raw.b + 0.03));
	float warm = smoothstep(0.02, 0.14, (raw.r - raw.b) / (raw.r + 0.03));
	float dyed = mix(1.0 - warm, cool, smoothstep(0.64, 0.72, at.y));
	float neck = cool * smoothstep(0.0, 0.14, (raw.g - raw.b) / (raw.g + 0.03));
	vec3 dye = coat_color[tier];
	int fx = coat_fx[tier];
	float light = dot(raw, LUMA) / 0.30;           // 원래 그림의 명암 (배가 밝고 날개 끝이 어둡다)
	float shade = pow(clamp(light, 0.02, 1.7), mix(0.60, 0.30, dot(dye, LUMA) / 0.6));
	if (tier == 0) {                                // 원래 그림에서 푸른빛을 덜고 목의 초록은 남긴다
		vec3 plain = raw * vec3(0.578, 0.658, 0.823);
		return mix(plain, dye * 0.92 * pow(light, 0.7), 0.60 * dyed * (1.0 - 0.75 * neck));
	}
	vec3 sun = normalize((to_view * vec4(SUN, 0.0)).xyz);
	float gleam = dot(normal, normalize(sun + view));
	vec3 done = dye;
	if (fx == 4) {                                  // rainbow_cycle
		done = mix(vec3(0.66), prism(at.y * 0.62 + at.z * 0.42 + seed - now * 0.10) * 0.66, 0.72);
	}
	done = mix(done, mix(done * 1.10, vec3(0.62), 0.22), neck) * 1.03 * shade;   // 목 깃은 같은 색의 밝은 띠
	if (fx == 1) {                                  // matte_tint: 배와 턱 밑이 살짝 밝다
		done = mix(done, vec3(0.62), 0.22 * smoothstep(0.60, 0.22, at.y));
	} else if (fx == 2) {                           // soft_gloss
		done += (0.20 * smoothstep(0.88, 0.985, gleam) + 0.06 * smoothstep(0.55, 0.95, gleam)) * mix(dye, vec3(0.62), 0.6);
	} else if (fx == 3) {                           // metallic_gold
		float turn = dot(normal, sun) * 0.5 + 0.5;
		vec3 metal = mix(vec3(0.42, 0.22, 0.05), dye * 1.02, smoothstep(0.12, 0.66, turn));
		metal = mix(metal, vec3(0.80, 0.74, 0.50), smoothstep(0.86, 0.99, gleam));
		done = metal * mix(shade, 1.0, 0.45);
		float sweep = abs(fract(at.y * 0.42 + at.z * 0.55 + seed - now * 0.32) - 0.5);
		glow = dyed * (0.05 * dye + vec3(0.72, 0.62, 0.36) * 0.40 * smoothstep(0.05, 0.0, sweep));
	} else if (fx == 4) {
		done += 0.12 * smoothstep(0.84, 0.98, gleam);
		glow = dyed * done * 0.10;
	}
	return mix(raw * vec3(0.86), done, dyed);
}
"""

# 전용 모델이 있는 품종의 빛깔. 넣은 그림을 그대로 쓰되, 광장의 화면 보정을 거꾸로 셈해 파일에서 보던 색으로 보이게 한다
# (동료 동물의 model_actor.gd와 같은 식). 황금 깃에는 빛줄기가 흐르고, 무지개 깃은 색이 천천히 돌고, 천사의 고리는 스스로 빛난다.
const BREED_COAT := """
uniform int breed_fx = 0;     // 3 황금, 4 무지개 (coat_fx와 같은 번호)
uniform float flow = 1.0;     // 0이면 빛과 색이 흐르지 않는다 (사진)
vec3 breed_coat(vec3 raw, float seed, vec3 at, vec3 normal, vec3 view, mat4 to_view, float now, out vec3 glow) {
	glow = vec3(0.0);
	now *= flow;
	float halo = smoothstep(1.2, 1.8, shine);
	float plume = clamp(shine, 0.0, 1.0) * (1.0 - halo);
	if (breed_fx == 4) {
		vec3 axis = vec3(0.57735);
		float turn = now * 0.55 + seed * TAU;
		vec3 spun = raw * cos(turn) + cross(axis, raw) * sin(turn) + axis * dot(axis, raw) * (1.0 - cos(turn));
		raw = mix(raw, clamp(spun, 0.0, 1.0), plume);
	}
	vec3 done = 1.08 * (0.56 * raw + 0.12 * raw * raw * raw * raw);
	if (breed_fx == 3) {
		vec3 sun = normalize((to_view * vec4(-0.35, 0.67, 0.655, 0.0)).xyz);
		done += plume * vec3(0.30, 0.25, 0.12) * smoothstep(0.80, 0.985, dot(normal, normalize(sun + view)));
		float sweep = abs(fract(at.y * 0.42 + at.z * 0.55 + seed - now * 0.32) - 0.5);
		glow = plume * vec3(0.29, 0.24, 0.13) * smoothstep(0.05, 0.0, sweep);
	}
	// 고리를 따라 밝은 빛이 돈다
	vec2 around = normalize(at.xz - HALO.xz + vec2(1e-5));
	float spin = now * 2.6 + seed * TAU;
	glow += halo * raw * (0.30 + 0.75 * pow(max(0.0, dot(around, vec2(cos(spin), sin(spin)))), 6.0));
	return done;
}
"""

const FX := ["matte","matte_tint","soft_gloss","metallic_gold","rainbow_cycle"]     # pigeon_tiers.csv의 shader_fx
static var _coats := []

## 광장의 화면 보정(filmic, 흰색 1)을 거꾸로 셈한 물감 색. 햇빛을 정면으로 받으면 화면에서 바로 그 색이 된다.
static func paint(c: Color) -> Vector3:
	var out := Vector3(c.r,c.g,c.b)
	for k in 3:
		out[k] = .56*out[k]+.12*pow(out[k],4.)
	return out

## 색표를 재질에 넣는다.
static func set_coats(mat: ShaderMaterial) -> void:
	if _coats.is_empty():
		var colors := PackedVector3Array()
		var kinds := PackedInt32Array()
		for tier in IncData.tiers():
			colors.append(paint(tier.color))
			kinds.append(FX.find(tier.fx))
		_coats = [colors,kinds]
	mat.set_shader_parameter("coat_color",_coats[0])
	mat.set_shader_parameter("coat_fx",_coats[1])

static var _flap_shaders := {}

## 무리의 비둘기 재질. sharp는 줄인 모델이 그림을 한 단계 선명하게 읽는 정도다. 눈동자가 원래 모델처럼 검게 남는다.
static func create_pigeon_flap_material(albedo_tex: Texture2D, outline_grow: float, sharp := 0.) -> ShaderMaterial:
	if not _flap_shaders.has("body"):
		var body := Shader.new()
		body.code = "shader_type spatial; render_mode diffuse_lambert, specular_disabled;" + CLOCK + BIRD_VERTEX + PLUMAGE + """
uniform float sharp = 0.0;
void fragment() {
	if (UV.x < -2.5) {
		ALBEDO = UV.x < -3.5 ? vec3(1.,.91,.75) : vec3(.83,.018,.027);
	} else {
		vec3 glow;
		vec3 raw = UV.x < -1.5 ? feather : texture(albedo_tex, UV, sharp).rgb;
		ALBEDO = plumage(raw, int(coat.x + 0.5), coat.z, skin_at, NORMAL, VIEW, VIEW_MATRIX, plaza_time, glow) * coat.y;
		EMISSION = glow * coat.y;
	}
}
"""
		_flap_shaders["body"] = body
		var line := Shader.new()
		line.code = "shader_type spatial; render_mode cull_front, unshaded;" + CLOCK + BIRD_VERTEX + """
void fragment() {
	ALBEDO = vec3(0.013, 0.013, 0.018);
}
"""
		_flap_shaders["outline"] = line
	var mat := ShaderMaterial.new()
	mat.shader = _flap_shaders["body"]
	mat.set_shader_parameter("albedo_tex", albedo_tex)
	mat.set_shader_parameter("sharp", sharp)
	mat.set_shader_parameter("flock", true)
	set_coats(mat)
	if outline_grow > 0.0:
		var outline := ShaderMaterial.new()
		outline.shader = _flap_shaders["outline"]
		outline.set_shader_parameter("outline_grow", outline_grow)
		outline.set_shader_parameter("flock", true)
		mat.next_pass = outline
	return mat

## 전용 모델이 있는 품종의 재질. flock이 아니면 손님이나 사진의 한 마리다 (pose_puppet).
static func breed_material(tier: int, outline_grow: float, sharp: float, flock := true) -> ShaderMaterial:
	if not _flap_shaders.has("breed"):
		var body := Shader.new()
		body.code = "shader_type spatial; render_mode diffuse_lambert, specular_disabled;" + CLOCK + BIRD_VERTEX + BREED_COAT + """
uniform float sharp = 0.0;
void fragment() {
	if (UV.x < -2.5) {
		ALBEDO = UV.x < -3.5 ? vec3(1.,.91,.75) : vec3(.83,.018,.027);
	} else {
		vec3 glow;
		ALBEDO = breed_coat(texture(albedo_tex, UV, sharp).rgb, coat.z, skin_at, NORMAL, VIEW, VIEW_MATRIX, plaza_time, glow) * coat.y;
		EMISSION = glow * coat.y;
	}
}
"""
		_flap_shaders["breed"] = body
	if not _flap_shaders.has("outline"):
		create_pigeon_flap_material(null,0.)
	var data := joints(tier)
	var mat := ShaderMaterial.new()
	mat.shader = _flap_shaders["breed"]
	mat.set_shader_parameter("albedo_tex",load(FLOCK_DIR+breed(tier)+".png"))
	mat.set_shader_parameter("sharp",sharp)
	mat.set_shader_parameter("breed_fx",FX.find(IncData.tiers()[tier].fx))
	if outline_grow>0.:
		var line := ShaderMaterial.new()
		line.shader = _flap_shaders["outline"]
		line.set_shader_parameter("outline_grow",outline_grow)
		mat.next_pass = line
	var layer := mat
	while layer:
		layer.set_shader_parameter("flock",flock)
		layer.set_shader_parameter("jointed",true)
		layer.set_shader_parameter("habit",tier if tier in [1,4,6,7] else 0)
		layer.set_shader_parameter("joint",Vector4(data.hip[0],data.hip[1],data.neck[0],data.neck[1]))
		layer.set_shader_parameter("beak_angle",data.bend[0])
		layer.set_shader_parameter("bend",Vector3(data.bend[1],data.tilt,data.sink))
		layer.set_shader_parameter("gait",Vector4(data.gait[0],data.gait[1],data.gait[2],data.gait[3]))
		layer = layer.next_pass as ShaderMaterial
	return mat

# Beak pitch at ground contact and reach per GLB.
const ACTIONS := {
	"pigeon": [1.02, 0.715],
	"sparrow": [0.94, 0.749],
	"crow": [0.91, 0.771],
	"seagull": [0.88, 0.760],
}
## 한 번 쪼고 고개를 드는 데 0.14초 (animation_spec 3장). STRIKE에 부리가 먹이에 닿는다.
const PECK := .14
const STRIKE := .054

static func peck_pulse(t: float) -> float:
	return smoothstep(0.,STRIKE,t)*(1.-smoothstep(.07,PECK,t))

## 먹을 때의 박자: 콕, 콕, 고개 들고 삼키기
static func pecking(t: float) -> float:
	t = fposmod(t,.66)
	return peck_pulse(t)+peck_pulse(t-.23)

## 내려앉은 뒤 t초의 키: 0.82로 눌렸다가 살짝 넘쳐 1로 돌아온다 (animation_spec 3장)
static func squash(t: float) -> float:
	return 1.-.18*exp(-t*9.)*cos(t*13.) if t<.5 else 1.

const Santa := preload("res://scripts/santa.gd")
const RIGS := {
	"seagull": preload("res://assets/models/seagull2_rig.glb"),
	"pigeon": preload("res://assets/models/pigeon2_rig.glb"),
	"sparrow": preload("res://assets/models/sparrow2_rig.glb"),
	"crow": preload("res://assets/models/crow2_rig.glb"),
}

## 가까이서 혼자 움직이는 비둘기. 무리의 새와 같은 모델, 같은 색이다.
static func pigeon(tier := 0) -> Node3D:
	return rigged_bird("pigeon",tier) if breed(tier)=="" else _puppet(tier)

static var _breeds := {}
static var _joints := {}

## 그 종의 전용 모델(pigeon_fantail …). 구워 둔 파일(tools/build_flock_lod.py)이 없으면 빈 글자: 길비둘기를 그 색으로 칠해 쓴다.
static func breed(tier: int) -> String:
	if not _breeds.has(tier):
		var id := String(IncData.tiers()[tier].model)
		_breeds[tier] = id if tier>0 and ResourceLoader.exists(FLOCK_DIR+id+".res") and ResourceLoader.exists(FLOCK_DIR+id+".png") else ""
	return _breeds[tier]

## 품종마다 다른 몸: 숙이는 자리와 각도, 걸음, 부리가 닿는 거리(reach), 몸 반지름(girth) … 모두 키를 1로 볼 때의 값이다.
static func joints(tier: int) -> Dictionary:
	if breed(tier)=="":
		return HOMELY
	if not _joints.has(tier):
		_joints[tier] = (load(FLOCK_DIR+breed(tier)+".res") as ArrayMesh).get_meta("joints")
	return _joints[tier]

const HOMELY := {"gait": [.61,.085,.062,.035], "reach": .66, "girth": .32}     # 길비둘기

## 가까이서 혼자 움직이는 비둘기의 부리가 닿는 거리 (키를 1로 볼 때)
static func strike(tier: int) -> float:
	return ACTIONS.pigeon[1] if breed(tier)=="" else joints(tier).reach

## 뼈대가 없는 품종 한 마리. 무리와 같은 셰이더로 움직여서 관절이 있는 새(rigged_bird)와 똑같이 부릴 수 있다.
static func _puppet(tier: int) -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = flock_mesh(breed(tier),Santa.enabled,0).mesh
	body.scale = Vector3.ONE*BIRD_TALL
	body.extra_cull_margin = 1.
	var coat := breed_material(tier,BIRD_LINE,-.5,false)
	body.material_override = coat
	root.add_child(body)
	var gait: Array = joints(tier).gait
	root.set_meta("species","pigeon")
	root.set_meta("gait",Vector4(gait[0],gait[1],gait[2],gait[3]))
	root.set_meta("coats",[coat] as Array[ShaderMaterial])
	root.set_meta("puppet",coat)
	set_tier(root,tier)
	return root

## step = [걸음이나 날갯짓의 자리 0~1, 걷는 정도], dip 쪼는 정도, fly 나는 정도, look 고개를 돌리는 정도(-1~1)
static func pose_puppet(bird: Node3D, step := Vector2.ZERO, dip := 0., fly := 0., look := 0.) -> void:
	var layer: ShaderMaterial = bird.get_meta("puppet")
	while layer:
		layer.set_shader_parameter("step_state",step)
		layer.set_shader_parameter("peck",dip)
		layer.set_shader_parameter("flight",fly)
		layer.set_shader_parameter("glance",look)
		layer = layer.next_pass as ShaderMaterial

## 관절이 있는 새의 동작 이름을 같은 길이의 자세로 바꾼다.
static func _act(bird: Node3D, clip: StringName, t: float) -> void:
	match clip:
		&"Peck":
			pose_puppet(bird,Vector2.ZERO,peck_pulse(t))
		&"Flap":        # 신이 나서 파닥인다
			pose_puppet(bird,Vector2(fposmod(t/.14,1.),0),0.,.5*smoothstep(0.,.08,t)*(1.-smoothstep(.27,.42,t)))
		&"Takeoff":
			pose_puppet(bird,Vector2(fposmod(t/.16,1.),0),0.,smoothstep(0.,.30,t))
		&"Flight":
			pose_puppet(bird,Vector2(t/.25,0),0.,1.)
		&"Landing":
			pose_puppet(bird,Vector2(fposmod(t/.20,1.),0),0.,1.-smoothstep(.12,.5,t))
		_:
			pose_puppet(bird)

# Each visitor gets its own player, sampled on the gameplay clock.
const BIRD_TALL := 1.30          # 관절이 있는 새는 배율이 1일 때 키가 1.30m다. 무리로 그리는 새(flock_mesh)는 1m
const BIRD_LINE := .0125         # 새의 외곽선 굵기 (키를 1로 볼 때)

static func rigged_bird(species: String, tier := 0) -> Node3D:
	var root := Node3D.new()
	var scene: PackedScene = RIGS[species]
	var model := scene.instantiate() as Node3D
	root.add_child(model)
	model.scale = Vector3.ONE * BIRD_TALL
	var mesh := model.get_node("Skeleton3D/" + species.capitalize() + "2") as MeshInstance3D
	mesh.extra_cull_margin = 1.0
	var coats: Array[ShaderMaterial] = []
	for surface in mesh.mesh.get_surface_count():
		var worn := mesh.get_active_material(surface) as StandardMaterial3D
		var painted: bool = mesh.mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR
		if species == "pigeon":
			var coat := _coat_material(worn.albedo_texture)
			coats.append(coat)
			mesh.set_surface_override_material(surface, coat)
			continue
		var mat := worn.duplicate() as StandardMaterial3D
		mat.vertex_color_use_as_albedo = painted
		mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		mat.next_pass = _get_outline_pass(BIRD_LINE)
		mesh.set_surface_override_material(surface, mat)
	Santa.attach(model.get_node("Skeleton3D"),species)
	root.set_meta("rig_player", model.get_node("AnimationPlayer"))
	root.set_meta("species", species)
	root.set_meta("gait", GAITS[species])
	root.set_meta("coats", coats)
	if species == "pigeon":
		set_tier(root,tier)
	sample_rigged_bird(root, &"Idle", 0.0)
	return root

## 비둘기의 색을 바꾼다. seed는 무지개와 반짝임이 새마다 다르게 흐르게 한다.
static func set_tier(pigeon_node: Node3D, tier: int, shade := 1., seed_value := 0.) -> void:
	for coat: ShaderMaterial in pigeon_node.get_meta("coats"):
		coat.set_shader_parameter("dress",Vector3(tier,shade,seed_value))

static var _coat_shader: Shader

static func _coat_material(picture: Texture2D) -> ShaderMaterial:
	if _coat_shader==null:
		_coat_shader = Shader.new()
		_coat_shader.code = "shader_type spatial; render_mode diffuse_lambert, specular_disabled;" + CLOCK + PLUMAGE + """
uniform sampler2D albedo_tex : source_color;
uniform bool painted = false;
uniform vec3 dress = vec3(0.0, 1.0, 0.0);
varying vec3 skin_at;
void vertex() {
	skin_at = VERTEX;
}
void fragment() {
	vec3 glow;
	vec3 raw = painted ? COLOR.rgb : texture(albedo_tex, UV).rgb;
	ALBEDO = plumage(raw, int(dress.x + 0.5), dress.z, skin_at, NORMAL, VIEW, VIEW_MATRIX, plaza_time, glow) * dress.y;
	EMISSION = glow * dress.y;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = _coat_shader
	mat.set_shader_parameter("painted",picture==null)
	if picture:
		mat.set_shader_parameter("albedo_tex",picture)
	set_coats(mat)
	mat.next_pass = _get_outline_pass(BIRD_LINE)
	return mat

static func sample_rigged_bird(bird: Node3D, clip: StringName, seconds: float) -> void:
	if bird.has_meta("puppet"):
		_act(bird,clip,seconds)
		return
	var player: AnimationPlayer = bird.get_meta("rig_player")
	if player.assigned_animation != clip:
		player.play(clip)
		player.pause()
	player.seek(clampf(seconds, 0.0, player.get_animation(clip).length), true)

## 콕, 콕, 신이 나서 파닥. 관절이 있는 새의 Peck은 0.27초짜리라 그만큼 빨리 넘긴다.
static func feed_bird(node: Node3D, t: float) -> void:
	if t < 0.51:
		var beat := t if t<.25 else t-.25
		sample_rigged_bird(node, &"Peck", beat if node.has_meta("puppet") else beat*.27/PECK)
	else:
		sample_rigged_bird(node, &"Flap", t - 0.51)

static func pose_bird(node: Node3D, distance: float, weight: float) -> void:
	var gait: Vector4 = node.get_meta("gait")
	var stride_scale: float = node.get_meta("stride_scale", node.scale.x)
	var cycle := fposmod(distance / (gait.x * BIRD_TALL * stride_scale), 1.0)
	if node.has_meta("puppet"):
		pose_puppet(node,Vector2(cycle,weight))
		return
	var player: AnimationPlayer = node.get_meta("rig_player")
	sample_rigged_bird(node, &"Walk" if weight > 0.01 else &"Idle", cycle * player.get_animation(&"Walk").length)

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

## 선형 색 하나를 실수 하나로 접는다. 셰이더(BIRD_VERTEX)가 되펴는 식과 짝이다.
static func fold_color(c: Color) -> float:
	return roundf(sqrt(clampf(c.r,0.,1.))*255.)*65536.+roundf(sqrt(clampf(c.g,0.,1.))*255.)*256.+roundf(sqrt(clampf(c.b,0.,1.))*255.)

static func unfold_color(v: float) -> Color:
	var n := int(v)
	var c := Vector3(n>>16&255,n>>8&255,n&255)/255.
	return Color(c.x*c.x,c.y*c.y,c.z*c.z)

## 무리에 쓰는 비둘기. level 0은 관절 모델을 선 자세로 굳힌 원래 모델이고, 1~4는 거기서 면만 줄인 모델이다
## (tools/build_flock_lod.py). 어느 단계든 점마다 나는 자세 셋(CUSTOM0~2)과 날개 뼈에 붙은 정도(UV2.x)가
## 들어 있어 같은 셰이더로 움직인다. 품종(pigeon_fantail …)은 다섯 단계를 모두 구워 두었고, 관절에 붙은 정도가 CUSTOM3에 더 있다.
static func flock_mesh(species: String, hat := false, level := 0) -> Dictionary:
	var key := "%s%d%s" % [species,level,"+" if hat else ""]
	if _flock_data.has(key):
		return _flock_data[key]
	var data := {}
	if species.begins_with("pigeon_"):
		var baked: ArrayMesh = load(FLOCK_DIR+species+".res")
		data = {"arrays":baked.surface_get_arrays(level),"albedo_tex":load(FLOCK_DIR+species+".png")}
		var fit: Array = baked.get_meta("joints").hat
		hat = hat and fit[3]>0.                # 볏, 왕관, 고리를 이미 쓴 새는 그대로 둔다
		if hat:
			_put_hat(data.arrays,preload("res://scripts/flock_lod.gd").hat_arrays([9,8,6,5,4][level],Vector3(fit[0],fit[1],fit[2]),fit[3]))
			hat = false
	elif level==0:
		data = _close_bird(species)
	else:
		data = {"arrays":(load(FLOCK_DIR+species+".res") as ArrayMesh).surface_get_arrays(level-1),"albedo_tex":load(FLOCK_DIR+species+".png")}
	if hat:
		_put_hat(data.arrays,preload("res://scripts/flock_lod.gd").hat_arrays([9,8,6,5,4][level]))
	var mesh := ArrayMesh.new()
	var format := (Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)|(Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)|(Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
	if data.arrays[Mesh.ARRAY_CUSTOM3]!=null:
		format |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data.arrays,[],{},format)
	_flock_data[key] = {"mesh":mesh,"albedo_tex":data.albedo_tex}
	return _flock_data[key]

## 모자는 정수리의 점을 따라 움직인다.
static func _put_hat(arrays: Array, extra: Array) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var base := points.size()
	var more: int = extra[Mesh.ARRAY_VERTEX].size()
	var joint: Variant = arrays[Mesh.ARRAY_CUSTOM3]
	var crown := 0
	for i in base:
		if points[i].y>points[crown].y and (joint==null or joint[i*4+2]>.98):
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
		if joint!=null:                   # 모자는 머리와 함께 움직인다
			joint.append_array(PackedFloat32Array([0.,1.,1.,1.]))
	if joint!=null:
		arrays[Mesh.ARRAY_CUSTOM3] = joint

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
	var attached := PackedVector2Array()  # [날개 뼈에 붙은 정도, 접어 넣은 깃 색]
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
			attached.append(Vector2(wing,fold_color(tone)))
			colors.append(Color.WHITE)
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

## Accessories go by creature id: tiers shifted when the roster grew from 18 to 30.
## 구구단 v4.0 — 18종 도심 생물 변종(닭둘기·메카비둘기·재벌 까마귀·요리사 쥐·삼색냥 등) 3D 빌더!
# Body length of each model at scale 1 (without tail feathers or a raised tail).
const MODEL_LENGTH := {"pigeon": .925496, "sparrow": 1.221568, "crow": 1.237210, "seagull": 1.335067, "rat": .80, "cat": 2.10}

static func species_of(creature_id: String) -> String:
	return creature_id.get_slice("_", 0)

static func build_variant_creature_visual(creature_id: String) -> Node3D:
	var species := species_of(creature_id)
	if species in ["rat", "cat"]:
		var actor := _mammal(species)
		preload("res://scripts/critter.gd").dress(actor, creature_id)
		return actor
	return rigged_bird(species)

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

const MAMMALS := {
	"rat": preload("res://assets/models/rat_rig.glb"),
	"cat": preload("res://assets/models/cat_rig.glb"),
}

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
