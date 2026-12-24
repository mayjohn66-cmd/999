// 뼈대를 세우고 정점 무게를 정리하는 공용 도구. 뼈 이름은 Godot SkeletonProfileHumanoid와 같다.
// +X가 캐릭터의 왼쪽(정면에서 볼 때 화면 오른쪽), +Z가 앞.
import * as THREE from 'three';
import { cross, norm, smooth, sub } from '../util.js';

/** +Y가 자식을 향하는 뼈 축. 팔은 앞(+Z), 다리는 앞(+Z)을 기준면으로 잡는다. */
function restBasis(a, b) {
	const y = norm(sub(b, a));
	const hint = Math.abs(y[2]) > 0.9 ? [0, 1, 0] : [0, 0, 1];
	const x = norm(cross(y, hint));
	const z = cross(x, y);
	const m = new THREE.Matrix4().makeBasis(new THREE.Vector3(...x), new THREE.Vector3(...y), new THREE.Vector3(...z));
	return new THREE.Quaternion().setFromRotationMatrix(m);
}

/** 좌우 한 쌍의 뼈. 부모 이름의 *는 Left/Right로 바뀐다. a, b는 왼쪽 뼈의 머리와 꼬리 */
export const both = (name, parent, a, b) => [
	['Left' + name, parent.replace('*', 'Left'), a, b],
	['Right' + name, parent.replace('*', 'Right'), [-a[0], a[1], a[2]], [-b[0], b[1], b[2]]],
];

/** 순서대로 이어진 뼈 사슬을 값 q의 경계들로 나눈다. stops = [[뼈, 시작, 끝], ...] */
export function chain(q, first, stops) {
	let w = [[first, 1]];
	for (const [bone, a, b] of stops) {
		const k = smooth(a, b, q);
		if (k <= 0) continue;
		w = w.map(([n, v]) => [n, v * (1 - k)]);
		w.push([bone, k]);
	}
	return w.filter((e) => e[1] > 1e-3);
}

export function blend(a, b, k) {
	if (k <= 0) return a;
	const m = new Map();
	for (const [n, v] of a) m.set(n, (m.get(n) || 0) + v * (1 - k));
	for (const [n, v] of b) m.set(n, (m.get(n) || 0) + v * k);
	return [...m].filter((e) => e[1] > 1e-3);
}

/** @param BONES [이름, 부모, 머리 위치, 꼬리 위치] 목록. 부모가 자식보다 먼저 온다 */
export function makeRig(BONES) {
	const BONE_INDEX = Object.fromEntries(BONES.map((b, i) => [b[0], i]));

	/** THREE.Bone 배열을 만든다. userData.rest = 기준 자세의 월드 회전(애니메이션 제작용). */
	function buildBones() {
		const bones = BONES.map(([name, , a, b]) => {
			const bone = new THREE.Bone();
			bone.name = name;
			bone.userData = {};
			bone._rest = restBasis(a, b);
			bone._pos = new THREE.Vector3(...a);
			return bone;
		});
		BONES.forEach(([, parent], i) => {
			const bone = bones[i];
			if (parent === null) {
				bone.position.copy(bone._pos);
				bone.quaternion.copy(bone._rest);
				return;
			}
			const p = bones[BONE_INDEX[parent]];
			p.add(bone);
			const inv = p._rest.clone().invert();
			bone.position.copy(bone._pos).sub(p._pos).applyQuaternion(inv);
			bone.quaternion.copy(inv).multiply(bone._rest);
		});
		bones.forEach((b) => (b._restLocal = b.quaternion.clone()));
		return bones;
	}

	/** three.js용 상위 4개 가중치로 정리. */
	function pack(w) {
		const top = [...w].sort((a, b) => b[1] - a[1]).slice(0, 4);
		const sum = top.reduce((s, e) => s + e[1], 0) || 1;
		const J = [0, 0, 0, 0];
		const W = [0, 0, 0, 0];
		top.forEach(([n, v], i) => {
			if (!(n in BONE_INDEX)) throw new Error('없는 뼈: ' + n);
			J[i] = BONE_INDEX[n];
			W[i] = v / sum;
		});
		return [J, W];
	}

	return { BONES, BONE_INDEX, buildBones, pack };
}
