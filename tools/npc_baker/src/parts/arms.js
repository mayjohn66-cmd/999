// 팔뚝과 손 — 굵은 틀을 손으로 짜고 Catmull–Clark로 부드럽게 나눈다.
import { Part } from '../mesh.js';
import { uv } from '../atlas.js';
import { catmullClark, makeCage } from '../kit/cage.js';
import { clamp, cross, dot, len, mad, mul, norm, sub, TAU } from '../util.js';
import { wArm } from '../rig.js';
import { SKIN_INK, SKIN_SHADE } from './head.js';

const m3 = (x, y, z) => [x / 1000, y / 1000, z / 1000];
const BACK = norm([0.8, 0.6, 0]); // 손등 방향(왼손)

function cage() {
	const { V, Q, vert, link, digit } = makeCage();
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
	for (let j = 0; j < rows.length - 1; j++) link(rows[j], rows[j + 1], j === 5 ? 9 : -1);

	/** 자리는 mm로 적는다 */
	const finger = (base, stations, frame) => digit(base, stations.map(([c, ...s]) => [m3(...c), ...s.map((v) => v / 1000)]), frame);
	const fingerFrame = (t) => {
		const up = norm(mad(BACK, t, -dot(BACK, t)));
		const side = norm(cross(t, up)); // 엄지 쪽(+Z)
		return [side, up];
	};
	const K = knuckle;
	finger([K[0], K[1], K[8], K[9]], [[[364, 789, 5], 8, 8.4], [[374.5, 767.5, 4.4], 7.6, 7.8], [[382.5, 751.5, 2.4], 6.9, 6.8], [[389.6, 737.6, 0], 5, 4.6]], fingerFrame);
	finger([K[1], K[2], K[7], K[8]], [[[364.4, 783, -12.4], 8.2, 8.6], [[371, 761, -13], 7.8, 8], [[375, 742, -13.6], 7, 7], [[377.2, 723.4, -14], 5, 4.8]], fingerFrame);
	finger([K[2], K[3], K[6], K[7]], [[[360.6, 783.5, -28.2], 7.9, 8.2], [[364.6, 763, -29.6], 7.4, 7.6], [[365.6, 746, -29.8], 6.7, 6.7], [[364.4, 728, -29.2], 4.8, 4.6]], fingerFrame);
	finger([K[3], K[4], K[5], K[6]], [[[353, 787.5, -43.4], 7.2, 7.5], [[353.6, 773, -45.2], 6.7, 6.8], [[351.4, 760, -45.4], 6, 6], [[346.6, 745.6, -44.4], 4.2, 4.2]], fingerFrame);
	// 엄지: 손목과 손바닥 사이 앞쪽 옆면에서 나온다
	const w = rows[5];
	const p = rows[6];
	finger([w[0], p[0], p[9], w[9]], [[[312.5, 816, 8.6], 10.6, 11.4], [[313.6, 795, 16], 8.8, 9.2], [[317, 775, 20.4], 8, 8], [[321.6, 756, 22.2], 5.4, 5]], (t) => {
		const up = norm(mad(BACK, t, -dot(BACK, t)));
		return [mul(cross(up, t), -1), up];
	});
	return [V, Q];
}

const AXIS = [m3(246, 975, -34), m3(316.5, 844, -20), m3(354.5, 805, -19), m3(377, 733, -16)];
const CUM = AXIS.reduce((s, p, i) => (i ? [...s, s[i - 1] + len(sub(p, AXIS[i - 1]))] : [0]), []);
const ARM_LEN = CUM[3];
/** 팔을 따라 잰 거리 비율과 둘레 각(0 손등, + 앞). */
function armUV(p) {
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
	// 한 번만 나누되, 꼭짓점은 한 번 더 나눴을 때의 자리로 옮긴다 — 면은 1/4, 굵기는 그대로
	V = catmullClark(V, Q)[0].slice(0, V.length);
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
