// 게임용 npc_baker.glb 내보내기.
// 미리보기의 툰 셰이더는 파일에 담을 수 없으므로, 어느 엔진에서나 그대로 보이는 표준 재질과
// 외곽선 껍데기(뒤집힌 메쉬)로 바꿔 담는다.
import * as THREE from 'three';
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js';
import { buildClips } from './anim.js';
import { inkSwatch } from './atlas.js';
import { join } from './mesh.js';
import { buildBones, pack } from './rig.js';

export const FILE = 'npc_baker.glb';
const LINE = 0.0019; // 외곽선 굵기(m)
const FULL = 65535;

const array = (Type, n, size, get) => {
	const a = new Type(n * size);
	for (let i = 0; i < n; i++) a.set(get(i), i * size);
	return a;
};

/** 뼈 번호와 무게. 무게는 정수로 바꿔도 합이 정확히 1이 되게 맞춘다. */
function skin(g, n, get) {
	const J = new Uint8Array(n * 4);
	const W = new Uint16Array(n * 4);
	for (let i = 0; i < n; i++) {
		const [j, w] = pack(get(i));
		const q = w.map((v) => Math.round(v * FULL));
		q[0] += FULL - q.reduce((s, v) => s + v, 0);
		J.set(j.map((b, k) => (q[k] ? b : 0)), i * 4);
		W.set(q, i * 4);
	}
	g.setAttribute('skinIndex', new THREE.BufferAttribute(J, 4));
	g.setAttribute('skinWeight', new THREE.BufferAttribute(W, 4, true));
}
const indices = (n, list) => new THREE.BufferAttribute(n > FULL ? new Uint32Array(list) : new Uint16Array(list), 1);

/** 화면에 보이는 겉면. 안 쓰는 정점은 버린다. */
function surface(part) {
	const seat = new Map();
	const id = part.I.map((i) => {
		if (!seat.has(i)) seat.set(i, seat.size);
		return seat.get(i);
	});
	const use = [...seat.keys()];
	const n = use.length;
	const g = new THREE.BufferGeometry();
	const vec = (size, get) => new THREE.BufferAttribute(array(Float32Array, n, size, (i) => get(use[i])), size);
	g.setAttribute('position', vec(3, (i) => part.P[i]));
	g.setAttribute('normal', vec(3, (i) => part.N[i]));
	g.setAttribute('uv', vec(2, (i) => part.UV[i]));
	skin(g, n, (i) => part.W[use[i]]);
	g.setIndex(indices(n, id));
	const names = Object.keys(part.morph);
	if (names.length) {
		g.morphTargetsRelative = true;
		g.morphAttributes.position = names.map((k) => {
			const a = vec(3, (i) => part.morph[k][i]);
			a.name = k;
			return a;
		});
	}
	return g;
}

/**
 * 노멀맵용 접선. 엔진마다 제각각 계산하지 않도록 파일에 담는다.
 * three는 v가 늘어나는 쪽(그림 아래)을 +로 보지만 glTF는 그림 위쪽이 +라서 부호를 뒤집는다.
 */
function tangents(g) {
	g.computeTangents();
	const t = g.attributes.tangent;
	const n = g.attributes.normal;
	const v = new THREE.Vector3();
	const m = new THREE.Vector3();
	for (let i = 0; i < t.count; i++) {
		v.fromBufferAttribute(t, i);
		m.fromBufferAttribute(n, i);
		// 단색 칸처럼 그림 방향이 없는 면은 아무 쪽이나 고른다
		if (v.lengthSq() < 0.5) v.set(0, 1, 0).cross(m).lengthSq() > 1e-4 ? v.normalize() : v.set(1, 0, 0);
		t.setXYZW(i, v.x, v.y, v.z, -t.getW(i) || 1);
	}
}

/** 외곽선: 겉면을 바깥으로 살짝 부풀리고 앞뒤를 뒤집은 껍데기. */
function shell(parts) {
	const seat = new Map();
	const list = [];
	const id = [];
	for (const part of parts) {
		const at = (i) => {
			const [p, h, k] = [part.P[i], part.H[i], LINE * part.L[i]];
			const q = [p[0] + h[0] * k, Math.max(0, p[1] + h[1] * k), p[2] + h[2] * k]; // 바닥 아래로는 나가지 않는다
			const w = part.W[i];
			const key = `${q.map((v) => Math.round(v * 2e5))}|${part.IK[i]}|${w.map(([b, v]) => b + Math.round(v * 500))}`;
			if (!seat.has(key)) {
				seat.set(key, list.length);
				list.push({ q, n: h.map((v) => -v), uv: inkSwatch(part.IK[i]), w });
			}
			return seat.get(key);
		};
		for (let t = 0; t < part.I.length; t += 3) {
			const [a, b, c] = [part.I[t], part.I[t + 1], part.I[t + 2]];
			if (Math.max(part.L[a], part.L[b], part.L[c]) < 0.02) continue; // 선을 두지 않는 면
			const f = [at(a), at(c), at(b)];
			if (f[0] !== f[1] && f[1] !== f[2] && f[0] !== f[2]) id.push(...f);
		}
	}
	const n = list.length;
	const g = new THREE.BufferGeometry();
	g.setAttribute('position', new THREE.BufferAttribute(array(Float32Array, n, 3, (i) => list[i].q), 3));
	g.setAttribute('normal', new THREE.BufferAttribute(array(Float32Array, n, 3, (i) => list[i].n), 3));
	g.setAttribute('uv', new THREE.BufferAttribute(array(Float32Array, n, 2, (i) => list[i].uv), 2));
	skin(g, n, (i) => list[i].w);
	g.setIndex(indices(n, id));
	return g;
}

export function standardMaterial(map, normalMap) {
	const m = new THREE.MeshStandardMaterial({ map, normalMap, roughness: 1, metalness: 0 });
	m.normalScale.y = -1; // 접선이 없는 미리보기 메쉬용. 파일에는 담기지 않는다
	m.name = 'Baker';
	return m;
}
export function unlitMaterial(map) {
	const m = new THREE.MeshBasicMaterial({ map });
	m.name = 'Baker';
	return m;
}

/**
 * @param art { color, normal } 그려 둔 텍스처(THREE.Texture)
 * @param o { bun, line, unlit } 옆머리 묶음 · 외곽선 껍데기 · 빛을 받지 않는 재질
 */
export function buildExportScene(parts, art, o) {
	const scene = new THREE.Scene();
	scene.name = 'npc_baker';
	const bones = buildBones();
	scene.add(bones[0]);
	scene.updateMatrixWorld(true);
	const skeleton = new THREE.Skeleton(bones);
	const paint = o.unlit ? unlitMaterial(art.color) : standardMaterial(art.color, art.normal);
	const ink = new THREE.MeshBasicMaterial({ map: art.color }); // 팔레트의 선 색 칸을 쓴다
	ink.name = 'Baker_Line';
	const stats = { triangles: 0, vertices: 0, line: 0, bones: bones.length };
	const add = (name, geometry, material) => {
		const m = new THREE.SkinnedMesh(geometry, material);
		m.name = name;
		scene.add(m);
		m.bind(skeleton, new THREE.Matrix4());
		stats[material === ink ? 'line' : 'triangles'] += geometry.index.count / 3;
		stats.vertices += geometry.attributes.position.count;
	};
	const whole = Object.fromEntries(Object.entries(parts).map(([k, v]) => [k, join('Baker_' + k, v)]));
	const main = ['Head', 'Hair', 'Body'];
	const skinOf = (k) => {
		const g = surface(whole[k]);
		if (!o.unlit) tangents(g);
		return g;
	};
	for (const k of main) add('Baker_' + k, skinOf(k), paint);
	if (o.line) add('Baker_Line', shell(main.map((k) => whole[k])), ink);
	if (o.bun) {
		add('Baker_HairBun', skinOf('HairBun'), paint);
		if (o.line) add('Baker_HairBun_Line', shell([whole.HairBun]), ink);
	}
	const clips = Object.values(buildClips(bones));
	// Godot은 이름 끝의 "-loop"를 떼고 반복 재생으로 불러온다
	for (const c of clips) if (c.name === 'Idle') c.name = 'Idle-loop';
	return { scene, clips, stats };
}

/** @returns {Promise<{ buffer: ArrayBuffer, stats: object }>} */
export async function exportGLB(parts, art, o = {}) {
	const { scene, clips, stats } = buildExportScene(parts, art, { bun: false, line: true, unlit: false, ...o });
	const exporter = new GLTFExporter();
	// 엔진이 텍스처를 꺼낼 때 쓰는 이름을 붙인다
	exporter.register((writer) => ({
		afterParse() {
			const { json } = writer;
			(json.textures || []).forEach((t) => (json.images[t.source].name = t.name));
			(json.skins || []).forEach((s) => (s.name = 'Baker_Skeleton'));
		},
	}));
	const buffer = await exporter.parseAsync(scene, { binary: true, animations: clips });
	return { buffer, stats: { ...stats, bytes: buffer.byteLength, clips: clips.map((c) => c.name) } };
}

export function download(buffer, name = FILE) {
	const url = URL.createObjectURL(new Blob([buffer], { type: 'model/gltf-binary' }));
	const a = document.createElement('a');
	a.href = url;
	a.download = name;
	document.body.append(a);
	a.click();
	a.remove();
	setTimeout(() => URL.revokeObjectURL(url), 10000);
}
