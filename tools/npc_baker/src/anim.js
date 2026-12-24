// 동작 두 개(Idle · Greet). 굽는 방법과 회전을 적는 규칙은 kit/motion.js에 있다.
// 치마·머리·리본은 용수철로 뒤따라오게 한다.
import * as THREE from 'three';
import { breath, FRONT, makeMotion, pair, RAD, rot, settle, turn, via, wink } from './kit/motion.js';
import { ARM, BONES, BONE_INDEX, LEG } from './rig.js';
import { clamp, smooth, TAU } from './util.js';

const { Quaternion, Vector3 } = THREE;

// ── 뒤따라오는 것들(용수철) ──
// [뼈, 빠르기(rad/s), 멈추는 힘, 바람 세기(도), 바람 어긋남, 가슴을 따라가는 정도(어깨와 등에 얹힌 긴 머리)]
const SPRINGS = [
	['Skirt_F', 9, 0.4, 0.5, 0.0],
	['Skirt_B', 9, 0.4, 0.9, 1.7],
	['Skirt_L', 9, 0.4, 0.8, 0.8],
	['Skirt_R', 9, 0.4, 0.8, 2.6],
	['ApronBow', 11, 0.28, 2.0, 0.5],
	['Hair_Ahoge', 12, 0.16, 3.2, 1.1],
	['Hair_Bun', 24, 0.3, 0.3, 0.0],
	['Hair_F', 15, 0.36, 0.7, 0.4],
	['Hair_B', 13, 0.34, 1.3, 2.1],
	['Hair_L', 13, 0.32, 1.4, 1.2],
	['Hair_R', 13, 0.32, 1.4, 2.9],
	['Hair_LockL', 11, 0.5, 0.5, 0.9, 0.8],
	['Hair_LockR', 11, 0.5, 0.5, 2.4, 0.8],
	['Hair_Back', 9, 0.5, 0.6, 1.6, 0.7],
];

/** 오른손바닥은 기준 자세에서 허벅지 쪽을 비스듬히 본다 */
const { armPose, bake, toClip } = makeMotion({ BONES, BONE_INDEX }, { ARM, LEG, palm: [0.8, -0.6, 0], springs: SPRINGS });

// ── 서 있는 기본 자세: 힘을 조금 뺀 어깨, 몸 옆으로 내린 팔 ──
function stance() {
	const p = {
		hips: new Vector3(0.004, -0.0025, 0),
		Hips: rot(0, 0, 0.5),
		Spine: rot(1.4, 0, -0.7),
		Chest: rot(0.4, 0, -0.3),
		Neck: rot(2.4, 0, 0.3),
		Head: rot(-1.2, 0, 1.6),
		LeftShoulder: rot(0, 0, -1.2),
		RightShoulder: rot(0, 0, 1.2),
		LeftUpperArm: rot(-4, 0, -9),
		RightUpperArm: rot(-4, 0, 9),
		LeftLowerArm: rot(-13, 0, -2),
		RightLowerArm: rot(-13, 0, 2),
		LeftHand: rot(-4, 0, -3),
		RightHand: rot(-4, 0, 3),
		Blink: 0,
		Smile: 0,
		wind: 0,
	};
	return p;
}
const IDLE_TIME = 8;
function idlePose(t) {
	const p = stance();
	const w = TAU / IDLE_TIME;
	const s = (k, ph = 0) => Math.sin(w * k * t + ph);
	const b = breath(t);
	const b2 = breath(t - 0.18); // 어깨·팔은 가슴보다 살짝 늦게
	p.hips.x += 0.005 * s(1);
	p.hips.y -= 0.0004 * (1 - b);
	turn(p, 'Hips', 0, 0.7 * s(1, 0.4), -0.45 * s(1));
	turn(p, 'Spine', 0.5 * b, -0.4 * s(1, 0.4), 0.7 * s(1, -0.2));
	turn(p, 'Chest', -1.7 * b, -0.5 * s(1, 0.2), 0.35 * s(1, -0.4));
	turn(p, 'Neck', 0.8 * b, 0.6 * s(1, -0.3), -0.3 * s(1, -0.5));
	turn(p, 'Head', 0.5 * b2 + 0.9 * s(2, 1.1), 1.9 * s(1, -0.7), 1.1 * s(1, -0.9) + 0.4 * s(2, 0.3));
	pair(p, 'Shoulder', 0, 0, 1.5 * b2);
	pair(p, 'UpperArm', -0.7 * b2, 0, -1.1 * b2);
	turn(p, 'LeftUpperArm', 1.2 * s(1, -0.6), 0, 0.7 * s(1, -0.8));
	turn(p, 'RightUpperArm', 1.2 * s(1, 0.5), 0, 0.7 * s(1, -0.8));
	turn(p, 'LeftLowerArm', 1.6 * s(1, -1.1) - 0.8 * b2, 0, 0);
	turn(p, 'RightLowerArm', 1.6 * s(1, 0) - 0.8 * b2, 0, 0);
	turn(p, 'LeftHand', 2.2 * s(1, -1.6), 0, 1.4 * s(2, -0.4));
	turn(p, 'RightHand', 2.2 * s(1, -0.5), 0, 1.4 * s(2, -1.2));
	// 피곤한 사람의 느린 눈: 한 번은 가볍게, 한 번은 스르르 내려왔다가
	const heavy = 0.42 * smooth(5.0, 5.75, t) * (1 - smooth(5.95, 6.3, t));
	p.Blink = Math.max(wink(t, 1.5), wink(t, 3.1, 0.09, 0.03, 0.18), heavy, wink(t, 5.78, 0.12, 0.09, 0.32));
	p.wind = 1;
	return p;
}

const GREET_TIME = 3;
const WAVE = armPose([-0.6, -0.74, 0.3], [-0.35, 0.45, 0.82], [-0.2, 0.95, 0.24], [0.16, -0.18, 1], [-0.1, 0.97, 0.2], [0.14, -0.15, 1]);
// 올라가는 길목: 팔꿈치를 굽혀 손을 배 앞으로 가져온다
const LIFT = armPose([-0.42, -0.86, 0.3], [0, 0.3, 0.95], [-0.22, 0.1, 0.97], [0.75, -0.5, 0.2], [-0.12, 0.2, 0.97], [0.7, -0.5, 0.2]);

function greetPose(t) {
	const p = stance();
	const T = GREET_TIME;
	const up = (d) => settle(0.1 + d, 0.62 + d, t) * (1 - smooth(1.98 + d, 2.62 + d, t));
	const on = smooth(0.1, 0.6, t) * (1 - smooth(2.05, 2.75, t)); // 몸 전체의 인사 정도
	const dip = Math.sin(Math.PI * clamp(t / 0.42)) * (t < 0.42 ? 1 : 0); // 시작할 때 살짝 가라앉는 예비 동작
	const nod = smooth(1.02, 1.3, t) * (1 - smooth(1.42, 1.86, t));
	const life = Math.sin(Math.PI * clamp(t / T));

	p.hips.x += 0.011 * on;
	p.hips.y -= 0.0035 * dip + 0.0025 * nod;
	turn(p, 'Hips', 0.4 * nod, -1.2 * on, 1.1 * on);
	turn(p, 'Spine', 1.2 * dip + 1.6 * nod, 0.6 * on, -1.8 * on);
	turn(p, 'Chest', -1.8 * on * (1 - nod) + 1.6 * nod + 0.8 * dip, 1.4 * on, -1.6 * on);
	turn(p, 'Neck', 3 * nod, -0.6 * on, 1.8 * on);
	turn(p, 'Head', 7.5 * nod - 1.6 * on * (1 - nod) + 1.2 * dip, -1.5 * on, 6.2 * on - 1.2 * nod);

	// 오른팔: 위팔이 먼저, 아래팔과 손이 조금씩 늦게 따라온다
	const [ku, kf, kh] = [up(0), up(0.05), up(0.1)];
	p.RightShoulder.premultiply(rot(0, 0, -4.5 * ku));
	p.RightUpperArm = via(p.RightUpperArm, LIFT.upper, WAVE.upper, ku);
	p.RightLowerArm = via(p.RightLowerArm, LIFT.lower, WAVE.lower, kf);
	p.RightHand = via(p.RightHand, LIFT.hand, WAVE.hand, kh);
	if (ku > 1) p.RightUpperArm.premultiply(rot(0, 0, -10 * (ku - 1)));
	// 손 흔들기: 팔꿈치에서 세 번, 손목은 반 박자 뒤에
	const env = smooth(0.5, 0.78, t) * (1 - smooth(1.8, 2.12, t));
	const swing = (d) => Math.sin(TAU * 2.35 * (t - 0.52 - d)) * env;
	const spin = (bone, parentRot, deg) => {
		// 정면을 축으로 흔든다: 부모가 돈 만큼 축을 되돌려서 건다
		const axis = FRONT.clone().applyQuaternion(parentRot.clone().invert());
		p[bone].premultiply(new Quaternion().setFromAxisAngle(axis, deg * RAD));
	};
	spin('RightLowerArm', p.RightUpperArm, 11 * swing(0));
	spin('RightHand', p.RightUpperArm.clone().multiply(p.RightLowerArm), 13 * swing(0.07));
	turn(p, 'RightUpperArm', 0, 0, 1.4 * swing(-0.03));

	// 왼팔은 몸이 기우는 만큼만 자연스럽게
	turn(p, 'LeftUpperArm', -1.5 * on, 0, 2.2 * on);
	turn(p, 'LeftLowerArm', -5 * on, 0, 0);
	turn(p, 'LeftHand', 3 * on - 3 * nod, 0, 0);

	// 눈웃음: 고개를 끄덕이는 동안 지그시 감는다
	p.Blink = smooth(0.92, 1.12, t) * (1 - smooth(1.66, 1.98, t));
	p.Smile = smooth(0.15, 0.55, t) * (1 - smooth(2.45, 2.95, t));
	p.wind = 0.6 * life;
	return p;
}

export function buildClips(bones, faces = ['Baker_Head']) {
	return {
		Idle: toClip('Idle', bake(idlePose, IDLE_TIME, 15, true), bones, faces),
		Greet: toClip('Greet', bake(greetPose, GREET_TIME, 30, false), bones, faces),
	};
}

