// 앞치마: 가슴판·주머니·허리띠·치마판·목끈·뒤 리본, 그리고 주머니 속 소품
import { thin } from '../kit/thin.js';
import { Part } from '../mesh.js';
import { INK, swatch, uv } from '../atlas.js';
import { add, clamp, cross, curve, deg, dot, gauss, len, lerp, mad, mix, mul, norm, smooth, spline, sub, TAU, wave } from '../util.js';
import { blend, wNeck, wSkirt, wTorso } from '../rig.js';
import { around, neckNormal, skirt, surfAt, torso, torsoNormal } from './shapes.js';

export const LINEN_SHADE = [0.875, 0.83, 0.8];
const LINEN_INK = INK.linen;
const D = Math.PI / 180;
const linen = (name, o = {}) => new Part(name, { shade: LINEN_SHADE, ink: LINEN_INK, ...o });

// ── 가슴판 ──────────────────────────────────────────────
const BIB_TOP = 1.2135;
const BIB_LOW = 1.0;
// 옆선: 높이 → 방위각(도). 정면 그림에서 잰 가장자리의 x로 적는다
const BIB_EDGE = curve([[1000, 109], [1015, 114.5], [1030, 119.8], [1040, 116.8], [1050, 114], [1060, 112.8], [1080, 110.8], [1100, 110.2], [1120, 110.2], [1140, 108.8], [1160, 106], [1180, 101.8], [1190, 99.6], [1213.5, 95]].map(([y, x]) => [y / 1000, around(surfAt(torso, x / 1000, y / 1000)) / D]));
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
	const nv = 32;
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
// 위아래 선의 높이: 방위각(도) → mm. 앞 가운데와 등 가운데가 처지고 옆구리에서 가장 높다
const BELT_TOP = curve([[0, 1006.5], [60, 1007.5], [90, 1008.5], [115, 1007], [140, 1003.5], [160, 1000], [180, 999]]);
const BELT_LOW = curve([[0, 973], [30, 974.4], [60, 978.4], [90, 982.4], [115, 981], [140, 976], [160, 970], [180, 967.5]]);
function waist() {
	const part = linen('Waistband');
	const rows = [[0, 0.0035, 0], [0, 0.0093, 0.02], [0.25, 0.0106, 0.27], [0.7, 0.0106, 0.7], [0.97, 0.01, 0.96], [1, 0.002, 1]]; // [위에서 아래로, 뜬 높이, 그림의 자리]
	part.grid(56, rows.length - 1, (u, v, i, j) => {
		const [k, off, q] = rows[rows.length - 1 - j];
		const a = (u - 0.5) * TAU;
		const turn = Math.abs(a) / D;
		const p = torso(a, lerp(BELT_TOP(turn), BELT_LOW(turn), k) / 1000, off);
		return { p, uv: uv('cloth', wave(u * 4), 0.02 + 0.2 * q), w: wSkirt(p) };
	});
	return part.normals(60);
}

// ── 치마판 ──────────────────────────────────────────────
const AP_TOP = 0.99;
const AP_LOW = 0.626;
// 옆선: 높이 → 방위각(도). 정면 그림과 옆 그림에서 잰 가장자리의 가운데
const AP_EDGE = curve([[0.62, 70], [0.65, 70.2], [0.715, 71.2], [0.8, 73], [0.86, 75.4], [0.925, 79.4], [0.96, 84], [0.99, 90]]);
/** 앞치마에 완전히 덮이는 치마 부분(외곽선을 그리지 않는다). */
export const underApron = (a, y) => Math.abs(a) < (AP_EDGE(Math.max(y, 0.62)) - 4) * D && y > 0.642 && y < 0.99;
const apronV = (y) => (0.99 - y) / 0.37;
const apronOff = (a, y) => {
	const k = smooth(0.95, 0.66, y);
	return 0.0066 - 0.0042 * smooth(0.954, 0.984, y) + 0.0022 * k * Math.sin(a * 5.2 + 0.5) + 0.0014 * k * Math.sin(a * 9.1 + 1.9) + 0.0014 * k;
};
const apronPoint = (a, y, extra = 0) => skirt(a, y, apronOff(a, y) + extra);

function apronSkirt() {
	const part = linen('ApronSkirt');
	const nu = 30;
	const nv = 26;
	const pt = (u, v, extra = 0) => {
		const y0 = lerp(AP_LOW, AP_TOP, v);
		const e = AP_EDGE(y0) * D;
		const a = (u * 2 - 1) * e;
		// 밑단은 가운데가 살짝 처진다
		const y = y0 + (1 - v) * 0.0165 * Math.pow(Math.abs(u * 2 - 1), 2);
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
 * normal(t, p) 바깥 방향, width(t) 반폭(m), th(t) 두께(m), inside 뒷면에만 쓸 색 칸, pinch(t) 접혀서 안쪽 면이 맞닿은 정도(1이면 안쪽에 외곽선을 두지 않는다)
 */
function ribbon(part, path, normal, width, th, tex, weight, { n = 16, ts = null, caps = true, cut = 0, bulge = 0, bias = 0, inside = null, pinch = () => 0 } = {}) {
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
		const [thick, tight] = [th(t), pinch(t)];
		const put = ([q, h], color = null) => {
			const p = add(add(c, mul(Bn, q * w)), add(mul(N, h * (thick / 2) + bulge * (1 - q * q)), mul(T, k * q)));
			return part.v(p, color || tex(q * 0.5 + 0.5, t), { w: weight(p, t), line: h < 0 ? 1 - tight : 1, bias });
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

// ── 목끈: 실제 메쉬 위에 내려놓는다 ─────────────────────
/** 메쉬들의 겉면. (o, d) → o에서 d 방향으로 처음 닿는 [거리, 파트 이름], 없으면 null */
function landing(parts, low) {
	const T = [];
	for (const { P, I, name } of parts)
		for (let i = 0; i < I.length; i += 3) {
			const [a, b, c] = [P[I[i]], P[I[i + 1]], P[I[i + 2]]];
			if (Math.max(a[1], b[1], c[1]) > low) T.push([a, sub(b, a), sub(c, a), name]);
		}
	return (o, d) => {
		let best = null;
		for (const [a, e, f, name] of T) {
			const h = cross(d, f);
			const k = dot(e, h);
			if (Math.abs(k) < 1e-13) continue;
			const s = sub(o, a);
			const u = dot(s, h) / k;
			if (u < -1e-3 || u > 1.001) continue;
			const q = cross(s, e);
			const v = dot(d, q) / k;
			if (v < -1e-3 || u + v > 1.001) continue;
			const t = dot(f, q) / k;
			if (t > 0 && (best === null || t < best[0])) best = [t, name];
		}
		return best;
	};
}
/** 이웃 칸끼리 고르게 섞는다. rows[j][…] */
const relax = (rows, times) => {
	for (let n = 0; n < times; n++) rows = rows.map((r, j) => r.map((v, c) => 0.25 * rows[Math.max(0, j - 1)][c] + 0.5 * v + 0.25 * rows[Math.min(rows.length - 1, j + 1)][c]));
	return rows;
};

const STRAP = { half: 0.0108, thick: 0.0021, sink: 0.0004 };
/** @param under 끈 밑에 깔리는 파트들(목 · 스웨터 · 가슴판) */
function straps(under) {
	const part = linen('NeckStrap');
	const cast = landing(under, 1.17);
	// 끈 겉면의 가운데 선. 정면에서도 옆에서도 곧다: 가슴판 모서리 → 옷깃 위 → 어깨와 목이 만나는 비탈 → 목덜미
	const L = [
		surfAt(bibPoint, 0.0872, 1.191, 0.0064),
		surfAt(bibPoint, 0.0846, 1.2085, 0.0064),
		[0.0797, 1.228, 0.0562],
		[0.0745, 1.248, 0.0435],
		[0.0708, 1.262, 0.0343],
		[0.0661, 1.277, 0.0236],
		[0.0622, 1.288, 0.0146],
		[0.0586, 1.2975, 0.0046],
		[0.0547, 1.306, -0.0082],
		[0.049, 1.3142, -0.0235],
		[0.0405, 1.3202, -0.0358],
		[0.023, 1.3233, -0.043],
	];
	const line = spline([...L, [0, 1.3242, -0.0452], ...[...L].reverse().map((p) => [-p[0], p[1], p[2]])]);
	// 끝 모서리, 가슴판을 벗어나는 자리, 옷깃을 넘는 자리는 촘촘히
	const half = [0, 0.004, 0.011, 0.022];
	for (let t = 0.022; t < 0.5 - 0.008; ) {
		const y = line.at(t)[1];
		t += (y > 1.274 && y < 1.306) || Math.abs(y - 1.216) < 0.008 ? 0.0056 : y > 1.306 && line.at(t)[2] > -0.03 ? 0.0075 : 0.012;
		half.push(t);
	}
	const k0 = 0.5 / half.at(-1);
	const spread = half.map((t, i) => (i < 4 ? t : lerp(t, t * k0, smooth(0.1, 0.4, t)))); // 마지막 칸이 정확히 목덜미 가운데에 온다
	const ts = [...spread, ...spread.slice(0, -1).map((t) => 1 - t).reverse()];
	const n = ts.length - 1;
	const width = ts.map((t) => {
		const e = Math.min(t, 1 - t) / 0.02; // 끝 모서리를 둥글린다
		return STRAP.half * (e >= 1 ? 1 : 0.72 + 0.28 * Math.sqrt(1 - (1 - e) ** 2));
	});
	const Q = [-1, -0.5, 0, 0.5, 1];

	// 가운데 선은 매끈한 채로 두고, 바깥 방향은 끈 너비만큼의 몸 곡면을 고루 섞어 잡는다
	const C = ts.map((t) => line.at(t));
	const T = ts.map((t) => line.tangent(t));
	const square = (N) => N.map((v, j) => norm(mad(v, T[j], -dot(v, T[j]))));
	const outward = (p) => {
		const a = around(p);
		return norm(mix(torsoNormal(a, p[1]), neckNormal(a, p[1]), smooth(1.282, 1.304, p[1])));
	};
	let F = square(C.map(outward));
	for (let round = 0; round < 3; round++) {
		const wide = C.map((c, j) => {
			const B = cross(T[j], F[j]);
			return [-0.9, -0.45, 0, 0.45, 0.9].reduce((m, q) => add(m, outward(mad(c, B, q * width[j]))), [0, 0, 0]);
		});
		F = square(relax(wide.map(norm), 10));
	}
	const REACH = 0.03;
	const drop = (p, f) => {
		const hit = cast(mad(p, f, REACH), mul(f, -1));
		return hit && hit[0] < REACH * 2 ? [REACH - hit[0], hit[1]] : [0, 'Neck'];
	};

	// 단면의 다섯 점을 내려놓는다. 당겨진 천이라서 오목한 자리는 너비로도 길이로도 곧게 건너지른다
	const B = C.map((_, j) => cross(T[j], F[j]));
	const land = C.map((c, j) => Q.map((q) => drop(mad(c, B[j], q * width[j]), F[j])));
	const floor = land.map((r) => r.map((v) => v[0]));
	const thick = C.map((c) => lerp(0.0032, STRAP.thick, smooth(1.2125, 1.24, c[1])));
	const hang = floor.map((h, j) => h.map((v) => Math.max(v, -thick[j]))); // 겉면이 가운데 선에 오게 당겨 걸고, 밑의 옷이 더 높은 데서만 밀려 올라간다
	const tab = land.map((r) => (r.some((v) => v[1] === 'Bib') ? 1 : 0));
	const across = hang.map((h, j) => {
		const taut = h.map((v, i) => {
			let m = v;
			for (let a = 0; a < i; a++) for (let b = i + 1; b < 5; b++) m = Math.max(m, lerp(h[a], h[b], (i - a) / (b - a)));
			return m;
		});
		const flat = Math.max(...h.slice(1, 4)) + 0.0018 * tab[j]; // 가슴판에 박은 자리는 판판하고, 외곽선이 둘릴 만큼만 뜬다
		return taut.map((v) => lerp(flat, v, smooth(1.222, 1.245, C[j][1])));
	});
	const SPAN = 0.048;
	const run = C.reduce((s, c, j) => [...s, j ? s[j - 1] + len(sub(c, C[j - 1])) : 0], []);
	const along = across.map((h, j) =>
		h.map((v, i) => {
			let m = v;
			for (let a = j - 1; a >= 0 && run[j] - run[a] < SPAN; a--) for (let b = j + 1; b <= n && run[b] - run[j] < SPAN; b++) m = Math.max(m, lerp(across[a][i], across[b][i], (run[j] - run[a]) / (run[b] - run[a])));
			return m;
		}),
	);
	const seat = relax(along, 6).map((h, j) => h.map((v, i) => Math.max(v, floor[j][i])));

	const tex = (q, t) => uv('cloth', 0.52 + 0.44 * (q * 0.5 + 0.5), 0.64 + 0.3 * Math.abs(t * 2 - 1));
	const at = (j, i, h) => mad(mad(C[j], B[j], Q[i] * width[j]), F[j], h);
	// 밑에 깔린 살·옷과 똑같이 움직이도록 무게는 바닥 자리에서 읽는다
	const rows = C.map((_, j) => {
		const put = (i, h) => part.v(at(j, i, h), tex(Q[i], ts[j]), { w: wNeck(at(j, i, floor[j][i])), bias: -0.22 });
		const top = (i) => put(i, seat[j][i] + thick[j] + 0.0006 * (1 - Q[i] * Q[i]));
		const under = (i) => put(i, seat[j][i] - (tab[j] ? 0 : STRAP.sink));
		return { top: Q.map((_, i) => top(i)), a: [under(0), top(0)], b: [top(4), under(4)], back: [under(4), under(0)], cap: Q.map((_, i) => [under(i), top(i)]) };
	});
	for (let j = 0; j < n; j++)
		for (const k of ['a', 'top', 'b', ...(tab[j] && tab[j + 1] ? ['back'] : [])]) {
			const [r, q] = [rows[j][k], rows[j + 1][k]];
			for (let i = 0; i < r.length - 1; i++) part.quad(r[i], r[i + 1], q[i + 1], q[i]);
		}
	for (const j of [0, n])
		for (let i = 0; i < 4; i++) {
			const [a, b] = [rows[j].cap[i], rows[j].cap[i + 1]];
			part.quad(...(j ? [a[1], b[1], b[0], a[0]] : [a[0], b[0], b[1], a[1]]));
		}
	// 끈과 바닥 사이에 남는 틈은 끈이 드리운 그늘로 막는다. 빛과 상관없이 늘 같은 색
	for (const i of [0, 4])
		for (let j = 0; j < n; j++) {
			if (Math.max(seat[j][i] - floor[j][i], seat[j + 1][i] - floor[j + 1][i]) < 0.0002) continue;
			const foot = (u) => {
				const f = norm(mix(F[j], F[j + 1], u));
				const p = mix(at(j, i, 0), at(j + 1, i, 0), u);
				const [h, on] = drop(p, f);
				return { p: mad(p, f, h), on, low: mad(p, f, h - STRAP.sink * 2), up: mix(at(j, i, seat[j][i] - STRAP.sink), at(j + 1, i, seat[j + 1][i] - STRAP.sink), u) };
			};
			const stops = [foot(0), foot(1)];
			if (stops[0].on !== stops[1].on) {
				// 옷깃 끝을 지나는 칸은 바로 그 자리에서 살과 니트로 나눈다
				let [lo, hi] = [0, 1];
				for (let k = 0; k < 14; k++) {
					const m = (lo + hi) / 2;
					if (foot(m).on === stops[0].on) lo = m;
					else hi = m;
				}
				stops.splice(1, 0, foot(lo), foot(hi));
			}
			for (let k = 0; k < stops.length - 1; k++) {
				const [a, b] = [stops[k], stops[k + 1]];
				if (a.on !== b.on || a.on === 'Bib') continue;
				const o = { uv: swatch(a.on === 'Neck' ? 'skinShade' : 'sweaterShade'), shade: [1, 1, 1], line: 0 };
				const put = (s, p) => part.v(p, o.uv, { ...o, w: wNeck(s.p) });
				const q = [put(a, a.low), put(a, a.up), put(b, b.up), put(b, b.low)];
				part.quad(...(i ? q.reverse() : q));
			}
		}
	part.normals(50);
	// 단추(징)
	for (const s of [1, -1]) part.merge(dome(bibAt(0.0862 * s, 1.2035, 0.0072), norm([0.5 * s, 0.2, 0.85]), 0.0068, 0.003, swatch('metal')));
	return part;
}

function dome(c, N, r, h, tex) {
	const part = new Part('dome', { shade: [0.72, 0.68, 0.7], ink: INK.prop });
	const X = norm(cross([0, 1, 0], N));
	const Y = cross(N, X);
	part.grid(28, 4, (u, v) => {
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
		const over = (t) => (s > 0 ? t : 1 - t); // 매듭에서 나가는 쪽이 0. 띠의 겉이 늘 바깥을 보도록 오른쪽 고리는 거꾸로 잇는다
		// 고리: 두 겹이 매듭에서 바깥 아래 뒤로 뻗어 나갔다가 접혀 돌아온다. 겉 겹은 등 뒤의 가운데를, 속 겹은 앞쪽 바깥을 본다
		const spine = spline([[8, 979, -101], [28, 964, -114], [51, 936, -125], [74, 901, -129]].map((p) => P(...p)));
		const face = norm(m([-0.42, -0.04, -0.9]));
		const gap = curve([[0, 1.6], [0.15, 5], [0.42, 9.2], [0.7, 8.4], [0.9, 4.6], [1, 0]]); // 두 겹이 가운데에서 벌어진 정도(mm)
		const out = [0, 0.14, 0.3, 0.48, 0.66, 0.82, 0.94, 1];
		const low = norm(m([-0.6, -0.67, 0.43])); // 띠의 아래쪽 모서리 방향. 속 겹은 이쪽으로 조금 처져서, 옆에서 보면 위가 벌어진다
		const loop = [...out.map((t) => [t, 1]), ...out.slice(0, -1).reverse().map((t) => [t, -1])].map(([t, side]) => mad(mad(m(spine.at(t)), face, (side * gap(t)) / 1000), low, side < 0 ? gap(t) * 0.0005 : 0));
		const turnAt = 0.5; // 접히는 자리
		const bent = (t) => smooth(0.03, 0.13, Math.abs(over(t) - turnAt)); // 접힌 데에서는 얇게 눌린다
		ribbon(
			part,
			s > 0 ? loop : loop.slice().reverse(),
			(t) => {
				const q = over(t);
				const turn = smooth(turnAt - 0.045, turnAt + 0.045, q) * Math.PI;
				return norm(mad(mul(face, Math.cos(turn)), m(spine.tangent(q < turnAt ? q / turnAt : (1 - q) / (1 - turnAt))), Math.sin(turn)));
			},
			(t) => {
				const q = Math.min(1, Math.abs(over(t) - turnAt) / turnAt); // 접힌 끝에서 0, 매듭에서 1
				return lerp(0.0184, 0.0064, Math.pow(q, 1.35));
			},
			(t) => lerp(0.0011, 0.0026, bent(t)),
			(u, t) => clothTex(u, over(t)),
			w,
			{ pinch: (t) => 1 - bent(t), ts: [0, 0.06, 0.12, 0.18, 0.24, 0.3, 0.36, 0.41, 0.445, 0.468, 0.485, 0.5, 0.515, 0.532, 0.555, 0.59, 0.64, 0.7, 0.76, 0.82, 0.88, 0.94, 1], inside: swatch('apronIn') },
		);
		// 꼬리: 치마를 따라 내려오다 바깥 모서리부터 뒤로 뜬다. 끝은 비스듬히 자른다
		const tail = [[7, 971, -101], [20, 941, -109], [32, 900, -120], [41, 850, -133], [49, 803, -147], [53, 770, -157]].map((p) => m(P(...p)));
		ribbon(part, tail, (t) => [lerp(0, -0.62, smooth(0.05, 0.75, t)) * s, 0.2, -1], (t) => lerp(0.0052, 0.0134, smooth(0, 0.42, t)), () => 0.0024, clothTex, w, { n: 22, cut: -0.0098 * s });
	}
	// 매듭
	const N = 20;
	part.grid(N, 10, (u, v) => {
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
	// 아래 두 모서리를 둥글린다: 둥근 자리는 각도로 고르게, 그 위는 높이로 고르게 나눈다
	const round = 7;
	const nv = round + 6;
	const bend = r / (top - low);
	const high = (j) => (j < round ? bend * (1 - Math.cos((j / round) * Math.PI * 0.5)) : lerp(bend, 1, (j - round) / (nv - round)));
	const pt = (u, row, extra = 0) => {
		const v = high(row * nv);
		const y = lerp(low, top, v);
		const k = clamp((low + r - y) / r);
		const inset = r * (1 - Math.sqrt(1 - k * k)) + 0.003 * (1 - v);
		const x = lerp(x0 + inset, x1 - inset, u);
		const off = 0.0038 + 0.0072 * smooth(0.25, 1, v) * Math.pow(Math.max(0, Math.sin(u * Math.PI)), 0.16) - 0.003 * gauss(x - POCKET.split, 0.005) * smooth(0, 0.6, v);
		return bibAt(x, y, off + extra);
	};
	const [deep, tall] = [pt(0.5, 0)[1], pt(0.5, 1)[1]]; // 가운데가 가장 낮고 가장 높다. 그림이 칸 밖으로 밀려나 번지지 않게 여기에 맞춘다
	part.grid(nu, nv, (u, v) => {
		const p = pt(u, v);
		return { p, uv: uv('pocket', (p[0] - x0) / (x1 - x0), (tall - p[1]) / (tall - deep)), w: wTorso(p) };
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
		40,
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
	const C = frameAt(0.0795, 1.1957, 0.0108);
	const arc = Array.from({ length: 9 }, (_, i) => {
		const a = deg(196 - i * 25.5);
		return C(Math.cos(a) * 21.5 + 1, Math.sin(a) * 13 - 1 - (i / 8) * 8, 2 + 3.5 * Math.sin((i / 8) * Math.PI));
	});
	const cs = spline(arc);
	const M = 54; // 마디 하나를 아홉 칸으로 나눠 볼록한 테두리가 둥글게 이어진다
	const K = 18;
	const rows = [];
	for (let j = 0; j <= M; j++) {
		const t = j / M;
		const T = cs.tangent(t);
		const Z = norm(sub(C(0, 0, 10), C(0, 0, 0)));
		const X = norm(cross(T, Z));
		const seg = (t * 6) % 1;
		const r = 0.0156 * Math.pow(Math.sin(clamp(0.03 + t * 0.94) * Math.PI), 0.6) * (0.88 + 0.18 * Math.sin(seg * Math.PI));
		const row = [];
		for (let i = 0; i <= K; i++) {
			const a = (i / K) * TAU;
			row.push(cro.v(add(cs.at(t), add(mul(X, Math.cos(a) * r * 1.12), mul(Z, Math.sin(a) * r * 0.72))), uv('props', 0.55 + 0.42 * ((i / K) * 1), 0.02 + 0.44 * t)));
		}
		rows.push(row);
	}
	for (let j = 0; j < M; j++) for (let i = 0; i < K; i++) cro.quad(rows[j][i], rows[j + 1][i], rows[j + 1][i + 1], rows[j][i + 1]);
	// 양 끝을 뾰족하게 막는다
	for (const [j, s] of [[0, -1], [M, 1]]) {
		const tip = cro.v(mad(cs.at(j / M), cs.tangent(j / M), 0.0022 * s), uv('props', 0.76, 0.02 + 0.44 * (j / M)));
		for (let i = 0; i < K; i++) s > 0 ? cro.tri(rows[j][i], tip, rows[j][i + 1]) : cro.tri(rows[j][i + 1], tip, rows[j][i]);
	}
	cro.normals(70);
	out.push(cro);
	out.forEach((p) => p.weigh(wTorso));
	return out;
}

/** @param body 목끈이 얹힐 [목, 스웨터] */
export function buildApron(body) {
	const front = thin(bib());
	return [front, ...[waist(), apronSkirt(), straps([...body, front]), bow(), pocket(), ...props()].map((p) => thin(p))];
}
