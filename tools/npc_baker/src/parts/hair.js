// 머리카락 — 둥근 덩어리(겉틀) 위를 흐르는 가닥들. 가닥 하나 = 가운데 선 + 폭 + 렌즈 모양 단면.
// 좌표는 시트의 정면·옆·뒤 그림에서 잰 mm.
import { Part } from '../mesh.js';
import { INK, swatch, uv } from '../atlas.js';
import { add, clamp, cross, curve, deg, dot, lerp, mad, mix, mul, norm, rng, smooth, spline, sub } from '../util.js';
import { wHair } from '../rig.js';
import { castHead, faceZ } from './head.js';

const mm = (rows) => curve(rows.map(([y, v]) => [y / 1000, v / 1000]));

// 겉틀: 높이별 반폭·앞·뒤
const HW = mm([
	[1300, 40], [1315, 62], [1330, 84], [1350, 110], [1370, 130], [1390, 141], [1410, 144], [1430, 143], [1450, 141], [1470, 138],
	[1490, 134], [1510, 129], [1530, 122.5], [1550, 114], [1570, 102.5], [1585, 90], [1597, 76], [1607, 59], [1614, 41], [1618.5, 20], [1620, 0],
]);
const HF = mm([
	[1300, 30], [1330, 78], [1360, 104], [1390, 120], [1420, 130], [1450, 138], [1470, 143], [1490, 145.5], [1510, 145], [1530, 141],
	[1550, 132.5], [1567, 120], [1583, 104], [1596, 86], [1604, 69], [1611, 50], [1617, 28], [1620, 0],
]);
const HB = mm([
	[1300, 40], [1330, 82], [1350, 104], [1370, 122], [1390, 136], [1410, 143], [1430, 141], [1450, 137], [1470, 133], [1490, 130], [1510, 126.5],
	[1530, 120.5], [1550, 111.5], [1570, 99], [1587, 85], [1601, 68], [1611, 49], [1617.5, 28], [1620, 0],
]);
const N1 = 2.05;
const TOP = 1.6199;
const cy = (y) => clamp(y, 1.301, TOP);
const sect = (k) => Math.pow(1 - Math.pow(clamp(Math.abs(k)), N1), 1 / N1);

const C = [0, 1.47, 0];

// 가운데에서 방향별 거리 — 미리 표로 구워 둔다
const TA = 96;
const TE = 64;
const TABLE = (() => {
	const inside = (p) => {
		const y = p[1];
		if (y <= 1.301 || y >= TOP) return false;
		const w = HW(y);
		if (Math.abs(p[0]) >= w) return false;
		const s = sect(p[0] / w);
		return p[2] >= 0 ? p[2] < HF(y) * s : -p[2] < HB(y) * s;
	};
	const t = [];
	for (let j = 0; j <= TE; j++) {
		const e = -Math.PI / 2 + (Math.PI * j) / TE;
		const row = [];
		for (let i = 0; i <= TA; i++) {
			const a = -Math.PI + (2 * Math.PI * i) / TA;
			const d = [Math.sin(a) * Math.cos(e), Math.sin(e), Math.cos(a) * Math.cos(e)];
			let lo = 0;
			let hi = 0.3;
			for (let k = 0; k < 22; k++) {
				const m = (lo + hi) / 2;
				if (inside(mad(C, d, m))) lo = m;
				else hi = m;
			}
			row.push(lo);
		}
		t.push(row);
	}
	return t;
})();
function radius(d) {
	const a = ((Math.atan2(d[0], d[2]) + Math.PI) / (2 * Math.PI)) * TA;
	const e = ((Math.asin(clamp(d[1], -1, 1)) + Math.PI / 2) / Math.PI) * TE;
	const i = Math.min(TA - 1, Math.floor(a));
	const j = Math.min(TE - 1, Math.floor(e));
	return lerp(lerp(TABLE[j][i], TABLE[j][i + 1], a - i), lerp(TABLE[j + 1][i], TABLE[j + 1][i + 1], a - i), e - j);
}

/** 겉틀의 바깥 방향. */
export function hairOut(p) {
	const y = p[1];
	return norm([p[0] / 0.0205, (y - 1.468) / (y > 1.468 ? 0.0235 : 0.05), p[2] / 0.0205]);
}

// 시트에서 읽은 점을 겉틀 위의 3D 점으로. 단위 mm, off = 겉틀에서 띄우는 거리
// 가닥 두께와 외곽선이 얹히는 만큼 뼈대 선은 조금 안쪽에 둔다
const lift = (p, off) => mad(p, hairOut(p), (off - lerp(2.5, 5.5, smooth(1.42, 1.54, p[1])) + 3 * smooth(1.57, 1.605, p[1])) / 1000);
/** 정면 그림의 (x, y) */
export const F = (x, y, off = 0) => {
	const yy = cy(y / 1000);
	return lift([x / 1000, y / 1000, HF(yy) * sect(x / 1000 / HW(yy))], off);
};
/** 뒤 그림의 (x, y) — x는 캐릭터 기준(왼쪽이 +) */
export const B = (x, y, off = 0) => {
	const yy = cy(y / 1000);
	return lift([x / 1000, y / 1000, -HB(yy) * sect(x / 1000 / HW(yy))], off);
};
/** 옆 그림의 (z, y), 왼쪽 면(+X) */
export const L = (z, y, off = 0) => {
	const yy = cy(y / 1000);
	const d = z >= 0 ? HF(yy) : HB(yy);
	return lift([HW(yy) * sect(z / 1000 / d), y / 1000, z / 1000], off);
};
/** 위에서 본 (x, z) — 정수리를 넘어가는 가닥용 */
export const T = (x, z, off = 0) => {
	let lo = 1.47;
	let hi = TOP;
	for (let i = 0; i < 26; i++) {
		const m = (lo + hi) / 2;
		const w = HW(m) * sect(z / 1000 / (z >= 0 ? HF(m) : HB(m)));
		if (Math.abs(z / 1000) < (z >= 0 ? HF(m) : HB(m)) && Math.abs(x / 1000) < w) lo = m;
		else hi = m;
	}
	return lift([x / 1000, lo, z / 1000], off);
};
/** 앞머리가 놓이는 면: 가운데는 겉틀만큼 도톰하고, 관자놀이로 갈수록 얼굴에 붙는다. 단위 m */
function fringeZ(x, y) {
	const yy = cy(y);
	const shell = HF(yy) * sect(x / HW(yy)) - 0.0045;
	const ax = Math.abs(x);
	const k = smooth(0.008, 0.047, ax) * (1 - smooth(1.532, 1.592, y));
	return k <= 0 ? shell : lerp(shell, Math.min(shell, faceZ(x, y) + lerp(0.008, 0.012, smooth(0.035, 0.07, ax))), k);
}
function fringeN(x, y) {
	const e = 0.003;
	return norm([(fringeZ(x - e, y) - fringeZ(x + e, y)) / (2 * e), (fringeZ(x, y - e) - fringeZ(x, y + e)) / (2 * e), 1]);
}
export const G = (x, y, off = 0) => mad([x / 1000, y / 1000, fringeZ(x / 1000, y / 1000)], fringeN(x / 1000, y / 1000), off / 1000);
/** 직접 찍은 3D 점 */
export const P = (x, y, z) => [x / 1000, y / 1000, z / 1000];
const X = (path) => path.map((p) => [-p[0], p[1], p[2]]);

// ── 가닥 ────────────────────────────────────────────────
export const HAIR_SHADE = [0.865, 0.8, 0.785];
export const HAIR_INK = INK.hair;
const FRONT = { 5: [-1, -0.5, 0, 0.5, 1], 6: [-1, -0.62, -0.22, 0.22, 0.62, 1] };

export const hairV = (y) => clamp((1.7 - y) / 0.4);

let seed = 7;
/**
 * @param {number[][]} path 가운데 선(3D)
 * @param {number[][]} width [[길이비율, 반폭mm], ...]
 * @param {object} o h 두께mm, n 마디 수, q 앞면 분할, wrap 겉틀에 감기는 정도, soft 법선을 겉틀로 눕히는 정도, root 뿌리 쪽 선 굵기
 */
export function lock(path, width, o = {}) {
	const { h = 6, n = 12, soft = 0.62, sway = 1, wrap = 1, flat = 0.35, face = null, roll = null, root = 1, fringe = false, up = 0 } = o;
	const front = FRONT[o.q ?? 5];
	const part = new Part('lock', { shade: HAIR_SHADE, ink: HAIR_INK, line: o.line ?? 1 });
	const s = spline(path);
	const W = curve(width.map(([t, w]) => [t, w / 1000]));
	const wMax = Math.max(...width.map((e) => e[1]));
	const r = rng((seed += 101));
	const uw = clamp(wMax / 34, 0.28, 0.92) * 0.25;
	const u0 = Math.floor(r() * 4) * 0.25 + r() * (0.25 - uw);
	const rows = [];
	const soften = [];
	for (let j = 0; j <= n; j++) {
		// 끝쪽 마디를 촘촘히
		const t = 1 - Math.pow(1 - j / n, 1.25);
		const c = s.at(t);
		const T = s.tangent(t);
		let N = face ? norm(face(t, c)) : fringe ? fringeN(c[0], c[1]) : hairOut(c);
		N = norm(mad(N, T, -dot(N, T)));
		if (roll) {
			const a = roll(t);
			N = norm(add(mul(N, Math.cos(a)), mul(cross(T, N), Math.sin(a))));
		}
		const Bn = cross(N, T); // 바깥에서 봤을 때 오른쪽이 +
		const w = W(t);
		const hh = (h / 1000) * Math.pow(clamp(w / (wMax / 1000)), 0.8) * smooth(-0.05, 0.12, t);
		const dir0 = norm(sub(c, C));
		const off = Math.hypot(...sub(c, C)) - radius(dir0);
		const k = wrap * (1 - smooth(0.62, 1, t) * 0.75);
		const line = (o.line ?? 1) * lerp(root, 1, smooth(0.05, 0.42, t));
		const deep = c[2] - fringeZ(c[0], c[1]);
		const at = (q, rise) => {
			if (fringe) {
				const e = mad(c, Bn, q * w);
				const g = mad([e[0], e[1], fringeZ(e[0], e[1]) + deep], fringeN(e[0], e[1]), rise);
				return mix(mad(e, N, rise), g, k);
			}
			const flatP = add(mad(c, Bn, q * w), mul(N, rise));
			const d = norm(sub(mad(c, Bn, q * w), C));
			const bent = mad(C, d, radius(d) + off + rise);
			return mix(flatP, bent, k);
		};
		const ring = [];
		const uvAt = (q, p) => (o.dark ? swatch('hairIn') : uv('hair', u0 + (q * 0.5 + 0.5) * uw, hairV(p[1] + up)));
		const weight = (p) => wHair(p, smooth(0.35, 1, t) * sway);
		if (j === n) {
			const id = part.v(c, uvAt(0, c), { w: weight(c), line });
			// 안쪽 면의 끝점은 따로 — 그림 칸과 단색 칸이 한 삼각형에 섞이면 엉뚱한 색이 줄무늬로 나온다
			const back = part.v(c, swatch('hairIn'), { w: weight(c), line, shade: [0.93, 0.9, 0.89] });
			rows.push([id, back]);
			soften.push([id, N]);
			break;
		}
		for (const q of front) {
			const p = at(q, hh * (1 - Math.pow(Math.abs(q), 2.3)));
			const id = part.v(p, uvAt(q, p), { w: weight(p), line });
			ring.push(id);
			soften.push([id, N]);
		}
		// 뒷면(안쪽) — 늘 그늘색 한 톤
		for (const q of [1, 0, -1]) {
			const p = at(q, q ? 0 : -hh * flat);
			ring.push(part.v(p, swatch('hairIn'), { w: weight(p), line, shade: [0.93, 0.9, 0.89] }));
		}
		rows.push(ring);
	}
	const nf = front.length;
	for (let j = 0; j < rows.length - 1; j++) {
		const a = rows[j];
		const b = rows[j + 1];
		for (let i = 0; i < a.length - 1; i++) {
			if (i === nf - 1) continue; // 앞면 끝 → 뒷면 시작은 같은 자리
			if (b.length === 2) part.tri(b[i < nf ? 0 : 1], a[i + 1], a[i]);
			else part.quad(b[i], b[i + 1], a[i + 1], a[i]);
		}
	}
	part.normals(75);
	for (const [id, N] of soften) {
		const e = hairOut(part.P[id]);
		part.N[id] = norm(mix(part.N[id], norm(mix(N, e, 0.6)), soft));
	}
	return part;
}

/** 두피 쪽을 막는 속머리: 정수리에서는 겉틀, 옆과 앞에서는 머리통에 붙는다. */
function cap() {
	const part = new Part('HairCap', { shade: HAIR_SHADE, ink: HAIR_INK, line: 0 });
	part.grid(32, 11, (u, v) => {
		const a = -Math.PI + u * Math.PI * 2;
		const front = 1 - smooth(0.95, 1.4, Math.abs(a));
		const e = lerp(lerp(-0.5, 0.66, front), Math.PI / 2, Math.pow(v, 0.9));
		const d = [Math.sin(a) * Math.cos(e), Math.sin(e), Math.cos(a) * Math.cos(e)];
		const p = mix(mad(castHead(d), d, 0.004), mad(C, d, radius(d) - 0.0075), smooth(0.72, 1.12, e));
		return { p, uv: uv('hair', 0.5 + 0.12 * Math.sin(a), hairV(lerp(1.312, p[1], smooth(0.5, 0.95, e)))), w: wHair(p, 0) };
	});
	return part.normals(100);
}

/** 밑단 안쪽을 두르는 그늘진 속머리. 가닥 사이로 목이 휑하게 비치지 않게 한다. */
function under() {
	const part = new Part('HairUnder', { shade: [0.93, 0.9, 0.89], ink: HAIR_INK, line: 0 });
	const N = 26;
	const zig = Array.from({ length: N + 1 }, (_, i) => (i % 2 ? 0.0085 : -0.004) * (0.7 + 0.6 * Math.abs(Math.sin(i * 2.3))));
	const pt = (i, v) => {
		const a = deg(lerp(104, 256, i / N));
		const s = Math.sin(a);
		const c = Math.cos(a);
		const y = lerp(lerp(1.352, 1.36, Math.abs(s)) + zig[i], 1.47, v);
		const k = smooth(1.34, 1.42, y);
		const r = lerp(0.088, 0.117, k) - 0.004 * smooth(1.43, 1.47, y);
		return [s * r * 1.04, y, c * r - 0.004];
	};
	for (const inner of [false, true])
		part.grid(
			N,
			3,
			(u, v, i, j) => {
				const p = pt(inner ? N - i : i, j / 3);
				if (inner) p.forEach((_, c) => c !== 1 && (p[c] *= 0.985));
				return { p, uv: swatch('hairIn'), w: wHair(p, (1 - v) * 0.8), bias: inner ? 0.05 : 0 };
			},
		);
	return part.normals(80);
}

export function buildHair() {
	seed = 7;
	const out = [cap(), under()];
	const put = (path, w, o) => out.push(lock(path, w, o));
	const both = (fn) => {
		fn((p) => p, 1);
		fn(X, -1);
	};
	const W0 = (x, off = 0) => T(x, 62, off); // 가마(가닥이 모이는 점) 언저리

	// ── 밑단: 겉잎 아래에서 삐져나오는 뾰족한 가닥 ─────────
	const hem = (p, w, o) => put(p, w, { h: 6, n: 11, wrap: 0.5, soft: 0.5, ...o });
	for (const [x0, x1, tx, ty, tz, w] of [
		[-10, -12, -24, 1324, -92, 15], [11, 11, 17, 1322, -93, 15], [-37, -39, -45, 1331, -90, 15], [38, 40, 48, 1332, -90, 15],
		[-62, -65, -72, 1328, -72, 16], [62, 65, 74, 1328, -72, 16], [-85, -88, -94, 1335, -56, 16], [85, 88, 94, 1335, -56, 16],
	])
		hem([B(x0, 1480, -8), B(x0 * 1.05, 1425, -6), P(x1, 1378, tz - 26), P(x1 * 1.02, 1350, tz - 6), P(tx, ty, tz - 6)], [[0, w], [0.45, w + 2], [0.75, w * 0.74], [1, 0]]);
	// 뒤로 살짝 말려 나온 끝
	for (const x of [-52, 47]) hem([B(x, 1470, -2), B(x * 1.02, 1425, -1), P(x * 1.02, 1385, -124), P(x * 1.05, 1364, -112), P(x * 1.18, 1351, -121)], [[0, 9], [0.45, 14], [0.75, 9], [1, 0]]);

	both((m, s) => {
		const turn = (a) => ({ face: () => [s * Math.sin(a), 0.05, Math.cos(a)] });
		// 귀 뒤에서 옆으로 퍼지는 밑단
		// 정면에서도 도톰한 뭉치로 보이게 단면을 두껍게 잡는다
		hem(m([L(-50, 1545, -14), L(-56, 1482, -8), P(127, 1428, -50), P(123, 1396, -48), P(114, 1370, -46), P(116, 1354, -48), P(131, 1346, -54)]), [[0, 3], [0.2, 13], [0.42, 19], [0.62, 17], [0.8, 9], [0.92, 5], [1, 0]], { n: 15, h: 12, flat: 0.8, up: -0.034, ...turn(1.05) });
		hem(m([L(-30, 1545, -14), L(-34, 1480, -8), P(121, 1425, -26), P(110, 1384, -24), P(94, 1358, -20), P(82, 1343, -18), P(92, 1330, -20)]), [[0, 3], [0.2, 13], [0.42, 19], [0.68, 14], [0.84, 7.5], [0.93, 4.5], [1, 0]], { n: 15, h: 10, flat: 0.8, up: -0.024, ...turn(1.0) });
		hem(m([L(-70, 1535, -14), L(-80, 1470, -8), P(117, 1415, -74), P(108, 1378, -70), P(100, 1358, -62), P(104, 1346, -66)]), [[0, 3], [0.2, 12], [0.42, 18], [0.7, 13], [0.87, 6.5], [1, 0]], { n: 12, h: 9, flat: 0.8, up: -0.03, ...turn(1.95) });
		// 귀 앞으로 내려와 턱선을 감싸는 긴 가닥 둘. 그늘은 끝에만 든다
		hem(m([P(88, 1558, -4), P(117, 1488, -10), P(119, 1440, -10), P(108, 1402, -8), P(90, 1370, -1), P(74, 1350, 5), P(65, 1338, 7), P(68, 1325, 6)]), [[0, 3], [0.2, 14], [0.42, 21], [0.66, 17], [0.82, 9.5], [0.92, 5.5], [1, 0]], { n: 15, h: 8, wrap: 0.2, up: 0.03, ...turn(0.9) });
		hem(m([P(86, 1548, 14), P(106, 1482, 12), P(107, 1436, 15), P(96, 1398, 19), P(77, 1368, 25), P(60, 1350, 30), P(50, 1340, 30), P(56, 1326, 28)]), [[0, 3], [0.2, 14], [0.42, 20], [0.66, 16], [0.82, 9], [0.92, 5], [1, 0]], { n: 15, h: 8, wrap: 0.1, up: -0.02, ...turn(0.9) });
	});
	put([B(24, 1545, -1), B(33, 1500, 1), P(40, 1465, -141), P(44, 1450, -163)], [[0, 3], [0.35, 12], [0.7, 8], [1, 0]], { h: 5 });
	put([B(-26, 1480, -1), B(-33, 1435, 3), P(-36, 1402, -147), P(-32, 1378, -132)], [[0, 4], [0.4, 11], [0.75, 7], [1, 0]], { h: 5 });

	// ── 겉잎: 가마에서 뒤로 넘어가는 넓은 가닥. 가운데 잎이 맨 위. 층 사이는 가닥 두께보다 넓게 벌린다 ─────────
	const leaf = (p, w, o) => put(p, w, { h: 2.4, n: 16, soft: 0.8, root: 0.12, ...o });
	both((m) => {
		leaf(m([W0(12, -5), T(40, 20, -5), L(-28, 1590, -5), L(-56, 1545, -5), L(-70, 1490, -3), L(-78, 1438, 3), P(119, 1388, -85)]), [[0, 5], [0.22, 17], [0.5, 25], [0.75, 22], [0.9, 11], [1, 0]]);
		leaf(m([W0(9, -2), T(30, 8, -2), T(54, -44, -2), B(86, 1545, -2), B(101, 1490, -2), B(108, 1436, 0), P(94, 1380, -92)]), [[0, 5], [0.22, 17], [0.5, 26], [0.75, 23], [0.9, 11], [1, 0]]);
		leaf(m([W0(6, 1), T(18, 0, 1), T(36, -58, 1), B(56, 1540, 1), B(65, 1485, 1), B(71, 1432, 2), P(60, 1384, -126)]), [[0, 5], [0.25, 15], [0.55, 26], [0.78, 22], [0.91, 11], [1, 0]]);
	});
	leaf([W0(0, 3), T(1, 0, 4), T(0, -60, 4), B(-2, 1540, 4), B(-3, 1490, 4), B(-1, 1450, 4), B(1, 1406, 3)], [[0, 4], [0.22, 13], [0.42, 30], [0.62, 43], [0.8, 32], [0.92, 13], [1, 0]], { n: 20, q: 6 });

	// ── 옆: 바깥으로 뻗치는 가닥 ─────────
	leaf([W0(16, -2), T(48, 40, -2), L(6, 1574, -2), L(-18, 1530, -2), L(-38, 1486, 1), P(145, 1454, -56), P(171, 1430, -66)], [[0, 4], [0.25, 15], [0.55, 20], [0.76, 14], [0.9, 6], [1, 0]], { h: 6.5, flat: 0.9 });
	leaf([W0(18, 1), T(52, 48, 1), L(16, 1580, 1), L(-4, 1545, 1), L(-20, 1514, 4), P(137, 1501, -38), P(158, 1491, -56)], [[0, 4], [0.25, 14], [0.55, 18], [0.78, 12], [0.91, 5], [1, 0]], { h: 5.5, flat: 0.9 });
	leaf([W0(19, 4), T(52, 56, 4), L(26, 1576, 4), L(10, 1540, 3), P(126, 1504, -6), P(128, 1476, -20), P(135, 1458, -39)], [[0, 4], [0.25, 13], [0.6, 17], [0.8, 11], [0.92, 4.5], [1, 0]]);
	leaf([L(-38, 1540, -10), L(-54, 1475, 1), P(142, 1430, -60), P(147, 1400, -60), P(145, 1380, -58), P(135, 1366, -56)], [[0, 1], [0.4, 12], [0.7, 8.5], [0.88, 5], [1, 0]], { n: 14, h: 6, flat: 1, up: -0.03 });

	leaf(X([W0(16, -2), T(48, 40, -2), L(6, 1574, -2), L(-14, 1522, -2), L(-28, 1472, 2), P(144, 1442, -44), P(170, 1423, -52)]), [[0, 4], [0.25, 15], [0.55, 20], [0.78, 13], [0.91, 5.5], [1, 0]], { h: 6.5, flat: 0.9 });
	leaf(X([L(-10, 1570, 1), L(-28, 1528, 3), P(138, 1494, -36), P(143, 1468, -34), P(139, 1444, -28)]), [[0, 4], [0.4, 9], [0.75, 6], [1, 0]], { n: 12, h: 4.5, flat: 1, up: -0.03 });
	leaf(X([W0(18, 2), T(50, 50, 2), L(20, 1586, 2), L(-6, 1566, 4), P(125, 1549, -30), P(152, 1538, -42)]), [[0, 4], [0.3, 15], [0.62, 15], [0.82, 8], [1, 0]], { h: 5.5, flat: 0.9 });
	leaf(X([L(-38, 1540, -10), L(-54, 1475, 1), P(141, 1428, -60), P(147, 1398, -60), P(145, 1379, -58), P(135, 1365, -56)]), [[0, 1], [0.4, 12], [0.7, 8.5], [0.88, 5], [1, 0]], { n: 14, h: 6, flat: 1, up: -0.03 });

	// 옆머리 바로 뒤를 받치는 가닥 — 옆머리와 겉잎 사이를 메운다
	both((m) => leaf(m([W0(15, -3), F(56, 1584, -6), P(84, 1562, 60), P(99, 1527, 38), P(111, 1486, 17), P(115, 1444, 7), P(105, 1404, 6)]), [[0, 4], [0.25, 17], [0.45, 27], [0.75, 24], [0.9, 12], [1, 0]]));

	// ── 앞머리 ─────────
	const bang = (p, w, o) => put(p, w, { h: 3, n: 15, soft: 0.7, root: 0.2, fringe: true, ...o });
	// 바깥쪽 큰 가닥: 바깥 가장자리는 옆머리 밑으로 들어간다
	bang([G(-12, 1590, -5), G(-43, 1568, -5), G(-63, 1530, -4), G(-71, 1498, -2), G(-76, 1470, 0), G(-79, 1448, 2)], [[0, 4], [0.3, 18], [0.6, 20], [0.8, 14], [1, 0]]);
	bang([G(12, 1590, -5), G(43, 1568, -5), G(63, 1530, -4), G(71, 1498, -2), G(76, 1470, 0), G(79, 1448, 2)], [[0, 4], [0.3, 18], [0.6, 20], [0.8, 14], [1, 0]]);
	bang([G(-9, 1592, 0), G(-32, 1568, 0), G(-46, 1532, 1), G(-53, 1500, 2), G(-56, 1477, 2), G(-57, 1454, 3)], [[0, 4], [0.3, 13], [0.56, 13], [0.8, 7.5], [1, 0]]);
	bang([G(9, 1592, 0), G(30, 1568, 0), G(41, 1532, 1), G(48, 1501, 2), G(54, 1478, 2), G(63, 1455, 3)], [[0, 4], [0.3, 12], [0.56, 12], [0.8, 7.5], [1, 0]]);
	bang([G(-7, 1592, -2), G(-19, 1562, -2), G(-26, 1515, -2), G(-24, 1482, -4), G(-18, 1458, -10), P(-9, 1437, 116)], [[0, 4], [0.35, 16], [0.62, 19], [0.84, 9], [1, 0]]);
	bang([G(6, 1592, -2), G(17, 1562, -2), G(23, 1518, -2), G(22, 1488, -4), P(14, 1453, 122)], [[0, 4], [0.4, 17], [0.68, 15], [1, 0]]);
	bang([G(-1, 1594, 4), G(-3, 1570, 4), G(-4, 1535, 4), G(-4, 1500, 3), G(-1, 1470, -1), P(7, 1449, 126), P(19, 1433, 114)], [[0, 4], [0.2, 17], [0.42, 28], [0.62, 26], [0.8, 15], [0.92, 6.5], [1, 0]], { h: 5, n: 17, q: 6 });
	bang([G(-9, 1592, 8), G(-16, 1560, 10.5), G(-13, 1528, 11), G(-1, 1504, 10.5), G(22, 1486, 8)], [[0, 1.5], [0.35, 4.6], [0.7, 4], [1, 0]], { h: 2.6, n: 11, root: 0.6 });

	// ── 얼굴을 감싸는 옆머리: 앞 가장자리는 눈꼬리 바로 뒤, 끝은 볼을 덮는다 ─────────
	both((m) => {
		put(m([P(92, 1462, 34), P(89, 1437, 40), P(78, 1420, 54), P(62, 1408, 72)]), [[0, 9], [0.4, 11], [0.75, 6.5], [1, 0]], { h: 4, wrap: 0.2, n: 10 });
		put(
			m([W0(13, 6), F(36, 1590, 7), P(68, 1562, 86), P(84, 1527, 58), P(93, 1492, 38), P(95, 1456, 30), P(90, 1428, 36), P(76, 1408, 54), P(55, 1394, 76)]),
			[[0, 3], [0.14, 14], [0.3, 25], [0.5, 29], [0.68, 27], [0.82, 17], [0.92, 8], [1, 0]],
			{ h: 6, n: 20, wrap: 0.45, q: 6, root: 0.3 },
		);
	});

	out.push(whorl(), ahoge());
	return out;
}

/** 가마: 가닥 뿌리들이 한 점에 모이며 생기는 자잘한 선을 부드럽게 덮는다. */
function whorl() {
	const part = new Part('HairWhorl', { shade: HAIR_SHADE, ink: HAIR_INK, line: 0 });
	part.grid(18, 4, (u, v) => {
		const a = u * Math.PI * 2;
		const r = 21 * (1 - v);
		const p = T(Math.sin(a) * r, 63 + Math.cos(a) * r * 0.9, lerp(1.5, 8.5, Math.sqrt(1 - (1 - v) ** 2)));
		return { p, uv: uv('hair', 0.62 + 0.06 * Math.sin(a), hairV(1.6 + 0.004 * v)), w: wHair(p, 0) };
	});
	part.normals();
	part.N = part.P.map(hairOut);
	return part;
}

function ahoge() {
	const path = [P(1, 1586, 60), P(-12, 1606, 70), P(-22, 1636, 79), P(-14, 1655, 70), P(4, 1666, 55), P(22, 1665, 40), P(37, 1654, 26)];
	const part = lock(path, [[0, 1.6], [0.2, 6.8], [0.36, 8.6], [0.52, 7], [0.7, 4.6], [0.86, 2.6], [1, 0]], { h: 3.4, n: 20, wrap: 0, soft: 0.2, flat: 1, face: () => [0.35, 0.15, 1], sway: 0 });
	part.W = part.P.map((p) => {
		const k = smooth(1.603, 1.63, p[1]);
		return k <= 0 ? [['Head', 1]] : k >= 1 ? [['Hair_Ahoge', 1]] : [['Head', 1 - k], ['Hair_Ahoge', k]];
	});
	return part;
}

// ── 올림머리(초상화의 오른쪽 번) — 켜고 끌 수 있는 별도 메쉬 ─────────
const BUN = P(110, 1627, -20);
const TIE = P(83, 1593, -19);
export function buildBun() {
	seed = 4001;
	const out = [];
	const R = 0.039;
	// 소용돌이 축: 앞·오른쪽을 비스듬히 본다
	const A = norm([0.42, 0.34, 0.84]);
	const U = norm(cross([0, 1, 0], A));
	const V = cross(A, U);
	const on = (polar, phi, r) => {
		const s = Math.sin(polar);
		return add(BUN, add(mul(A, Math.cos(polar) * r * 0.94), add(mul(U, s * Math.cos(phi) * r * 1.06), mul(V, s * Math.sin(phi) * r))));
	};
	const face = (_, c) => norm(sub(c, BUN));
	const core = new Part('BunCore', { shade: HAIR_SHADE, ink: HAIR_INK });
	core.grid(14, 9, (u, v) => {
		const p = on(Math.PI * (1 - v), u * Math.PI * 2, R - 0.001);
		return { p, uv: swatch('hair'), bias: 0.06 };
	});
	out.push(core.normals());
	const strand = (p, w, o) => out.push(lock(p, w, { h: 6, n: 16, wrap: 0, soft: 0.25, up: -0.085, face, q: 6, ...o }));
	// 돌돌 말린 굵은 가닥들: 뒤에서 앞으로 조금씩 겹쳐 감는다
	for (const [phi, turn, a, b, hw, up] of [
		[1.1, 4.4, 2.95, 2.35, 15, 0.5], [3.9, 4.6, 2.5, 1.85, 16, 1.5], [0.2, 4.7, 2.05, 1.4, 16, 0.5],
		[2.9, 4.5, 1.6, 1.0, 16, 2.5], [5.6, 4.4, 1.15, 0.55, 14.5, 1.5], [2.2, 4.0, 0.72, 0.12, 12, 3],
	]) {
		const path = Array.from({ length: 12 }, (_, i) => {
			const t = i / 11;
			return on(lerp(a, b, t), phi + turn * t, R + (up + 3 * Math.sin(t * Math.PI)) / 1000);
		});
		strand(path, [[0, 2], [0.2, hw * 0.85], [0.5, hw], [0.8, hw * 0.62], [1, 0]], { n: 18, h: 5 });
	}
	// 머리에서 끈까지 끌어올린 부분
	const D = norm(sub(BUN, TIE));
	const X1 = norm(cross(D, [0, 0, 1]));
	const Z1 = cross(X1, D);
	const ring = (c, r, a) => add(c, add(mul(X1, Math.cos(a) * r), mul(Z1, Math.sin(a) * r * 1.1)));
	const stem = new Part('BunStem', { shade: HAIR_SHADE, ink: HAIR_INK, line: 0.6 });
	stem.grid(16, 3, (u, v) => {
		const r = lerp(0.036, 0.0135, Math.pow(v, 0.55));
		const p = ring(mad(TIE, D, lerp(-0.03, 0.005, v)), r, -u * Math.PI * 2);
		return { p, uv: uv('hair', u, hairV(1.47 + 0.08 * v)), line: v * 0.8 };
	});
	out.push(stem.normals());
	const tie = new Part('BunTie', { shade: [0.7, 0.66, 0.7], ink: INK.dark });
	tie.grid(14, 6, (u, v) => {
		const a = u * Math.PI * 2;
		const b = v * Math.PI * 2;
		const p = mad(ring(mad(TIE, D, 0.002), 0.0165 + 0.0052 * Math.cos(b), a), D, -0.0062 * Math.sin(b));
		return { p, uv: swatch('tie') };
	});
	out.push(tie.normals());
	// 삐져나온 잔머리
	const wisp = (pts, w, o) => strand(pts, w, { h: 2.6, n: 10, q: 5, soft: 0.1, ...o });
	const B3 = (x, y, z) => add(BUN, [x / 1000, y / 1000, z / 1000]);
	wisp([B3(-20, 16, 12), B3(-37, 29, 17), B3(-43, 46, 13), B3(-29, 57, 10)], [[0, 1], [0.3, 7], [0.55, 6.5], [1, 0]]);
	wisp([B3(5, 28, 6), B3(18, 49, 7), B3(37, 54, 2), B3(50, 44, 0)], [[0, 1], [0.3, 6], [0.55, 5.5], [1, 0]]);
	wisp([B3(26, -8, 10), B3(43, -24, 18), B3(50, -44, 17), B3(62, -60, 14)], [[0, 1], [0.3, 7], [0.5, 6.5], [1, 0]]);
	wisp([B3(14, -24, 10), B3(24, -46, 21), B3(23, -70, 20), B3(33, -92, 17)], [[0, 1], [0.3, 6], [0.5, 5.5], [1, 0]]);
	wisp([B3(28, 6, -8), B3(48, 11, -16), B3(61, 3, -20), B3(66, -12, -20)], [[0, 1], [0.3, 6], [0.5, 5], [1, 0]]);
	for (const p of out) p.W = p.P.map((q) => {
		const k = smooth(-0.012, 0.016, dot(sub(q, TIE), D));
		return k <= 0 ? [['Head', 1]] : k >= 1 ? [['Hair_Bun', 1]] : [['Head', 1 - k], ['Hair_Bun', k]];
	});
	return out;
}
