// 동작 두 개(Idle · Greet)를 코드로 연기시켜 키프레임으로 굽는다.
//
// 뼈마다 "캐릭터 축(X 왼쪽 · Y 위 · Z 앞) 기준으로 얼마나 돌았나"를 적는다. 부모가 돌면 그 축도 따라 돈다.
//   실제 뼈 회전 = 부모기준자세⁻¹ · (적은 회전) · 내 기준자세
// 다리는 발이 바닥에 붙어 있도록 역운동학으로 풀고, 치마·머리·리본은 용수철로 뒤따라오게 한다.
import * as THREE from 'three';
import { ARM, BONES, BONE_INDEX, LEG } from './rig.js';
import { clamp, smooth, TAU } from './util.js';

const { Quaternion, Vector3 } = THREE;
const RAD = Math.PI / 180;
const V = (a) => new Vector3(a[0], a[1], a[2]);
const E = new THREE.Euler();
/** x 숙이기(+앞으로), y 돌기(+왼쪽으로), z 기울이기(+오른쪽으로) — 도 단위 */
const rot = (x = 0, y = 0, z = 0) => new Quaternion().setFromEuler(E.set(x * RAD, y * RAD, z * RAD, 'YXZ'));
const slerp = (a, b, k) => a.clone().slerp(b, clamp(k));
/** 가운데 자세 쪽으로 휘어 가는 길(팔이 몸을 뚫지 않고 앞으로 돌아 올라간다) */
const via = (a, m, b, k) => slerp(slerp(a, m, k), slerp(m, b, k), k);

/** 방향 d를 보고 r 쪽이 앞면인 틀 */
function basis(d, r) {
	const y = d.clone().normalize();
	const x = new Vector3().crossVectors(y, r).normalize();
	const z = new Vector3().crossVectors(x, y);
	return new Quaternion().setFromRotationMatrix(new THREE.Matrix4().makeBasis(x, y, z));
}
/** 기준 자세의 (방향, 앞면)을 새 (방향, 앞면)으로 옮기는 회전 */
const aim = (d0, r0, d1, r1) => basis(V(d1), V(r1)).multiply(basis(d0, r0).invert());

const mirror = (a) => [-a[0], a[1], a[2]];
const ARM_R = Object.fromEntries(Object.entries(ARM).map(([k, v]) => [k, V(mirror(v))]));
const dirs = {
	upper: ARM_R.lower.clone().sub(ARM_R.upper),
	fore: ARM_R.hand.clone().sub(ARM_R.lower),
	hand: ARM_R.tip.clone().sub(ARM_R.hand),
};
const FRONT = new Vector3(0, 0, 1);
const PALM_R = new Vector3(0.8, -0.6, 0); // 기준 자세에서 오른손바닥이 보는 쪽

/** 오른팔 자세: 위팔·아래팔·손이 각각 어디를 가리키고 손바닥이 어디를 보는지 → 뼈별 회전 */
function armPose(u, ur, f, fr, h, hr) {
	const U = aim(dirs.upper, FRONT, u, ur);
	const F = aim(dirs.fore, PALM_R, f, fr);
	const H = aim(dirs.hand, PALM_R, h, hr);
	return { upper: U, lower: U.clone().invert().multiply(F), hand: F.clone().invert().multiply(H) };
}

// ── 다리: 골반이 움직여도 발은 제자리 ──
const legRest = ['Left', 'Right'].map((side) => {
	const s = side === 'Left' ? 1 : -1;
	const p = (a) => V([a[0] * s, a[1], a[2]]);
	const [hip, knee, foot] = [p(LEG.upper), p(LEG.lower), p(LEG.foot)];
	const axis = foot.clone().sub(hip);
	const at = knee.clone().sub(hip);
	const pole = at.clone().addScaledVector(axis, -at.dot(axis) / axis.lengthSq()).normalize();
	return { side, hip, knee, foot, pole, a: at.length(), b: foot.distanceTo(knee) };
});
function solveLeg(L, hipPos, hipRot, out) {
	const axis = L.foot.clone().sub(hipPos);
	const d = Math.min(axis.length(), L.a + L.b - 1e-5);
	axis.normalize();
	const pole = L.pole.clone().addScaledVector(axis, -L.pole.dot(axis)).normalize();
	const c = (L.a * L.a - L.b * L.b + d * d) / (2 * d);
	const h = Math.sqrt(Math.max(0, L.a * L.a - c * c));
	const knee = hipPos.clone().addScaledVector(axis, c).addScaledVector(pole, h);
	const swing = (r0, r1) => basis(r1, L.pole).multiply(basis(r0, L.pole).invert());
	const up = swing(L.knee.clone().sub(L.hip), knee.clone().sub(hipPos));
	const lo = swing(L.foot.clone().sub(L.knee), L.foot.clone().sub(knee));
	out[L.side + 'UpperLeg'] = hipRot.clone().invert().multiply(up);
	out[L.side + 'LowerLeg'] = up.clone().invert().multiply(lo);
	out[L.side + 'Foot'] = lo.clone().invert();
}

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
/** 이미 적힌 회전 위에 조금 더 돌린다 */
const turn = (p, bone, x, y, z) => p[bone].premultiply(rot(x, y, z));
const pair = (p, bone, x, y, z) => {
	turn(p, 'Left' + bone, x, y, z);
	turn(p, 'Right' + bone, x, -y, -z);
};

/** 눈 깜빡임 하나: 빨리 감고 천천히 뜬다 */
const wink = (t, at, close = 0.1, hold = 0.05, open = 0.22) => smooth(at, at + close, t) * (1 - smooth(at + close + hold, at + close + hold + open, t));

/** 들숨은 짧고 날숨은 긴 호흡(0~1), 한 번에 4초 */
function breath(t) {
	const u = (((t / 4) % 1) + 1) % 1;
	return u < 0.42 ? 0.5 - 0.5 * Math.cos((Math.PI * u) / 0.42) : 0.5 + 0.5 * Math.cos((Math.PI * (u - 0.42)) / 0.58);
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

/** 살짝 튕기며 멈추는 손 올리기(0→1) */
const settle = (a, b, t, over = 0.06) => {
	const k = smooth(a, b, t);
	return k + over * Math.sin(Math.PI * smooth(b - 0.12, b + 0.3, t)) * (t > b - 0.12 ? 1 : 0);
};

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

const REST_POS = Object.fromEntries(BONES.map((b) => [b[0], V(b[2])]));
const PARENT = Object.fromEntries(BONES.map((b) => [b[0], b[1]]));
const TAIL = Object.fromEntries(BONES.map((b) => [b[0], V(b[3])]));
const NAMES = BONES.map((b) => b[0]);

/** 적어 둔 회전들을 월드로 푼다: 뼈마다 { q 회전, p 위치 } */
function forward(local, hipsOffset) {
	const W = {};
	for (const n of NAMES) {
		const q = local[n] || new Quaternion();
		const parent = PARENT[n];
		if (!parent) {
			W[n] = { q: q.clone(), p: REST_POS[n].clone().add(hipsOffset) };
			continue;
		}
		const w = W[parent];
		W[n] = { q: w.q.clone().multiply(q), p: REST_POS[n].clone().sub(REST_POS[parent]).applyQuaternion(w.q).add(w.p) };
	}
	return W;
}

/** 다리까지 풀린 한 순간의 자세 */
function solve(pose) {
	const local = {};
	for (const n of NAMES) if (pose[n]) local[n] = pose[n];
	const hq = local.Hips || new Quaternion();
	for (const L of legRest) {
		const hip = L.hip.clone().sub(REST_POS.Hips).applyQuaternion(hq).add(REST_POS.Hips).add(pose.hips);
		solveLeg(L, hip, hq, local);
	}
	return { local, world: forward(local, pose.hips) };
}

/**
 * 한 동작을 굽는다.
 * @returns {{ times, bones: {이름: Quaternion[]}, hips: Vector3[], Blink: number[], Smile: number[] }}
 */
function bake(poseAt, length, fps, loop) {
	const STEP = 1 / 240;
	const every = Math.round(240 / fps);
	const total = Math.round(length * 240);
	const sim = SPRINGS.map(([name, w, z, wind, ph, lean = 0]) => {
		const rest = TAIL[name].clone().sub(REST_POS[name]);
		return { name, w, z, wind, ph, lean, seat: TAIL[name].clone().sub(REST_POS.Chest), rest, L: rest.length(), x: null, v: new Vector3(), was: null, q: new Quaternion() };
	});
	const out = { times: [], hips: [], Blink: [], Smile: [], bones: Object.fromEntries(NAMES.map((n) => [n, []])) };
	const wrap = (t) => (loop ? ((t % length) + length) % length : clamp(t, 0, length));
	// 반복 동작은 한 바퀴를 미리 돌려 용수철이 자리 잡은 뒤의 한 바퀴를 쓴다
	for (let i = loop ? -total : -120; i <= total; i++) {
		const t = wrap(i * STEP);
		const key = i >= 0 && i % every === 0;
		const pose = poseAt(loop && i === total ? 0 : t);
		const { local, world } = solve(pose);
		for (const s of sim) {
			const w = world[PARENT[s.name]];
			const head = world[s.name].p;
			// 산들바람: 반복이 이어지도록 동작 길이의 정수배 주기만 쓴다
			const k = TAU / length;
			const g = s.wind * pose.wind;
			const gust = rot(g * Math.sin(k * 2 * t + s.ph), 0, g * 0.8 * Math.sin(k * 3 * t + s.ph * 1.7));
			const goal = s.rest.clone().applyQuaternion(gust).applyQuaternion(w.q).add(head);
			// 옷 위에 얹힌 머리끝은 고개를 돌려도 가슴 위 제자리 가까이에 남는다
			if (s.lean) goal.lerp(s.seat.clone().applyQuaternion(world.Chest.q).add(world.Chest.p), s.lean);
			if (!s.x) {
				s.x = goal.clone();
				s.was = goal.clone();
			}
			const gv = goal.clone().sub(s.was).multiplyScalar(0.45 / STEP);
			s.was.copy(goal);
			const a = goal.clone().sub(s.x).multiplyScalar(s.w * s.w).addScaledVector(s.v.clone().sub(gv), -2 * s.z * s.w);
			s.v.addScaledVector(a, STEP);
			s.x.addScaledVector(s.v, STEP);
			// 길이는 그대로 두고 방향만 흔들린다
			const dir = s.x.clone().sub(head);
			s.x.copy(head).addScaledVector(dir, s.L / dir.length());
			if (key) {
				const d = s.x.clone().sub(head).applyQuaternion(w.q.clone().invert()).normalize();
				s.q = new Quaternion().setFromUnitVectors(s.rest.clone().normalize(), d);
			}
		}
		if (!key) continue;
		for (const s of sim) local[s.name] = s.q;
		out.times.push(i * STEP);
		out.hips.push(REST_POS.Hips.clone().add(pose.hips));
		out.Blink.push(pose.Blink);
		out.Smile.push(pose.Smile);
		for (const n of NAMES) out.bones[n].push((local[n] || new Quaternion()).clone());
	}
	return out;
}

/** 구운 값을 THREE.AnimationClip으로. face = 표정 모프를 가진 메쉬 이름들 */
function toClip(name, data, bones, faces) {
	const T = Float32Array.from(data.times);
	const tracks = [new THREE.VectorKeyframeTrack('Hips.position', T, Float32Array.from(data.hips.flatMap((v) => v.toArray())))];
	for (const n of NAMES) {
		const bone = bones[BONE_INDEX[n]];
		const parent = PARENT[n] ? bones[BONE_INDEX[PARENT[n]]]._rest : new Quaternion();
		const pre = parent.clone().invert();
		const val = [];
		let last = null;
		let moved = 0;
		for (const q of data.bones[n]) {
			const r = pre.clone().multiply(q).multiply(bone._rest);
			if (last && last.dot(r) < 0) r.set(-r.x, -r.y, -r.z, -r.w);
			moved = Math.max(moved, bone._restLocal.angleTo(r));
			val.push(r.x, r.y, r.z, r.w);
			last = r;
		}
		if (moved < 1e-4) continue; // 한 번도 안 움직이는 뼈는 뺀다
		tracks.push(new THREE.QuaternionKeyframeTrack(n + '.quaternion', T, Float32Array.from(val)));
	}
	for (const f of faces) for (const k of ['Blink', 'Smile']) tracks.push(new THREE.NumberKeyframeTrack(`${f}.morphTargetInfluences[${k}]`, T, Float32Array.from(data[k])));
	return new THREE.AnimationClip(name, data.times.at(-1), tracks);
}

export function buildClips(bones, faces = ['Baker_Head']) {
	return {
		Idle: toClip('Idle', bake(idlePose, IDLE_TIME, 15, true), bones, faces),
		Greet: toClip('Greet', bake(greetPose, GREET_TIME, 30, false), bones, faces),
	};
}

