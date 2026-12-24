// 머리카락 — 둥근 덩어리(겉틀) 위를 흐르는 가닥들. 가닥 하나 = 가운데 선 + 폭 + 렌즈 모양 단면.
// 좌표는 시트의 정면·옆·뒤 그림에서 잰 mm.
import { Part } from '../mesh.js';
import { swatch, uv } from '../atlas.js';
import { add, clamp, cross, curve, dot, lerp, mad, mix, mul, norm, rng, smooth, spline, sub } from '../util.js';
import { wHair } from '../rig.js';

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
const lift = (p, off) => (off ? mad(p, hairOut(p), off / 1000) : p);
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
/** 직접 찍은 3D 점 */
export const P = (x, y, z) => [x / 1000, y / 1000, z / 1000];
const X = (path) => path.map((p) => [-p[0], p[1], p[2]]);

// ── 가닥 ────────────────────────────────────────────────
export const HAIR_SHADE = [0.865, 0.8, 0.785];
export const HAIR_INK = '#5d4a42';
const FRONT = [-1, -0.62, -0.22, 0.22, 0.62, 1];
const REAR = [0.5, -0.5];

export const hairV = (y) => clamp((1.7 - y) / 0.4);

let seed = 7;
/**
 * @param {number[][]} path 가운데 선(3D)
 * @param {number[][]} width [[길이비율, 반폭mm], ...]
 * @param {object} o h 두께mm, n 마디 수, wrap 겉틀에 감기는 정도, soft 법선을 겉틀로 눕히는 정도
 */
export function lock(path, width, o = {}) {
	const { h = 6, n = 14, soft = 0.62, sway = 1, wrap = 1, flat = 0.35, face = null, roll = null } = o;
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
		let N = face ? norm(face(t, c)) : hairOut(c);
		N = norm(mad(N, T, -dot(N, T)));
		if (roll) {
			const a = roll(t);
			N = norm(add(mul(N, Math.cos(a)), mul(cross(T, N), Math.sin(a))));
		}
		const Bn = cross(N, T); // 바깥에서 봤을 때 오른쪽이 +
		const w = W(t);
		const hh = (h / 1000) * Math.pow(clamp(w / (wMax / 1000)), 0.55) * smooth(-0.05, 0.12, t);
		const dir0 = norm(sub(c, C));
		const off = Math.hypot(...sub(c, C)) - radius(dir0);
		const k = wrap * (1 - smooth(0.62, 1, t) * 0.75);
		const at = (q, rise) => {
			const flatP = add(mad(c, Bn, q * w), mul(N, rise));
			const d = norm(sub(mad(c, Bn, q * w), C));
			const bent = mad(C, d, radius(d) + off + rise);
			return mix(flatP, bent, k);
		};
		const ring = [];
		const uvAt = (q, p) => (o.dark ? swatch('hairIn') : uv('hair', u0 + (q * 0.5 + 0.5) * uw, hairV(p[1])));
		const weight = (p) => wHair(p, smooth(0.35, 1, t) * sway);
		if (j === n) {
			const p = c;
			const id = part.v(p, uvAt(0, p), { w: weight(p) });
			rows.push([id]);
			soften.push([id, N]);
			break;
		}
		for (const q of FRONT) {
			const p = at(q, hh * (1 - Math.pow(Math.abs(q), 2.3)));
			const id = part.v(p, uvAt(q, p), { w: weight(p) });
			ring.push(id);
			soften.push([id, N]);
		}
		// 뒷면(안쪽) — 늘 그늘색
		for (const q of [1, ...REAR, -1]) {
			const p = at(q, Math.abs(q) === 1 ? 0 : -hh * flat);
			ring.push(part.v(p, swatch('hairIn'), { w: weight(p), bias: 0.25 }));
		}
		rows.push(ring);
	}
	const nf = FRONT.length;
	for (let j = 0; j < rows.length - 1; j++) {
		const a = rows[j];
		const b = rows[j + 1];
		for (let i = 0; i < a.length - 1; i++) {
			if (i === nf - 1) continue; // 앞면 끝 → 뒷면 시작은 같은 자리
			if (b.length === 1) part.tri(b[0], a[i + 1], a[i]);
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

/** 두피 쪽을 막는 속머리(겉 + 안). */
function cap() {
	const part = new Part('HairCap', { shade: HAIR_SHADE, ink: HAIR_INK, line: 0 });
	const nu = 36;
	const nv = 12;
	const shell = (inner) =>
		part.grid(
			nu,
			nv,
			(u, v) => {
				const a = -Math.PI + u * Math.PI * 2;
				const front = 1 - smooth(0.95, 1.5, Math.abs(a));
				const e = lerp(lerp(-0.55, 0.4, front), Math.PI / 2, v);
				const d = [Math.sin(a) * Math.cos(e), Math.sin(e), Math.cos(a) * Math.cos(e)];
				const gap = lerp(0.034, 0.002, smooth(-0.1, 0.55, e) * 0.62 + smooth(0.9, 1.45, e) * 0.38) + (inner ? 0.004 : 0);
				const p = mad(C, d, Math.max(0.088, radius(d) - gap));
				const top = p[1] > 1.52 && !inner;
				return { p, uv: top ? uv('hair', 0.5 + 0.12 * Math.sin(a), hairV(p[1])) : swatch(inner ? 'hairDeep' : 'hairIn'), w: wHair(p, 0), bias: top ? 0 : 0.12 };
			},
			{ flip: inner },
		);
	shell(false);
	shell(true);
	part.normals(100);
	return part;
}

export function buildHair() {
	seed = 7;
	const out = [cap()];
	const put = (path, w, o) => out.push(lock(path, w, o));
	const both = (fn) => {
		fn((p) => p, 1);
		fn(X, -1);
	};
	const W0 = (x, off = 0) => T(x, 62, off); // 가마(가닥이 모이는 점) 언저리

	// ── 밑단: 겉잎 아래에서 삐져나오는 뾰족한 가닥 ─────────
	const hem = (p, w, o) => put(p, w, { h: 7, n: 13, wrap: 0.5, soft: 0.5, ...o });
	for (const [x0, x1, tx, ty, tz, w] of [
		[-10, -13, -25, 1317, -82, 15], [11, 11, 18, 1316, -84, 15], [-36, -38, -43, 1327, -86, 15], [37, 39, 46, 1328, -86, 15],
		[-62, -64, -71, 1326, -80, 16], [62, 64, 73, 1326, -80, 16], [-86, -86, -93, 1331, -68, 16], [86, 86, 93, 1331, -68, 16],
	])
		hem([B(x0, 1480, -9), B(x0 * 1.05, 1425, -7), P(x1, 1378, tz - 34), P(x1 * 1.02, 1347, tz - 12), P(tx, ty, tz - 9)], [[0, w], [0.45, w + 2], [0.75, w * 0.74], [1, 0]]);

	both((m, s) => {
		// 귀 뒤에서 옆으로 퍼지는 밑단. 넓은 면이 앞옆을 보게 튼다
		const turn = (a) => ({ face: () => [Math.sin(a), 0.05, Math.cos(a)].map((v, i) => (i === 0 ? v * s : v)) });
		hem(m([L(-58, 1535, -6), L(-64, 1480, -5), P(131, 1420, -62), P(124, 1378, -58), P(119, 1360, -56), P(131, 1346, -60)]), [[0, 14], [0.4, 20], [0.7, 13], [0.86, 7], [1, 0]], { n: 16 });
		hem(m([L(-30, 1540, -6), L(-34, 1480, -5), P(131, 1420, -30), P(114, 1376, -28), P(95, 1352, -26), P(94, 1330, -30)]), [[0, 14], [0.4, 21], [0.7, 14], [0.87, 7], [1, 0]], { n: 16, ...turn(1.15) });
		hem(m([L(0, 1540, -7), L(-2, 1480, -6), P(123, 1420, 0), P(103, 1378, 4), P(80, 1352, 6), P(70, 1325, 2)]), [[0, 14], [0.4, 21], [0.7, 14], [0.87, 7], [1, 0]], { n: 16, ...turn(0.85) });
		hem(m([L(26, 1530, -8), P(108, 1470, 34), P(103, 1420, 30), P(80, 1378, 32), P(60, 1350, 32), P(52, 1327, 27)]), [[0, 12], [0.4, 18], [0.7, 13], [0.87, 7], [1, 0]], { n: 16, ...turn(0.6) });
	});
	put([B(24, 1545, -1), B(33, 1500, 1), P(40, 1465, -146), P(44, 1449, -167)], [[0, 3], [0.35, 12], [0.7, 8], [1, 0]], { h: 5, n: 14 });
	put([B(-26, 1480, -1), B(-33, 1435, 3), P(-36, 1402, -151), P(-32, 1377, -134)], [[0, 4], [0.4, 11], [0.75, 7], [1, 0]], { h: 5, n: 14 });

	// ── 겉잎: 가마에서 뒤로 넘어가는 넓은 가닥. 가운데 잎이 맨 위 ─────────
	const leaf = (p, w, o) => put(p, w, { h: 3.4, n: 20, soft: 0.8, ...o });
	both((m) => {
		leaf(m([W0(12, -3), T(40, 20, -3), L(-28, 1590, -3), L(-56, 1545, -3), L(-70, 1490, -3), L(-78, 1438, 0), P(118, 1386, -88)]), [[0, 5], [0.22, 17], [0.5, 25], [0.75, 22], [0.9, 11], [1, 0]]);
		leaf(m([W0(9, -1), T(30, 8, -1), T(54, -44, -1), B(86, 1545, -1), B(101, 1490, -1), B(108, 1436, 1), P(95, 1378, -96)]), [[0, 5], [0.22, 17], [0.5, 26], [0.75, 23], [0.9, 11], [1, 0]]);
		leaf(m([W0(6, 1.5), T(18, 0, 1.5), T(36, -58, 1.5), B(56, 1540, 1.5), B(65, 1485, 1.5), B(71, 1432, 2), P(60, 1383, -132)]), [[0, 5], [0.25, 15], [0.55, 26], [0.78, 22], [0.91, 11], [1, 0]]);
	});
	leaf([W0(0, 3), T(1, 0, 4), T(0, -60, 4), B(-2, 1540, 4), B(-3, 1490, 4), B(-1, 1450, 4), B(1, 1406, 3)], [[0, 4], [0.22, 13], [0.42, 30], [0.62, 43], [0.8, 32], [0.92, 13], [1, 0]], { n: 22 });

	// ── 옆: 바깥으로 뻗치는 가닥 ─────────
	leaf([W0(16, 0), T(48, 40, 0), L(6, 1574, 0), L(-18, 1530, 0), L(-38, 1486, 2), P(147, 1452, -56), P(172, 1430, -66)], [[0, 4], [0.25, 15], [0.55, 20], [0.76, 14], [0.9, 6], [1, 0]]);
	leaf([W0(18, 2.5), T(52, 48, 2.5), L(16, 1580, 2.5), L(-4, 1545, 2.5), L(-20, 1514, 5), P(139, 1500, -38), P(158, 1491, -56)], [[0, 4], [0.25, 14], [0.55, 18], [0.78, 12], [0.91, 5], [1, 0]]);
	leaf([W0(19, 5), T(52, 56, 5), L(26, 1576, 5), L(12, 1540, 5), L(-2, 1502, 6), P(135, 1474, -20), P(140, 1457, -39)], [[0, 4], [0.25, 12], [0.6, 15], [0.8, 10], [0.92, 4.5], [1, 0]]);
	leaf([L(-44, 1520, 1), L(-54, 1475, 3), P(149, 1430, -62), P(154, 1398, -62), P(136, 1366, -58)], [[0, 5], [0.4, 12], [0.75, 7], [1, 0]], { n: 16 });

	leaf(X([W0(16, 0), T(48, 40, 0), L(6, 1574, 0), L(-14, 1522, 0), L(-28, 1472, 3), P(148, 1440, -44), P(171, 1424, -52)]), [[0, 4], [0.25, 15], [0.55, 20], [0.78, 13], [0.91, 5.5], [1, 0]]);
	leaf(X([L(-10, 1570, 1), L(-28, 1528, 3), P(142, 1492, -36), P(147, 1466, -34), P(141, 1443, -28)]), [[0, 4], [0.4, 9], [0.75, 6], [1, 0]], { n: 16 });
	leaf(X([W0(18, 3), T(50, 50, 3), L(20, 1586, 3), L(-6, 1566, 5), P(127, 1548, -30), P(152, 1541, -42)]), [[0, 4], [0.3, 15], [0.62, 15], [0.82, 8], [1, 0]]);
	leaf(X([L(-44, 1520, 1), L(-54, 1475, 3), P(148, 1428, -62), P(152, 1396, -62), P(134, 1364, -58)]), [[0, 5], [0.4, 12], [0.75, 7], [1, 0]], { n: 16 });

	both((m) => {
		// 옆머리 바로 뒤를 받치는 가닥과, 귀 앞으로 길게 내려오는 가닥
		leaf(m([W0(15, 1), F(58, 1592, 1), F(90, 1563, 1), P(116, 1524, 70), P(127, 1480, 48), P(126, 1438, 42), P(112, 1398, 44)]), [[0, 4], [0.25, 14], [0.55, 19], [0.78, 16], [0.92, 7], [1, 0]]);
		leaf(m([W0(16, 0), T(50, 52, 0), L(22, 1572, 0), L(8, 1530, -1), L(0, 1488, -2), P(133, 1445, -4), P(122, 1400, 0), P(100, 1366, 6), P(86, 1341, 8)]), [[0, 4], [0.25, 14], [0.5, 19], [0.72, 19], [0.88, 11], [1, 0]]);
	});

	// ── 앞머리 ─────────
	// 이마와의 틈을 메우는 안쪽 짧은 층
	for (const [x, y, w] of [[-66, 1470, 13], [-8, 1453, 21], [4, 1462, 18], [66, 1470, 13]])
		put([F(x * 0.7, 1572, -12), F(x * 0.95, 1525, -15), P(x, y, 124 - Math.abs(x) * 0.42)], [[0, w * 0.7], [0.55, w], [1, 0]], { h: 7, n: 8, line: 0, wrap: 0.6, dark: true, flat: 1 });
	const bang = (p, w, o) => put(p, w, { h: 5, n: 18, soft: 0.7, ...o });
	bang([W0(-10, -2), F(-48, 1568, -2), F(-70, 1530, -3), P(-79, 1497, 88), P(-82, 1470, 80), P(-80, 1446, 78)], [[0, 4], [0.3, 17], [0.6, 16.5], [0.82, 10.5], [1, 0]]);
	bang([W0(10, -2), F(48, 1568, -2), F(68, 1530, -3), P(76, 1499, 90), P(79, 1474, 81), P(79, 1447, 78)], [[0, 4], [0.3, 17], [0.6, 16.5], [0.82, 10.5], [1, 0]]);
	bang([W0(-7, 0), F(-34, 1568, 0), F(-47, 1532, 0), F(-54, 1500, -4), P(-57, 1476, 110), P(-57, 1455, 104)], [[0, 4], [0.3, 13], [0.58, 11], [0.82, 5.8], [1, 0]]);
	bang([W0(7, 0), F(32, 1568, 0), F(42, 1532, 0), F(46, 1502, -4), P(52, 1479, 113), P(62, 1457, 102)], [[0, 4], [0.3, 12], [0.58, 9.5], [0.82, 5.8], [1, 0]]);
	bang([W0(-5, 1), F(-22, 1562, 1.5), F(-30, 1515, 1.5), F(-28, 1482, -1), P(-20, 1458, 128), P(-9, 1438, 118)], [[0, 4], [0.35, 11], [0.6, 11], [0.82, 6.5], [1, 0]]);
	bang([W0(4, 1), F(18, 1562, 1.5), F(26, 1518, 1.5), F(24, 1488, -1), P(13, 1454, 130)], [[0, 4], [0.4, 11], [0.7, 8.5], [1, 0]]);
	bang([W0(-1, 3), F(-4, 1570, 4), F(-5, 1535, 4), F(-5, 1500, 3), F(-1, 1470, -1), P(7, 1449, 128), P(19, 1433, 117)], [[0, 4], [0.2, 17], [0.42, 28], [0.62, 26], [0.8, 15], [0.92, 6.5], [1, 0]], { h: 6.5, n: 20 });
	bang([F(-9, 1594, 8), F(-16, 1560, 9), F(-12, 1528, 9), F(1, 1504, 8), F(22, 1487, 5)], [[0, 2], [0.35, 5], [0.7, 4], [1, 0]], { h: 3 });

	// ── 얼굴을 감싸는 옆머리 ─────────
	both((m, s) => {
		const e = s > 0 ? 0 : 2;
		put(m([P(97, 1462, 60), P(94, 1436, 62), P(80, 1417, 70), P(60, 1408, 79)]), [[0, 7], [0.4, 9], [0.75, 6], [1, 0]], { h: 4, wrap: 0.3, n: 12 });
		put(
			m([W0(13, 6), F(44, 1592, 7), F(71, 1567, 7), P(97, 1532, 80), P(106, 1495, 63), P(107 + e, 1462, 54), P(101 + e, 1434, 54), P(88, 1414, 62), P(72, 1402, 70), P(54, 1395, 79)]),
			[[0, 3], [0.14, 13], [0.3, 23], [0.5, 27], [0.68, 24], [0.82, 15.5], [0.92, 7.5], [1, 0]],
			{ h: 6.5, n: 24, wrap: 0.55 },
		);
	});

	out.push(ahoge());
	return out;
}

function ahoge() {
	const path = [P(-3, 1597, 64), P(-14, 1610, 72), P(-22, 1636, 79), P(-14, 1655, 70), P(4, 1666, 55), P(22, 1665, 40), P(37, 1654, 26)];
	const part = lock(path, [[0, 1.6], [0.2, 6.8], [0.36, 8.6], [0.52, 7], [0.7, 4.6], [0.86, 2.6], [1, 0]], { h: 3.4, n: 24, wrap: 0, soft: 0.2, flat: 1, face: () => [0.35, 0.15, 1], sway: 0 });
	part.W = part.P.map((p) => {
		const k = smooth(1.603, 1.63, p[1]);
		return k <= 0 ? [['Head', 1]] : k >= 1 ? [['Hair_Ahoge', 1]] : [['Head', 1 - k], ['Hair_Ahoge', k]];
	});
	return part;
}
