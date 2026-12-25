// 동작 두 개(Idle · Greet). 연기는 kit/gesture.js, 굽는 방법과 회전을 적는 규칙은 kit/motion.js에 있다.
// 치마·머리·리본은 용수철로 뒤따라오게 한다.
import * as THREE from 'three';
import { GREET_TIME, greeting, IDLE_TIME, idling } from './kit/gesture.js';
import { makeMotion, rot, wink } from './kit/motion.js';
import { ARM, BONES, BONE_INDEX, LEG } from './rig.js';
import { smooth } from './util.js';

const { Vector3 } = THREE;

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
const { armPose, bake, toClip } = makeMotion({ BONES, BONE_INDEX }, { ARM, LEG, palm: [0.857, -0.515, 0], springs: SPRINGS });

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
/** 피곤한 사람의 느린 눈: 한 번은 가볍게, 한 번은 스르르 내려왔다가 */
function tired(t) {
	const heavy = 0.42 * smooth(5.0, 5.75, t) * (1 - smooth(5.95, 6.3, t));
	return Math.max(wink(t, 1.5), wink(t, 3.1, 0.09, 0.03, 0.18), heavy, wink(t, 5.78, 0.12, 0.09, 0.32));
}
const WAVE = armPose([-0.6, -0.74, 0.3], [-0.35, 0.45, 0.82], [-0.2, 0.95, 0.24], [0.16, -0.18, 1], [-0.1, 0.97, 0.2], [0.14, -0.15, 1]);
// 올라가는 길목: 팔꿈치를 굽혀 손을 배 앞으로 가져온다
const LIFT = armPose([-0.42, -0.86, 0.3], [0, 0.3, 0.95], [-0.22, 0.1, 0.97], [0.75, -0.5, 0.2], [-0.12, 0.2, 0.97], [0.7, -0.5, 0.2]);

export function buildClips(bones, faces = ['Baker_Head']) {
	return {
		Idle: toClip('Idle', bake(idling(stance, tired), IDLE_TIME, 15, true), bones, faces),
		Greet: toClip('Greet', bake(greeting(stance, WAVE, LIFT), GREET_TIME, 30, false), bones, faces),
	};
}

