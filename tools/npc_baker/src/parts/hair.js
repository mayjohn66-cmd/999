// 머리카락 — 둥근 덩어리(겉틀) 위를 흐르는 가닥들. 가닥 하나 = 가운데 선 + 폭 + 렌즈 모양 단면.
// 좌표는 시트의 정면·옆·뒤 그림에서 잰 mm.
import { LINE, Part } from '../mesh.js';
import { INK, swatch, uv } from '../atlas.js';
import { add, clamp, cross, curve, deg, dot, len, lerp, mad, mix, mul, norm, pace, rng, smooth, spline, sub } from '../util.js';
import { wHair } from '../rig.js';
import { castHairHead, hairFaceZ } from './scalp.js';
import { hull, landing, m3, pinch, SPIKE, stroke } from './hair_kit.js';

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
function hairOut(p) {
	const y = p[1];
	return norm([p[0] / 0.0205, (y - 1.468) / (y > 1.468 ? 0.0235 : 0.05), p[2] / 0.0205]);
}

// 시트에서 읽은 점을 겉틀 위의 3D 점으로. 단위 mm, off = 겉틀에서 띄우는 거리
// 가닥 두께와 외곽선이 얹히는 만큼 뼈대 선은 조금 안쪽에 둔다
const lift = (p, off) => mad(p, hairOut(p), (off - lerp(2.5, 5.5, smooth(1.42, 1.54, p[1])) + 3 * smooth(1.57, 1.605, p[1])) / 1000);
/** 정면 그림의 (x, y) */
const F = (x, y, off = 0) => {
	const yy = cy(y / 1000);
	return lift([x / 1000, y / 1000, HF(yy) * sect(x / 1000 / HW(yy))], off);
};
/** 뒤 그림의 (x, y) — x는 캐릭터 기준(왼쪽이 +) */
const B = (x, y, off = 0) => {
	const yy = cy(y / 1000);
	return lift([x / 1000, y / 1000, -HB(yy) * sect(x / 1000 / HW(yy))], off);
};
/** 옆 그림의 (z, y), 왼쪽 면(+X) */
const L = (z, y, off = 0) => {
	const yy = cy(y / 1000);
	const d = z >= 0 ? HF(yy) : HB(yy);
	return lift([HW(yy) * sect(z / 1000 / d), y / 1000, z / 1000], off);
};
/** 위에서 본 (x, z) — 정수리를 넘어가는 가닥용 */
const T = (x, z, off = 0) => {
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
/** 겉틀에서 방위각 a(앞 0, 왼쪽 +90°), 높이 y인 자리. off = 바깥으로 띄우는 거리. 단위 mm → mm */
const rim = (a, y, off) => {
	const [s, c] = [Math.sin(a), Math.cos(a)];
	const w = HW(y / 1000);
	const d = (c >= 0 ? HF : HB)(y / 1000);
	const r = Math.pow(Math.pow(Math.abs(s) / w, N1) + Math.pow(Math.abs(c) / d, N1), -1 / N1) * 1000 + off;
	return [s * r, y, c * r];
};
/** 앞머리가 놓이는 면: 가운데는 겉틀만큼 도톰하고, 관자놀이로 갈수록 얼굴에 붙는다. 단위 m */
function fringeZ(x, y) {
	const yy = cy(y);
	const shell = HF(yy) * sect(x / HW(yy)) - 0.0045;
	const ax = Math.abs(x);
	const k = smooth(0.008, 0.047, ax) * (1 - smooth(1.532, 1.592, y));
	return k <= 0 ? shell : lerp(shell, Math.min(shell, hairFaceZ(x, y) + lerp(0.008, 0.012, smooth(0.035, 0.07, ax))), k);
}
function fringeN(x, y) {
	const e = 0.003;
	return norm([(fringeZ(x - e, y) - fringeZ(x + e, y)) / (2 * e), (fringeZ(x, y - e) - fringeZ(x, y + e)) / (2 * e), 1]);
}
const G = (x, y, off = 0) => mad([x / 1000, y / 1000, fringeZ(x / 1000, y / 1000)], fringeN(x / 1000, y / 1000), off / 1000);
/** 직접 찍은 3D 점 */
const P = (x, y, z) => [x / 1000, y / 1000, z / 1000];
const X = (path) => path.map((p) => [-p[0], p[1], p[2]]);

// ── 가닥 ────────────────────────────────────────────────
const HAIR_SHADE = [0.865, 0.8, 0.785];
const HAIR_INK = INK.hair;
const INNER = [0.93, 0.9, 0.89]; // 안쪽 면은 늘 그늘색 한 톤
const LIT = -0.07; // 겉면은 원화처럼 환하게 — 그늘은 주로 밑단 그림이 맡는다
const FRONT = { 5: [-1, -0.5, 0, 0.5, 1], 6: [-1, -0.62, -0.22, 0.22, 0.62, 1], 8: [-1, -0.82, -0.52, -0.18, 0.18, 0.52, 0.82, 1] };

const hairV = (y) => clamp((1.7 - y) / 0.4);

let seed = 7;
const FIND = 96;
/** 가닥을 끊을 자리(0 ~ 1). edge(t) → 가장자리와 등줄기의 점들(m). 굽은 만큼만 촘촘해서 윤곽이 꺾여 보이지 않는다 */
const joints = (edge) => pace(Array.from({ length: FIND + 1 }, (_, i) => edge(i / FIND).map((p) => mul(p, 1000))), { tol: 0.09, longest: 22, tight: (d) => 2 + 0.4 * d }).map((v) => v / FIND);
/** 끝점까지 남은 길이(mm)를 재는 자 */
const remain = (mid) => {
	const left = [0];
	for (let i = FIND; i > 0; i--) left.push(left[left.length - 1] + len(sub(mid(i / FIND), mid((i - 1) / FIND))) * 1000);
	return (t) => {
		const x = (1 - t) * FIND;
		const i = Math.min(FIND - 1, Math.floor(x));
		return lerp(left[i], left[i + 1], x - i);
	};
};
/** 끝점에서 외곽선이 가닥 방향으로 뻗는 배율 */
const POINT = SPIKE / 1000 / LINE;

/**
 * @param {number[][]} path 가운데 선(3D)
 * @param {number[][]} width [[길이비율, 반폭mm], ...]
 * @param {object} o h 두께mm, q 앞면 분할, wrap 겉틀에 감기는 정도, soft 법선을 겉틀로 눕히는 정도, root 뿌리 쪽 선 굵기,
 *   keel 뿌리 쪽 안쪽 두께mm(겹 사이로 건너편이 비치지 않게), bare 끝을 뺀 나머지에 외곽선을 두지 않을 쪽(±1 — 늘 다른 가닥에 덮이는 절반)
 */
function lock(path, width, o = {}) {
	const { h = 6, soft = 0.62, sway = 1, wrap = 1, flat = 0.35, face = null, roll = null, root = 1, fringe = false, up = 0, twin = false, keel = 0, bare = 0 } = o;
	const front = FRONT[o.q ?? 5];
	const part = new Part('lock', { shade: HAIR_SHADE, ink: HAIR_INK, line: o.line ?? 1 });
	const s = spline(path);
	const W = curve(width.map(([t, w]) => [t, w / 1000]));
	const wMax = Math.max(...width.map((e) => e[1]));
	const r = rng((seed += 101));
	const uw = clamp(wMax / 34, 0.28, 0.92) * 0.25;
	const u0 = Math.floor(r() * 4) * 0.25 + r() * (0.25 - uw);
	/** 길이비율 t에서 자른 단면. at(옆 자리 -1 ~ 1, 솟은 높이) → 점 */
	const slice = (t) => {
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
		const off = Math.hypot(...sub(c, C)) - radius(norm(sub(c, C)));
		const k = wrap * (1 - smooth(0.62, 1, t) * 0.75);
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
		return { c, T, N, Bn, hh, at };
	};
	const left = remain((t) => s.at(t));
	const rows = [];
	const soften = [];
	const brim = []; // 가장자리와 끝점은 외곽선이 부푸는 방향을 가닥의 모양에서 바로 얻는다. 면의 평균보다 고르다
	for (const t of joints((v) => ((e) => [e.at(-1, 0), e.at(0, e.hh), e.at(1, 0)])(slice(v)))) {
		const { c, T, N, Bn, hh, at } = slice(t);
		const line = (o.line ?? 1) * lerp(root, 1, smooth(0.05, 0.42, t)) * pinch(left(t));
		const mute = 1 - smooth(0.62, 0.76, t);
		const L = (q) => hull(line * (q * bare > 0 ? 1 - mute : 1));
		const uvAt = (q, p) => (o.dark ? swatch('hairIn') : uv('hair', u0 + (q * 0.5 + 0.5) * uw, hairV(p[1] + up)));
		const weight = (p) => wHair(p, smooth(0.35, 1, t) * sway);
		if (t === 1) {
			const top = { w: weight(c), line: (o.line ?? 1) * POINT };
			const id = part.v(c, uvAt(0, c), top);
			// 안쪽 면의 끝점은 따로 — 그림 칸과 단색 칸이 한 삼각형에 섞이면 엉뚱한 색이 줄무늬로 나온다
			const back = twin ? part.v(c, uvAt(0, c), top) : part.v(c, swatch('hairIn'), { ...top, shade: INNER });
			rows.push([id, back]);
			soften.push([id, N]);
			brim.push([id, T], [back, T]);
			break;
		}
		const ring = [];
		const add1 = (q, id) => {
			ring.push(id);
			if (Math.abs(q) === 1) brim.push([id, mul(Bn, q)]);
		};
		for (const q of front) {
			const p = at(q, hh * (1 - Math.pow(Math.abs(q), 2.3)));
			const id = part.v(p, uvAt(q, p), { w: weight(p), line: L(q), bias: LIT });
			add1(q, id);
			soften.push([id, N]);
		}
		// 뒷면(안쪽) — 늘 그늘색 한 톤
		for (const q of [1, 0, -1]) {
			const p = at(q, q ? 0 : -Math.max(hh * flat, (keel / 1000) * (1 - smooth(0.35, 0.65, t))));
			add1(q, twin ? part.v(p, uvAt(-q, p), { w: weight(p), line: L(q) }) : part.v(p, swatch('hairIn'), { w: weight(p), line: L(q || bare), shade: INNER }));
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
	for (const [id, d] of brim) part.H[id] = d;
	return part;
}

/**
 * 양쪽 가장자리를 직접 찍는 뭉치 — 그림의 윤곽을 그대로 옮긴다. 끝이 갈고리처럼 휘는 밑단에 쓴다.
 * rows = [[한쪽 끝 x, y, z, 반대쪽 끝 x, y, z, 부푼 높이], ...] 위 → 아래, tip = 끝점. 단위 mm
 * root면 윗동을 겉머리 밑으로 이어 올려 숨긴다.
 */
function clump(rows, tip, o = {}) {
	const { q = 6, soft = 0.55, sway = 1, up = 0, flat = 0.25, root = true } = o;
	let bare = o.bare ?? 0; // 끝을 뺀 나머지에 외곽선을 두지 않을 쪽(1 = 뒤에 적은 끝의 절반)
	if (root) {
		const [a, b] = [0, 3].map((k) => Math.atan2(rows[0][k], rows[0][k + 2]));
		rows = [[1552, 2, 0.75], [1505, 4, 0.92]].map(([y, h, k]) => {
			const m = Math.abs(b - a) > Math.PI ? Math.PI * Math.sign(a) : (a + b) / 2;
			return [...rim(lerp(m, a, k), y, -15), ...rim(lerp(m, b, k), y, -15), h];
		}).concat(rows);
	}
	const part = new Part('clump', { shade: HAIR_SHADE, ink: HAIR_INK, line: o.line ?? 1 });
	const K = rows.length;
	const end = mul(tip, 0.001);
	let edge = [0, 3].map((k) => spline([...rows.map((r) => mul(r.slice(k, k + 3), 0.001)), end]));
	const H = curve([...rows.map((r, i) => [i, r[6] / 1000]), [K, 0]]);
	const both = (s) => {
		const i = Math.min(K - 1, Math.floor(s));
		return edge.map((e) => e.at(lerp(e.knots[i], e.knots[i + 1], s - i)));
	};
	const mid = (s) => mul(add(...both(clamp(s, 0, K))), 0.5);
	const out = (s, side) => norm(cross(norm(sub(mid(s + 0.05), mid(s - 0.05))), side));
	{
		const [a, b] = both(K * 0.4);
		if (dot(out(K * 0.4, norm(sub(b, a))), hairOut(mid(K * 0.4))) < 0) {
			edge = [edge[1], edge[0]];
			bare = -bare;
		}
	}
	const front = FRONT[q];
	const wide = Math.max(...rows.map((r) => Math.hypot(r[0] - r[3], r[1] - r[4], r[2] - r[5]) / 2 + r[6] * 0.5));
	const r = rng((seed += 101));
	const uw = clamp(wide / 60, 0.2, 0.5) * 0.25;
	const u0 = Math.floor(r() * 4) * 0.25 + r() * (0.25 - uw);
	const rings = [];
	const soften = [];
	const brim = [];
	let side = [1, 0, 0];
	const left = remain((t) => mid(K * t));
	const crest = (k) => {
		const [a, b] = both(k);
		return mad(mul(add(a, b), 0.5), out(Math.min(k, K - 0.05), norm(sub(b, a))), H(k));
	};
	const steps = joints((t) => [...both(K * t), t < 1 ? crest(K * t) : end]);
	for (const t of steps) {
		const s = K * t;
		const w = (p) => wHair(p, smooth(0.35, 1, t) * sway);
		const skin = (k, p) => uv('hair', u0 + (k * 0.5 + 0.5) * uw, hairV(p[1] + up / 1000));
		if (t === 1) {
			const T = norm(sub(end, mid(K - 0.05)));
			const top = { w: w(end), line: part.line * POINT };
			const id = part.v(end, skin(0, end), top);
			const back = part.v(end, swatch('hairIn'), { ...top, shade: INNER });
			rings.push([id, back]);
			soften.push([id, out(K - 0.05, side)]);
			brim.push([id, T], [back, T]);
			break;
		}
		const [a, b] = both(s);
		side = norm(sub(b, a));
		const c = mul(add(a, b), 0.5);
		const N = out(s, side);
		const half = mul(sub(b, a), 0.5);
		const line = part.line * pinch(left(t));
		const mute = 1 - smooth(0.62, 0.76, t);
		const L = (k) => hull(line * (k * bare > 0 ? 1 - mute : 1));
		const ring = [];
		const add1 = (k, id) => {
			ring.push(id);
			if (Math.abs(k) === 1) brim.push([id, norm(mad(mul(side, k), N, -k * dot(side, N)))]);
		};
		for (const k of front) {
			const p = mad(add(c, mul(half, k)), N, H(s) * (1 - Math.pow(Math.abs(k), 2.3)));
			const id = part.v(p, skin(k, p), { w: w(p), bias: LIT * 1.6, line: L(k) });
			add1(k, id);
			soften.push([id, N]);
		}
		for (const k of [1, 0, -1]) {
			const p = mad(add(c, mul(half, k)), N, k ? 0 : -H(s) * flat);
			add1(k, part.v(p, swatch('hairIn'), { w: w(p), shade: INNER, line: L(k || bare) }));
		}
		rings.push(ring);
	}
	const nf = front.length;
	for (let j = 0; j < rings.length - 1; j++) {
		const [a, b] = [rings[j], rings[j + 1]];
		for (let i = 0; i < a.length - 1; i++) {
			if (i === nf - 1) continue;
			if (b.length === 2) part.tri(b[i < nf ? 0 : 1], a[i + 1], a[i]);
			else part.quad(b[i], b[i + 1], a[i + 1], a[i]);
		}
	}
	part.normals(75);
	for (const [id, N] of soften) part.N[id] = norm(mix(part.N[id], norm(mix(N, hairOut(part.P[id]), 0.6)), soft));
	for (const [id, d] of brim) part.H[id] = d;
	return part;
}

/** 두피 쪽을 막는 속머리: 정수리에서는 겉틀, 옆과 앞에서는 머리통에 붙는다. */
function cap() {
	const part = new Part('HairCap', { shade: HAIR_SHADE, ink: HAIR_INK, line: 0 });
	part.grid(56, 18, (u, v) => {
		const a = -Math.PI + u * Math.PI * 2;
		const front = 1 - smooth(0.95, 1.4, Math.abs(a));
		const e = lerp(lerp(-0.5, 0.66, front), Math.PI / 2, Math.pow(v, 0.9));
		const d = [Math.sin(a) * Math.cos(e), Math.sin(e), Math.cos(a) * Math.cos(e)];
		const p = mix(mad(castHairHead(d), d, 0.004), mad(C, d, radius(d) - 0.0085), smooth(0.72, 1.12, e));
		return { p, uv: uv('hair', 0.5 + 0.12 * Math.sin(a), hairV(lerp(1.312, p[1], smooth(0.5, 0.95, e)))), w: wHair(p, 0) };
	});
	return part.normals(100);
}

/** 앞머리 뒤를 받치는 그늘진 면 — 옆에서 봤을 때 가닥 사이로 건너편이 비치지 않게 한다. */
function backing() {
	const part = new Part('HairBacking', { shade: INNER, ink: HAIR_INK, line: 0 });
	part.grid(16, 6, (u, v, i, j) => {
		const p = G(lerp(-66, 66, u), lerp(1546, 1594, v), -7);
		// 정수리 쪽은 겉머리 색 — 가닥 뿌리 사이로 보여도 구멍처럼 어둡지 않다
		return { p, uv: swatch(j > 2 ? 'hair' : 'hairIn'), uv2: j === 2 ? swatch('hair') : null, w: wHair(p, 0), bias: j > 1 ? -0.1 : 0 };
	});
	return part.normals(80);
}

/** 밑단 안쪽을 두르는 그늘진 속머리. 가닥 사이로 목이 휑하게 비치지 않게 한다. */
function under() {
	const part = new Part('HairUnder', { shade: [0.93, 0.9, 0.89], ink: HAIR_INK, line: 0 });
	const N = 26;
	const zig = Array.from({ length: N + 1 }, (_, i) => (i % 2 ? 0.0035 : -0.0025) * (0.7 + 0.6 * Math.abs(Math.sin(i * 2.3))));
	const pt = (i, v) => {
		const a = deg(lerp(104, 256, i / N));
		const s = Math.sin(a);
		const c = Math.cos(a);
		const y = lerp(lerp(1.35, 1.355, Math.abs(s)) + zig[i], 1.47, v);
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
	const out = [cap(), under(), backing()];
	const put = (path, w, o) => out.push(lock(path, w, o));
	const both = (fn) => {
		fn((p) => p, 1);
		fn(X, -1);
	};
	const W0 = (x, off = 0) => T(x, 62, off); // 가마(가닥이 모이는 점) 언저리

	// ── 밑단: 시트의 정면·옆·뒤 윤곽을 직접 따라간 갈고리 뭉치 ─────────
	const tuft = (rows, tip, o) => out.push(clump(rows, tip, o));
	both((m, s) => {
		const M = (rows, tip, o) => tuft(rows.map((r) => [s * r[0], r[1], r[2], s * r[3], r[4], r[5], r[6]]), [s * tip[0], tip[1], tip[2]], o);
		// 턱 옆 안쪽의 그늘진 가닥
		M([[91, 1438, 14, 100, 1438, 2, 4], [83, 1418, 22, 97, 1418, 4, 6], [74, 1398, 30, 94, 1398, 8, 7], [64, 1372, 36, 84, 1372, 16, 7], [53, 1355, 41, 70, 1355, 26, 6], [46, 1344, 43, 60, 1345, 33, 4], [48, 1335, 42, 56, 1336, 36, 2.5]], [53, 1327, 40], { up: -46, root: false, bare: 1 });
		// 귀 앞으로 내려와 턱선을 감싸는 앞 뭉치
		M([[82, 1490, 24, 108, 1490, -8, 5], [87, 1455, 12, 111, 1455, -13, 7], [87, 1425, 14, 109, 1425, -13, 8], [81, 1400, 29, 106, 1398, -12, 9], [74, 1382, 35, 101, 1380, -9, 9], [68, 1366, 38, 92, 1364, 6, 8], [62, 1348, 38, 79, 1347, 25, 5], [62, 1336, 35, 73, 1337, 27, 3]], [69, 1324, 26], { up: 22, root: false });
		M([[84, 1392, 14, 98, 1392, -6, 5], [81, 1366, 14, 90, 1366, 1, 4]], [76, 1344, 12], { up: 6, root: false });
		// 귀 뒤: 앞으로 휘는 갈고리
		M([[97, 1440, -34, 100, 1440, -50, 6], [97, 1392, -16, 107, 1390, -34, 6], [98, 1366, -15, 106, 1366, -31, 6], [96, 1354, -14, 101, 1352, -25, 4], [93.5, 1346, -9, 96, 1345, -15, 2.5]], [91, 1339, -2], { up: -6, root: false });
		// 옆에서 바깥으로 뻗치는 큰 갈고리
		M([[113, 1470, -32, 116, 1470, -82, 5], [108, 1442, -32, 122, 1442, -88, 11], [105, 1415, -32, 124, 1415, -84, 22], [104, 1395, -30, 121, 1395, -78, 25], [104, 1378, -31, 116, 1378, -70, 18], [107, 1363, -34, 115, 1366, -60, 8], [115, 1352, -40, 120, 1356, -54, 3.5]], [130, 1346, -50], { q: 8, up: 4 });
		// 뒤로 돌아가며 이어지는 갈고리 셋
		M([[115, 1440, -52, 90, 1440, -92, 4], [106, 1385, -34, 84, 1385, -72, 9], [98, 1363, -32, 80, 1366, -62, 7], [88, 1352, -36, 75, 1352, -57, 5], [83, 1342, -44, 73.5, 1343, -53.5, 3], [85, 1336, -50, 78, 1336, -56, 2]], [92, 1330, -61]);
		M([[94, 1440, -86, 62, 1440, -112, 4], [82, 1385, -70, 58, 1385, -93, 8], [73, 1362, -62, 56, 1360, -78, 6], [68, 1347, -61, 57, 1346, -71, 4], [66.5, 1336, -65, 60.5, 1336, -70.5, 2.5]], [71, 1325, -77]);
		M([[68, 1440, -108, 34, 1440, -124, 4], [62, 1385, -92, 36, 1385, -112, 8], [56, 1362, -82, 36, 1364, -99, 6], [51, 1347, -83, 38, 1350, -93, 4], [49, 1339, -88, 42, 1341, -92.5, 2.5]], [46, 1331, -98]);
	});
	// 뒤 가운데
	tuft([[42, 1440, -121, 8, 1440, -128, 4], [40, 1385, -110, 8, 1385, -120, 7], [35, 1360, -99, 9, 1360, -106, 5], [27, 1342, -95, 9, 1342, -100, 4], [20, 1330, -95, 12.5, 1329, -97, 2.5]], [25, 1319, -100]);
	tuft([[12, 1440, -128, -14, 1440, -128, 4], [9, 1385, -121, -12, 1385, -120, 6], [7, 1360, -107, -10, 1360, -106, 5], [2, 1342, -102, -9, 1342, -100, 4], [-4, 1330, -99, -11, 1328, -98, 2.5]], [-19, 1316, -101]);
	tuft([[-10, 1440, -128, -42, 1440, -121, 4], [-12, 1385, -120, -39, 1385, -110, 7], [-12, 1358, -106, -34, 1358, -99, 5], [-12, 1340, -99, -25, 1340, -96, 3.5]], [-21, 1321, -97]);
	// 겉으로 한 겹 말려 나온 끝
	tuft([[64, 1440, -114, 30, 1440, -128, 4], [62, 1410, -120, 32, 1410, -133, 7], [56, 1384, -114, 34, 1384, -122, 7], [51, 1368, -106, 38, 1370, -111, 4]], [50, 1356, -121], { up: 6 });
	tuft([[-30, 1440, -128, -68, 1440, -113, 4], [-33, 1410, -133, -66, 1410, -119, 7], [-36, 1384, -121, -60, 1384, -112, 7], [-41, 1370, -110, -54, 1368, -105, 4]], [-54, 1355, -120], { up: 6 });

	// ── 겉잎: 가마에서 뒤로 넘어가는 넓은 가닥. 가운데 잎이 맨 위. 층 사이는 가닥 두께보다 넓게 벌린다 ─────────
	const leaf = (p, w, o) => put(p, w, { h: 2.4, soft: 0.8, root: 0.12, flat: 2.4, keel: 9, ...o });
	both((m) => {
		leaf(m([W0(12, -5), T(40, 20, -5), L(-28, 1590, -5), L(-56, 1545, -5), L(-72, 1490, -2), L(-84, 1442, 3), P(119, 1406, -84), P(113, 1383, -66)]), [[0, 5], [0.22, 17], [0.5, 25], [0.74, 22], [0.9, 12], [1, 0]]);
		leaf(m([W0(9, -2), T(30, 8, -2), T(54, -44, -2), B(86, 1545, -2), B(101, 1490, -2), B(107, 1440, 0), P(100, 1402, -93), P(82, 1380, -96)]), [[0, 5], [0.22, 17], [0.5, 26], [0.74, 23], [0.9, 12], [1, 0]]);
		leaf(m([W0(6, 1), T(18, 0, 1), T(36, -58, 1), B(56, 1540, 1), B(65, 1485, 1), B(69, 1438, 2), P(63, 1404, -128), P(46, 1383, -126)]), [[0, 5], [0.25, 15], [0.55, 26], [0.76, 22], [0.91, 12], [1, 0]]);
	});
	leaf([W0(0, 3), T(1, 0, 4), T(0, -60, 4), B(-2, 1540, 4), B(-3, 1490, 4), B(-1, 1450, 4), B(1, 1406, 3)], [[0, 4], [0.22, 13], [0.42, 30], [0.62, 43], [0.8, 32], [0.92, 13], [1, 0]], { q: 6 });

	// ── 옆: 바깥으로 뻗치는 가닥 ─────────
	leaf([W0(16, -2), T(48, 40, -2), L(6, 1574, -2), L(-18, 1530, -2), L(-38, 1486, 1), P(145, 1454, -56), P(171, 1430, -66)], [[0, 4], [0.25, 15], [0.55, 20], [0.76, 14], [0.9, 6], [1, 0]], { h: 6.5, flat: 0.9 });
	leaf([W0(18, 1), T(52, 48, 1), L(16, 1580, 1), L(-4, 1545, 1), L(-20, 1514, 4), P(137, 1501, -38), P(158, 1491, -56)], [[0, 4], [0.25, 14], [0.55, 18], [0.78, 12], [0.91, 5], [1, 0]], { h: 5.5, flat: 0.9 });
	leaf([W0(19, 4), T(52, 56, 4), L(26, 1576, 4), L(10, 1540, 3), P(126, 1504, -6), P(128, 1476, -20), P(135, 1458, -39)], [[0, 4], [0.25, 13], [0.6, 17], [0.8, 11], [0.92, 4.5], [1, 0]]);
	leaf([L(-38, 1540, -10), L(-54, 1475, 1), P(142, 1430, -60), P(147, 1400, -60), P(145, 1380, -58), P(135, 1366, -56)], [[0, 1], [0.4, 12], [0.7, 8.5], [0.88, 5], [1, 0]], { h: 6, flat: 1, up: -0.03 });

	leaf(X([W0(16, -2), T(48, 40, -2), L(6, 1574, -2), L(-14, 1522, -2), L(-28, 1472, 2), P(144, 1442, -44), P(170, 1423, -52)]), [[0, 4], [0.25, 15], [0.55, 20], [0.78, 13], [0.91, 5.5], [1, 0]], { h: 6.5, flat: 0.9 });
	leaf(X([L(-10, 1570, 1), L(-28, 1528, 3), P(138, 1494, -36), P(143, 1468, -34), P(139, 1444, -28)]), [[0, 4], [0.4, 9], [0.75, 6], [1, 0]], { h: 4.5, flat: 1, up: -0.03 });
	leaf(X([W0(18, 2), T(50, 50, 2), L(20, 1586, 2), L(-6, 1566, 4), P(125, 1549, -30), P(152, 1538, -42)]), [[0, 4], [0.3, 15], [0.62, 15], [0.82, 8], [1, 0]], { h: 5.5, flat: 0.9 });
	leaf(X([L(-38, 1540, -10), L(-54, 1475, 1), P(141, 1428, -60), P(147, 1398, -60), P(145, 1379, -58), P(135, 1365, -56)]), [[0, 1], [0.4, 12], [0.7, 8.5], [0.88, 5], [1, 0]], { h: 6, flat: 1, up: -0.03 });

	// 옆머리 바로 뒤를 받치는 가닥 — 옆머리와 겉잎 사이를 메운다
	both((m) => leaf(m([W0(15, -3), F(56, 1584, -6), P(84, 1562, 60), P(99, 1527, 38), P(110, 1488, 16), P(110, 1452, 12), P(100, 1416, 14)]), [[0, 4], [0.1, 13], [0.25, 21], [0.45, 27], [0.74, 24], [0.9, 12], [1, 0]]));

	// ── 앞머리 ─────────
	const bang = (p, w, o) => put(p, w, { h: 3, soft: 0.7, root: 0.2, fringe: true, flat: 1.6, ...o });
	// 바깥쪽 큰 가닥: 바깥 가장자리는 옆머리 밑으로 들어간다
	bang([G(-12, 1590, -5), G(-43, 1568, -5), G(-63, 1530, -4), G(-71, 1498, -2), G(-76, 1470, 0), G(-79, 1448, 2)], [[0, 4], [0.3, 18], [0.6, 20], [0.8, 14], [1, 0]]);
	bang([G(12, 1590, -5), G(43, 1568, -5), G(63, 1530, -4), G(71, 1498, -2), G(76, 1470, 0), G(79, 1448, 2)], [[0, 4], [0.3, 18], [0.6, 20], [0.8, 14], [1, 0]]);
	bang([G(-9, 1592, 0), G(-32, 1568, 0), G(-46, 1532, 1), G(-53, 1500, 2), G(-56, 1477, 2), G(-57, 1454, 3)], [[0, 4], [0.3, 13], [0.56, 13], [0.8, 7.5], [1, 0]]);
	bang([G(9, 1592, 0), G(30, 1568, 0), G(41, 1532, 1), G(48, 1501, 2), G(54, 1478, 2), G(63, 1455, 3)], [[0, 4], [0.3, 12], [0.56, 12], [0.8, 7.5], [1, 0]]);
	bang([G(-7, 1592, -2), G(-19, 1562, -2), G(-26, 1515, -2), G(-24, 1482, -4), G(-18, 1458, -10), P(-9, 1437, 116)], [[0, 4], [0.35, 16], [0.62, 19], [0.84, 9], [1, 0]]);
	bang([G(6, 1592, -2), G(17, 1562, -2), G(23, 1518, -2), G(22, 1488, -4), P(14, 1453, 122)], [[0, 4], [0.4, 17], [0.68, 15], [1, 0]]);
	bang([G(-1, 1594, 4), G(-3, 1570, 4), G(-4, 1535, 4), G(-4, 1500, 3), G(-1, 1470, -1), P(7, 1449, 126), P(19, 1433, 114)], [[0, 4], [0.2, 17], [0.42, 28], [0.62, 26], [0.8, 15], [0.92, 6.5], [1, 0]], { h: 5, q: 6, flat: 2.6 });
	bang([G(-9, 1592, 8), G(-16, 1560, 11), G(-13, 1528, 12.5), G(-1, 1504, 13), G(21, 1487, 13)], [[0, 1.5], [0.35, 4.6], [0.7, 4], [1, 0]], { h: 2.6, root: 0.6 });

	// ── 얼굴을 감싸는 옆머리: 앞 가장자리는 눈꼬리 바로 뒤, 끝은 볼을 덮는다 ─────────
	both((m, s) => {
		put(m([P(92, 1462, 34), P(89, 1437, 40), P(78, 1420, 54), P(62, 1408, 72)]), [[0, 9], [0.4, 11], [0.75, 6.5], [1, 0]], { h: 4, wrap: 0.2, bare: s });
		put(
			m([W0(13, 6), F(36, 1590, 7), P(68, 1562, 86), P(84, 1527, 58), P(93, 1492, 38), P(95, 1456, 30), P(90, 1428, 36), P(76, 1408, 54), P(55, 1394, 76)]),
			[[0, 3], [0.14, 14], [0.3, 25], [0.5, 29], [0.68, 27], [0.82, 17], [0.92, 8], [1, 0]],
			{ h: 6, wrap: 0.45, q: 6, root: 0.3, keel: 11 },
		);
	});

	// 가르마 양옆, 앞머리가 솟는 자리의 먹선
	const below = landing(out.slice());
	both((m) => out.push(stroke(m([F(11.5, 1588), F(20, 1592.5), F(31, 1588.5), F(41, 1579), F(49, 1568)]).map((p) => mul(p, 1000)), 2.1, below, { peak: 0.3, pull: 80, dir: (p) => hairOut(m3(p)), weigh: (p) => wHair(m3(p), 0) })));
	out.push(whorl(), ahoge());
	tuckLines(out);
	return out;
}

/**
 * 다른 가닥에 얇게 덮인 자리의 외곽선을 지운다. 그대로 두면 덮은 가닥을 살짝 뚫고 나와 점선처럼 보인다.
 * 둘레까지 모두 덮인 정점만 지우므로, 덮개 밖으로 나오는 선은 끊기지 않는다.
 * keep(파트, 자리 m)가 참인 정점은 건드리지 않는다: 머리의 윤곽을 이루는 돔은 드문드문 지우면 선에 턱이 진다.
 */
export function tuckLines(parts, keep = null) {
	const NEAR = 0.0002;
	const FAR = 0.0045;
	const CELL = 0.008; // 삼각형을 나눠 담는 칸(m). 정점마다 가까운 칸만 뒤진다
	const bound = (ps) => [0, 1, 2].flatMap((c) => [Math.min(...ps.map((p) => p[c])), Math.max(...ps.map((p) => p[c]))]);
	const meet = (a, b) => a[0] <= b[1] && a[1] >= b[0] && a[2] <= b[3] && a[3] >= b[2] && a[4] <= b[5] && a[5] >= b[4];
	/** 상자가 걸친 칸을 차례로 fn에 넘긴다. fn이 참이면 멈춘다 */
	const cells = (box, fn) => {
		const [x0, x1, y0, y1, z0, z1] = box.map((v) => Math.floor(v / CELL) + 512);
		for (let x = x0; x <= x1; x++) for (let y = y0; y <= y1; y++) for (let z = z0; z <= z1; z++) if (fn(x * 2 ** 20 + y * 2 ** 10 + z)) return true;
		return false;
	};
	const grid = new Map();
	parts.forEach(({ P, I }, j) => {
		for (let t = 0; t < I.length; t += 3) {
			const q = [P[I[t]], P[I[t + 1]], P[I[t + 2]]];
			const tri = { j, q, box: bound(q) };
			cells(tri.box, (c) => {
				if (grid.has(c)) grid.get(c).push(tri);
				else grid.set(c, [tri]);
			});
		}
	});
	const hit = (p, dir, [a, b, c]) => {
		const [e1, e2, s] = [sub(b, a), sub(c, a), sub(p, a)];
		const h = cross(dir, e2);
		const det = dot(e1, h);
		if (Math.abs(det) < 1e-14) return false;
		const u = dot(s, h) / det;
		const q = cross(s, e1);
		const v = dot(dir, q) / det;
		const t = dot(e2, q) / det;
		return u >= 0 && v >= 0 && u + v <= 1 && t >= NEAR && t <= FAR;
	};
	const hidden = parts.map((part, k) => {
		const seat = new Map(); // 앞뒤 면이 나눠 가진 같은 자리의 정점을 하나로 본다
		const id = part.P.map((p) => {
			const key = p.map((v) => Math.round(v * 1e6)).join();
			if (!seat.has(key)) seat.set(key, seat.size);
			return seat.get(key);
		});
		const cover = [];
		part.P.forEach((p, i) => {
			if (cover[id[i]] !== undefined || part.L[i] < 0.02) return;
			const dir = hairOut(p);
			const box = bound([p, mad(p, dir, FAR)]);
			cover[id[i]] = cells(box, (c) => grid.get(c)?.some((t) => t.j !== k && meet(box, t.box) && hit(p, dir, t.q)));
		});
		const open = new Set();
		for (let t = 0; t < part.I.length; t += 3) {
			const tri = [0, 1, 2].map((c) => id[part.I[t + c]]);
			if (tri.some((v) => cover[v] === false)) tri.forEach((v) => open.add(v));
		}
		return part.P.map((_, i) => cover[id[i]] && !open.has(id[i]));
	});
	parts.forEach((part, k) => hidden[k].forEach((h, i) => h && !keep?.(part, part.P[i]) && (part.L[i] = 0)));
}

/** 가마: 가닥 뿌리들이 한 점에 모이며 생기는 자잘한 선을 부드럽게 덮는다. */
function whorl() {
	const part = new Part('HairWhorl', { shade: HAIR_SHADE, ink: HAIR_INK, line: 0 });
	part.grid(40, 9, (u, vv) => {
		const a = u * Math.PI * 2;
		const v = Math.max(0, (vv * 9 - 1) / 8);
		const r = 21 * (1 - v) + (vv ? 0 : 1.5);
		const lifted = vv ? lerp(1.5, 8.5, Math.sqrt(1 - (1 - v) ** 2)) : -7; // 맨 아랫줄은 속머리까지 내려 틈을 막는다
		const p = T(Math.sin(a) * r, 63 + Math.cos(a) * r * 0.9, lifted);
		return { p, uv: uv('hair', 0.62 + 0.06 * Math.sin(a), hairV(1.6 + 0.004 * v)), w: wHair(p, 0) };
	});
	part.normals();
	part.N = part.P.map(hairOut);
	return part;
}

function ahoge() {
	const path = [P(1, 1586, 60), P(-12, 1606, 70), P(-22, 1636, 79), P(-14, 1655, 70), P(4, 1666, 55), P(22, 1665, 40), P(37, 1654, 26)];
	const part = lock(path, [[0, 1.6], [0.2, 6.8], [0.36, 8.6], [0.52, 7], [0.7, 4.6], [0.86, 2.6], [1, 0]], { h: 3.4, wrap: 0, soft: 0.2, flat: 1, face: () => [0.35, 0.15, 1], sway: 0, twin: true });
	part.W = part.P.map((p) => {
		const k = smooth(1.603, 1.63, p[1]);
		return k <= 0 ? [['Head', 1]] : k >= 1 ? [['Hair_Ahoge', 1]] : [['Head', 1 - k], ['Hair_Ahoge', k]];
	});
	return part;
}

// ── 올림머리(초상화의 오른쪽 번) — 켜고 끌 수 있는 별도 메쉬 ─────────
const BUN = P(99, 1592, -50); // 뭉치 가운데
const BUN_R = 0.042;
const TIE = P(84, 1588.5, -24); // 끈 가운데
const TIE_D = norm([0.604, 0.772, -0.2]); // 끈이 바라보는 쪽
export function buildBun() {
	seed = 4001;
	const out = [];
	const local = (x, y, z) => add(BUN, [x / 1000, y / 1000, z / 1000]);
	/** 초상화에서 잰 자리(가운데에서 오른쪽으로 x, 위로 y mm)를 뭉치 겉면으로. side −1이면 뒷면 */
	const on = (side, off) => ([x, y, back]) => {
		const k = Math.min(1, Math.hypot(x, y) / 1000 / BUN_R);
		const z = (back ? -1 : side) * Math.sqrt(1 - k * k) * 0.92 * BUN_R;
		const p = [x / 1000, y / 1000, z];
		return add(BUN, mad(p, norm(p), off / 1000));
	};
	const face = (_, c) => sub(c, BUN);
	const strand = (path, w, o) => out.push(lock(path, w, { h: 6, wrap: 0, soft: 0.12, up: -0.085, face, flat: 0.2, ...o }));
	const ball = (name, c, r, nu, nv) => {
		const part = new Part(name, { shade: HAIR_SHADE, ink: HAIR_INK });
		part.grid(nu, nv, (u, v) => {
			const [a, b] = [u * Math.PI * 2, Math.PI * (v - 0.5)];
			return { p: add(c, [Math.sin(a) * Math.cos(b) * r[0], Math.sin(b) * r[1], Math.cos(a) * Math.cos(b) * r[2]]), uv: swatch('hair'), bias: LIT };
		});
		out.push(part.normals());
	};
	ball('BunCore', BUN, [BUN_R - 0.002, BUN_R - 0.002, BUN_R * 0.9], 36, 18);
	const fat = (w) => [[0, w * 0.55], [0.25, w * 0.92], [0.55, w], [0.8, w * 0.72], [1, 0]];
	// 끝은 이웃 가닥 밑으로 밀어 넣는다
	const tuck = (i, n) => (i === n - 1 ? 5 : 0);
	// 테두리: 끈에서 위로 넘어가 바깥쪽을 감아 내려오는 굵은 가닥. rows = [[각도(오른쪽 0°, 위 90°), 앞뒤 z mm], ...]
	const coil = (off, w, rows) => strand(rows.map(([a, z], i) => {
		const s = Math.sqrt(1 - (z / 920 / BUN_R) ** 2) * BUN_R;
		const p = [Math.cos(deg(a)) * s, Math.sin(deg(a)) * s, z / 1000];
		return add(BUN, mad(p, norm(p), (off - (i ? tuck(i, rows.length) : 6)) / 1000));
	}), [[0, 0.5], [0.12, w * 0.7], [0.3, w * 0.95], [0.6, w], [0.85, w * 0.7], [1, 0]], { h: 7 });
	coil(-2, 9, [[158, 2], [115, 8], [70, 11], [30, 11], [-10, 9], [-50, 7], [-95, 8], [-130, 12]]);
	coil(1.6, 8.5, [[172, -14], [125, -7], [78, -2], [30, -2], [-15, -5], [-60, -8], [-105, -7], [-145, -2]]);
	coil(-0.6, 10, [[190, -22], [142, -22], [95, -18], [50, -17], [5, -19], [-40, -22], [-85, -22], [-130, -18]]);
	// 앞: 끈에서 부챗살처럼 나와 위로 넘어가는 다발들, 가운데 뭉치를 감아 도는 가닥
	const lay = (off, pts, w) => strand(pts.map((q, i) => on(1, off - tuck(i, pts.length) * 2)(q)), fat(w));
	lay(0.6, [[-24, 5], [-33, 14], [-37, 24], [-31, 32], [-18, 34, 1], [-4, 28, 1]], 7.5);
	lay(1.8, [[-21, 6], [-22, 22], [-15, 34], [-2, 40], [10, 34, 1], [18, 22, 1]], 8);
	lay(3, [[-16, 5], [-11, 23], [2, 32], [17, 31], [28, 21], [36, 7]], 8.5);
	lay(2, [[20, 26], [33, 15], [38, 0], [32, -12], [18, -20], [5, -22]], 8);
	lay(1.4, [[40, 2], [39, -16], [29, -29], [16, -31], [5, -25]], 8.5);
	lay(-0.6, [[43, -14], [36, -34], [21, -40], [8, -32]], 7);
	ball('BunHeart', on(1, -8)([9, 4]), [0.0175, 0.0165, 0.015], 28, 14);
	strand([[-13, 4], [-6, 18], [8, 25.5], [22, 22], [28, 10], [25, -5], [14, -16], [4, -20]].map(on(1, 3)), [[0, 3], [0.3, 4.6], [0.7, 4.4], [1, 0]], { h: 5 });
	strand([[-4, 6], [4, 14], [14, 15], [21, 8]].map(on(1, 6)), [[0, 0.6], [0.4, 2.6], [1, 0]], { h: 3 });
	// 뒤: 가운데로 말려 들어가는 가닥
	const rear = (off, pts, w) => strand(pts.map((q, i) => on(-1, off - tuck(i, pts.length))(q)), fat(w));
	rear(1.2, [[-30, -4], [-27, 14], [-13, 27], [6, 29], [23, 20], [29, 4], [22, -12]], 8.5);
	rear(2, [[-24, -14], [-19, 4], [-7, 15], [8, 14], [17, 3], [13, -10], [0, -14]], 8);
	rear(1.4, [[30, 6], [27, -13], [13, -26], [-5, -26], [-17, -16], [-14, -3]], 8);

	// 머리에서 끈까지 모아 올린 부분과 검은 끈
	const X1 = norm(cross(TIE_D, [0, 0, 1]));
	const Z1 = cross(X1, TIE_D);
	const ring = (along, r, a) => add(mad(TIE, TIE_D, along), add(mul(X1, Math.cos(a) * r), mul(Z1, Math.sin(a) * r)));
	const stem = new Part('BunStem', { shade: HAIR_SHADE, ink: HAIR_INK, line: 0.6 });
	stem.grid(36, 7, (u, v) => {
		const p = ring(lerp(-0.026, 0.003, v), lerp(0.036, 0.0175, Math.pow(v, 0.7)), -u * Math.PI * 2);
		return { p, uv: uv('hair', u, hairV(1.47 + 0.08 * v)), line: v * 0.8, bias: LIT };
	});
	out.push(stem.normals());
	const tie = new Part('BunTie', { shade: [0.7, 0.66, 0.7], ink: INK.dark });
	tie.grid(40, 10, (u, v) => {
		const b = v * Math.PI * 2;
		return { p: ring(-0.0042 * Math.sin(b), 0.0192 + 0.0034 * Math.cos(b), u * Math.PI * 2), uv: swatch('tie') };
	});
	out.push(tie.normals());

	// 삐져나온 잔머리
	const wisp = (pts, w) => strand(pts.map((q) => local(...q)), w, { h: 2.6, soft: 0.1 });
	wisp([[-27, 6, 30], [-29, 25, 26], [-23, 43, 18], [-9, 56, 12]], [[0, 2], [0.3, 4], [0.6, 3.4], [1, 0]]);
	wisp([[-42, 8, 30], [-49, 20, 30], [-53, 33, 28]], [[0, 2.4], [0.4, 2.4], [1, 0]]);
	wisp([[39, 2, 14], [47, -17, 14], [45, -31, 12], [36, -39, 10]], [[0, 1], [0.4, 1.9], [0.7, 1.6], [1, 0]]);
	wisp([[2, -36, 16], [17, -44, 14], [31, -55, 10], [45, -57, 6], [57, -52, 2]], [[0, 3], [0.3, 5], [0.6, 3.6], [1, 0]]);
	wisp([[4, -42, 22], [20, -51, 22], [34, -65, 18], [43, -79, 14], [47, -96, 12]], [[0, 3], [0.3, 5.4], [0.65, 3.6], [1, 0]]);
	for (const p of out) p.W = p.P.map((q) => {
		const k = smooth(-0.012, 0.016, dot(sub(q, TIE), TIE_D));
		return k <= 0 ? [['Head', 1]] : k >= 1 ? [['Hair_Bun', 1]] : [['Head', 1 - k], ['Hair_Bun', k]];
	});
	return out;
}
