// 팔뚝과 손 — 굵은 틀을 손으로 짜고 Catmull–Clark로 두 번 부드럽게 나눈다.
import { Part } from '../mesh.js';
import { uv } from '../atlas.js';
import { add, clamp, cross, dot, len, lerp, mad, mix, mul, norm, sub, TAU } from '../util.js';
import { wArm } from '../rig.js';
import { SKIN_INK, SKIN_SHADE } from './head.js';

/** 사각형 그물을 한 번 부드럽게 나눈다(열린 가장자리 지원). */
export function catmullClark(V, Q) {
	const key = (a, b) => (a < b ? a + '_' + b : b + '_' + a);
	const F = Q.map((q) => mul(q.reduce((s, i) => add(s, V[i]), [0, 0, 0]), 0.25));
	const E = new Map();
	Q.forEach((q, f) =>
		q.forEach((a, k) => {
			const b = q[(k + 1) % 4];
			const e = E.get(key(a, b)) || { a, b, f: [] };
			e.f.push(f);
			E.set(key(a, b), e);
		}),
	);
	const vf = V.map(() => []);
	Q.forEach((q, f) => q.forEach((i) => vf[i].push(f)));
	const ve = V.map(() => []);
	for (const e of E.values()) {
		ve[e.a].push(e);
		ve[e.b].push(e);
	}
	const out = V.map((p, i) => {
		const edge = ve[i].filter((e) => e.f.length === 1);
		if (edge.length) {
			let s = mul(p, 6);
			for (const e of edge) s = add(s, V[e.a === i ? e.b : e.a]);
			return mul(s, 1 / (6 + edge.length));
		}
		const n = vf[i].length;
		const f = mul(vf[i].reduce((s, k) => add(s, F[k]), [0, 0, 0]), 1 / n);
		const r = mul(ve[i].reduce((s, e) => add(s, mix(V[e.a], V[e.b], 0.5)), [0, 0, 0]), 1 / ve[i].length);
		return mul(add(add(f, mul(r, 2)), mul(p, n - 3)), 1 / n);
	});
	const fi = F.map((p) => out.push(p) - 1);
	for (const e of E.values()) {
		const m = mix(V[e.a], V[e.b], 0.5);
		e.i = out.push(e.f.length === 1 ? m : mul(add(mul(m, 2), add(F[e.f[0]], F[e.f[1]])), 0.25)) - 1;
	}
	const R = [];
	Q.forEach((q, f) =>
		q.forEach((a, k) => {
			const e1 = E.get(key(a, q[(k + 1) % 4])).i;
			const e0 = E.get(key(q[(k + 3) % 4], a)).i;
			R.push([a, e1, fi[f], e0]);
		}),
	);
	return [out, R];
}

const m3 = (x, y, z) => [x / 1000, y / 1000, z / 1000];
const BACK = norm([0.8, 0.6, 0]); // 손등 방향(왼손)

function cage() {
	const V = [];
	const Q = [];
	const vert = (p) => V.push(p) - 1;
	const ANG = [72, 36, 0, -36, -72, -108, -144, 180, 144, 108].map((d) => (d / 180) * Math.PI);
	// 앞에서 본 바깥점·안쪽점, 옆에서 본 가운데·반깊이. 틀은 나누면서 줄어드니 조금 크게 잡는다
	const tube = ([o, i, zc, b], sq = 1) => {
		const c = [(o[0] + i[0]) / 2, (o[1] + i[1]) / 2];
		const u = [(o[0] - i[0]) / 2, (o[1] - i[1]) / 2];
		return ANG.map((a) => {
			const ca = Math.sign(Math.cos(a)) * Math.pow(Math.abs(Math.cos(a)), sq);
			const sa = Math.sin(a);
			return vert(m3(c[0] + u[0] * ca * 1.075, c[1] + u[1] * ca * 1.075, zc + b * sa * 1.09));
		});
	};
	const rows = [
		tube([[254, 1019], [207, 995], -37.5, 28.5]),
		tube([[268, 991], [221, 967], -36, 29]),
		tube([[279, 969], [232, 945.5], -34.5, 29]),
		tube([[294, 935], [249, 912], -31.5, 28]),
		tube([[312.5, 893], [272.5, 873], -26.5, 25.5]),
		tube([[325.5, 868], [287.5, 852], -22.5, 22.8]),
		tube([[336, 849.5], [297.5, 838], -20, 21.5], 0.9),
		tube([[350, 830], [317.5, 812], -19.5, 27], 0.8),
	];
	// 손가락 뿌리 줄: 손등 5점 → 손바닥 5점
	const Z = [13.6, -4, -19.6, -34.6, -50.4];
	const top = [[362, 813], [366, 809.5], [365, 808], [360, 809], [352, 812.5]];
	const thick = [19, 21, 21, 20, 17];
	const knuckle = [];
	top.forEach((t, k) => knuckle.push(vert(m3(t[0], t[1], Z[k]))));
	for (let k = 4; k >= 0; k--) knuckle.push(vert(m3(top[k][0] - BACK[0] * thick[k] - 1.5, top[k][1] - BACK[1] * thick[k] - 1, Z[k])));
	rows.push(knuckle);
	const link = (a, b, hole) => {
		for (let k = 0; k < a.length; k++) {
			if (hole === k) continue;
			const e = (k + 1) % a.length;
			Q.push([a[k], b[k], b[e], a[e]]);
		}
	};
	for (let j = 0; j < rows.length - 1; j++) link(rows[j], rows[j + 1], j === 6 ? 9 : -1);

	const digit = (base, stations, frame) => {
		let prev = base;
		stations.forEach(([c, s, s2 = s], j) => {
			const a = j ? stations[j - 1][0] : null;
			const b = stations[Math.min(j + 1, stations.length - 1)][0];
			const t = norm(sub(m3(...b), m3(...(a || c))));
			const [e1, e2] = frame(t, j);
			const p = m3(...c);
			const corner = (x, y) => vert(add(p, add(mul(e1, (x * s) / 1000), mul(e2, (y * s2) / 1000))));
			const ring = [corner(1, 1), corner(-1, 1), corner(-1, -1), corner(1, -1)];
			link(prev, ring, -1);
			prev = ring;
		});
		Q.push([prev[0], prev[3], prev[2], prev[1]]);
	};
	const fingerFrame = (t) => {
		const up = norm(mad(BACK, t, -dot(BACK, t)));
		const side = norm(cross(t, up)); // 엄지 쪽(+Z)
		return [side, up];
	};
	const K = knuckle;
	digit([K[0], K[1], K[8], K[9]], [[[364, 789, 5], 8, 8.4], [[374.5, 767.5, 4.4], 7.6, 7.8], [[382.5, 751.5, 2.4], 6.9, 6.8], [[389.6, 737.6, 0], 5, 4.6]], fingerFrame);
	digit([K[1], K[2], K[7], K[8]], [[[364.4, 783, -12.4], 8.2, 8.6], [[371, 761, -13], 7.8, 8], [[375, 742, -13.6], 7, 7], [[377.2, 723.4, -14], 5, 4.8]], fingerFrame);
	digit([K[2], K[3], K[6], K[7]], [[[360.6, 783.5, -28.2], 7.9, 8.2], [[364.6, 763, -29.6], 7.4, 7.6], [[365.6, 746, -29.8], 6.7, 6.7], [[364.4, 728, -29.2], 4.8, 4.6]], fingerFrame);
	digit([K[3], K[4], K[5], K[6]], [[[353, 787.5, -43.4], 7.2, 7.5], [[353.6, 773, -45.2], 6.7, 6.8], [[351.4, 760, -45.4], 6, 6], [[346.6, 745.6, -44.4], 4.2, 4.2]], fingerFrame);
	// 엄지: 손목과 손바닥 사이 앞쪽 옆면에서 나온다
	const w = rows[6];
	const p = rows[7];
	digit([w[0], p[0], p[9], w[9]], [[[312.5, 816, 8.6], 10.6, 11.4], [[313.6, 795, 16], 8.8, 9.2], [[317, 775, 20.4], 8, 8], [[321.6, 756, 22.2], 5.4, 5]], (t) => {
		const up = norm(mad(BACK, t, -dot(BACK, t)));
		return [mul(cross(up, t), -1), up];
	});
	return [V, Q];
}

const AXIS = [m3(246, 975, -34), m3(316.5, 844, -20), m3(354.5, 805, -19), m3(377, 733, -16)];
const CUM = AXIS.reduce((s, p, i) => (i ? [...s, s[i - 1] + len(sub(p, AXIS[i - 1]))] : [0]), []);
export const ARM_LEN = CUM[3];
/** 팔을 따라 잰 거리 비율과 둘레 각(0 손등, + 앞). */
export function armUV(p) {
	let best = [1e9, 0, 0];
	for (let i = 0; i < 3; i++) {
		const d = sub(AXIS[i + 1], AXIS[i]);
		const t = clamp(dot(sub(p, AXIS[i]), d) / dot(d, d), i === 0 ? -1 : 0, i === 2 ? 1.2 : 1);
		const c = mad(AXIS[i], d, t);
		const r = len(sub(p, c));
		if (r < best[0]) best = [r, CUM[i] + t * len(d), c];
	}
	const o = sub(p, best[2]);
	const a = Math.atan2(o[2], o[0] * 0.88 + o[1] * 0.476);
	return [0.5 + a / TAU, clamp(best[1] / (ARM_LEN * 1.04) + 0.02)];
}

export function buildArms() {
	let [V, Q] = cage();
	[V, Q] = catmullClark(V, Q);
	[V, Q] = catmullClark(V, Q);
	const part = new Part('LeftArm', { shade: SKIN_SHADE, ink: SKIN_INK });
	const cache = new Map();
	const get = (i, u, v) => {
		const k = `${i}:${Math.round(u * 1e4)}`;
		if (!cache.has(k)) cache.set(k, part.v(V[i], uv('arm', u, v), { w: wArm(V[i]) }));
		return cache.get(k);
	};
	for (const q of Q) {
		const c = q.map((i) => armUV(V[i]));
		const u0 = c[0][0];
		const us = c.map(([u]) => (u - u0 > 0.5 ? u - 1 : u - u0 < -0.5 ? u + 1 : u));
		const shift = Math.min(...us) < 0 ? 1 : 0;
		const over = Math.max(...us) + shift > 1.001;
		part.quad(...q.map((i, k) => get(i, clamp(over && shift === 0 ? us[k] : us[k] + (Math.max(...us) + shift > 1.001 ? 0 : shift)), c[k][1])));
	}
	part.normals();
	return [part, part.mirror()];
}
export { lerp };
