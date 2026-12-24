// 뼈대 — 이름은 Godot SkeletonProfileHumanoid와 같다. 치마·머리·리본 보조 뼈만 덧붙였다.
// +X가 캐릭터의 왼쪽(정면에서 볼 때 화면 오른쪽), +Z가 앞.
import { blend, both, chain, makeRig } from './kit/bones.js';
import { clamp, dot, smooth, sub } from './util.js';

export { blend } from './kit/bones.js';

const ARM = {
	shoulder: [0.032, 1.262, -0.03],
	upper: [0.124, 1.238, -0.035],
	lower: [0.2155, 1.033, -0.034],
	hand: [0.3135, 0.848, -0.021],
	tip: [0.372, 0.74, -0.018],
};
const LEG = {
	upper: [0.068, 0.9, 0.0],
	lower: [0.074, 0.452, 0.004],
	foot: [0.0745, 0.088, -0.026],
	tip: [0.0745, 0.02, 0.07],
};

// [이름, 부모, 머리 위치, 꼬리 위치]
export const BONES = [
	['Hips', null, [0, 0.93, -0.004], [0, 1.0, -0.004]],
	['Spine', 'Hips', [0, 1.0, -0.004], [0, 1.115, -0.008]],
	['Chest', 'Spine', [0, 1.115, -0.008], [0, 1.285, -0.026]],
	['Neck', 'Chest', [0, 1.285, -0.026], [0, 1.362, -0.008]],
	['Head', 'Neck', [0, 1.362, -0.008], [0, 1.62, 0.0]],
	...both('Shoulder', 'Chest', ARM.shoulder, ARM.upper),
	...both('UpperArm', '*Shoulder', ARM.upper, ARM.lower),
	...both('LowerArm', '*UpperArm', ARM.lower, ARM.hand),
	...both('Hand', '*LowerArm', ARM.hand, ARM.tip),
	...both('UpperLeg', 'Hips', LEG.upper, LEG.lower),
	...both('LowerLeg', '*UpperLeg', LEG.lower, LEG.foot),
	...both('Foot', '*LowerLeg', LEG.foot, LEG.tip),
	['Skirt_F', 'Hips', [0, 0.96, 0.09], [0, 0.55, 0.17]],
	['Skirt_B', 'Hips', [0, 0.96, -0.085], [0, 0.55, -0.165]],
	['Skirt_L', 'Hips', [0.11, 0.96, 0], [0.215, 0.55, 0]],
	['Skirt_R', 'Hips', [-0.11, 0.96, 0], [-0.215, 0.55, 0]],
	['ApronBow', 'Hips', [0, 0.985, -0.095], [0, 0.78, -0.15]],
	['Hair_Ahoge', 'Head', [-0.004, 1.603, 0.062], [0.01, 1.668, 0.045]],
	['Hair_Bun', 'Head', [0.084, 1.5885, -0.024], [0.102, 1.614, -0.05]],
	['Hair_F', 'Head', [0, 1.55, 0.11], [0, 1.45, 0.14]],
	['Hair_B', 'Head', [0, 1.5, -0.1], [0, 1.35, -0.11]],
	['Hair_L', 'Head', [0.115, 1.5, 0.01], [0.13, 1.36, 0.01]],
	['Hair_R', 'Head', [-0.115, 1.5, 0.01], [-0.13, 1.36, 0.01]],
	// 긴 머리: 어깨 앞으로 내려온 옆머리 둘과 등으로 흐르는 뒷머리
	['Hair_LockL', 'Head', [0.084, 1.41, 0.0], [0.084, 1.23, 0.07]],
	['Hair_LockR', 'Head', [-0.084, 1.41, 0.0], [-0.084, 1.23, 0.07]],
	['Hair_Back', 'Head', [0, 1.42, -0.11], [0, 1.13, -0.13]],
];

export const { BONE_INDEX, buildBones, pack } = makeRig(BONES);

// ── 가중치 ──────────────────────────────────────────────
// 전부 "위치의 함수"라서, 겹쳐 놓은 옷감(스웨터·앞치마·끈)도 같은 자리면 똑같이 움직인다.

export function wTorso(p) {
	const [x, y] = p;
	const base = chain(y, 'Hips', [
		['Spine', 0.985, 1.05],
		['Chest', 1.06, 1.17],
		['Neck', 1.27, 1.335],
	]);
	// 어깨 쪽은 쇄골·위팔을 조금 따라간다
	const s = x >= 0 ? 'Left' : 'Right';
	const ax = Math.abs(x);
	const up = smooth(1.1, 1.2, y);
	const sh = smooth(0.05, 0.12, ax) * up * 0.7;
	const ua = smooth(0.105, 0.16, ax) * up * 0.8;
	return blend(blend(base, [[s + 'Shoulder', 1]], sh), [[s + 'UpperArm', 1]], ua);
}

/** 팔을 따라 잰 위치 q(어깨 관절 0, 팔꿈치 1, 손목 2). */
function armParam(p) {
	const x = Math.abs(p[0]);
	const q = [x, p[1], p[2]];
	const seg = (a, b) => {
		const d = sub(b, a);
		return dot(sub(q, a), d) / dot(d, d);
	};
	const u = seg(ARM.upper, ARM.lower);
	const l = seg(ARM.lower, ARM.hand);
	return u < 1 && l < 0.5 ? Math.min(u, 1 + Math.max(0, l)) : 1 + l;
}

export function wArm(p) {
	const s = p[0] >= 0 ? 'Left' : 'Right';
	const q = armParam(p);
	const arm = chain(q, s + 'UpperArm', [
		[s + 'LowerArm', 0.84, 1.16],
		[s + 'Hand', 1.9, 2.08],
	]);
	// 어깨 가까이는 몸통 가중치로 자연스럽게 넘긴다
	return blend(arm, wTorso(p), 1 - smooth(-0.1, 0.3, q));
}

export function wLeg(p) {
	const s = p[0] >= 0 ? 'Left' : 'Right';
	return chain(-p[1], s + 'UpperLeg', [
		[s + 'LowerLeg', -0.5, -0.41],
		[s + 'Foot', -0.115, -0.075],
	]);
}

/** 치마: 허리에서 내려갈수록 네 방향 치마 뼈로. */
export function wSkirt(p) {
	const k = smooth(0.965, 0.72, p[1]) * 1;
	const a = Math.atan2(p[0] / 0.222, p[2] / 0.176);
	const f = Math.max(0, Math.cos(a)) ** 2;
	const b = Math.max(0, -Math.cos(a)) ** 2;
	const l = Math.max(0, Math.sin(a)) ** 2;
	const r = Math.max(0, -Math.sin(a)) ** 2;
	const rest = [['Skirt_F', f], ['Skirt_B', b], ['Skirt_L', l], ['Skirt_R', r]].filter((e) => e[1] > 1e-3);
	return blend(chain(p[1], 'Hips', [['Spine', 0.985, 1.05]]), rest, k);
}

export function wHead() {
	return [['Head', 1]];
}

export function wNeck(p) {
	return blend(wTorso(p), [['Head', 1]], smooth(1.33, 1.375, p[1]));
}

/** 머리카락: 끝으로 갈수록 방향별 머리 뼈. amount = 0(뿌리)~1(끝) */
export function wHair(p, amount) {
	const a = Math.atan2(p[0], p[2] + 0.0);
	const f = Math.max(0, Math.cos(a)) ** 2;
	const b = Math.max(0, -Math.cos(a)) ** 2;
	const l = Math.max(0, Math.sin(a)) ** 2;
	const r = Math.max(0, -Math.sin(a)) ** 2;
	const tip = [['Hair_F', f], ['Hair_B', b], ['Hair_L', l], ['Hair_R', r]].filter((e) => e[1] > 1e-3);
	return blend([['Head', 1]], tip, clamp(amount) * 0.9);
}

/** 어깨 앞의 긴 옆머리: 턱 높이부터 자기 뼈를 따른다 */
export const wLock = (p) => blend([['Head', 1]], [[p[0] >= 0 ? 'Hair_LockL' : 'Hair_LockR', 1]], smooth(1.44, 1.34, p[1]));
/** 등으로 흐르는 뒷머리 */
export const wBack = (p) => blend([['Head', 1]], [['Hair_Back', 1]], smooth(1.45, 1.31, p[1]));

export { ARM, LEG };
