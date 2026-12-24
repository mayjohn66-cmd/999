// 왼발. 발목 고리에서 시작해 굽은 관처럼 발뒤꿈치를 돌아 앞꿈치까지 간 다음, 발가락 다섯을 뽑는다. 길이는 mm, 몸 좌표.
import { fitted, makeCage, rimOf, soften } from '../../../npc_baker/src/kit/cage.js';
import { add, cross, curve, dot, lerp, mad, mul, norm, smooth, sub, TAU } from '../../../npc_baker/src/util.js';
import { uv } from '../atlas.js';
import { leg } from './trunk.js';

/** 다리의 관이 발로 넘어가는 높이 */
export const SHANK = 128;
/** 고리의 꼭짓점이 놓이는 둘레 각(0이 앞 = 발등, +가 바깥쪽): 발등 여섯(엄지 쪽부터), 발바닥 여섯(새끼 쪽부터) */
const RING = [-75, -45, -15, 15, 45, 75, 105, 135, 165, 195, 225, 255].map((d) => (d / 360) * TAU);
/**
 * 발목에서 앞꿈치까지의 고리들: 발등, 바깥쪽 끝, 발바닥(뒤꿈치), 안쪽 끝의 자리. 앞 · 옆 윤곽에서 선 굵기만큼 들어간 값이다.
 * 마지막 수는 고리가 눕는 정도: 0이면 발목처럼 둥글고, 1이면 발가락 줄을 따라 비스듬히 지나가며 윗면이 바깥으로 비탈진다
 */
const RINGS = [
	[[74.4, 104, 18.4], [102.2, 103, -11], [74, 98, -48.2], [46.6, 105, -12], 0],
	[[75, 90.4, 26], [101.3, 86, -6], [74.5, 72, -53], [48, 86, -10], 0],
	[[75.6, 79, 38], [106.4, 68, 8], [73.5, 45, -58.4], [46.2, 66, -10], 0.15],
	[[76, 69.2, 52], [112.6, 54.5, 26], [73, 17, -56.4], [44.4, 49, -2], 0.35],
	[[75.6, 59.3, 66], [118.8, 43.5, 41], [74, 2.4, -32], [46.6, 37, 22], 0.55],
	[[74.5, 49.2, 80.5], [126, 33, 55], [80, 4.5, 16], [47.8, 28, 52], 0.75],
	[[72.6, 43.4, 97], [131.6, 21.4, 69.5], [87, 2.5, 68], [48.4, 24.6, 89], 1],
];
/** 발가락 뿌리: 갈피마다 발등 쪽과 발바닥 쪽. 발등이 꺼졌다 솟으면 앞에서 볼 때 토막 선이 생기므로 줄곧 내리막이어야 한다 */
const ROOT = [
	[[54.4, 31, 112], [80.6, 32.6, 109.5], [94, 30.6, 102.5], [106.4, 27.2, 95], [119, 23.6, 86.5], [130.8, 18.2, 79.5]],
	[[130, 4.6, 82], [118.6, 2.8, 91], [105.6, 2.6, 100], [93, 2.6, 107], [79.4, 2.6, 113], [57.5, 4.4, 114]],
];
/** 발가락마다의 마디: 가운데, 옆 반폭, 위아래 반폭. 윗선이 발등에서 내리막으로만 이어져야 앞에서 볼 때 군선이 없다 */
const TOES = [
	[[[67.4, 17.2, 118.5], 12.6, 15.2], [[68.8, 15.9, 129.5], 12.4, 13.4], [[69.6, 14.6, 137], 9.4, 10], [[70, 14.4, 140.4], 4.4, 4.8]],
	[[[87, 15.6, 113], 6.8, 13], [[89, 13.4, 124], 6.6, 10.6], [[90, 11, 132], 5.2, 7.4], [[90.4, 10, 135.4], 2.5, 3.2]],
	[[[100.4, 14.4, 106], 6.3, 11.8], [[102.8, 12.4, 115.6], 6.1, 9.6], [[104.2, 10, 122.8], 4.8, 6.6], [[104.6, 9, 126], 2.3, 2.9]],
	[[[112.6, 12.8, 97.5], 5.9, 10.4], [[115.6, 10.9, 105.6], 5.7, 8.5], [[117, 8.8, 111.4], 4.4, 5.8], [[117.4, 8, 114.2], 2.1, 2.6]],
	[[[125, 10.8, 88], 5.5, 8.4], [[127.7, 9.4, 94.4], 5.3, 7], [[128.8, 7.9, 99.6], 4.1, 5], [[129, 7.3, 102.2], 2, 2.4]],
];
const CORNER = 0.74;

/** 네 끝을 지나는 둥근 고리. 위아래 끝에서는 옆으로, 양옆 끝에서는 고리의 결을 따라 지나간다 */
function around([top, outer, sole, inner, lean], a) {
	const q = ((a / TAU) * 4 + 4) % 4;
	const [k, t] = [Math.floor(q), ((q % 1) * TAU) / 4];
	const up = k === 0 || k === 3;
	const [pole, side] = [up ? top : sole, k < 2 ? outer : inner];
	const tilt = up ? lean : Math.max(0, lean * 2 - 1); // 아래쪽은 뒤꿈치를 다 돌아 나온 다음부터 눕는다
	const o = [pole[0], side[1], lerp(side[2], pole[2], tilt)];
	const [p, s] = (k % 2 ? [Math.sin(t), Math.cos(t)] : [Math.cos(t), Math.sin(t)]).map((v) => v ** (up ? 0.86 : lerp(0.86, 0.7, tilt)));
	return mad(mad(o, sub(pole, o), k ? p : lerp(p, 1 - s ** 1.3, lean)), sub(side, o), s);
}

/** @returns { V 꼭짓점(mm), Q 사각형, rim 발목 고리(다리의 세로줄 순서) } */
export function buildFoot(cols) {
	const c = makeCage();
	const rows = [...[SHANK, SHANK - 9].map((y) => RING.map((a) => c.vert(leg.at(a, y)))), ...RINGS.map((r) => RING.map((a) => c.vert(around(r, a))))];
	const root = ROOT.flat().map((p) => c.vert(p));
	rows.push(root);
	for (let j = 0; j < rows.length - 1; j++) c.link(rows[j], rows[j + 1]);
	const frame = (t) => {
		const side = norm(mad([1, 0, 0], t, -t[0])); // 새끼발가락 쪽
		return [mul(side, -1), norm(cross(t, side))];
	};
	TOES.forEach((toe, k) => c.digit([root[k], root[k + 1], root[10 - k], root[11 - k]], toe.map(([p, a, b]) => [p, a * CORNER, b * CORNER]), (t) => {
		const [side, up] = frame(t);
		return [side, up[1] < 0 ? mul(up, -1) : up];
	}));
	const soft = soften(fitted(c, 3), 2);
	const P = soft.V.map(([x, y, z]) => [x, Math.max(y, 1.6), z]); // 바닥에 닿는 면은 평평하다
	const rim = rimOf(soft.Q);
	const mid = mul(rim.reduce((m, i) => add(m, P[i]), [0, 0, 0]), 1 / rim.length);
	const tri = (a, b, d) => dot(cross(sub(P[b], mid), sub(P[d], mid)), sub(P[a], mid));
	const out = soft.Q.reduce((n, [a, b, d, e]) => n + tri(a, b, d) + tri(a, d, e), 0) > 0;
	// 다리의 세로줄은 뒤에서 시작해 안쪽 → 앞 → 바깥으로 돈다
	const first = leg.at(-TAU / 2, SHANK);
	const far = (i) => Math.hypot(...sub(P[i], first));
	const s = rim.reduce((m, i, k) => (far(i) < far(rim[m]) ? k : m), 0);
	const step = P[rim[(s + 3) % rim.length]][0] < first[0] ? 1 : -1;
	if (rim.length !== cols) throw new Error(`발목 고리 ${rim.length}칸, 다리 ${cols}칸`);
	return { V: P, Q: out ? soft.Q : soft.Q.map((q) => [...q].reverse()), rim: Array.from({ length: cols + 1 }, (_, i) => rim[(s + step * i + rim.length * 2) % rim.length]) };
}

/** 발가락 사이의 골이 지나는 자리: 앞뒤 z → x */
const CLEFTS = [[[109, 80], [115, 80.2], [130, 81.8]], [[102, 93.6], [110, 94], [120, 96.2]], [[95, 106.2], [100, 106.8], [110, 109.4]], [[86, 118.4], [92, 119], [100, 121.8]]].map(curve);
/** 외곽선의 굵기 배율. 발가락 사이와 작은 발가락들의 윗면은 선이 나란히 여럿 놓이므로 반으로 줄인다. 비스듬히 볼 때 발가락이 한 덩어리로 검어지지 않는다 */
export function footLine([x, y, z]) {
	const cleft = Math.max(...CLEFTS.map((c) => smooth(4.6, 2.2, Math.abs(x - c(z)))));
	const small = smooth(76, 83, x) * smooth(130, 126, x) * smooth(6, 13, y);
	return 1 - 0.5 * smooth(84, 94, z) * Math.max(cleft, small);
}
/** 발등이 발가락으로 넘어가는 자리는 골이 얕다. 거기 생기는 짧은 토막 선을 지운다(갈피의 선은 그림에 있다) */
export const footCalm = ([, y, z]) => 2 * smooth(58, 70, z) * smooth(16, 24, y);

/** 면마다 그림이 놓이는 곳: 발가락 앞면은 앞에서 본 그림, 위를 보는 면은 위에서 본 그림, 바닥은 작은 그림, 나머지는 둘레를 펼친 띠. n은 면의 방향 */
export const footFace = ([, y, z], n) => (z > 92 && y < 44 && n[2] > 0.4 ? 'front' : n[1] > 0.45 ? 'top' : n[1] < -0.8 ? 'sole' : 'side');
const MAPS = {
	front: ([x, y]) => [0.02 + 0.45 * ((x - 44) / 94), 0.645 + 0.09 * ((42 - y) / 42)],
	top: ([x, , z]) => [0.02 + 0.45 * ((x - 44) / 94), 0.745 + 0.25 * ((z - 6) / 138)],
	sole: ([x, , z]) => [0.54 + 0.36 * ((x - 44) / 94), 0.69 + 0.3 * ((z + 62) / 206)],
	side: ([, y], turn) => [0.5 + 0.94 * (turn / TAU - 0.5), 0.512 + 0.12 * ((130 - y) / 130)],
};
export const footSpot = (face, p, turn) => MAPS[face](p, turn);
export const footUV = (face, p, turn) => uv('leg', ...footSpot(face, p, turn));
/** 둘레의 어느 쪽인가(0 ~ 2π, 뒤꿈치 한가운데가 0). 가운데는 발목에서 발바닥으로 내려가며 앞으로 옮겨 간다 */
export const footTurn = ([x, y, z]) => (Math.atan2(x - 76, z - lerp(-18, 30, smooth(104, 50, y))) + TAU * 1.5) % TAU;
