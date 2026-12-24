// 소체의 뼈대. 이름과 개수(19)는 Godot SkeletonProfileHumanoid의 몸 뼈와 같다. 보조 뼈는 인물마다 덧붙인다.
// +X가 캐릭터의 왼쪽(정면에서 볼 때 화면 오른쪽), +Z가 앞.
import { blend, both, chain, makeRig } from '../../npc_baker/src/kit/bones.js';
import { dot, lerp, smooth, sub } from '../../npc_baker/src/util.js';

export const ARM = {
	shoulder: [0.034, 1.3, -0.03],
	upper: [0.138, 1.28, -0.026],
	lower: [0.21, 1.068, -0.027],
	hand: [0.3075, 0.8895, 0.005],
	tip: [0.3705, 0.744, 0.012],
};
export const LEG = {
	upper: [0.082, 0.862, 0.004],
	lower: [0.0725, 0.468, 0.004],
	foot: [0.075, 0.09, -0.024],
	tip: [0.085, 0.02, 0.085],
};

// [이름, 부모, 머리 위치, 꼬리 위치]
export const BONES = [
	['Hips', null, [0, 0.905, -0.002], [0, 0.985, 0.004]],
	['Spine', 'Hips', [0, 0.985, 0.004], [0, 1.115, 0.01]],
	['Chest', 'Spine', [0, 1.115, 0.01], [0, 1.315, -0.022]],
	['Neck', 'Chest', [0, 1.315, -0.022], [0, 1.398, -0.002]],
	['Head', 'Neck', [0, 1.398, -0.002], [0, 1.62, 0.011]],
	...both('Shoulder', 'Chest', ARM.shoulder, ARM.upper),
	...both('UpperArm', '*Shoulder', ARM.upper, ARM.lower),
	...both('LowerArm', '*UpperArm', ARM.lower, ARM.hand),
	...both('Hand', '*LowerArm', ARM.hand, ARM.tip),
	...both('UpperLeg', 'Hips', LEG.upper, LEG.lower),
	...both('LowerLeg', '*UpperLeg', LEG.lower, LEG.foot),
	...both('Foot', '*LowerLeg', LEG.foot, LEG.tip),
];
export const { BONE_INDEX, buildBones, pack } = makeRig(BONES);

// ── 가중치 ──────────────────────────────────────────────
// 전부 "위치의 함수"라서, 겹쳐 놓은 살과 옷도 같은 자리면 똑같이 움직인다. 이 몸에 입힐 옷도 같은 함수를 쓴다. 자리는 m

export const wHead = () => [['Head', 1]];

/** 몸통과 거기 입은 옷. 어깨는 빗장뼈를, 어깨 끝은 위팔도 조금 따라간다 */
export function wTorso([x, y]) {
	const base = chain(y, 'Hips', [
		['Spine', 0.955, 1.03],
		['Chest', 1.06, 1.17],
		['Neck', 1.32, 1.375],
	]);
	const s = x >= 0 ? 'Left' : 'Right';
	const ax = Math.abs(x);
	const collar = blend(base, [[s + 'Shoulder', 1]], smooth(0.045, 0.12, ax) * smooth(1.1, 1.22, y) * 0.7);
	return blend(collar, [[s + 'UpperArm', 1]], smooth(0.1, 0.165, ax) * smooth(1.2, 1.29, y) * 0.8);
}

/** 목: 턱 밑의 이음선(비스듬한 평면)에 닿으면 머리와 똑같이 움직인다 */
export function wNeck(p) {
	const rim = 1.388 - 0.17 * p[2];
	return blend(wTorso(p), [['Head', 1]], smooth(rim - 0.045, rim - 0.001, p[1]));
}

/** 팔을 따라 잰 위치 q(어깨 관절 0, 팔꿈치 1, 손목 2) */
function armParam([x, y, z]) {
	const q = [Math.abs(x), y, z];
	const seg = (a, b) => {
		const d = sub(b, a);
		return dot(sub(q, a), d) / dot(d, d);
	};
	const u = seg(ARM.upper, ARM.lower);
	const l = seg(ARM.lower, ARM.hand);
	return u < 1 && l < 0.5 ? Math.min(u, 1 + Math.max(0, l)) : 1 + l;
}
/**
 * 팔. 어깨둘레에서는 몸통에 입은 옷과 똑같이 움직여서, 팔을 들어도 옷과 살 사이가 벌어지지 않는다.
 * @param free 어깨둘레를 벗어나 팔뼈만 따라가는 정도(0~1)
 */
export function wArm(p, free = 1) {
	const s = p[0] >= 0 ? 'Left' : 'Right';
	const arm = chain(armParam(p), s + 'UpperArm', [
		[s + 'LowerArm', 0.82, 1.18],
		[s + 'Hand', 1.86, 2.08],
	]);
	return blend(wTorso(p), arm, free);
}

/** 다리와 반바지: 가랑이 가운데는 골반에 남고, 바깥으로 갈수록 넓적다리를 따라간다 */
export function wLeg([x, y]) {
	const s = x >= 0 ? 'Left' : 'Right';
	const leg = chain(-y, s + 'UpperLeg', [
		[s + 'LowerLeg', -0.515, -0.42],
		[s + 'Foot', -0.125, -0.07],
	]);
	const k = smooth(0.915, 0.79, y) * lerp(smooth(0, 0.05, Math.abs(x)), 1, smooth(0.795, 0.735, y));
	return blend([['Hips', 1]], leg, k);
}
