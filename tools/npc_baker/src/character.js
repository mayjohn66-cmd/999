// 파트들을 모아 스킨 메쉬로 굳힌다.
import * as THREE from 'three';
import { join } from './mesh.js';
import { buildBones, pack } from './rig.js';
import { buildHead } from './parts/head.js';
import { buildBun, buildHair } from './parts/hair.js';
import { buildLongHair } from './parts/hair_long.js';
import { buildLegs, buildNeck, buildSweater } from './parts/body.js';
import { buildLining, buildSkirt } from './parts/skirt.js';
import { buildApron, underApron } from './parts/apron.js';
import { buildArms } from './parts/arms.js';
import { buildShoes } from './parts/shoes.js';

function toGeometry(part) {
	const g = new THREE.BufferGeometry();
	const n = part.P.length;
	const f = (k, size, get) => {
		const a = new Float32Array(n * size);
		for (let i = 0; i < n; i++) {
			const v = get(i);
			if (size === 1) a[i] = v;
			else for (let c = 0; c < size; c++) a[i * size + c] = v[c];
		}
		g.setAttribute(k, new THREE.BufferAttribute(a, size));
	};
	f('position', 3, (i) => part.P[i]);
	f('normal', 3, (i) => part.N[i]);
	f('hull', 3, (i) => part.H[i]);
	f('uv', 2, (i) => part.UV[i]);
	f('shade', 3, (i) => part.SH[i]);
	f('bias', 1, (i) => part.S[i]);
	f('line', 2, (i) => [part.L[i], part.K[i]]);
	const ink = new Map();
	f('ink', 3, (i) => {
		const k = part.IK[i];
		if (!ink.has(k)) ink.set(k, new THREE.Color(k).toArray());
		return ink.get(k);
	});
	const J = new Uint16Array(n * 4);
	const W = new Float32Array(n * 4);
	for (let i = 0; i < n; i++) {
		if (!(part.W[i]?.reduce((s, [, k]) => s + k, 0) > 0.5)) throw new Error(`${part.name}: ${i}번 정점에 가중치가 없다`);
		const [j, w] = pack(part.W[i]);
		J.set(j, i * 4);
		W.set(w, i * 4);
	}
	g.setAttribute('skinIndex', new THREE.BufferAttribute(J, 4));
	g.setAttribute('skinWeight', new THREE.BufferAttribute(W, 4));
	g.setIndex(n > 65535 ? new THREE.BufferAttribute(new Uint32Array(part.I), 1) : new THREE.BufferAttribute(new Uint16Array(part.I), 1));
	const names = Object.keys(part.morph);
	if (names.length) {
		g.morphTargetsRelative = true;
		g.morphAttributes.position = names.map((k) => {
			const a = new Float32Array(n * 3);
			part.morph[k].forEach((d, i) => a.set(d, i * 3));
			const b = new THREE.BufferAttribute(a, 3);
			b.name = k;
			return b;
		});
	}
	return g;
}

/** 파트를 전부 만든다. 텍스처 채색과 메쉬 조립이 같은 파트를 나눠 쓴다. */
export function buildParts() {
	const body = [buildNeck(), buildSweater()];
	return {
		Head: [].concat(buildHead()),
		Hair: buildLongHair(),
		HairBob: [].concat(buildHair()),
		HairBun: buildBun(),
		Body: [...body, ...buildArms(), ...buildLegs(), ...buildShoes(), buildLining(), buildSkirt(underApron), ...buildApron(body)],
	};
}

export function buildCharacter(parts, material, outline) {
	const root = new THREE.Group();
	root.name = 'npc_baker';
	const bones = buildBones();
	root.add(bones[0]);
	root.updateMatrixWorld(true);
	const skeleton = new THREE.Skeleton(bones);
	const meshes = {};
	for (const k in parts) {
		const geo = toGeometry(join('Baker_' + k, parts[k]));
		const m = new THREE.SkinnedMesh(geo, material);
		m.name = 'Baker_' + k;
		m.frustumCulled = false;
		const o = new THREE.SkinnedMesh(geo, outline);
		o.name = m.name + '_Line';
		o.frustumCulled = false;
		o.renderOrder = -1;
		for (const s of [m, o]) {
			root.add(s);
			s.bind(skeleton, new THREE.Matrix4());
			s.updateMorphTargets();
		}
		// 외곽선 메쉬는 같은 표정값을 나눠 쓴다
		if (m.morphTargetInfluences) o.morphTargetInfluences = m.morphTargetInfluences;
		meshes[k] = m;
		meshes[k + '_Line'] = o;
	}
	return { root, bones, skeleton, meshes };
}
