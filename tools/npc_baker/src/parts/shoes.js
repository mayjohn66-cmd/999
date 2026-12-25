// 갈색 페니 로퍼. 골(신발 속 발 모양)을 옆벽과 발등 두 면을 둥글게 이은 입체로 적고, 그 겉면에 갑피 · 띠 · 혀를 얹는다.
// 길이는 mm, 왼발. 가운데(x = CX)를 0으로 두고 짓는다.
import { INK, swatch, uv } from '../atlas.js';
import { carve, root } from '../kit/field.js';
import { column } from '../kit/loft.js';
import { thin } from '../kit/thin.js';
import { finish, seam, settle, slope, stops, weave } from '../kit/weave.js';
import { Part } from '../mesh.js';
import { wLeg } from '../rig.js';
import { clamp, curve, lerp, mad, mix, norm, smooth, sub, TAU } from '../util.js';

export const CX = 74.5;
export const LEATHER = [0.75, 0.68, 0.69];

// ── 골 ──────────────────────────────────────────────────
const along = (...rows) => curve(rows);
/** 옆벽: 높이마다의 바닥 모양. 앞코는 둥글고 뒤축은 네모지다 */
const box = column({
	w: along([0, 43.8], [25, 44.2], [40, 43.4], [52, 41.6], [64, 39], [76, 36.8], [88, 35], [100, 33.4], [116, 31]),
	f: along([0, 129], [14, 132.4], [25, 134.4], [36, 134.8], [46, 134], [60, 131], [116, 116]),
	b: along([0, -71], [48, -71], [64, -71.2], [74, -70.6], [82, -68.9], [88, -67.3], [94, -65.4], [100, -63], [106, -60.4], [116, -56]),
	e: () => 72,
	nf: () => 2.25,
	nb: () => 3.4,
	range: [-5, 116],
});
/** 발허리와 뒤축은 앞볼보다 좁다. 신목은 양말을 감싸야 해서 위로 갈수록 덜 좁아진다. 앞뒤 자리와 높이 → 폭의 비율 */
const NARROW = along([-76, 0.18], [-40, 0.18], [-20, 0.165], [0, 0.13], [24, 0.066], [44, 0.02], [62, 0], [140, 0]);
const slim = (y, z) => 1 - NARROW(z) * smooth(82, 44, y);
/** 옆벽까지의 거리 */
const wall = (x, y, z) => box.field(x / slim(y, z), y, z);
/** 옆벽을 둘레 각 a(0이 앞, +가 바깥쪽)에서 만나는 자리 */
const wallAt = (a, y) => {
	const p = box.at(a, y);
	return [p[0] * slim(y, p[2]), y, p[2]];
};
/** 발등을 옆에서 본 윤곽 */
const TOP = along([-80, 170], [0, 134], [20, 115.6], [29, 105.6], [35, 98.8], [40, 93], [45, 87.4], [52, 81.4], [60, 75.4], [70, 69.2], [80, 64.4], [90, 61], [100, 58.8], [110, 57.6], [120, 57], [140, 57]);
const CROWN = along([20, 0.012], [50, 0.0095], [90, 0.007], [130, 0.0065]); // 가로로 둥근 정도
const lid = (x, y, z) => {
	const s = (TOP(z + 1) - TOP(z - 1)) / 2;
	return (y - TOP(z) + CROWN(z) * x * x) / Math.hypot(1, s, 2 * CROWN(z) * x);
};
const last = (x, y, z) => carve(wall(x, y, z), lid(x, y, z), 32);
const out = (p) => norm(slope(last, p));
/** 속의 한 점에서 그쪽으로 뻗은 선이 겉면에 닿는 자리 */
const cast = (c, d) => mad(c, d, root((r) => last(...mad(c, d, r)), 0, 170, 22));
/** 옆에서 본 (z, y) → 바깥쪽 겉면의 자리 */
export const onSide = (z, y) => cast([0, y, z], [1, 0, 0]);
/** 앞코 둘레의 자리: 위에서 본 각(도, 0이 앞, 90이 바깥쪽 옆)과 높이 */
export const onToe = (a, y) => cast([0, y, 60], [Math.sin((a * Math.PI) / 180), 0, Math.cos((a * Math.PI) / 180)]);

// ── 바닥 ────────────────────────────────────────────────
/** 밑창의 윗선과 아랫선: 앞뒤 자리 → 높이 */
const WELT = along([-76, 33], [-45, 31], [-25, 29], [0, 25.2], [20, 21], [40, 17.6], [60, 15.8], [80, 15.2], [100, 15.4], [120, 16], [132, 16.6], [138, 17]);
const LOW = along([-76, 15], [-20, 14.5], [-6, 13.5], [8, 10], [22, 5], [36, 1.2], [50, 0], [90, 0], [108, 1.3], [124, 4], [137, 8]);

const COLS = 64;
/** 바닥 둘레를 나눈 자리들. 0이 앞코, 가운데가 뒤축이고 바깥쪽으로 먼저 돈다 */
const ROUND = (() => {
	const at = (a) => {
		const p = wallAt(a, 20);
		return wallAt(a, WELT(p[2]));
	};
	const n = 1440;
	const pts = Array.from({ length: n + 1 }, (_, i) => at((i / n) * TAU));
	const L = [0];
	for (let i = 1; i <= n; i++) L.push(L[i - 1] + Math.hypot(...sub(pts[i], pts[i - 1])) * (1 + 0.5 * smooth(20, 70, pts[i][2]))); // 둥근 앞코는 더 촘촘하게
	let i = 0;
	const row = Array.from({ length: COLS + 1 }, (_, k) => {
		const want = (L[n] * k) / COLS;
		while (i < n - 1 && L[i + 1] < want) i++;
		return pts[i].map((v, c) => lerp(v, pts[i + 1][c], (want - L[i]) / (L[i + 1] - L[i])));
	});
	for (const k of [0, COLS / 2, COLS]) row[k][0] = 0;
	return row;
})();
/** 뒤축 쪽에서 센 자리 번호 → 앞코에서 0, 뒤축에서 1 */
const half = (i) => 1 - Math.abs(1 - (2 * i) / COLS);
const side = (i) => (i <= COLS / 2 ? 1 : -1);

// ── 갑피 ────────────────────────────────────────────────
/** 신목: 띠의 뒤 가장자리에서 시작해 옆으로 내려왔다가 뒤축으로 올라간다(바깥쪽 반쪽) */
const MOUTH = seam(last, [[0, 84, 49], [12, 83.6, 48.4], [22, 80.4, 46], [30.5, 75.6, 40], [35.4, 68.6, 31], [37.4, 63.4, 20], [37.8, 64.6, 9], [37, 71, -4], [35.6, 78.6, -22], [32, 86.6, -40], [22, 95, -56], [0, 100, -63]], () => [0, 1, 0]);
const MOUTH_AT = curve([[0, 0], [0.22, 0.13], [0.44, 0.27], [0.56, 0.42], [0.8, 0.73], [1, 1]]); // 바닥 둘레 → 신목 둘레
const flip = (p, i) => (side(i) < 0 ? [-p[0], p[1], p[2]] : p);

const w = (p) => wLeg([(p[0] + CX) / 1000, 0.05, 0]);
const put = (p) => [p[0] + CX, p[1], p[2]];

/**
 * 가죽 끝의 말린 두께. 겉에서 넘어가는 줄(edge)과 안감(inner)으로 나눠 짠다. 외곽선은 가죽 끝에서 나가는 쪽으로만 벌려서, 어느 쪽에서 봐도 끝에 제 굵기로 붙는다
 * @param at (i) → [끝의 자리(바깥쪽 반쪽), 끝에서 나가는 방향, 좌우 부호, 두께를 둘 정도 0~1]
 * @param edge · inner [끝에서 나간 길이, 속으로 들어간 길이]들
 */
function rim(part, cols, at, edge, inner, tex) {
	const turn = (v, s) => [v[0] * s, v[1], v[2]];
	const row = ([up, inside]) => (i) => {
		const [p, v, s, k] = at(i);
		return put(turn(mad(mad(p, v, up * k), out(p), -inside), s));
	};
	const wide = (f) => Object.assign(f, { side: (i) => ((q) => turn(q[1], q[2]))(at(i)), line: 1 });
	const inward = (p) => out(settle(last, sub(p, [CX, 0, 0]), 0, 3)).map((v) => -v);
	const soft = (p) => ({ w: w(sub(p, [CX, 0, 0])) });
	weave(part, cols, edge.map((r, j) => (j ? wide(row(r)) : row(r))), (p, i, j) => ({ uv: tex(i), ...soft(p), line: at(i)[3] }), (p) => out(sub(p, [CX, 0, 0])));
	weave(part, cols, inner.map((r, j) => (j < 2 ? wide(row(r)) : row(r))), (p, i, j) => ({ uv: swatch('shoeIn'), ...soft(p), line: 0 }), inward);
}

function upper() {
	const part = new Part('LeftShoe', { shade: LEATHER, ink: INK.dark });
	const ends = Array.from({ length: COLS + 1 }, (_, i) => MOUTH.at(MOUTH_AT(half(i))));
	const path = (i, t) => {
		const [a, b] = [flip(ROUND[i], i), ends[i]];
		const c = [0, 38, clamp(a[2], -24, 62)];
		const [d0, d1] = [norm(sub(a, c)), norm(sub(b, c))];
		const turn = Math.acos(clamp(d0[0] * d1[0] + d0[1] * d1[1] + d0[2] * d1[2], -1, 1));
		const d = d0.map((v, k) => (Math.sin((1 - t) * turn) * v + Math.sin(t * turn) * d1[k]) / Math.sin(turn));
		return flip(cast(c, norm(d)), i);
	};
	const rows = stops(path, COLS, { shortest: 2.4, longest: 9, tol: 0.1 });
	const spot = (i, t) => uv('shoe', i / COLS, 1 - t);
	const vert = (line) => (p, i, j) => ({ uv: spot(i, rows[j]), w: w(p), line });
	const cloth = rows.map((t) => (i) => path(i, t));
	weave(part, COLS, cloth.map((f) => (i) => put(f(i))), (p, i, j) => ({ ...vert(1)(sub(p, [CX, 0, 0]), i, j) }), (p) => out(sub(p, [CX, 0, 0])));
	// 신목의 두께: 둥글게 말려 양말 쪽으로 넘어간다. 띠에 덮이는 앞쪽에는 두지 않는다
	const bare = (i) => smooth(0.3, 0.44, MOUTH_AT(half(i)));
	rim(part, COLS, (i) => {
		const k = MOUTH_AT(half(i));
		const p = MOUTH.at(k);
		return [p, MOUTH.side(k, p), side(i), bare(i)];
	}, [[0, 0], [1.1, 0.5], [1.5, 1.6]], [[1.5, 1.6], [0.8, 2.8], [-9, 3.4]], (i) => uv('shoe', i / COLS, 0));
	return finish(part);
}

// ── 발등의 띠와 혀 ──────────────────────────────────────
const [N_STRAP, ENDS] = [36, 0.9];
/** 띠의 자리: 가로 q(−1 안쪽 밑 ~ 1 바깥쪽 밑), 앞뒤 f(0 뒤 ~ 1 앞) → 겉면의 자리 */
function onStrap(q, f) {
	const k = Math.pow(Math.abs(q), 2.4);
	const z = lerp(lerp(44.6, 11.4, k), lerp(68.6, 37.4, k), f);
	const a = (q * lerp(63, 79, f) * Math.PI) / 180;
	return cast([0, 40, z], [Math.sin(a), Math.cos(a), 0]);
}
function strap() {
	const part = new Part('Strap', { shade: LEATHER, ink: INK.dark });
	const rows = [[0, -1], [0, 1.3], [0.05, 2.5], [0.3, 2.8], [0.7, 2.8], [0.95, 2.5], [1, 1.3], [1, -1]];
	const at = (i) => lerp(-1, 1, i / N_STRAP);
	weave(part, N_STRAP, rows.map(([f, up]) => (i) => {
		const q = at(i);
		const p = onStrap(q, f);
		const end = smooth(1, ENDS, Math.abs(q)); // 양 끝은 옆면에 박아 붙인 것처럼 낮아진다
		return put(mad(p, out(p), lerp(-1, up, end)));
	}), (p, i, j) => ({ uv: uv('strap', ...strapSpot(rows[j][0], at(i))), w: w(sub(p, [CX, 0, 0])) }), (p) => out(settle(last, sub(p, [CX, 0, 0]), 0, 3)));
	return finish(part);
}
/** 혀: 띠 밑에서 올라와 발목 앞을 감싸는 둥근 판. 뒤 가장자리를 옆에서 본 선 */
const TONGUE = seam(last, [[0, 108.4, 26], [10, 107.4, 25], [20, 102.4, 19.4], [27.6, 94.6, 13], [32, 85, 8.6], [35, 75, 8.6], [37, 64, 12.6], [38.6, 56, 18]], () => [0, 0, -1]);
function tongue() {
	const part = new Part('Tongue', { shade: LEATHER, ink: INK.dark });
	const n = 32;
	const edge = (i) => {
		const q = (2 * i) / n - 1;
		const s = q < 0 ? -1 : 1;
		return [s, Math.abs(q)];
	};
	const spot = (i, d, lift) => {
		const [s, k] = edge(i);
		const p = TONGUE.at(k * 0.94);
		const v = TONGUE.side(k * 0.94, p); // 뒤쪽(발목 쪽)
		const q = d ? settle(last, mad(p, v, -d)) : p;
		const r = mad(q, out(q), lift);
		return [r[0] * s, r[1], r[2]];
	};
	const rows = [[34, -1.2], [24, -1], [14, -0.6], [6, -0.3], [2, -0.4], [0, -0.8]];
	weave(part, n, rows.map(([d, lift]) => (i) => put(spot(i, d, lift))), (p, i, j) => ({ uv: uv('strap', ...tongueSpot((2 * i) / n - 1, 1 - rows[j][0] / 34)), w: w(sub(p, [CX, 0, 0])) }), (p) => out(settle(last, sub(p, [CX, 0, 0]), 0, 3)));
	rim(part, n, (i) => {
		const [s, k] = edge(i);
		const p = TONGUE.at(k * 0.94);
		return [p, TONGUE.side(k * 0.94, p), s, 1];
	}, [[0, 0.8], [0.6, 1.4], [0.6, 2.4]], [[0.6, 2.4], [0, 3.2], [-7, 4]], (i) => uv('strap', ...tongueSpot((2 * i) / n - 1, 1)));
	return finish(part);
}

// ── 밑창과 굽 ───────────────────────────────────────────
const HEEL = -21; // 굽의 앞면
/** 바닥 가장자리는 옆과 앞코로 갈수록 둥글게 들린다. q 가로 자리(−1~1) */
const [TIP, BACK] = [ROUND[0][2], ROUND[COLS / 2][2]]; // 앞코와 뒤축의 끝
const under = (z, q) => LOW(z) + Math.min(11, 0.72 * (WELT(z) - LOW(z))) * Math.max(Math.pow(Math.abs(q), 2.8), Math.pow(clamp((z - 90) / (TIP - 90)), 3));
const heelLow = (z, q) => 7.5 * Math.max(Math.pow(Math.min(1, Math.abs(q)), 3.6), Math.pow(clamp((z + 48) / (BACK + 48)), 4));
const grow = (p, d) => {
	const g = norm(slope((x, y, z) => wall(x, 20, z), [p[0], 20, p[2]]));
	return [p[0] + g[0] * d, p[1], p[2] + g[2] * d];
};
const wide = (z) => root((x) => wall(x, 20, z), 0, 60, 22); // 그 자리의 바닥 반폭
function sole() {
	const part = new Part('Sole', { shade: [0.84, 0.8, 0.8], ink: INK.dark });
	const dark = { uv: swatch('sole') };
	const ring = (d, y) => (i) => {
		const [x, , z] = grow(ROUND[i], d); // ROUND의 x는 앞코에서 바깥쪽으로 돌아 한 바퀴 이어진다
		return put([x, y(ROUND[i][2]), z]);
	};
	const edge = [ring(-0.4, (z) => under(z, 1)), ring(1.5, (z) => under(z, 1) + 2.6), ring(1.7, (z) => WELT(z) - 0.8), ring(0.7, (z) => WELT(z) + 0.6), ring(-3, (z) => WELT(z) + 0.4)];
	const flat = new Map(); // 옆면은 한 톤으로 빛을 받는다
	const face = (ids, get) => ids.forEach((row) => row.forEach((id, i) => flat.set(id, get(i))));
	const away = (p) => ((g) => norm([g[0], 0.12, g[2]]))(slope((x, y, z) => wall(x, 20, z), [p[0], 20, p[2]]));
	face(part.grid(COLS, edge.length - 1, (u, v, i, j) => ({ p: edge[j](i).map((q) => q / 1000), ...dark, w: w(ROUND[i]) })), (i) => away(ROUND[i]));
	// 바닥
	part.grid(16, COLS / 2, (u, v, i, j) => {
		const q = i === 0 ? 1 : i === 16 ? -1 : Math.cos(u * Math.PI);
		const [a, b] = [j, COLS - j].map(ring(-0.4, (z) => under(z, q)));
		const p = q === 1 ? a : q === -1 ? b : mix(b, a, (q + 1) / 2);
		return { p: p.map((v) => v / 1000), ...dark, w: w(ROUND[j]), line: Math.abs(q) < 1 && p[2] < HEEL + 12 ? 0 : 1 }; // 굽과 만나는 오목한 자리에는 선을 두지 않는다
	});
	// 굽: 밑창보다 옆이 조금 좁고 뒤끝은 나란하다. 앞은 반듯한 D자다
	const x0 = wide(HEEL) * 0.94;
	const loop = [[x0, HEEL], ...ROUND.filter((p) => p[2] < HEEL).map(([x, , z]) => [x * 0.94, z]), [-x0, HEEL]];
	const all = [...loop, ...[-0.6, 0, 0.6].map((q) => [x0 * q, HEEL]), loop[0]];
	const out2 = ([x, z], d) => (z >= HEEL ? [x * (1 + d / x0), z] : ((g) => [g[0], g[2]])(grow([x, 20, z], d)));
	const rows = [[-0.4, (z, q) => heelLow(z, q)], [0.7, (z, q) => heelLow(z, q) + 2.4], [0.7, (z) => under(z, 1) + 3.4]];
	face(part.grid(all.length - 1, rows.length - 1, (u, v, i, j) => {
		const [d, y] = rows[j];
		const [x, z] = out2(all[i], d);
		const front = all[i][1] >= HEEL; // 앞면은 밑창 속에서 끝난다
		return { p: [(x + CX) / 1000, (j === 2 && front ? LOW(HEEL) + 5 : y(z, x / Math.max(6, wide(z) + d))) / 1000, z / 1000], ...dark, w: w([x, 0, z]), line: j === 2 ? 0 : 1 };
	}), (i) => (all[i][1] >= HEEL ? [0, 0.12, 0.99] : away([all[i][0], 20, all[i][1]])));
	const inward = [1, 0.8, 0.4, 0];
	part.grid(all.length - 1, inward.length - 1, (u, v, i, j) => {
		const [xe, ze] = out2(all[i], -0.4);
		const [x, z] = [xe * inward[j], lerp(-46, ze, inward[j])];
		return { p: [(x + CX) / 1000, heelLow(z, x / Math.max(6, wide(z) - 0.4)) / 1000, z / 1000], ...dark, w: w([0, 0, z]) };
	}, { flip: true });
	part.normals(50);
	for (const [i, n] of flat) part.N[i] = n;
	return part;
}

/** 띠와 혀는 한 칸을 나눠 쓴다: 위 한 토막이 혀, 나머지가 띠 */
export const strapSpot = (f, q) => [f, lerp(0.16, 1, (q + 1) / 2)];
export const tongueSpot = (a, t) => [(a + 1) / 2, 0.13 * t];

/** 띠 밑에 깔린 혀인가: 띠는 겉면에서 떠 있다 */
export const onTongue = ([x, y, z]) => last(x - CX, y, z) < 0.9;

export function buildShoes() {
	const shoe = upper();
	for (const p of [strap(), tongue()]) shoe.merge(p);
	thin(shoe);
	const base = thin(sole());
	return [shoe, shoe.mirror(), base, base.mirror()];
}
