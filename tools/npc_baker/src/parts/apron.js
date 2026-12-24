// 앞치마: 가슴판·주머니·허리띠·치마판·목끈·뒤 리본, 그리고 주머니 속 소품
import { Part } from '../mesh.js';
import { INK, swatch, uv } from '../atlas.js';
import { add, clamp, cross, curve, deg, dot, gauss, lerp, mad, mix, mul, norm, smooth, spline, sub, TAU } from '../util.js';
import { blend, wSkirt, wTorso } from '../rig.js';
import { wave } from './body.js';
import { skirt, surfAt, torso } from './shapes.js';

const LINEN_SHADE = [0.875, 0.83, 0.8];
const LINEN_INK = INK.linen;
const D = Math.PI / 180;
const linen = (name, o = {}) => new Part(name, { shade: LINEN_SHADE, ink: LINEN_INK, ...o });

// ── 가슴판 ──────────────────────────────────────────────
const BIB_TOP = 1.2135;
const BIB_LOW = 1.0;
// 옆선: 높이 → 방위각(도)
const BIB_EDGE = curve([[1.0, 75.5], [1.015, 75.5], [1.03, 73], [1.045, 68], [1.06, 62.5], [1.08, 59], [1.1, 57.5], [1.12, 56.4], [1.14, 55], [1.16, 53.8], [1.19, 52.8], [1.2135, 51.5]]);
/** 가슴판이 몸에서 떠 있는 정도 — 허리띠 위에서 살짝 부풀어 얹힌다. */
const bibOff = (a, y) => {
	const side = smooth(38 * D, 74 * D, Math.abs(a));
	const puff = 0.0135 * gauss(y - 1.0245, 0.0135) * (1 - side) + 0.0012 * Math.sin(a * 9 + 0.6) * gauss(y - 1.035, 0.02);
	return 0.0058 - 0.0036 * side - 0.0012 * smooth(68 * D, 76 * D, Math.abs(a)) + puff - 0.003 * smooth(1.012, 1.0, y) * (1 - 0.5 * side);
};
const bibPoint = (a, y, extra = 0) => torso(a, y, bibOff(a, y) + extra);
/** 정면 그림의 (x, y)로 가슴판 위 점 찾기. */
const bibAt = (x, y, extra = 0) => surfAt(bibPoint, x, y, extra);

function bib() {
	const part = linen('Bib');
	const nu = 26;
	const nv = 20;
	const ys = (v) => lerp(BIB_LOW, BIB_TOP, v);
	const pt = (u, v, extra = 0) => {
		const y = ys(v);
		return bibPoint((u * 2 - 1) * BIB_EDGE(y) * D, y - 0.0016 * gauss(u - 0.5, 0.3) * smooth(0.9, 1, v), extra);
	};
	const place = (u, v) => [u, (1.225 - pt(u, v)[1]) / 0.24];
	part.stitch = place; // 박음질 선을 긋기 위한 (판 안의 u, v) → 칸 좌표
	part.grid(nu, nv, (u, v) => {
		const p = pt(u, v);
		return { p, uv: uv('bib', ...place(u, v)), w: wTorso(p) };
	});
	rim(part, nu, nv, pt, 0.0036, swatch('apron'), wTorso, { bottom: false });
	return part.normals(50);
}
/** 천의 가장자리에 두께를 준다(안쪽으로 접어 넣는 띠). */
function rim(part, nu, nv, pt, th, tex, weight, sides = {}) {
	const strip = (n, f, flip) =>
		part.grid(
			n,
			1,
			(u, v) => {
				const [a, b] = f(u);
				const p = pt(a, b, v === 0 ? 0 : -th);
				return { p, uv: tex, w: weight(p), line: v === 0 ? 1 : 0 };
			},
			{ flip },
		);
	if (sides.top !== false) strip(nu, (u) => [u, 1], false);
	if (sides.bottom !== false) strip(nu, (u) => [u, 0], true);
	if (sides.left !== false) strip(nv, (u) => [0, u], false);
	if (sides.right !== false) strip(nv, (u) => [1, u], true);
}

// ── 허리띠 ──────────────────────────────────────────────
function waist() {
	const part = linen('Waistband');
	const rows = [[1.0085, 0.0035, 0], [1.0085, 0.0085, 0.02], [1.0, 0.0098, 0.27], [0.985, 0.0095, 0.7], [0.976, 0.0085, 0.96], [0.975, 0.002, 1]];
	part.grid(40, rows.length - 1, (u, v, i, j) => {
		const [y, off, q] = rows[rows.length - 1 - j];
		const a = (u - 0.5) * TAU;
		const sag = -0.002 * Math.cos(a) - 0.0105 * smooth(-0.55, -1, Math.cos(a));
		const p = torso(a, y, off);
		p[1] += sag;
		return { p, uv: uv('cloth', wave(u * 4), 0.02 + 0.2 * q), w: wSkirt(p) };
	});
	return part.normals(60);
}

// ── 치마판 ──────────────────────────────────────────────
const AP_TOP = 0.982;
const AP_LOW = 0.628;
const AP_EDGE = curve([[0.62, 65.5], [0.65, 66], [0.7, 67], [0.76, 69], [0.83, 72], [0.89, 76], [0.93, 80], [0.96, 85], [0.985, 92]]);
/** 앞치마에 완전히 덮이는 치마 부분(외곽선을 그리지 않는다). */
export const underApron = (a, y) => Math.abs(a) < (AP_EDGE(Math.max(y, 0.62)) - 4) * D && y > 0.642 && y < 0.985;
const apronV = (y) => (0.99 - y) / 0.37;
const apronOff = (a, y) => {
	const k = smooth(0.95, 0.66, y);
	return 0.0066 + 0.0022 * k * Math.sin(a * 5.2 + 0.5) + 0.0014 * k * Math.sin(a * 9.1 + 1.9) + 0.0014 * k;
};
const apronPoint = (a, y, extra = 0) => skirt(a, y, apronOff(a, y) + extra);

function apronSkirt() {
	const part = linen('ApronSkirt');
	const nu = 30;
	const nv = 16;
	const pt = (u, v, extra = 0) => {
		const y0 = lerp(AP_LOW, AP_TOP, v);
		const e = AP_EDGE(y0) * D;
		const a = (u * 2 - 1) * e;
		// 밑단은 가운데가 살짝 처진다
		const y = y0 + (1 - v) * 0.014 * Math.pow(Math.abs(u * 2 - 1), 2);
		return apronPoint(a, y, extra);
	};
	const place = (u, v) => [u, apronV(pt(u, v)[1])];
	part.stitch = place;
	part.grid(nu, nv, (u, v) => {
		const p = pt(u, v);
		return { p, uv: uv('apron', ...place(u, v)), w: wSkirt(p) };
	});
	rim(part, nu, nv, pt, 0.0045, swatch('apronIn'), wSkirt, { top: false });
	// 안감
	part.grid(
		nu,
		4,
		(u, v) => {
			const p = pt(u, v * 0.5, -0.0042);
			return { p, uv: swatch('apronIn'), w: wSkirt(p), line: 0, bias: 0.3 };
		},
		{ flip: true },
	);
	return part.normals(50);
}

// ── 띠(목끈·리본) ───────────────────────────────────────
/**
 * 가운데 선을 따라가는 납작한 띠.
 * normal(t, p) 바깥 방향, width(t) 반폭(m), th 두께, inside 뒷면에만 쓸 색 칸
 */
function ribbon(part, path, normal, width, th, tex, weight, { n = 16, ts = null, caps = true, cut = 0, bulge = 0, bias = 0, inside = null } = {}) {
	if (ts) n = ts.length - 1;
	const s = spline(path);
	const rows = [];
	for (let j = 0; j <= n; j++) {
		const t = ts ? ts[j] : j / n;
		const c = s.at(t);
		const T = s.tangent(t);
		let N = normal(t, c);
		N = norm(mad(N, T, -dot(N, T)));
		const Bn = cross(T, N);
		const w = width(t);
		const k = t === 1 ? cut : 0;
		const put = ([q, h], color = null) => {
			const p = add(add(c, mul(Bn, q * w)), add(mul(N, h * (th / 2) + bulge * (1 - q * q)), mul(T, k * q)));
			return part.v(p, color || tex(q * 0.5 + 0.5, t), { w: weight(p, t), line: 1, bias });
		};
		const [a, b, d, e, f, g] = [[-1, 1], [0, 1], [1, 1], [1, -1], [0, -1], [-1, -1]];
		rows.push([[a, b, d].map((q) => put(q)), [d, e].map((q) => put(q)), [e, f, g].map((q) => put(q, inside)), [g, a].map((q) => put(q))]);
		if (caps && (j === 0 || j === n)) {
			const m = [g, f, b, a, f, e, d, b].map((q) => put(q));
			const o = j ? [3, 2, 1, 0, 7, 6, 5, 4] : [0, 1, 2, 3, 4, 5, 6, 7];
			for (const i of [0, 4]) part.quad(...[0, 1, 2, 3].map((x) => m[o[i + x]]));
		}
	}
	for (let j = 0; j < n; j++)
		rows[j].forEach((strip, k) => {
			const next = rows[j + 1][k];
			for (let i = 0; i < strip.length - 1; i++) part.quad(strip[i], strip[i + 1], next[i + 1], next[i]);
		});
}

const clothTex = (u, t) => uv('cloth', 0.04 + 0.4 * u, 0.3 + 0.66 * t);

function straps() {
	const part = linen('NeckStrap');
	const P = (x, y, z) => [x / 1000, y / 1000, z / 1000];
	// 정면 시트에서 곧게 올라가는 끈: 가슴판 → 스웨터 → 옷깃 위 → 목 옆 → 목덜미
	const L = [
		surfAt(bibPoint, 0.0872, 1.191, 0.0034),
		surfAt(bibPoint, 0.0846, 1.2085, 0.0036),
		surfAt(torso, 0.0805, 1.228, 0.0074),
		surfAt(torso, 0.0752, 1.25, 0.0066),
		surfAt(torso, 0.0702, 1.268, 0.0086),
		surfAt(torso, 0.0652, 1.2845, 0.0082),
		P(59.8, 1301.4, 30),
		P(50.8, 1317.6, 3),
		P(38.4, 1328, -22),
		P(23.5, 1333.8, -40.5),
	];
	const path = [...L, P(0, 1334.5, -50.5), ...[...L].reverse().map((p) => [-p[0], p[1], p[2]])];
	const normal = (t, p) => {
		// 앞에서는 가슴 바깥, 어깨에서는 위, 목덜미에서는 뒤를 본다
		const up = smooth(1.24, 1.315, p[1]);
		const back = smooth(-0.012, -0.05, p[2]);
		const f = norm([p[0] * 6, 0.35, 0.8]);
		const lean = lerp(0.3, 0.93, smooth(1.302, 1.33, p[1])); // 어깨에서는 눕고 목 옆으로 갈수록 선다
		const s = norm([Math.sign(p[0] || 1) * lean * smooth(0, 0.03, Math.abs(p[0])), Math.sqrt(1 - lean * lean), 0.3]);
		const b = norm([p[0] * 9, 0.28, -1]);
		return norm(mix(mix(f, s, up), b, back));
	};
	const ends = [0, 0.004, 0.011, 0.022];
	const ts = [...ends, ...Array.from({ length: 41 }, (_, i) => 0.022 + ((i + 1) / 42) * 0.956), ...ends.map((t) => 1 - t).reverse()];
	const round = (t) => {
		const e = Math.min(t, 1 - t) / 0.02; // 끝 모서리를 둥글린다
		return 0.0108 * (e >= 1 ? 1 : 0.72 + 0.28 * Math.sqrt(1 - (1 - e) ** 2));
	};
	ribbon(part, path, normal, round, 0.0032, (u, t) => uv('cloth', 0.52 + 0.44 * u, 0.64 + 0.3 * Math.abs(t * 2 - 1)), (p) => blend(wTorso(p), [['Neck', 1]], 0.55 * smooth(1.3, 1.33, p[1])), { ts, bulge: 0.0006, bias: -0.22 });
	part.normals(50);
	// 단추(징)
	for (const s of [1, -1]) {
		const c = bibAt(0.0862 * s, 1.2035, 0.0072);
		const N = norm([0.5 * s, 0.2, 0.85]);
		const r = dome(c, N, 0.0068, 0.003, swatch('metal'));
		part.N && part.merge(r);
	}
	return part;
}

function dome(c, N, r, h, tex) {
	const part = new Part('dome', { shade: [0.72, 0.68, 0.7], ink: INK.prop });
	const X = norm(cross([0, 1, 0], N));
	const Y = cross(N, X);
	part.grid(12, 3, (u, v) => {
		const a = u * TAU;
		const k = 1 - v;
		const p = add(add(c, add(mul(X, Math.cos(a) * r * k), mul(Y, Math.sin(a) * r * k))), mul(N, h * (1 - k * k * k * k)));
		return { p, uv: v > 0.3 && v < 0.6 ? swatch('metalDark') : tex };
	});
	part.weigh(wTorso);
	return part.normals(50);
}

// ── 뒤 리본 ─────────────────────────────────────────────
function bow() {
	const part = linen('Bow');
	const P = (x, y, z) => [x / 1000, y / 1000, z / 1000];
	const w = (p) => {
		const k = smooth(-0.088, -0.108, p[2]);
		return blend(wSkirt(p), [['ApronBow', 1]], clamp(0.35 + 0.65 * k));
	};
	for (const s of [1, -1]) {
		const m = (p) => [p[0] * s, p[1], p[2]];
		// 고리: 매듭에서 바깥 아래로 처졌다가 안쪽으로 되돌아온다. 안쪽 면은 그늘진 색
		const loop = [P(7, 981, -103), P(28, 967, -118), P(50, 943, -128), P(66, 917, -127), P(74, 899, -119), P(70, 893, -110), P(54, 906, -107), P(32, 934, -104), P(8, 972, -97)].map(m);
		ribbon(
			part,
			s > 0 ? loop : loop.slice().reverse(),
			(t) => {
				const q = s > 0 ? t : 1 - t;
				const turn = smooth(0.4, 0.62, q) * Math.PI;
				return norm([Math.sin(turn) * 0.62 * s + 0.16 * s * Math.cos(turn), Math.sin(turn) * -0.78 + Math.cos(turn) * 0.34, -Math.cos(turn)]);
			},
			(t) => {
				const q = s > 0 ? t : 1 - t;
				return q < 0.5 ? lerp(0.0066, 0.0182, Math.pow(smooth(0, 0.46, q), 0.8)) : lerp(0.0062, 0.0182, Math.pow(smooth(1, 0.54, q), 0.9));
			},
			0.0026,
			(u, t) => clothTex(u, s > 0 ? t : 1 - t),
			w,
			{ n: 24, inside: swatch('apronIn') },
		);
		// 꼬리: 치마를 따라 내려오다 끝이 살짝 뜬다. 끝은 비스듬히 자른다
		const tail = [P(7, 972, -101), P(20, 941, -107), P(32, 900, -116), P(41, 850, -130), P(49, 803, -146), P(53, 770, -157)].map(m);
		ribbon(part, tail, (t) => [(0.1 + 0.4 * t) * s, 0.25 + 0.15 * t, -1], (t) => lerp(0.0052, 0.0128, smooth(0, 0.42, t)), 0.0024, clothTex, w, { n: 14, cut: -0.0092 * s });
	}
	// 매듭
	const N = 14;
	part.grid(N, 8, (u, v) => {
		const a = u * TAU;
		const e = (v - 0.5) * Math.PI;
		const sq = (c) => Math.sign(c) * Math.pow(Math.abs(c), 0.72);
		const p = P(sq(Math.cos(e)) * sq(Math.sin(a)) * (12.6 + 1.8 * Math.sin(e)), 978 + sq(Math.sin(e)) * 14.5, -104 + sq(Math.cos(e)) * sq(Math.cos(a)) * 9);
		// 가운데가 살짝 팬 매듭
		p[1] -= 0.0026 * smooth(0.4, 1, Math.sin(e)) * gauss(p[0], 0.0045);
		p[2] += 0.0016 * gauss(p[0], 0.0022) * (p[2] < -0.104 ? 1 : 0);
		return { p, uv: uv('cloth', 0.55 + 0.4 * u, 0.3 + 0.3 * v), w: w(p) };
	});
	return part.normals(55);
}

// ── 주머니와 소품 ───────────────────────────────────────
export const POCKET = { x0: -0.0745, x1: 0.0755, top: 1.143, low: 1.0485, r: 0.022, split: 0.0175 };
function pocket() {
	const part = linen('Pocket');
	const { x0, x1, top, low, r } = POCKET;
	const nu = 18;
	const nv = 12;
	const pt = (u, v, extra = 0) => {
		const y = lerp(low, top, v);
		// 아래 두 모서리를 둥글린다
		const k = clamp((low + r - y) / r);
		const inset = r * (1 - Math.sqrt(1 - k * k)) + 0.003 * (1 - v);
		const x = lerp(x0 + inset, x1 - inset, u);
		const off = 0.0038 + 0.0072 * smooth(0.25, 1, v) * Math.pow(Math.max(0, Math.sin(u * Math.PI)), 0.16) - 0.003 * gauss(x - POCKET.split, 0.005) * smooth(0, 0.6, v);
		return bibAt(x, y, off + extra);
	};
	part.grid(nu, nv, (u, v) => {
		const p = pt(u, v);
		return { p, uv: uv('pocket', (p[0] - x0) / (x1 - x0), (top - p[1]) / (top - low)), w: wTorso(p) };
	});
	rim(part, nu, nv, pt, 0.0045, swatch('linenEdge'), wTorso, {});
	return part.normals(50);
}

/** 정면 (x, y)를 원점으로 가슴판에 붙는 좌표틀. half = 가로로 닿는 반폭(판판한 물건이 굽은 가슴판을 뚫지 않게 현을 기준으로 놓는다) */
function frameAt(x, y, lift, half = 0.01) {
	const [a, b] = [bibAt(x - half, y, lift), bibAt(x + half, y, lift)];
	const o = half > 0.02 ? mix(a, b, 0.5) : bibAt(x, y, lift);
	const X = norm(sub(b, a));
	const Y0 = norm(sub(bibAt(x, y + 0.01, lift), bibAt(x, y - 0.01, lift)));
	const Z = norm(cross(X, Y0));
	const Y = cross(Z, X);
	return (a, b, c) => add(o, add(add(mul(X, a / 1000), mul(Y, b / 1000)), mul(Z, c / 1000)));
}

function box(part, F, x0, x1, y0, y1, z0, z1, faces) {
	const q = (a, b, c, d, tex) => {
		const id = [a, b, c, d].map((p, i) => part.v(F(...p), tex(i)));
		part.quad(...id);
	};
	const flat = (n) => () => swatch(n);
	const f = { front: flat('paper'), back: flat('paper'), side: flat('paper'), top: flat('paper'), ...faces };
	q([x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1], f.front);
	q([x1, y0, z0], [x0, y0, z0], [x0, y1, z0], [x1, y1, z0], f.back);
	q([x1, y0, z1], [x1, y0, z0], [x1, y1, z0], [x1, y1, z1], f.side);
	q([x0, y0, z0], [x0, y0, z1], [x0, y1, z1], [x0, y1, z0], f.side);
	q([x0, y1, z1], [x1, y1, z1], [x1, y1, z0], [x0, y1, z0], f.top);
}

function tube(part, pts, rad, tex, n = 6, caps = true, seg = 0) {
	const s = spline(pts);
	const m = seg || Math.max(4, pts.length * 3);
	const rows = [];
	let X = null;
	for (let j = 0; j <= m; j++) {
		const t = j / m;
		const T = s.tangent(t);
		X = norm(cross(X ? cross(T, X) : Math.abs(T[1]) > 0.8 ? [0, 0, 1] : [0, 1, 0], T));
		const Y = cross(T, X);
		const r = typeof rad === 'function' ? rad(t) : rad;
		const row = [];
		for (let i = 0; i < n; i++) {
			const a = (i / n) * TAU;
			row.push(part.v(add(s.at(t), add(mul(X, Math.cos(a) * r), mul(Y, Math.sin(a) * r))), typeof tex === 'function' ? tex(t) : tex));
		}
		rows.push(row);
	}
	for (let j = 0; j < m; j++) for (let i = 0; i < n; i++) part.quad(rows[j][i], rows[j][(i + 1) % n], rows[j + 1][(i + 1) % n], rows[j + 1][i]);
	if (caps)
		for (const [row, flip] of [[rows[0], true], [rows[m], false]])
			for (let i = 1; i < n - 1; i++) flip ? part.tri(row[0], row[i + 1], row[i]) : part.tri(row[0], row[i], row[i + 1]);
}

function props() {
	const out = [];
	// 스프링 수첩
	const note = new Part('Notepad', { shade: [0.84, 0.8, 0.84], ink: INK.prop });
	const N = frameAt(-0.0315, 1.143, 0.0036, 0.033);
	const tilt = deg(2.6);
	const F = (a, b, c) => N(a * Math.cos(tilt) - b * Math.sin(tilt), a * Math.sin(tilt) + b * Math.cos(tilt), c);
	const paper = (i) => uv('props', [0.02, 0.48, 0.48, 0.02][i], [0.82, 0.82, 0.52, 0.52][i]);
	box(note, F, -33, 32, -7, 22.5, -0.5, 2.4, { front: paper });
	box(note, F, -32, 35.5, -7, 21, -2.4, -0.5, { front: () => swatch('metal'), side: () => swatch('metal'), top: () => swatch('metal'), back: () => swatch('metal') });
	note.normals(30);
	const ring = new Part('Spiral', { shade: [0.7, 0.66, 0.68], ink: INK.prop, line: 0.35 });
	for (let i = 0; i < 7; i++) {
		const x = -28.5 + i * 9.4;
		const pts = Array.from({ length: 5 }, (_, k) => {
			const a = deg(-70 + k * 80);
			return F(x + 1.1 * Math.sin(a * 0.5), 21.4 + Math.sin(a) * 4.6, 0.6 + Math.cos(a) * 4);
		});
		tube(ring, pts, 0.0011, swatch('metalDark'), 4, false, 8);
	}
	ring.normals();
	out.push(note, ring);
	// 펜
	const pen = new Part('Pen', { shade: [0.7, 0.66, 0.68], ink: INK.dark, line: 0.7 });
	const G = frameAt(0.0318, 1.143, 0.0142);
	tube(pen, [G(-0.4, -26, -0.5), G(-0.2, -16, 0.2), G(0, 0, 0.6), G(0.2, 18, 0.2), G(0.3, 30, -0.6)], (t) => 0.0037 * Math.min(1, 0.35 + 5 * Math.min(t, 1 - t)), (t) => swatch(t < 0.18 ? 'metal' : t > 0.52 && t < 0.6 ? 'metal' : 'pen'), 8);
	tube(pen, [G(0, 24, 4), G(0, 14, 5.2), G(0, 3, 4.6)], 0.0011, swatch('metalDark'), 5);
	pen.normals(50);
	out.push(pen);
	// 반죽 도장(동그란 머리의 금속 도구)
	const tool = new Part('Tool', { shade: [0.72, 0.69, 0.72], ink: INK.prop, line: 0.8 });
	const H = frameAt(0.0545, 1.143, 0.0125);
	tube(tool, [bibAt(0.0472, 1.071, 0.0072), bibAt(0.0501, 1.099, 0.0094), bibAt(0.054, 1.135, 0.0142), H(4.6, 25, 0)], 0.0021, swatch('metal'), 6);
	const cen = H(8.6, 32.5, -2);
	const ax = norm(sub(H(8.6 + 1.7, 32.5 + 7, -2 + 5.2), cen));
	const ux = norm(cross(ax, [0, 0, 1]));
	const uz = cross(ux, ax);
	const prof = [[0, -4], [11, -3.4], [17, -0.8], [19, 1.2], [17.2, 2.6], [0, 2.2]];
	tool.grid(
		18,
		prof.length - 1,
		(u, v, i, j) => {
			const [r, h] = prof[prof.length - 1 - j];
			const a = u * TAU;
			const p = add(cen, add(add(mul(ux, (Math.cos(a) * r) / 1000), mul(uz, (Math.sin(a) * r) / 1000)), mul(ax, h / 1000)));
			return { p, uv: swatch(j <= 1 ? 'metal' : 'metalDark') };
		},
	);
	tool.normals(50);
	out.push(tool);
	// 크루아상 배지
	const cro = new Part('Croissant', { shade: [0.86, 0.7, 0.6], ink: INK.crust });
	const C = frameAt(0.0795, 1.2, 0.0105);
	const arc = Array.from({ length: 9 }, (_, i) => {
		const a = deg(196 - i * 25.5);
		return C(Math.cos(a) * 20.5 + 1, Math.sin(a) * 12.5 - 1 - (i / 8) * 9, 2 + 3.5 * Math.sin((i / 8) * Math.PI));
	});
	const cs = spline(arc);
	const M = 24;
	const K = 10;
	const rows = [];
	for (let j = 0; j <= M; j++) {
		const t = j / M;
		const T = cs.tangent(t);
		const Z = norm(sub(C(0, 0, 10), C(0, 0, 0)));
		const X = norm(cross(T, Z));
		const seg = (t * 6) % 1;
		const r = 0.0152 * Math.pow(Math.sin(clamp(0.05 + t * 0.9) * Math.PI), 0.6) * (0.88 + 0.18 * Math.sin(seg * Math.PI));
		const row = [];
		for (let i = 0; i <= K; i++) {
			const a = (i / K) * TAU;
			row.push(cro.v(add(cs.at(t), add(mul(X, Math.cos(a) * r * 1.12), mul(Z, Math.sin(a) * r * 0.72))), uv('props', 0.55 + 0.42 * ((i / K) * 1), 0.02 + 0.44 * t)));
		}
		rows.push(row);
	}
	for (let j = 0; j < M; j++) for (let i = 0; i < K; i++) cro.quad(rows[j][i], rows[j + 1][i], rows[j + 1][i + 1], rows[j][i + 1]);
	cro.normals(70);
	out.push(cro);
	out.forEach((p) => p.weigh(wTorso));
	return out;
}

export function buildApron() {
	return [bib(), waist(), apronSkirt(), straps(), bow(), pocket(), ...props()];
}
