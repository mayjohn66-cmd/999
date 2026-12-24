// 왼손. 손바닥이 앞을 보고 엄지가 바깥쪽에 있다(시트의 정면 그림). 길이는 mm.
// 손 좌표 [u, v, w]로 적는다: u 손목 → 손끝, v 엄지 쪽, w 손바닥 쪽. 앞뒤 두께는 시트에 없어서 손 너비에 맞춰 정했다.
import { fitted, makeCage, rimOf, soften } from '../../../npc_baker/src/kit/cage.js';
import { add, cross, curve, dot, mad, mul, norm, smooth, sub, TAU } from '../../../npc_baker/src/util.js';
import { uv } from '../atlas.js';
import { arm } from './trunk.js';

const WRIST = [313.9, 876.9, 0]; // 손목 가운데
const U = [0.352, -0.936, 0]; // 시트에서 가운뎃손가락이 뻗은 방향
const V = [0.936, 0.352, 0];
/** 손 한가운데의 앞뒤 자리. 손가락 쪽은 살짝 앞으로 굽는다 */
const DEEP = curve([[-20, 5], [10, 7], [40, 9], [84, 9.5], [150, 10]]);
const world = ([u, v, w]) => mad(mad(mad(WRIST, U, u), V, v), [0, 0, 1], DEEP(u) + w);
/** 몸 좌표 → 손 좌표(w는 앞이 +) */
export const handOf = (p) => {
	const d = sub(p, WRIST);
	const u = dot(d, U);
	return [u, dot(d, V), p[2] - DEEP(u)];
};
/** 팔의 관이 손으로 넘어가는 자리(팔을 따라 잰 거리) */
export const CUFF = 415;

/** 손목 고리의 꼭짓점이 놓이는 둘레 각(엄지 쪽이 0, 손바닥이 90°): 손등 다섯, 손바닥 다섯 */
const RING = [-18, -54, -90, -126, -162, 162, 126, 90, 54, 18].map((d) => (d / 360) * TAU);
/** 손바닥의 가로 단면들: u, 새끼 쪽 · 엄지 쪽 끝 v, 손등 · 손바닥 두께, 엄지 두덩이 더 나온 정도 */
const PALM = [
	[-4, -19.2, 20.2, 13.6, 13.4, 0],
	[10, -19.8, 27.6, 12.8, 13.4, 2.4],
	[25, -24.2, 36.6, 12.2, 13, 4.4],
	[49, -24.4, 31.6, 11.6, 11.8, 2],
	[61, -23.4, 32.4, 11, 10.6, 0],
];
/** 손가락 뿌리의 다섯 자리(엄지 쪽부터): 겉과 손가락 사이의 갈피 [u, v] */
const ROOT = [[82, 33.8], [84.5, 18.4], [79.5, 2.2], [75.5, -11.4], [73, -24.6]];
/** 손가락마다의 마디: [u, v, w], 옆 반폭, 앞뒤 반폭 */
const FINGERS = [
	[[[95, 27.5, 0], 6.5, 7.2], [[112, 28, 1.6], 5.7, 6.4], [[127, 27.5, 4.4], 4.8, 5.4], [[136, 27.9, 6.8], 3.7, 4], [[140.4, 28.6, 8], 1.7, 1.9]],
	[[[97, 9.6, 1], 6.5, 7.5], [[114, 7, 2.8], 5.9, 6.7], [[130, 3.8, 6], 5.1, 5.6], [[141.5, 1.9, 9], 4, 4.2], [[147, 1.2, 10.4], 1.8, 2]],
	[[[95, -4.6, 0], 5.6, 7], [[111, -6.5, 1.8], 5, 6.2], [[126, -8.3, 5.2], 4.7, 5.2], [[136, -8.6, 8.2], 3.6, 3.9], [[140.6, -8.9, 9.4], 1.7, 1.9]],
	[[[88, -21.6, -1], 4.9, 5.8], [[101, -26.5, 0.6], 4.2, 4.8], [[109.5, -29.6, 2.6], 3.5, 3.9], [[114, -31, 4], 2.6, 2.9], [[117, -31.6, 4.8], 1.3, 1.5]],
];
const THUMB = [[[49.5, 38, 5], 8, 9], [[63.4, 41.9, 8.6], 6.9, 7.6], [[74.2, 48.4, 11], 5.4, 6], [[79.6, 52.2, 12], 3.5, 3.9], [[82, 54.2, 12.4], 1.6, 1.8]];
/** 둥근 단면의 네 귀퉁이가 놓이는 자리. 0.71이면 타원이다 */
const CORNER = 0.735;

/** @returns { V 몸 좌표(mm)의 꼭짓점, Q 사각형, rim 손목 고리(팔의 세로줄 순서) } */
export function buildHand(cols) {
	const c = makeCage();
	// 손목: 팔의 관이 끝난 자리를 그대로 이어받는다
	const rows = [RING.map((a) => c.vert(handOf(arm.at(TAU / 4 - a, CUFF))))];
	for (const [u, lo, hi, back, palm, mound] of PALM)
		rows.push(RING.map((a) => {
			const [k, s] = [Math.cos(a), Math.sin(a)];
			const flat = (v) => Math.sign(v) * Math.pow(Math.abs(v), 0.82);
			return c.vert([u, (lo + hi) / 2 + ((hi - lo) / 2) * flat(k), flat(s) * (s < 0 ? back : palm) + (s > 0 ? mound * (0.35 + 0.65 * k) : 0)]);
		}));
	const back = ROOT.map(([u, v]) => c.vert([u - 1.5, v, -9]));
	const front = ROOT.map(([u, v]) => c.vert([u, v, 8.6]));
	const root = [...back, ...front.reverse()];
	rows.push(root);
	const HOLE = 3; // 엄지가 나오는 칸: 셋째와 넷째 단면 사이
	for (let j = 0; j < rows.length - 1; j++) c.link(rows[j], rows[j + 1], j === HOLE ? 9 : -1);
	const round = (list) => list.map(([p, a, b]) => [p, a * CORNER, b * CORNER]);
	const frame = (t) => {
		const up = norm(mad([0, 0, -1], t, t[2])); // 손등 쪽
		return [norm(cross(t, up)), up];
	};
	const plus = (t) => {
		const [e, up] = frame(t);
		return [e[1] < 0 ? mul(e, -1) : e, up]; // 옆 방향은 늘 엄지 쪽
	};
	FINGERS.forEach((f, k) => c.digit([root[k], root[k + 1], root[8 - k], root[9 - k]], round(f), plus));
	const [a, b] = [rows[HOLE], rows[HOLE + 1]];
	c.digit([a[0], b[0], b[9], a[9]], round(THUMB), plus);
	const soft = soften(fitted(c, 3), 2);
	const P = soft.V.map(world);
	// 안팎과, 손목 고리의 시작 자리를 팔에 맞춘다
	const rim = rimOf(soft.Q);
	const first = arm.at(TAU / 4, CUFF);
	const far = (i) => Math.hypot(...sub(P[i], first));
	const s = rim.reduce((m, i, k) => (far(i) < far(rim[m]) ? k : m), 0);
	const turn = (n) => rim[(s + n * rim.length + rim.length) % rim.length];
	const step = dot(sub(P[turn(1 / rim.length)], first), [0, 0, 1]) > 0 ? 1 : -1; // 팔의 세로줄은 바깥 → 앞 → 안 → 뒤로 돈다
	// 면이 바깥을 보게 뒤집는다. 손목 고리의 가운데에서 재면 뚫린 자리는 부피에 들지 않는다
	const mid = mul(rim.reduce((m, i) => add(m, P[i]), [0, 0, 0]), 1 / rim.length);
	const tri = (a, b, c) => dot(cross(sub(P[b], mid), sub(P[c], mid)), sub(P[a], mid));
	const out = soft.Q.reduce((n, [a, b, c, d]) => n + tri(a, b, c) + tri(a, c, d), 0) > 0;
	if (rim.length !== cols) throw new Error(`손목 고리 ${rim.length}칸, 팔 ${cols}칸`);
	return { V: P, Q: out ? soft.Q : soft.Q.map((q) => [...q].reverse()), rim: Array.from({ length: cols + 1 }, (_, i) => rim[(s + step * i + rim.length * 2) % rim.length]) };
}

/** 엄지가 손바닥에서 갈라지기 시작하는 자리는 골이 얕아 선이 얼룩진다. 거기만 외곽선을 지운다 */
export const handLine = ([u, v, w]) => smooth(7, 13, Math.hypot(u - 46, v - 31, (w - 6) * 0.7));

/** 손의 그림 자리: 손바닥 그림이 왼쪽, 손등 그림이 오른쪽 */
export const handSpot = ([u, v], palm) => [(palm ? 0.25 : 0.75) + (v - 11) / 194, 0.53 + 0.46 * ((u + 28) / 178)];
export const handUV = (q, palm) => uv('arm', ...handSpot(q, palm));
