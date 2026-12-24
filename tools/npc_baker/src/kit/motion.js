// 동작을 코드로 연기시켜 키프레임으로 굽는 공용 도구.
//
// 뼈마다 "캐릭터 축(X 왼쪽 · Y 위 · Z 앞) 기준으로 얼마나 돌았나"를 적는다. 부모가 돌면 그 축도 따라 돈다.
//   실제 뼈 회전 = 부모기준자세⁻¹ · (적은 회전) · 내 기준자세
// 다리는 발이 바닥에 붙어 있도록 역운동학으로 풀고, 보조 뼈는 용수철로 뒤따라오게 한다.
import * as THREE from 'three';
import { clamp, smooth, TAU } from '../util.js';

const { Quaternion, Vector3 } = THREE;
export const RAD = Math.PI / 180;
const V = (a) => new Vector3(a[0], a[1], a[2]);
const E = new THREE.Euler();
/** x 숙이기(+앞으로), y 돌기(+왼쪽으로), z 기울이기(+오른쪽으로) — 도 단위 */
export const rot = (x = 0, y = 0, z = 0) => new Quaternion().setFromEuler(E.set(x * RAD, y * RAD, z * RAD, 'YXZ'));
const slerp = (a, b, k) => a.clone().slerp(b, clamp(k));
/** 가운데 자세 쪽으로 휘어 가는 길(팔이 몸을 뚫지 않고 앞으로 돌아 올라간다) */
export const via = (a, m, b, k) => slerp(slerp(a, m, k), slerp(m, b, k), k);

/** 방향 d를 보고 r 쪽이 앞면인 틀 */
function basis(d, r) {
	const y = d.clone().normalize();
	const x = new Vector3().crossVectors(y, r).normalize();
	const z = new Vector3().crossVectors(x, y);
	return new Quaternion().setFromRotationMatrix(new THREE.Matrix4().makeBasis(x, y, z));
}
/** 기준 자세의 (방향, 앞면)을 새 (방향, 앞면)으로 옮기는 회전 */
const aim = (d0, r0, d1, r1) => basis(V(d1), V(r1)).multiply(basis(d0, r0).invert());

export const FRONT = new Vector3(0, 0, 1);

/** 이미 적힌 회전 위에 조금 더 돌린다 */
export const turn = (p, bone, x, y, z) => p[bone].premultiply(rot(x, y, z));
export const pair = (p, bone, x, y, z) => {
	turn(p, 'Left' + bone, x, y, z);
	turn(p, 'Right' + bone, x, -y, -z);
};

/** 눈 깜빡임 하나: 빨리 감고 천천히 뜬다 */
export const wink = (t, at, close = 0.1, hold = 0.05, open = 0.22) => smooth(at, at + close, t) * (1 - smooth(at + close + hold, at + close + hold + open, t));

/** 들숨은 짧고 날숨은 긴 호흡(0~1), 한 번에 4초 */
export function breath(t) {
	const u = (((t / 4) % 1) + 1) % 1;
	return u < 0.42 ? 0.5 - 0.5 * Math.cos((Math.PI * u) / 0.42) : 0.5 + 0.5 * Math.cos((Math.PI * (u - 0.42)) / 0.58);
}

/** 살짝 튕기며 멈추는 손 올리기(0→1) */
export const settle = (a, b, t, over = 0.06) => {
	const k = smooth(a, b, t);
	return k + over * Math.sin(Math.PI * smooth(b - 0.12, b + 0.3, t)) * (t > b - 0.12 ? 1 : 0);
};

/** 기준 자세로 가만히 서 있는 동작. 미리보기에서 다른 동작과 똑같이 고를 수 있다 */
export function restClip(bones, faces = []) {
	const T = [0];
	return new THREE.AnimationClip('Rest', 1, [
		new THREE.VectorKeyframeTrack(`${bones[0].name}.position`, T, bones[0]._pos.toArray()),
		...bones.map((b) => new THREE.QuaternionKeyframeTrack(`${b.name}.quaternion`, T, b._restLocal.toArray())),
		...faces.flatMap((f) => ['Blink', 'Smile'].map((k) => new THREE.NumberKeyframeTrack(`${f}.morphTargetInfluences[${k}]`, T, T))),
	]);
}

/**
 * 한 뼈대로 동작을 굽는 함수들을 돌려준다.
 * @param rig makeRig이 돌려준 { BONES, BONE_INDEX }
 * @param o ARM · LEG 왼쪽 관절 자리들, palm 기준 자세에서 오른손바닥이 보는 쪽,
 *   springs 뒤따라오는 보조 뼈들: [뼈, 빠르기(rad/s), 멈추는 힘, 바람 세기(도), 바람 어긋남, 가슴을 따라가는 정도]
 */
export function makeMotion({ BONES, BONE_INDEX }, { ARM, LEG, palm, springs = [] }) {
	const mirror = (a) => [-a[0], a[1], a[2]];
	const ARM_R = Object.fromEntries(Object.entries(ARM).map(([k, v]) => [k, V(mirror(v))]));
	const dirs = {
		upper: ARM_R.lower.clone().sub(ARM_R.upper),
		fore: ARM_R.hand.clone().sub(ARM_R.lower),
		hand: ARM_R.tip.clone().sub(ARM_R.hand),
	};
	const PALM_R = new Vector3(...palm);

	/** 오른팔 자세: 위팔·아래팔·손이 각각 어디를 가리키고 손바닥이 어디를 보는지 → 뼈별 회전 */
	function armPose(u, ur, f, fr, h, hr) {
		const U = aim(dirs.upper, FRONT, u, ur);
		const F = aim(dirs.fore, PALM_R, f, fr);
		const H = aim(dirs.hand, PALM_R, h, hr);
		return { upper: U, lower: U.clone().invert().multiply(F), hand: F.clone().invert().multiply(H) };
	}

	/**
	 * 맨팔이 드러나는 인물의 굽힌 오른팔. 팔꿈치는 늘 안쪽으로 접히고, 손바닥을 돌리는 비틀림은 아래팔과 손목이 나눠 맡는다.
	 * @param u 위팔 · f 아래팔 · h 손이 가리키는 쪽, look 손바닥이 볼 쪽
	 * @param share 비틀림 가운데 아래팔이 맡는 몫
	 */
	function bentArm(u, f, h, look, share = 0.5) {
		const [U, F] = [V(u).normalize(), V(f).normalize()];
		const across = (v, axis) => v.clone().addScaledVector(axis, -v.dot(axis)).normalize();
		const plain = across(U, F).negate(); // 비틀지 않았을 때 손바닥 쪽
		const goal = across(V(look), F);
		// 오른손은 손끝에서 볼 때 시계 방향으로, 엄지가 몸 쪽을 지나며 돌아간다
		let roll = Math.atan2(plain.clone().cross(goal).dot(F), plain.dot(goal));
		if (roll > 0.6) roll -= TAU;
		const side = plain.applyAxisAngle(F, roll * share);
		return armPose(U.toArray(), across(F, U).toArray(), F.toArray(), side.toArray(), h, look);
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
		const sim = springs.map(([name, w, z, wind, ph, lean = 0]) => {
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

	return { armPose, bentArm, bake, toClip };
}
