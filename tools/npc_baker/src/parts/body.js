// 목·스웨터·다리·양말
import { Part } from '../mesh.js';
import { INK, swatch, uv } from '../atlas.js';
import { clamp, curve, gauss, lerp, mix, mul, norm, pace, smooth, sub, TAU } from '../util.js';
import { blend, wArm, wLeg, wNeck, wTorso } from '../rig.js';
import { leg, neck, torso, torsoNormal } from './shapes.js';
import { SKIN_INK, SKIN_SHADE } from './head.js';

const KNIT_SHADE = [0.73, 0.65, 0.65];
const KNIT_INK = INK.dark;

// ── 목 ──────────────────────────────────────────────────
const NECK_TOP = 1.385;
const NECK_LOW = 1.235;
const neckUV = (a, y) => uv('neck', 0.5 + a / TAU, (NECK_TOP - y) / (NECK_TOP - NECK_LOW));

export function buildNeck() {
	const part = new Part('Neck', { shade: SKIN_SHADE, ink: SKIN_INK });
	const tall = (i) => lerp(NECK_LOW, NECK_TOP, i / 60);
	const ys = pace(Array.from({ length: 61 }, (_, i) => [0, 0.5, 1].map((k) => mul(neck(k * Math.PI, tall(i)), 1000))), { tol: 0.1, longest: 16, shortest: 2.5 }).map(tall); // 어깨로 벌어지는 자리일수록 촘촘하다
	part.grid(40, ys.length - 1, (u, v, i, j) => {
		const a = (u - 0.5) * TAU;
		const p = neck(a, ys[j]);
		return { p, uv: neckUV(a, ys[j]), w: wNeck(p) };
	});
	return part.normals();
}

// ── 스웨터 ──────────────────────────────────────────────
const D = Math.PI / 180;
/** 0→1→0→1… 반복 무늬가 이음매에서 뒤집히지 않게 접어서 쓴다. */
export const wave = (t) => 1 - Math.abs((t % 2) - 1);
// 목둘레선과 목 밴드 아래선(방위각 → 높이)
// 양 끝에 대칭점을 하나씩 더 둬서 앞뒤 가운데가 꺾이지 않는다
const COLLAR_TOP = curve([[-25, 1.2625], [0, 1.2605], [25, 1.2625], [42, 1.269], [54.6, 1.2775], [63, 1.2855], [72, 1.2945], [82, 1.3012], [90, 1.3036], [110, 1.3042], [140, 1.301], [160, 1.2965], [180, 1.2945], [200, 1.2965]]);
const COLLAR_LOW = curve([[-19, 1.2368], [0, 1.2345], [19, 1.2368], [43, 1.2465], [53.5, 1.254], [68, 1.27], [76, 1.2815], [84, 1.2895], [92, 1.2935], [110, 1.2925], [140, 1.281], [160, 1.271], [180, 1.267], [200, 1.271]]);

const COLS = 48;
const HOLE = [10, 17]; // 소매 구멍: 정면에서 75°~127.5° 사이의 칸
const LEVEL = [1.2931, 1.262, 1.238, 1.213, 1.188, 1.163, 1.14, 1.12, 1.104, 1.082, 1.058, 1.034, 1.012, 0.99, 0.972];
const HOLE_ROWS = 8;
const SIDE_TOP = 1.2935;
const BOTTOM = 0.972;
export const torsoV = (y) => (1.3 - y) / (1.3 - BOTTOM);

function levelY(k, adeg) {
	const c = COLLAR_LOW(adeg);
	return c + ((LEVEL[k] - SIDE_TOP) / (BOTTOM - SIDE_TOP)) * (BOTTOM - c);
}

/** 소매 구멍 네모를 둥글게 만드는 눌림(사각형 → 원). */
function roundHole(col, row) {
	const cx = (HOLE[0] + HOLE[1]) / 2;
	const cyy = HOLE_ROWS / 2;
	const hx = (HOLE[1] - HOLE[0]) / 2;
	const hy = HOLE_ROWS / 2;
	const a = (col - cx) / hx;
	const b = (row - cyy) / hy;
	const m = Math.max(Math.abs(a), Math.abs(b));
	const k = m <= 1 ? 1 : Math.max(0, 1 - (m - 1) / 0.55);
	if (k <= 0) return [col, row];
	const ca = clamp(a, -1, 1);
	const cb = clamp(b, -1, 1);
	const da = ca * Math.sqrt(1 - (cb * cb) / 2) - ca;
	const db = cb * Math.sqrt(1 - (ca * ca) / 2) - cb;
	return [col + da * hx * k, row + db * hy * k];
}

const ringMid = (o, i) => [(o[0] + i[0]) / 2, (o[1] + i[1]) / 2];

// 소매 마디: 정면 그림의 [바깥점, 안쪽점], 옆 그림의 [가운데 z, 반깊이]
const SLEEVE = [
	[[133.8, 1290.4], [126.8, 1104], -26, 56],
	[[142.8, 1286.2], [127.5, 1096], -28, 57.5],
	[[154.5, 1273.5], [129, 1088.5], -31, 58.5],
	[[166, 1251], [130.5, 1081], -34, 58.5],
	[[179.5, 1223.5], [132, 1073], -35, 58],
	[[188.5, 1206.5], [133.5, 1067.5], -36, 57],
	[[196.5, 1185], [136, 1061], -36.5, 56],
	[[205.5, 1163.5], [139, 1052], -37, 55.5],
	[[216, 1143.5], [142, 1044.5], -37, 55.5],
	[[229.5, 1123.5], [144.5, 1037], -37.5, 56],
	[[241.5, 1107.5], [146.5, 1030], -38.5, 57.5],
	[[247.5, 1095], [149, 1023.5], -39.5, 58],
	[[245, 1083], [153.5, 1018.5], -40, 55.5],
	[[251, 1069.5], [160, 1013.5], -40.5, 58.5],
	[[263, 1059.5], [163.5, 1006.5], -41, 62],
	[[271.5, 1048], [164.5, 997.5], -41, 63],
	[[273.5, 1035.5], [167.5, 989], -40, 60.5],
	[[271.5, 1022], [175, 982.5], -39, 55],
	[[266, 1013.5], [187, 979], -38, 47],
	[[259, 1010], [197, 979], -37.5, 41],
];
const CUFF = [
	[[266, 1013], [198, 977.5], -37.5, 42.5],
	[[273.5, 1013], [193.5, 973.5], -37.5, 47],
	[[279, 1001], [199, 960.5], -37, 47.5],
	[[284.5, 988], [206, 947.5], -36.5, 47.5],
	[[290, 975], [213, 936.5], -36, 46.5],
	[[291, 967], [219, 931], -35.5, 44],
	[[287, 962], [226, 930.5], -35, 40],
	[[281, 963], [234.5, 938], -34.5, 32],
	[[272, 982], [231, 957], -35.5, 30],
	[[262, 990], [236, 972], -36, 22], // 팔 속으로 들어가 틈을 막는다
];

/** 마디 표를 매끈하게 잇는다. 자리(0 ~ 줄 수 - 1) → 표와 같은 꼴의 한 줄 */
const through = (table) => {
	const f = [(r) => r[0][0], (r) => r[0][1], (r) => r[1][0], (r) => r[1][1], (r) => r[2], (r) => r[3]].map((g) => curve(table.map((r, i) => [i, g(r)])));
	return (t) => (([ox, oy, ix, iy, z, b]) => [[ox, oy], [ix, iy], z, b])(f.map((g) => g(t)));
};
/** from ~ to를 굽은 만큼 촘촘하게 나눈 자리들 */
const joints = (row, from, to) => {
	const n = Math.round((to - from) * 12);
	const at = (i) => lerp(from, to, i / n);
	return pace(Array.from({ length: n + 1 }, (_, i) => (([o, q, z, b]) => [[...o, z], [...q, z], [(o[0] + q[0]) / 2, (o[1] + q[1]) / 2, z + b], [(o[0] + q[0]) / 2, (o[1] + q[1]) / 2, z - b]])(row(at(i)))), { tol: 0.3, longest: 18, shortest: 2.4 }).map(at);
};
const sleeve = through(SLEEVE);
const cuff = through(CUFF);

/** 소매 칸의 세로 자리. 구멍 둘레와 첫 마디 사이(등에서는 4cm쯤 되는 넓은 띠)에 칸을 넉넉히 준다. */
const FIRST = Math.pow(0.5 / (SLEEVE.length - 1), 0.92);
export const SEAM_V = 0.1;
export const sleeveV = (t) => (t < FIRST ? (t / FIRST) * SEAM_V : lerp(SEAM_V, 1, (t - FIRST) / (1 - FIRST)));

function ellipseRing(row, theta) {
	const [o, i, zc, b] = row;
	const m = ringMid(o, i);
	const ux = (o[0] - i[0]) / 2;
	const uy = (o[1] - i[1]) / 2;
	const c = Math.cos(theta);
	const s = Math.sin(theta);
	return [(m[0] + ux * c) / 1000, (m[1] + uy * c) / 1000, (zc + b * s) / 1000];
}

/** 소매 겉면의 접힌 주름(그림자와 같은 자리). */
function sleeveFold(j, th) {
	const t = j - 1;
	const w = (c, wide, a, spread) => gauss(t - c, wide) * gauss(Math.atan2(Math.sin(th - a), Math.cos(th - a)), spread);
	return 0.0032 * w(12.6, 0.8, 1.2, 0.8) + 0.003 * w(14.2, 0.9, 2.4, 0.9) - 0.004 * w(11.2, 0.8, 0.6, 0.9) - 0.0028 * w(13.4, 0.7, 2.0, 0.6) - 0.002 * w(9, 1.4, 1.5, 0.4);
}

export function buildSweater() {
	const part = new Part('Sweater', { shade: KNIT_SHADE, ink: KNIT_INK });
	const half = COLS / 2;
	const az = (c) => (c - half) * (360 / COLS); // 뒤 이음매에서 시작
	const at = (c, k) => {
		// 구멍을 둥글게 만든 뒤 표면에 얹는다
		const side = c >= half ? 1 : -1;
		const cc = Math.abs(c - half);
		const [rc, rk] = roundHole(cc, k);
		const ad = rc * (360 / COLS);
		const k0 = clamp(Math.floor(rk), 0, LEVEL.length - 2);
		const y = lerp(levelY(k0, ad), levelY(k0 + 1, ad), rk - k0);
		return { a: side * ad * D, y };
	};
	const u = (a) => Math.abs(a) / Math.PI;
	// 옷깃과 소매 사이의 오목한 자리는 외곽선을 가늘게 — 껍데기가 겉으로 비치지 않게
	const pit = (p) => 1 - 0.5 * smooth(0.1, 0.115, Math.abs(p[0])) * smooth(1.25, 1.27, p[1]);
	// 목 밴드
	const band = [
		[-0.007, 0.0], [0.0, 0.0045], [0.35, 0.0058], [0.72, 0.0058], [0.97, 0.0045], [1.0, 0.002],
	];
	part.grid(COLS * 2, band.length - 1, (_, __, i, j) => {
		const r = band[band.length - 1 - j];
		const ad = Math.abs(az(i / 2));
		const a = az(i / 2) * D;
		const top = COLLAR_TOP(ad);
		const low = COLLAR_LOW(ad);
		const y = r[0] < 0 ? top - 0.0065 : lerp(top, low, r[0]);
		const thin = (1 - 0.9 * Math.sin(a) ** 4) * (1 - 0.5 * smooth(110, 160, ad)); // 어깨 위에서는 얇게 — 윤곽에 턱이 생기지 않게
		const sink = r[0] === 1 ? 0.0012 * Math.sin(a) ** 8 : 0; // 어깨 위에서는 끝이 몸통에 살짝 묻혀 두 외곽선이 끊기지 않고 이어진다
		const p = torso(a, y, r[0] < 0 ? -0.0015 : r[1] * thin - sink);
		return { p, uv: r[0] < 0 ? swatch('sweaterIn') : uv('knit', wave(u(a) * 3), 0.03 + 0.4 * r[0]), uv2: r[0] === 0 ? swatch('sweaterIn') : null, w: wTorso(p), line: r[0] === 1 ? 1 - 0.65 * Math.sin(a) ** 8 : 1 };
	});
	// 몸통
	const rows = [];
	const ids = [];
	const smoothN = []; // [정점, 몸통 곡면의 법선, 섞는 정도] — 겨드랑이 그늘이 들쭉날쭉하지 않게
	const loopN = new Map();
	for (let k = -1; k < LEVEL.length; k++) {
		const row = [];
		const id = [];
		for (let c = 0; c <= COLS; c++) {
			let a;
			let y;
			if (k < 0) {
				a = az(c) * D;
				y = COLLAR_LOW(Math.abs(az(c))) + 0.009; // 옷깃 밑으로 조금 들어간다
			} else ({ a, y } = at(c, k));
			const p = torso(a, y);
			row.push(p);
			id.push(part.v(p, uv('torso', u(a), torsoV(y)), { w: wTorso(p), line: k < 0 ? 0.85 * Math.sin(a) ** 16 : pit(p) }));
			const n = torsoNormal(a, y);
			smoothN.push([id[c], n, 1]);
			loopN.set(p, n);
		}
		rows.push(row);
		ids.push(id);
	}
	const inHole = (c, k) => {
		const cc = c >= half ? c - half : half - 1 - c;
		return cc >= HOLE[0] && cc < HOLE[1] && k >= 1 && k <= HOLE_ROWS;
	};
	// 소매 구멍을 둥글게 하느라 첫 줄이 내려앉은 칸에는 옷깃 끝에 맞춘 줄을 하나 더 둔다.
	// 없으면 볼록한 어깨를 곧은 면이 가로질러 옷깃만 떠 보인다.
	const rim = ids[1].map((id, c) => {
		const a = az(c) * D;
		const y = levelY(0, Math.abs(az(c)));
		const p = torso(a, y);
		if (Math.hypot(...sub(p, rows[1][c])) < 0.001) return id;
		const q = part.v(p, uv('torso', u(a), torsoV(y)), { w: wTorso(p), line: pit(p) * Math.sin(a) ** 16 });
		smoothN.push([q, torsoNormal(a, y), 1]);
		return q;
	});
	const strip = (up, down, c) => {
		const [a, b, d, e] = [down[c], down[c + 1], up[c + 1], up[c]];
		if (a !== e && b !== d) part.quad(a, b, d, e);
		else if (a !== e) part.tri(a, b, e);
		else if (b !== d) part.tri(a, b, d);
	};
	for (let c = 0; c < COLS; c++) {
		strip(ids[0], rim, c);
		strip(rim, ids[1], c);
		for (let k = 1; k < ids.length - 1; k++) if (!inHole(c, k)) strip(ids[k], ids[k + 1], c);
	}

	// 소매: 구멍 둘레 정점에서 그대로 이어 나간다
	for (const s of [1, -1]) {
		const loop = [];
		const col = (c) => (s > 0 ? half + c : half - c);
		const push = (c, k) => loop.push(rows[k + 1][col(c)]);
		const mid = Math.round((HOLE[0] + HOLE[1]) / 2);
		for (let c = mid; c > HOLE[0]; c--) push(c, 0); // 위 가운데 → 앞
		for (let k = 0; k < HOLE_ROWS; k++) push(HOLE[0], k);
		for (let c = HOLE[0]; c < HOLE[1]; c++) push(c, HOLE_ROWS);
		for (let k = HOLE_ROWS; k > 0; k--) push(HOLE[1], k);
		for (let c = HOLE[1]; c > mid; c--) push(c, 0);
		const n = loop.length;
		const cen = loop.reduce((q, p) => [q[0] + p[0] / n, q[1] + p[1] / n, q[2] + p[2] / n], [0, 0, 0]);
		const th = loop.map((p) => Math.atan2((p[2] - cen[2]) / 0.055, (p[1] - cen[1]) / 0.09));
		const at0 = th[0];
		const even = loop.map((_, i) => at0 + (i / n) * TAU);
		const un = th.map((t, i) => {
			let q = t;
			while (q < even[i] - Math.PI) q += TAU;
			while (q > even[i] + Math.PI) q -= TAU;
			return q;
		});
		const M = SLEEVE.length;
		// 줄 자리 j: 0 = 소매 구멍, 1 ~ M = 소매 마디(그 사이도 매끈하게 잇는다)
		const js = [0, ...joints(sleeve, 0, M - 1).map((v) => v + 1)];
		const pos = (j, i) => {
			const ii = i % n;
			if (j === 0) return loop[ii];
			const k = smooth(0, 6, j);
			const t = lerp(un[ii], even[ii], k);
			const row = sleeve(j - 1);
			const p = ellipseRing(row, t);
			const [o, q] = row;
			const c = [(o[0] + q[0]) / 2000, (o[1] + q[1]) / 2000, row[2] / 1000];
			const d = norm(sub(p, c));
			const f = sleeveFold(j, t);
			return [(p[0] + d[0] * f) * s, p[1] + d[1] * f, p[2] + d[2] * f];
		};
		// 둘레를 도는 방향: 위 → 앞 → 아래 → 뒤. 왼팔은 바깥에서 보면 시계 반대
		const grid = [];
		for (const j of js) {
			const row = [];
			const v = j === 0 ? 0 : sleeveV(Math.pow((j < 2 ? lerp(0.5, 1, j - 1) : j - 1) / (M - 1), 0.92));
			for (let i = 0; i <= n; i++) {
				const p = pos(j, i);
				const base = j === 0 ? wTorso(p) : wArm(p);
				row.push(part.v(p, uv('sleeve', i / n, v), { w: j > 0 && j < 4 ? blend(wTorso(p), base, j / 4) : base, line: j ? 1 : pit(p) }));
				if (j < 8) smoothN.push([row[i], loopN.get(loop[i % n]), 1 - smooth(0, 8, j)]);
			}
			grid.push(row);
		}
		for (let j = 0; j < js.length - 1; j++)
			for (let i = 0; i < n; i++) {
				const q = [grid[j][i], grid[j + 1][i], grid[j + 1][i + 1], grid[j][i + 1]];
				if (s < 0) part.quad(...q);
				else part.quad(q[3], q[2], q[1], q[0]);
			}
		// 걷어 올린 소매단
		const ks = [...joints(cuff, 0, 7), ...joints(cuff, 7, CUFF.length - 1).slice(1)];
		part.grid(
			36,
			ks.length - 1,
			(uu, _, i, j) => {
				const k = ks[ks.length - 1 - j];
				const p = ellipseRing(cuff(k), uu * TAU);
				p[0] *= s;
				const knit = (q) => uv('knit', wave(uu), 0.5 + 0.47 * clamp(q / 6)); // 바깥 0 → 몸 쪽 1 → 바깥 0
				return { p, uv: k >= 7 ? swatch('sweaterIn') : knit(k), uv2: k === 7 ? knit(6) : null, w: wArm(p) };
			},
			{ flip: s > 0 },
		);
	}
	part.normals(80);
	for (const [i, n, k] of smoothN) part.N[i] = norm(mix(part.N[i], n, k));
	part.S = part.S.map((s) => s - 0.07); // 어깨 위에 얼룩 그늘이 끼지 않게 문턱을 조금 낮춘다
	return part;
}

// ── 다리 ────────────────────────────────────────────────
const legV = (y) => clamp((0.62 - y) / 0.56);
function legSkin() {
	const part = new Part('LeftLeg', { shade: SKIN_SHADE, ink: SKIN_INK });
	const ys = [0.225, 0.24, 0.28, 0.32, 0.35, 0.38, 0.405, 0.425, 0.44, 0.455, 0.47, 0.49, 0.52, 0.56, 0.64]; // 양말 속과 치마 안감 위는 만들지 않는다
	part.grid(22, ys.length - 1, (u, v, i, j) => {
		const a = (u - 0.5) * TAU;
		const p = leg(a, ys[j], ys[j] < 0.245 ? -0.002 : 0); // 양말 속은 살짝 줄인다
		// 무릎뼈를 살짝
		p[2] += 0.0026 * gauss(a, 0.55) * gauss(ys[j] - 0.448, 0.02);
		return { p, uv: uv('leg', u, legV(ys[j])), w: wLeg(p) };
	});
	return part.normals();
}

/** 흘러내린 양말: 발목에 잡힌 주름을 진짜 굴곡으로 만든다. */
function sock(name, cell, top, cuffH, folds, shade, ink) {
	const part = new Part(name, { shade, ink });
	const bottom = 0.052;
	const rows = 26;
	const N = 26;
	const body = (a, y) => {
		let off = 0.0014;
		const cuff = smooth(top - cuffH - 0.003, top - cuffH + 0.003, y);
		off += (0.0012 + 0.0016 * smooth(top - 0.014, top, y)) * cuff + 0.0016 * gauss(y - top + cuffH, 0.005);
		for (const [yc, amp, tilt, ph] of folds) off += amp * gauss(y - yc - tilt * Math.sin(a + ph), 0.0085) * (0.75 + 0.25 * Math.cos(2 * a + ph)) * (1 - cuff);
		const p = leg(a, Math.max(y, 0.075), off);
		p[1] = y;
		return p;
	};
	const ys = [];
	for (let j = 0; j <= rows; j++) ys.push(lerp(bottom, top, j / rows));
	part.grid(N, rows, (u, v, i, j) => {
		const a = (u - 0.5) * TAU;
		const y = ys[j] + (j === rows ? 0.0024 * Math.cos(a) * -1 : 0);
		const p = body(a, y);
		return { p, uv: uv(cell, u, 1 - v), w: wLeg(p) };
	});
	// 목단의 두께
	part.grid(N, 2, (u, v, i, j) => {
		const a = (u - 0.5) * TAU;
		const y = top - 0.0024 * Math.cos(a);
		const outer = body(a, y);
		const inner = leg(a, top - 0.012, 0.0004);
		const p = j === 0 ? outer : j === 1 ? mix(outer, inner, 0.45).map((q, k) => (k === 1 ? y + 0.0012 : q)) : inner;
		return { p, uv: j < 2 ? uv(cell, u, 0.01) : uv(cell, u, 0.05), w: wLeg(p), bias: j === 2 ? 0.2 : 0 };
	});
	return part.normals(70);
}

export function buildLegs() {
	const l = legSkin();
	const out = [l, l.mirror()];
	// 왼발(+X): 짧게 흘러내린 갈색 / 오른발(−X): 길게 올린 크림색
	out.push(sock('SockBrown', 'sockB', 0.251, 0.033, [[0.203, 0.0066, 0.004, 0.4], [0.176, 0.0045, -0.007, 2.2], [0.156, 0.0066, 0.005, 1.1], [0.132, 0.0058, -0.005, 3.0], [0.112, 0.005, 0.004, 0.2]], [0.8, 0.74, 0.74], '#46261b'));
	out.push(sock('SockCream', 'sockA', 0.317, 0.042, [[0.262, 0.0014, 0.003, 0.2], [0.215, 0.002, 0.006, 1.2], [0.174, 0.0062, -0.005, 0.8], [0.152, 0.0035, 0.007, 2.4], [0.133, 0.0062, 0.004, 1.6], [0.112, 0.0045, -0.004, 0.4]], [0.86, 0.81, 0.78], '#5d4a40').mirror('SockCreamR'));
	return out;
}
