// 손을 짜는 공용 틀. 손바닥의 고리와 손가락 마디의 치수만 넘기면, 손목에서 손끝까지 한 장으로 잇는다.
// 손 좌표 [u, v, w]로 적는다: u 손목 → 손끝, v 엄지 쪽, w 손바닥 쪽. 길이는 mm.
import { add, cross, dot, mad, mul, norm, smooth, sub, TAU } from '../util.js';
import { fitted, makeCage, rimOf, soften } from './cage.js';

/** 고리의 꼭짓점 열 개가 놓이는 둘레 각(엄지 쪽이 0, 손바닥이 90°): 손등 다섯은 엄지 쪽부터, 손바닥 다섯은 새끼 쪽부터 */
export const RING = [-18, -54, -90, -126, -162, 162, 126, 90, 54, 18].map((d) => (d / 360) * TAU);
/** 둥근 단면의 네 귀퉁이가 놓이는 자리. 0.71이면 타원이다 */
const CORNER = 0.735;
const HOLE = 3; // 엄지가 나오는 칸: 셋째와 넷째 고리 사이

/** 손바닥 단면 하나의 고리: u, 새끼 쪽 · 엄지 쪽 끝 v, 손등 · 손바닥 두께, 엄지 두덩이 더 나온 정도 */
const slice = ([u, lo, hi, back, palm, mound]) =>
	RING.map((a) => {
		const [k, s] = [Math.cos(a), Math.sin(a)];
		const flat = (v) => Math.sign(v) * Math.pow(Math.abs(v), 0.82);
		return [u, (lo + hi) / 2 + ((hi - lo) / 2) * flat(k), flat(s) * (s < 0 ? back : palm) + (s > 0 ? mound * (0.35 + 0.65 * k) : 0)];
	});
/** 손가락 뿌리의 다섯 자리(엄지 쪽부터): 겉과 손가락 사이의 갈피 [u, v] */
const ROOT = [[82, 33.8], [84.5, 18.4], [79.5, 2.2], [75.5, -11.4], [73, -24.6]];
/**
 * 공용 소체의 편 손. 다른 인물의 손은 이 치수를 고치고 손가락을 구부려 만든다. 손의 그림은 모두 이 편 손 위에 그린다.
 *   palm 손바닥의 고리들, back · front 손가락 뿌리 다섯 자리의 손등 쪽과 손바닥 쪽
 *   fingers 손가락마다의 마디: [가운데 자리, 옆 반폭, 앞뒤 반폭], thumb 엄지의 마디, roll 엄지가 손바닥 쪽으로 돌아간 각
 */
export const FLAT = {
	palm: [[-4, -19.2, 20.2, 13.6, 13.4, 0], [10, -19.8, 27.6, 12.8, 13.4, 2.4], [25, -24.2, 36.6, 12.2, 13, 4.4], [49, -24.4, 31.6, 11.6, 11.8, 2], [61, -23.4, 32.4, 11, 10.6, 0]].map(slice),
	back: ROOT.map(([u, v]) => [u - 1.5, v, -9]),
	front: ROOT.map(([u, v]) => [u, v, 8.6]),
	fingers: [
		[[[95, 27.5, 0], 6.5, 7.2], [[112, 28, 1.6], 5.7, 6.4], [[127, 27.5, 4.4], 4.8, 5.4], [[136, 27.9, 6.8], 3.7, 4], [[140.4, 28.6, 8], 1.7, 1.9]],
		[[[97, 9.6, 1], 6.5, 7.5], [[114, 7, 2.8], 5.9, 6.7], [[130, 3.8, 6], 5.1, 5.6], [[141.5, 1.9, 9], 4, 4.2], [[147, 1.2, 10.4], 1.8, 2]],
		[[[95, -4.6, 0], 5.6, 7], [[111, -6.5, 1.8], 5, 6.2], [[126, -8.3, 5.2], 4.7, 5.2], [[136, -8.6, 8.2], 3.6, 3.9], [[140.6, -8.9, 9.4], 1.7, 1.9]],
		[[[88, -21.6, -1], 4.9, 5.8], [[101, -26.5, 0.6], 4.2, 4.8], [[109.5, -29.6, 2.6], 3.5, 3.9], [[114, -31, 4], 2.6, 2.9], [[117, -31.6, 4.8], 1.3, 1.5]],
	],
	thumb: [[[49.5, 38, 5], 8, 9], [[63.4, 41.9, 8.6], 6.9, 7.6], [[74.2, 48.4, 11], 5.4, 6], [[79.6, 52.2, 12], 3.5, 3.9], [[82, 54.2, 12.4], 1.6, 1.8]],
	roll: 0,
};

/**
 * @param S FLAT과 같은 꼴의 치수에 wrist(팔의 관이 끝난 자리의 고리)를 더한 것. 전부 손 좌표
 * @param place 손 좌표 → 몸 좌표
 * @param o from 팔의 첫 세로줄이 손목에 닿는 자리(몸 좌표), toward 다음 세로줄이 있는 쪽, cols 팔의 세로줄 수
 * @returns { V 몸 좌표의 꼭짓점, Q 사각형, rim 손목 고리(팔의 세로줄 순서) }. 꼭짓점과 사각형의 차례는 치수와 상관없이 늘 같다
 */
export function makeHand({ wrist, palm, back, front, fingers, thumb, roll }, place, { from, toward, cols }) {
	const c = makeCage();
	const rows = [wrist, ...palm].map((row) => row.map(c.vert));
	const [top, under] = [back, front].map((row) => row.map(c.vert));
	const root = [...top, ...under.reverse()];
	rows.push(root);
	for (let j = 0; j < rows.length - 1; j++) c.link(rows[j], rows[j + 1], j === HOLE ? 9 : -1);
	const round = (list) => list.map(([p, a, b]) => [p, a * CORNER, b * CORNER]);
	/** 마디의 옆 방향(늘 엄지 쪽)과 손등 쪽 방향. turn만큼 손등 쪽이 엄지 쪽으로 돌아간다 */
	const frame = (turn) => (t) => {
		const up = norm(mad([0, 0, -1], t, t[2]));
		const e = norm(cross(t, up));
		const side = e[1] < 0 ? mul(e, -1) : e;
		if (!turn) return [side, up];
		const [k, s] = [Math.cos(turn), Math.sin(turn)];
		return [mad(mul(side, k), up, -s), mad(mul(up, k), side, s)];
	};
	fingers.forEach((f, k) => c.digit([root[k], root[k + 1], root[8 - k], root[9 - k]], round(f), frame(0)));
	const [a, b] = [rows[HOLE], rows[HOLE + 1]];
	c.digit([a[0], b[0], b[9], a[9]], round(thumb), frame(roll));
	const soft = soften(fitted(c, 3), 2);
	const P = soft.V.map(place);
	// 안팎과, 손목 고리의 시작 자리를 팔에 맞춘다
	const rim = rimOf(soft.Q);
	const far = (i) => Math.hypot(...sub(P[i], from));
	const s = rim.reduce((m, i, k) => (far(i) < far(rim[m]) ? k : m), 0);
	const turn = (n) => rim[(s + n * rim.length + rim.length) % rim.length];
	const step = dot(sub(P[turn(1 / rim.length)], from), toward) > 0 ? 1 : -1;
	// 면이 바깥을 보게 뒤집는다. 손목 고리의 가운데에서 재면 뚫린 자리는 부피에 들지 않는다
	const mid = mul(rim.reduce((m, i) => add(m, P[i]), [0, 0, 0]), 1 / rim.length);
	const tri = (a, b, c) => dot(cross(sub(P[b], mid), sub(P[c], mid)), sub(P[a], mid));
	const out = soft.Q.reduce((n, [a, b, c, d]) => n + tri(a, b, c) + tri(a, c, d), 0) > 0;
	if (rim.length !== cols) throw new Error(`손목 고리 ${rim.length}칸, 팔 ${cols}칸`);
	return { V: P, Q: out ? soft.Q : soft.Q.map((q) => [...q].reverse()), rim: Array.from({ length: cols + 1 }, (_, i) => rim[(s + step * i + rim.length * 2) % rim.length]) };
}

/** 편 손의 그림 자리(0~1): 손바닥 그림이 왼쪽, 손등 그림이 오른쪽 */
export const handChart = ([u, v], palm) => [(palm ? 0.25 : 0.75) + (v - 11) / 194, (u + 28) / 178];
/** 편 손에서 엄지가 손바닥에서 갈라지기 시작하는 자리는 골이 얕아 선이 얼룩진다. 거기만 외곽선을 지운다 */
export const webLine = ([u, v, w]) => smooth(7, 13, Math.hypot(u - 46, v - 31, (w - 6) * 0.7));
