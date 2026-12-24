// 소체의 동작 두 개(Idle · Greet). 연기는 kit/gesture.js, 굽는 방법은 kit/motion.js에 있다.
// 기준 자세는 시트처럼 손바닥을 앞으로 보인 A자세다. 서 있을 때는 팔을 내리고 손바닥이 허벅지를 보게 돌린다.
import * as THREE from 'three';
import { GREET_TIME, greeting, IDLE_TIME, idling } from '../../npc_baker/src/kit/gesture.js';
import { makeMotion, rot, wink } from '../../npc_baker/src/kit/motion.js';
import { FACES } from './name.js';
import { ARM, BONE_INDEX, BONES, LEG } from './rig.js';

const { armPose, bentArm, bake, toClip } = makeMotion({ BONES, BONE_INDEX }, { ARM, LEG, palm: [0, 0, 1] });

/** 똑바로 아래로 내린 팔에서 손바닥이 앞(0°)에서 몸 쪽(90°)으로 돈 정도 */
const inward = (a) => [Math.sin((a * Math.PI) / 180), 0, Math.cos((a * Math.PI) / 180)];
/** 내린 오른팔. 비틀림을 위팔 · 아래팔 · 손목에 나눠서 한 자리가 꼬이지 않게 한다 */
const HANG = armPose([-0.285, -0.957, -0.04], inward(18), [-0.125, -0.97, 0.2], inward(48), [-0.055, -0.985, 0.17], inward(72));
const other = (q) => new THREE.Quaternion(q.x, -q.y, -q.z, q.w); // 왼팔은 거울

const stance = () => ({
	hips: new THREE.Vector3(0, -0.0015, 0),
	Hips: rot(),
	Spine: rot(0.8),
	Chest: rot(-0.3),
	Neck: rot(0.6),
	Head: rot(-0.6),
	LeftShoulder: rot(0, 0, -1),
	RightShoulder: rot(0, 0, 1),
	LeftUpperArm: other(HANG.upper),
	RightUpperArm: HANG.upper.clone(),
	LeftLowerArm: other(HANG.lower),
	RightLowerArm: HANG.lower.clone(),
	LeftHand: other(HANG.hand),
	RightHand: HANG.hand.clone(),
	Blink: 0,
	Smile: 0,
	wind: 0,
});
const blink = (t) => Math.max(wink(t, 1.5), wink(t, 5.2), wink(t, 5.56, 0.09, 0.03, 0.18));

const WAVE = bentArm([-0.44, -0.87, 0.24], [-0.16, 0.82, 0.55], [-0.1, 0.92, 0.38], [0.12, -0.3, 1], 0.55);
// 올라가는 길목: 팔꿈치를 굽혀 손을 배 앞으로 가져온다
const LIFT = bentArm([-0.42, -0.86, 0.3], [-0.22, 0.1, 0.97], [-0.12, 0.2, 0.97], [0.75, -0.45, 0.2], 0.6);

export function buildClips(bones) {
	return {
		Idle: toClip('Idle', bake(idling(stance, blink), IDLE_TIME, 15, true), bones, FACES),
		Greet: toClip('Greet', bake(greeting(stance, WAVE, LIFT), GREET_TIME, 30, false), bones, FACES),
	};
}
