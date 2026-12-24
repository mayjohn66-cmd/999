// 게임용 .glb를 굽는 공용 도구.
// 미리보기의 툰 셰이더는 파일에 담을 수 없으므로, 어느 엔진에서나 그대로 보이는 표준 재질과
// 외곽선 껍데기(뒤집힌 메쉬)로 바꿔 담는다.
// toon으로 내보내면 노멀맵 대신 툰 셰이더가 쓰는 값을 정점에 싣는다. 게임의 scripts/npc_toon.gdshader가 읽는다.
import * as THREE from 'three';
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js';
import { LINE } from '../mesh.js';

const TOON_ART = 1024; // 게임에서는 화면 높이의 1/3쯤으로 서므로 텍스처를 반으로 줄인다
const FULL = 65535;

const array = (Type, n, size, get) => {
	const a = new Type(n * size);
	for (let i = 0; i < n; i++) a.set(get(i), i * size);
	return a;
};

const indices = (n, list) => new THREE.BufferAttribute(n > FULL ? new Uint32Array(list) : new Uint16Array(list), 1);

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

/** @param name 엔진에서 보이는 재질 이름 */
export function standardMaterial(map, normalMap, name) {
	const m = new THREE.MeshStandardMaterial({ map, normalMap, roughness: 1, metalness: 0 });
	m.normalScale.y = -1; // 접선이 없는 미리보기 메쉬용. 파일에는 담기지 않는다
	m.name = name;
	return m;
}
export function unlitMaterial(map, name) {
	const m = new THREE.MeshBasicMaterial({ map });
	m.name = name;
	return m;
}

/**
 * 한 뼈대에 묶인 파트들을 파일로 굽는 함수들을 돌려준다.
 * @param rig makeRig이 돌려준 { buildBones, pack }
 * @param inkSwatch 외곽선 색 → 팔레트 칸의 UV
 * @param name 파일 안에서 쓰는 이름들의 앞부분. 메쉬는 name_부위, 재질은 name과 name_Line, 뼈대는 name_Skeleton
 * @param root 장면(뿌리 노드)의 이름
 */
export function makeExporter({ buildBones, pack }, inkSwatch, { name, root }) {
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
	/** 화면에 보이는 겉면. 안 쓰는 정점은 버린다. */
	function surface(part, toon) {
		const seat = new Map();
		const id = part.skin.map((i) => {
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
		if (toon) {
			// 그늘에서 곱할 색과 그늘이 지기 쉬운 정도
			const byte = (i) => [...part.SH[use[i]].map((v) => Math.round(v * 255)), 255];
			g.setAttribute('color', new THREE.BufferAttribute(array(Uint8Array, n, 4, byte), 4, true));
			g.setAttribute('uv1', vec(2, (i) => [part.S[i], 0]));
		}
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
	 * 외곽선: 겉면을 바깥으로 살짝 부풀리고 앞뒤를 뒤집은 껍데기. 머리카락의 먹선도 여기서 양옆으로 벌어진다.
	 * toon이면 부풀리지 않고 방향(법선)과 굵기 배율만 담는다. 화면에서의 굵기는 셰이더가 정한다.
	 */
	function shell(parts, toon) {
		const seat = new Map();
		const list = [];
		const id = [];
		for (const part of parts) {
			const at = (i) => {
				const [p, h, k] = [part.P[i], part.H[i], toon ? 0 : LINE * part.L[i]];
				const q = [p[0] + h[0] * k, Math.max(0, p[1] + h[1] * k), p[2] + h[2] * k]; // 바닥 아래로는 나가지 않는다
				const w = part.W[i];
				const key = `${q.map((v) => Math.round(v * 2e5))}|${part.IK[i]}|${w.map(([b, v]) => b + Math.round(v * 500))}|${toon ? [part.L[i], part.K[i], ...h.map((v) => Math.round(v * 200))] : ''}`;
				if (!seat.has(key)) {
					seat.set(key, list.length);
					list.push({ q, n: toon ? h : h.map((v) => -v), uv: inkSwatch(part.IK[i]), w, line: [part.L[i], part.K[i]] });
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
		if (toon) g.setAttribute('uv1', new THREE.BufferAttribute(array(Float32Array, n, 2, (i) => list[i].line), 2));
		skin(g, n, (i) => list[i].w);
		g.setIndex(indices(n, id));
		return g;
	}

	/**
	 * @param art { color, normal, burnt } 그려 둔 텍스처(THREE.Texture). color의 알파에 그늘을 담았으면, 툰이 아닌 재질에는 그늘을 색에 곱해 둔 burnt를 쓴다
	 * @param list [{ key: 부위 이름, part }] 순서대로 메쉬가 된다. groups가 있으면 외곽선 껍데기를 나눠 담는다
	 * @param groups [{ key: 외곽선 메쉬 이름, of: [부위 이름, ...] }]
	 * @param clips (bones) → AnimationClip 목록
	 * @param o { line, unlit, toon } 외곽선 껍데기 · 빛을 받지 않는 재질 · 게임 툰 셰이더용(앞의 둘 대신)
	 */
	function buildScene(art, list, groups, clips, o) {
		const scene = new THREE.Scene();
		scene.name = root;
		const bones = buildBones();
		scene.add(bones[0]);
		scene.updateMatrixWorld(true);
		const skeleton = new THREE.Skeleton(bones);
		const flat = o.unlit || o.toon;
		const line = o.line || o.toon;
		const color = (!o.toon && art.burnt) || art.color;
		const paint = flat ? unlitMaterial(color, name) : standardMaterial(color, art.normal, name);
		const ink = new THREE.MeshBasicMaterial({ map: color }); // 팔레트의 선 색 칸을 쓴다
		ink.name = name + '_Line';
		const stats = { triangles: 0, vertices: 0, line: 0, bones: bones.length };
		const add = (key, geometry, material) => {
			const m = new THREE.SkinnedMesh(geometry, material);
			m.name = `${name}_${key}`;
			scene.add(m);
			m.bind(skeleton, new THREE.Matrix4());
			stats[material === ink ? 'line' : 'triangles'] += geometry.index.count / 3;
			stats.vertices += geometry.attributes.position.count;
		};
		const byKey = Object.fromEntries(list.map((e) => [e.key, e.part]));
		for (const { key, of } of groups) {
			for (const k of of) {
				const g = surface(byKey[k], o.toon);
				if (!flat) tangents(g);
				add(k, g, paint);
			}
			if (line) add(key, shell(of.map((k) => byKey[k]), o.toon), ink);
		}
		const made = clips(bones);
		// Godot은 이름 끝의 "-loop"를 떼고 반복 재생으로 불러온다
		for (const c of made) if (c.name === 'Idle') c.name = 'Idle-loop';
		return { scene, clips: made, stats };
	}

	/** @returns {Promise<{ buffer: ArrayBuffer, stats: object }>} */
	async function writeGLB({ scene, clips, stats }, o) {
		const exporter = new GLTFExporter();
		// 엔진이 텍스처를 꺼낼 때 쓰는 이름을 붙인다
		exporter.register((writer) => ({
			afterParse() {
				const { json } = writer;
				(json.textures || []).forEach((t) => (json.images[t.source].name = t.name));
				(json.skins || []).forEach((s) => (s.name = name + '_Skeleton'));
			},
		}));
		const buffer = await exporter.parseAsync(scene, { binary: true, animations: clips, maxTextureSize: o.toon ? TOON_ART : Infinity });
		return { buffer, stats: { ...stats, bytes: buffer.byteLength, clips: clips.map((c) => c.name) } };
	}

	return { buildScene, writeGLB };
}

export function download(buffer, name) {
	const url = URL.createObjectURL(new Blob([buffer], { type: 'model/gltf-binary' }));
	const a = document.createElement('a');
	a.href = url;
	a.download = name;
	document.body.append(a);
	a.click();
	a.remove();
	setTimeout(() => URL.revokeObjectURL(url), 10000);
}
