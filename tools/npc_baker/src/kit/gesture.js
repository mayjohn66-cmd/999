// 서서 하는 두 동작의 공용 연기: 숨 쉬며 서 있기(8초 반복)와 손 인사(3초).
// 서 있는 자세, 눈 깜빡임, 팔이 지나는 자세는 인물마다 준다. 자세를 적는 규칙은 motion.js와 같다.
import * as THREE from 'three';
import { clamp, smooth, TAU } from '../util.js';
import { breath, FRONT, pair, RAD, rot, settle, turn, via } from './motion.js';

export const IDLE_TIME = 8;
/**
 * @param stance () → 서 있는 자세
 * @param blink (t) → 눈을 감은 정도(0~1)
 */
export const idling = (stance, blink) => (t) => {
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
	p.Blink = blink(t);
	p.wind = 1;
	return p;
};

export const GREET_TIME = 3;
/**
 * @param stance () → 서 있는 자세
 * @param WAVE 손을 든 오른팔(armPose)
 * @param LIFT 올라가는 길목의 오른팔(armPose)
 */
export const greeting = (stance, WAVE, LIFT) => (t) => {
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
		p[bone].premultiply(new THREE.Quaternion().setFromAxisAngle(axis, deg * RAD));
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
};
