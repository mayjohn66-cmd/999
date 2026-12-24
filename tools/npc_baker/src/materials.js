// 미리보기용 툰 셰이더와 외곽선.
import * as THREE from 'three';
import { LINE } from './mesh.js';

const VERT = /* glsl */ `
attribute vec3 shade;
attribute float bias;
varying vec2 vUv;
varying vec3 vN;
varying vec3 vShade;
varying float vBias;
#include <common>
#include <morphtarget_pars_vertex>
#include <skinning_pars_vertex>
void main() {
	vUv = uv;
	vShade = shade;
	vBias = bias;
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
}
`;

const FRAG = /* glsl */ `
uniform sampler2D map;
uniform vec3 uLight;
uniform float uStep1;
uniform float uStep2;
uniform float uSoft;
uniform float uFlat;
varying vec2 vUv;
varying vec3 vN;
varying vec3 vShade;
varying float vBias;
#include <common>

// 경계 한 줄을 화면 픽셀 폭만큼만 부드럽게 — 가까이서도 멀리서도 또렷하다
float band(float edge, float x) {
	float w = max(fwidth(x) * 0.8, uSoft);
	return smoothstep(edge - w, edge + w, x);
}

void main() {
	vec4 art = texture2D(map, vUv);
	vec3 base = art.rgb;
	vec3 n = normalize(vN);
	float h = dot(n, uLight) * 0.5 + 0.5 - vBias;
	float lit = min(band(uStep1, h), band(0.5, art.a * 2.0 - 1.0)); // 텍스처에 그려 둔 그늘(kit/cast.js). 불투명하면 없다
	float mid = band(uStep2, h);
	vec3 s1 = pow(vShade, vec3(2.2));
	vec3 s2 = s1 * mix(vec3(1.0), s1, 0.45);
	vec3 col = base * mix(mix(s2, s1, mid), vec3(1.0), lit);
	col = mix(col, base, uFlat);
	gl_FragColor = vec4(col, 1.0);
	#include <colorspace_fragment>
}
`;

export function toonMaterial(map) {
	return new THREE.ShaderMaterial({
		name: 'Baker_Toon',
		vertexShader: VERT,
		fragmentShader: FRAG,
		uniforms: {
			map: { value: map },
			uLight: { value: new THREE.Vector3(-0.3, 0.7, 0.8).normalize() },
			uStep1: { value: 0.52 },
			uStep2: { value: 0.27 },
			uSoft: { value: 0.004 },
			uFlat: { value: 0 },
		},
	});
}

const OUT_VERT = /* glsl */ `
attribute vec3 ink;
attribute vec3 hull;
attribute vec2 line; // 굵기 배율, 먹선이면 양쪽을 합친 배율. 외곽선이면 0 ~ -1 = 멀리서 덜 굵어지는 정도, -2 = 굵어지되 뒤로 물리는 선
uniform float uWidth;
uniform vec2 uRes;
uniform vec2 uPx;
uniform vec2 uThin;
uniform float uBack;
varying vec3 vInk;
varying float vLine;
varying float vPen;
varying float vWide;
varying vec3 vAt;
#include <common>
#include <morphtarget_pars_vertex>
#include <skinning_pars_vertex>
void main() {
	vInk = ink;
	vLine = line.x;
	vPen = line.y;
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
	// 실제 굵기(미터)를 기본으로 하되, 화면에서 uPx 픽셀 범위를 벗어나지 않게 잡는다. 내보내는 껍데기처럼 앞뒤로도 부풀려야 옷에 붙은 소품의 선이 끊기지 않는다
	float worldPx = uWidth * projectionMatrix[1][1] * uRes.y * 0.5 / (projectionMatrix[3][3] > 0.5 ? 1.0 : gl_Position.w);
	float calm = line.y < -1.5 ? 0.0 : min(line.y, 0.0);
	float k = clamp(worldPx, uPx.x * (1.0 + calm), uPx.y) / max(worldPx, 1e-4);
	// 먹선은 자리마다 굵기가 달라서 따로 붙잡는다: 너무 가늘어지면 점선처럼 끊겨 보이므로 uThin.x 픽셀로 받치고, 제 굵기가 uThin.y에도 못 미치면 지운다
	float ink = line.y * worldPx;
	if (line.y > 0.0) k = max(1.0, uThin.x / max(ink, 1e-4)) * smoothstep(uThin.y * 0.6, uThin.y * 1.4, ink);
	vec3 at = mvPosition.xyz + dirN * uWidth * k * line.x;
	vWide = worldPx * k * line.x;
	// 굵어진 먹선이 둥근 머리에 파묻히지 않게 그만큼 보는 쪽으로 당긴다
	vec3 eye = projectionMatrix[3][3] > 0.5 ? vec3(0.0, 0.0, 1.0) : normalize(-at);
	if (line.y > 0.0 && k > 1.0) at += eye * uWidth * line.y * (k - 1.0) * 0.7;
	// 가닥 가운데를 받치는 외곽선은 반대로 조금 물린다: 바로 밑의 겉면과 맞닿을 듯한 자리에서 점선처럼 새지 않고, 뒤가 트인 윤곽에만 남는다
	at -= eye * uBack * smoothstep(0.4, 1.0, -line.y);
	vAt = at;
	gl_Position = projectionMatrix * vec4(at, 1.0);
}
`;

const OUT_FRAG = /* glsl */ `
uniform float uEdge;
varying vec3 vInk;
varying float vLine;
varying float vPen;
varying float vWide;
varying vec3 vAt;
#include <common>
void main() {
	if (vLine < 0.02) discard; // 외곽선을 두지 않는 면
	if (vPen <= 0.0 && vWide < 0.3) discard; // 가늘어지는 끝은 점선으로 흩어지기 전에 끝낸다
	// 먹선 띠를 거의 옆날로 보면 화소 사이로 끊긴 점선이 되므로 지운다. 그 자리의 윤곽은 외곽선이 맡는다
	if (vPen > 0.0) {
		vec3 eye = isOrthographic ? vec3(0.0, 0.0, 1.0) : normalize(vAt);
		if (abs(dot(normalize(cross(dFdx(vAt), dFdy(vAt))), eye)) < uEdge) discard;
	}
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
			uWidth: { value: LINE },
			uPx: { value: new THREE.Vector2(1.1, 14) },
			uThin: { value: new THREE.Vector2(0.9, 0.3) },
			uBack: { value: 0.003 },
			uEdge: { value: 0.16 },
			uRes: { value: new THREE.Vector2(1024, 1024) },
		},
	});
}
