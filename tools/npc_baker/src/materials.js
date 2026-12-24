// 미리보기용 툰 셰이더와 외곽선.
import * as THREE from 'three';

const VERT = /* glsl */ `
attribute vec3 shade;
attribute float bias;
varying vec2 vUv;
varying vec3 vN;
varying vec3 vView;
varying vec3 vShade;
varying vec3 vCol;
varying float vBias;
#include <common>
#include <morphtarget_pars_vertex>
#include <skinning_pars_vertex>
void main() {
	vUv = uv;
	vShade = shade;
	vBias = bias;
	vCol = color;
	#include <beginnormal_vertex>
	#include <morphnormal_vertex>
	#include <skinbase_vertex>
	#include <skinnormal_vertex>
	#include <defaultnormal_vertex>
	#include <begin_vertex>
	#include <morphtarget_vertex>
	#include <skinning_vertex>
	#include <project_vertex>
	vN = transformedNormal;
	vView = -mvPosition.xyz;
}
`;

const FRAG = /* glsl */ `
uniform sampler2D map;
uniform vec3 uLight;
uniform float uStep1;
uniform float uStep2;
uniform float uSoft;
uniform float uRim;
uniform float uFlat;
varying vec2 vUv;
varying vec3 vN;
varying vec3 vView;
varying vec3 vShade;
varying vec3 vCol;
varying float vBias;
uniform sampler2D normalMap;
uniform float uBump;
#include <common>

// 화면 미분으로 접선 틀을 세워 노멀맵을 얹는다(+Y가 그림의 위쪽 = v가 줄어드는 쪽)
vec3 bump(vec3 n, vec3 p, vec2 st) {
	vec3 t = texture2D(normalMap, st).xyz * 2.0 - 1.0;
	t.xy *= vec2(uBump, -uBump);
	vec3 q0 = dFdx(p);
	vec3 q1 = dFdy(p);
	vec2 s0 = dFdx(st);
	vec2 s1 = dFdy(st);
	vec3 a = cross(q1, n);
	vec3 b = cross(n, q0);
	vec3 T = a * s0.x + b * s1.x;
	vec3 B = a * s0.y + b * s1.y;
	float d = max(dot(T, T), dot(B, B));
	return d <= 0.0 ? n : normalize(T * (t.x * inversesqrt(d)) + B * (t.y * inversesqrt(d)) + n * t.z);
}

// 경계 한 줄을 화면 픽셀 폭만큼만 부드럽게 — 가까이서도 멀리서도 또렷하다
float band(float edge, float x) {
	float w = max(fwidth(x) * 0.8, uSoft);
	return smoothstep(edge - w, edge + w, x);
}

void main() {
	vec3 base = texture2D(map, vUv).rgb * vCol;
	vec3 n = normalize(vN);
	if (uBump > 0.0) n = bump(n, -vView, vUv);
	vec3 v = normalize(vView);
	float h = dot(n, uLight) * 0.5 + 0.5 - vBias;
	float lit = band(uStep1, h);
	float mid = band(uStep2, h);
	vec3 s1 = pow(vShade, vec3(2.2));
	vec3 s2 = s1 * mix(vec3(1.0), s1, 0.75);
	vec3 col = base * mix(mix(s2, s1, mid), vec3(1.0), lit);
	// 빛 받는 쪽 가장자리에만 얇게 도는 림
	float rim = 1.0 - max(dot(n, v), 0.0);
	float r = band(0.74, rim) * lit * smoothstep(0.1, 0.6, n.y * 0.5 + 0.5);
	col += (min(base * 1.25 + 0.035, vec3(1.0)) - col) * r * uRim;
	col = mix(col, base, uFlat);
	gl_FragColor = vec4(col, 1.0);
	#include <colorspace_fragment>
}
`;

export function toonMaterial(map, normalMap) {
	return new THREE.ShaderMaterial({
		name: 'Baker_Toon',
		vertexShader: VERT,
		fragmentShader: FRAG,
		vertexColors: true,
		uniforms: {
			map: { value: map },
			normalMap: { value: normalMap },
			uBump: { value: 0.5 },
			uLight: { value: new THREE.Vector3(-0.3, 0.7, 0.8).normalize() },
			uStep1: { value: 0.52 },
			uStep2: { value: 0.27 },
			uSoft: { value: 0.004 },
			uRim: { value: 0.6 },
			uFlat: { value: 0 },
		},
	});
}

const OUT_VERT = /* glsl */ `
attribute vec3 ink;
attribute vec3 hull;
attribute float line;
uniform float uWidth;
uniform vec2 uRes;
uniform vec2 uPx;
varying vec3 vInk;
varying float vLine;
#include <common>
#include <morphtarget_pars_vertex>
#include <skinning_pars_vertex>
void main() {
	vInk = ink;
	vLine = line;
	vec3 objectNormal = hull; // 각진 모서리에서도 선이 끊기지 않게 이어 붙인 법선
	#include <morphnormal_vertex>
	#include <skinbase_vertex>
	#include <skinnormal_vertex>
	#include <defaultnormal_vertex>
	#include <begin_vertex>
	#include <morphtarget_vertex>
	#include <skinning_vertex>
	#include <project_vertex>
	vec3 dirN = normalize(transformedNormal);
	#ifdef FLIP_SIDED
	dirN = -dirN; // three가 BackSide에서 뒤집어 둔 것을 되돌린다
	#endif
	// 실제 굵기(미터)를 기본으로 하되, 화면에서 uPx 픽셀 범위를 벗어나지 않게 잡는다
	vec4 off = projectionMatrix * vec4(mvPosition.xyz + dirN * uWidth, 1.0);
	vec2 a = gl_Position.xy / gl_Position.w;
	vec2 b = off.xy / off.w;
	vec2 d = (b - a) * uRes * 0.5;
	float worldPx = uWidth * projectionMatrix[1][1] * uRes.y * 0.5 / (projectionMatrix[3][3] > 0.5 ? 1.0 : gl_Position.w);
	float k = clamp(worldPx, uPx.x, uPx.y) / max(worldPx, 1e-4);
	gl_Position.xy += d / (uRes * 0.5) * k * line * gl_Position.w;
	gl_Position.z += 0.00004 * gl_Position.w;
}
`;

const OUT_FRAG = /* glsl */ `
varying vec3 vInk;
varying float vLine;
#include <common>
void main() {
	if (vLine < 0.02) discard; // 외곽선을 두지 않는 면
	gl_FragColor = vec4(vInk, 1.0);
	#include <colorspace_fragment>
}
`;

export function outlineMaterial() {
	return new THREE.ShaderMaterial({
		name: 'Baker_OutlinePreview',
		vertexShader: OUT_VERT,
		fragmentShader: OUT_FRAG,
		side: THREE.BackSide,
		uniforms: {
			uWidth: { value: 0.0019 },
			uPx: { value: new THREE.Vector2(0.9, 3.6) },
			uRes: { value: new THREE.Vector2(1024, 1024) },
		},
	});
}
