// 긴 머리를 짜는 도구 — 넓은 가닥 한 장(blade), 그 위에 붙이는 그늘 조각(patch · cast)과 먹선(rimInk · stroke).
// 또렷한 그늘은 텍스처가 아니라 얇은 면이라 가까이서도 번지지 않는다. 먹선은 외곽선 메쉬에서만 폭이 벌어지는 띠라 멀리서도 끊기지 않는다. 좌표는 전부 mm.
import { LINE, Part } from '../mesh.js';
import { INK, swatch, uv } from '../atlas.js';
import { add, clamp, cross, curve, dot, len, lerp, mad, mix, mul, norm, pace, rng, smooth, spline, sub } from '../util.js';
import { drape } from './shapes.js';
import { formOut, onDome } from './hair_form.js';

export const SHADE = [0.775, 0.713, 0.737]; // 빛을 등진 면
export const FLAT = [1, 1, 1];
export const LIT = -0.2; // 겉면은 원화처럼 거의 다 환하다. 그늘은 붙인 조각이 맡는다
export const HEAD = () => [['Head', 1]];
/** 외곽선 굵기: 선이 없는 곳은 껍데기를 살짝 안으로 당겨 이웃과 맞닿은 자리에 새지 않게 한다. 거기서 끊김 없이 부풀어 선이 뾰족하게 시작하되, 1픽셀보다 가늘면 점선으로 보이므로 곧 0.3까지 굵어진다 */
export const hull = (v) => lerp(-0.35, Math.max(v, 0.3), smooth(0, 0.2, v));
/** 가닥 끝으로 갈수록 선도 가늘어진다. d = 끝점까지 남은 길이(mm) */
export const pinch = (d) => 0.3 + 0.7 * smooth(-6, 20, d);
/** 뾰족한 끝점 너머로 선이 더 뻗는 길이(mm). 양쪽 선이 여기서 한 점으로 모인다 */
export const SPIKE = 2.6;
export const m3 = (p) => [p[0] / 1000, p[1] / 1000, p[2] / 1000];
/** 머리결 그림의 세로축: 실제 높이 1.70m → 1.08m */
export const hairV = (y) => clamp((1700 - y) / 620);

const COLS = { 4: [-1, -0.42, 0.42, 1], 5: [-1, -0.6, 0, 0.6, 1], 6: [-1, -0.68, -0.24, 0.24, 0.68, 1], 8: [-1, -0.82, -0.52, -0.18, 0.18, 0.52, 0.82, 1] };
const steady = (v) => (typeof v === 'number' ? () => v : curve(v));
let seed = 11;
export const reseed = () => {
	seed = 11;
	cache.clear();
};

/** 옷 위에 얹히는 가닥: 몸에서 적어도 off만큼 밖에 있게 민다. */
function clear(p, off) {
	if (p[1] > 1306) return p;
	const a = Math.atan2(p[0], p[2]);
	const b = drape(a, p[1] / 1000);
	const r = Math.hypot(p[0], p[2]);
	const need = Math.hypot(b[0], b[2]) * 1000 + off;
	const k = smooth(1306, 1296, p[1]);
	return r >= need ? p : mad([0, p[1], 0], [p[0] / r, 0, p[2] / r], lerp(r, need, k));
}

/** 높이면 z = f(x, y)의 법선(앞쪽) */
const tilt = (f, x, y) => norm([(f(x - 0.5, y) - f(x + 0.5, y)) / 1, (f(x, y - 0.5) - f(x, y + 0.5)) / 1, 1]);

/**
 * 양쪽 가장자리를 직접 찍는 가닥. rows = [[A x, y, z, B x, y, z, 부푼 높이], ...] 위 → 아래, tip = 끝점.
 * sheet(x, y) → z를 주면 z를 뺀 [A x, y, B x, y, 부푼 높이]로 적고, 가닥이 그 겉면을 따라 휜다.
 * @param o ink {a, b} 가장자리별 외곽선 굵기([길이비율, 배율] 표), core 가운데의 외곽선 굵기(mid가 크면 가운데로 더 모인다), thick 안쪽 두께, band {a, b} 그 가장자리를 따라 접힌 그늘의 폭(전체 폭에 대한 비율),
 *   rowed = true면 이 표들의 첫 칸이 길이비율 대신 줄 번호(0 ~ 줄 수)다. point 끝점 너머로 뻗는 선의 길이 배율, tol 마디를 이은 변이 곡선에서 벗어나도 되는 정도(mm), hold 돔에 붙는 정도, lift 겉면에서 뜨는 높이({a, b}로 양쪽을 따로 줄 수 있다), rest 옷에서 뜨는 높이, ref 겉면이 보는 쪽, form 법선을 둥근 머리 모양으로 눕히는 정도, calm 멀리서 외곽선이 덜 굵어지는 정도, brace = true면 가운데를 받치는 선이 멀리서도 굵어진다(머리 전체의 윤곽이 되는 가닥),
 *   w (p, t) → 뼈 무게, grain (줄 번호, k, p) → 머리결 그림의 가로 자리(없으면 가닥마다 무작위)
 */
export function blade(name, rows, tip, o = {}) {
	const { q = 6, pow = 2.1, up = 0, form = 0, tol = 0.07, mid: focus = 1, point: reach = 1, sheet = null, calm = 0, brace = false } = o;
	const part = new Part(name, { shade: SHADE, ink: INK.hair });
	const K = rows.length;
	const D = sheet ? 2 : 3;
	const path = [0, D].map((k) => spline([...rows.map((r) => r.slice(k, k + D)), tip], D));
	const H = curve([...rows.map((r, i) => [i, r[2 * D]]), [K, 0]]);
	const flat = (s) => {
		const i = Math.min(K - 1, Math.floor(s));
		return path.map((e) => e.at(lerp(e.knots[i], e.knots[i + 1], s - i)));
	};
	const lay = (p) => (sheet ? [p[0], p[1], sheet(p[0], p[1])] : p);
	const both = (s) => flat(s).map(lay);
	const mid = (s) => {
		const [a, b] = flat(clamp(s, 0, K));
		return lay(a.map((v, i) => (v + b[i]) / 2));
	};
	const run = [0];
	const FINE = 160;
	for (let i = 1; i <= FINE; i++) run.push(run[i - 1] + len(sub(mid((K * i) / FINE), mid((K * (i - 1)) / FINE))));
	const long = run[FINE];
	const at = (t) => {
		const L = t * long;
		let i = 1;
		while (i < FINE && run[i] < L) i++;
		return (K * (i - 1 + (L - run[i - 1]) / Math.max(1e-9, run[i] - run[i - 1]))) / FINE;
	};
	const [ia, ib] = [steady(o.ink?.a ?? 1), steady(o.ink?.b ?? 1)];
	const [ba, bb] = [steady(o.band?.a ?? 0), steady(o.band?.b ?? 0)];
	const [hold, core, thick] = [steady(o.hold ?? 0), steady(o.core ?? 0), steady(o.thick ?? 4)];
	const [la, lb] = ['a', 'b'].map((e) => steady(o.lift?.[e] ?? o.lift ?? 0));
	const weigh = (part.weight = o.w || HEAD);
	const r = rng((seed += 101));
	const wide = Math.max(...rows.map((e) => len(sub(lay(e.slice(0, D)), lay(e.slice(D, 2 * D))))));
	const uw = clamp(wide / 90, 0.2, 0.92) * 0.25;
	const u0 = (o.strip ?? Math.floor(r() * 4)) * 0.25 + r() * (0.25 - uw);
	const frame = (s, side) => norm(cross(norm(sub(mid(s + 0.06), mid(s - 0.06))), side));
	const [a0, b0] = both(K * 0.45);
	const c0 = mid(K * 0.45);
	const ref = o.ref || (sheet ? [0, 0, 1] : norm([c0[0], 0, c0[2] + 12]));
	const sign = dot(frame(K * 0.45, norm(sub(b0, a0))), ref) >= 0 ? 1 : -1;
	const cols = COLS[q];
	const back = [1, 0.5, 0, -0.5, -1];
	/** 길이비율 t에서 자른 단면. key = 표를 읽는 자리, k = 가장자리 A(-1) ~ B(1) */
	const slice = (t) => {
		const s = t >= 1 ? K : at(t);
		const key = o.rowed ? s : t;
		const near = smooth(0, 12, (1 - t) * long); // 끝에 다다르면 옷에서 뜬 높이가 한 점으로 모인다
		const [a, b] = both(s);
		const [e, f] = both(Math.min(s, K - 0.02)); // 끝점에서는 폭이 없어 바로 앞의 방향을 쓴다
		const side = norm(sub(f, e));
		const c = mul(add(a, b), 0.5);
		const half = mul(sub(b, a), 0.5);
		const N = mul(frame(Math.min(s, K - 0.06), side), sign);
		const [h, k0, ua, ub] = [H(s), hold(key), la(key), lb(key)];
		const th = Math.min(thick(key), len(half) * 0.9);
		const [fa, fb] = sheet ? flat(s) : [];
		const facing = (k) => (sheet ? tilt(sheet, lerp(fa[0], fb[0], (k + 1) / 2), lerp(fa[1], fb[1], (k + 1) / 2)) : N);
		const point = (k, inner) => {
			const M = facing(k);
			const up0 = lerp(ua, ub, (k + 1) / 2);
			const base = sheet ? lay([lerp(fa[0], fb[0], (k + 1) / 2), lerp(fa[1], fb[1], (k + 1) / 2)]) : add(c, mul(half, k));
			let p = mad(base, M, h * (1 - Math.pow(Math.abs(k), pow)) + up0 * (1 - k0));
			if (k0 > 0) p = mix(p, onDome(p, up0 + h * 0.35 * (1 - k * k)), k0);
			if (inner) p = mad(p, M, -th * (1 - Math.pow(Math.abs(k), 3)));
			return o.rest ? clear(p, inner ? 1.2 : o.rest * lerp(0.5, 0.35 + 0.65 * (1 - Math.abs(k) ** 3), near) + 1.2) : p;
		};
		return { s, key, side, facing, point, lo: -1 + 2 * ba(key), hi: 1 - 2 * bb(key) };
	};
	// 마디: 가장자리 · 가운데 · 접힌 그늘의 경계와 외곽선 굵기가 모두 매끈하게 이어지는 만큼만 나눈다
	const FIND = 120;
	const steps = pace(
		Array.from({ length: FIND + 1 }, (_, i) => {
			const { key, point, lo, hi } = slice(i / FIND);
			const ends = [-1, 0, 1, ...(o.band?.a ? [lo] : []), ...(o.band?.b ? [hi] : [])].map((k) => point(k));
			const x = (i * long) / FIND;
			return [...ends, ...[ia, ib].map((f) => [x, hull(f(key)) * 1.2, 0])];
		}),
		{ tol, tight: (d) => 1.6 + 0.4 * d },
	).map((v) => v / FIND);
	const rings = [];
	const soft = [];
	const brim = []; // 가장자리와 끝점은 외곽선이 부푸는 방향을 가닥의 모양에서 바로 얻는다. 면의 평균보다 고르다
	part.rim = { a: [], b: [] };
	part.long = long;
	for (const t of steps) {
		const { s, key, side, facing, point, lo, hi } = slice(t);
		const thin = pinch((1 - t) * long);
		const line = [ia(key) * thin, ib(key) * thin];
		// 외곽선: 가장자리는 표대로, 그 사이는 고르게 잇는다. 겉면 가운데는 core만큼 받친다(옆에서 볼 때 가운데가 윤곽이 된다)
		const L = (k, inner) => hull(Math.max(lerp(line[0], line[1], (k + 1) / 2), inner ? 0 : core(key) * thin * (1 - k * k) ** focus));
		const put = (p, tex, k, more, inner) => part.v(m3(p), tex, { w: weigh(p, t), line: L(k, inner), calm: Math.abs(k) >= 0.95 ? calm : brace ? 2 : calm ? 1 : 0, ...more }); // 가운데를 받치는 선은 좁은 가닥에서 옆으로 비치지 않게 굵히지 않는다
		const skin = (k, p) => uv('hair', o.grain ? o.grain(s, k, p) : u0 + (k * 0.5 + 0.5) * uw, hairV(p[1] + up));
		if (t === 1) {
			const [p, N] = [point(0), facing(0)];
			const T = norm(sub(p, slice(1 - Math.min(0.2, 5 / long)).point(0)));
			const top = { line: reach && Math.max(ia(key), ib(key)) > 0.1 ? (SPIKE * reach) / 1000 / LINE : hull(0) };
			const front = put(p, skin(0, p), 0, { ...top, bias: LIT });
			soft.push([front, N]);
			const dark = put(p, swatch('hairIn'), 0, { ...top, shade: FLAT, bias: -1 });
			brim.push([front, T], [dark, T]);
			const ring = { front: [front], dark: [dark] };
			// 접힌 그늘의 끝점은 따로 둔다. 겉면의 그림 칸과 단색 칸이 한 삼각형에 섞이면 엉뚱한 색이 번진다
			for (const e of ['left', 'right']) if (rings.at(-1)[e]) {
				const id = put(p, swatch('hairIn'), 0, { ...top, shade: FLAT, bias: -1 });
				soft.push([id, N]);
				brim.push([id, T]);
				ring[e] = [id];
			}
			rings.push(ring);
			for (const e of ['a', 'b']) part.rim[e].push({ p, N, S: T, t, s });
			break;
		}
		const ring = { front: [], dark: [] };
		for (const [e, k] of [['a', -1], ['b', 1]]) {
			const M = facing(k);
			part.rim[e].push({ p: point(k), N: M, S: norm(mad(mul(side, k), M, -k * dot(side, M))), t, s });
		}
		const verge = (k, id) => Math.abs(k) === 1 && brim.push([id, part.rim[k < 0 ? 'a' : 'b'].at(-1).S]);
		for (const k of cols) {
			const e = lerp(lo, hi, (k + 1) / 2);
			const p = point(e);
			const id = put(p, skin(e, p), e, { bias: LIT });
			ring.front.push(id);
			soft.push([id, facing(e)]);
			verge(e, id);
		}
		// 접힌 그늘: 겉면과 같은 자리를 다른 색으로 이어 간다
		const fold = (from, to) => [0, 0.5, 1].map((v) => {
			const e = lerp(from, to, v);
			const p = point(e);
			const id = put(p, swatch('hairIn'), e, { shade: FLAT, bias: -1 });
			soft.push([id, facing(e)]);
			verge(e, id);
			return id;
		});
		if (o.band?.a) ring.left = fold(-1, lo);
		if (o.band?.b) ring.right = fold(hi, 1);
		ring.dark = back.map((e) => {
			const id = put(point(e, true), swatch('hairIn'), e, { shade: FLAT, bias: -1 }, true);
			verge(e, id);
			return id;
		});
		rings.push(ring);
	}
	const sew = (u, v, low) => {
		for (let i = 0; i < u.length - 1; i++) {
			if (v.length === 1) sign > 0 ? part.tri(low, u[i + 1], u[i]) : part.tri(low, u[i], u[i + 1]);
			else if (sign > 0) part.quad(v[i], v[i + 1], u[i + 1], u[i]);
			else part.quad(v[i + 1], v[i], u[i], u[i + 1]);
		}
	};
	for (let j = 0; j < rings.length - 1; j++) {
		const [u, v] = [rings[j], rings[j + 1]];
		for (const k of ['left', 'front', 'right', 'dark']) if (u[k]) sew(u[k], v[k], v[k][0]);
	}
	part.normals(75);
	for (const [id, N] of soft) {
		const p = mul(part.P[id], 1000);
		part.N[id] = norm(mix(norm(mix(part.N[id], N, 0.45)), formOut(p), form));
	}
	for (const [id, d] of brim) part.H[id] = d;
	return part;
}

// ── 겉면 찾기 ───────────────────────────────────────────
const cache = new Map();
const CELL = 8;
/** 파트의 삼각형을 높이 8mm 칸으로 나눠 둔다 */
function shelf(part) {
	let rows = cache.get(part);
	if (rows) return rows;
	rows = new Map();
	const { P, I } = part;
	for (let t = 0; t < I.length; t += 3) {
		const q = [0, 1, 2].map((k) => mul(P[I[t + k]], 1000));
		const e = [q[0], sub(q[1], q[0]), sub(q[2], q[0]), ...[0, 1, 2].flatMap((c) => [Math.min(q[0][c], q[1][c], q[2][c]), Math.max(q[0][c], q[1][c], q[2][c])])];
		for (let j = Math.floor(e[5] / CELL); j <= Math.floor(e[6] / CELL); j++) {
			if (!rows.has(j)) rows.set(j, []);
			rows.get(j).push(e);
		}
	}
	cache.set(part, rows);
	return rows;
}
/** 파트들 위에 점을 내려놓는 도구. (p, dir) → dir 쪽으로 가장 바깥에 있는 면의 자리(없으면 null) */
export function landing(parts, reach = 26) {
	const shelves = parts.map(shelf);
	return (p, dir) => {
		const from = mad(p, dir, reach);
		const to = mad(p, dir, -reach);
		const box = [0, 1, 2].map((c) => [Math.min(from[c], to[c]), Math.max(from[c], to[c])]);
		let best = Infinity;
		for (const rows of shelves)
			for (let j = Math.floor(box[1][0] / CELL); j <= Math.floor(box[1][1] / CELL); j++)
				for (const [a, e1, e2, x0, x1, y0, y1, z0, z1] of rows.get(j) || []) {
					if (x0 > box[0][1] || x1 < box[0][0] || y0 > box[1][1] || y1 < box[1][0] || z0 > box[2][1] || z1 < box[2][0]) continue;
					const h = cross(e2, dir);
					const det = dot(e1, h);
					if (Math.abs(det) < 1e-9) continue;
					const s = sub(from, a);
					const u = dot(s, h) / det;
					if (u < -1e-6 || u > 1.000001) continue;
					const c = cross(e1, s);
					const v = dot(dir, c) / det;
					if (v < -1e-6 || u + v > 1.000001) continue;
					const d = -dot(e2, c) / det;
					if (d > 0 && d < best) best = d;
				}
		return best < reach * 2 ? mad(from, dir, -best) : null;
	};
}

// ── 붙이는 그늘 ─────────────────────────────────────────
/** 면들이 dir 쪽을 보게 뒤집는다 */
function face(part, dir) {
	const { P, I } = part;
	for (let t = 0; t < I.length; t += 3) {
		const [a, b, c] = [P[I[t]], P[I[t + 1]], P[I[t + 2]]];
		if (dot(cross(sub(b, a), sub(c, a)), dir(mul(a, 1000))) < 0) [I[t + 1], I[t + 2]] = [I[t + 2], I[t + 1]];
	}
	return part.normals();
}

/** 곡선들을 함께 따라가며 끊을 자리(0 ~ 1). 굽은 데는 촘촘하고, 밑에 있는 면의 굴곡을 놓치지 않게 longest보다 벌어지지 않는다 */
const stops = (curves, longest) => {
	const n = 96;
	return pace(Array.from({ length: n + 1 }, (_, i) => curves.map((f) => f(i / n))), { tol: 0.04, longest, shortest: 0.8 }).map((v) => v / n);
};

/** 팽팽한 실처럼 봉우리와 비탈에는 바짝 붙고 좁은 골만 곧게 건너는 높이. pull이 클수록 넓은 골도 건넌다 */
function taut(h, pull = 4) {
	let r = h;
	for (let k = 0; k < pull; k++) r = r.map((v, i) => Math.max(h[i], ((r[i - 1] ?? v) + (r[i + 1] ?? v)) / 2));
	return r;
}

/** 두 곡선 사이를 메우는 납작한 그늘. on 위에 얹힌다. over를 주면 곡선의 높이를 그대로 지키되, 그보다 높은 머리가 있는 데서만 그 위 over(mm)로 완만하게 올라선다 */
export function patch(A, B, on, o = {}) {
	const { m = 4, color = 'hairIn', dir = formOut, w = HEAD, gap = 0.75, over = null, name = 'HairShade' } = o;
	const part = new Part(name, { shade: FLAT, ink: INK.hair, line: 0 });
	const [a, b] = [A, B].map((e) => (typeof e === 'function' ? e : ((s) => (t) => s.at(t))(spline(e))));
	const ts = o.ts || stops([a, b], 6);
	const n = ts.length - 1;
	let spots = ts.map((t) => Array.from({ length: m + 1 }, (_, i) => {
		const p = mix(a(t), b(t), i / m);
		const d = dir(p);
		const hit = on ? on(p, d) : p;
		const h = hit && dot(sub(hit, p), d);
		return { p, d, h: over === null ? h : Math.max(0, (h ?? -1) + over) };
	}));
	if (over !== null) {
		const long = spots[0].map((_, i) => taut(spots.map((r) => r[i].h)));
		spots = spots.map((r, j) => ((h) => r.map((e, i) => ({ ...e, h: h[i] })))(taut(long.map((c) => c[j]))));
	}
	const rows = spots.map((r) => r.map(({ p, d, h }) => (h === null ? null : part.v(m3(mad(p, d, h + gap)), swatch(color), { w: w(p), bias: -1 }))));
	for (let j = 0; j < n; j++)
		for (let i = 0; i < m; i++) {
			const f = [rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]];
			if (!f.some((v) => v === null)) part.quad(...f);
		}
	return face(part, dir);
}

/** 가장자리 위의 점을 0~1로 고르는 함수. g(가장자리 점) → 자리 */
const along = (list, g) => (t) => {
	const s = t * (list.length - 1);
	const i = Math.min(list.length - 2, Math.floor(s));
	return mix(g(list[i]), g(list[i + 1]), s - i);
};
const inside = (table, k, room = 0) => k >= table[0][0] - room && k <= table.at(-1)[0] + room;
/** 폭 표는 [[높이, 폭], ...] 아래 → 위. { s: [[줄 번호, 폭], ...] }이면 가닥을 따라 적은 것이다. 표 밖에서는 0 */
const widths = (table) => {
	const [list, key] = table.s ? [table.s, (e) => e.s] : [table, (e) => e.p[1]];
	const f = curve(list);
	return (e) => (inside(list, key(e), 0.01) ? Math.max(0, f(key(e))) : 0);
};

/** 가닥의 가장자리가 아래 머리에 드리우는 그늘 */
export function cast(lock, side, table, on, o = {}) {
	const list = lock.rim[side].filter((e) => (table.s ? inside(table.s, e.s, 0.15) : inside(table, e.p[1], 3)));
	const wd = widths(table);
	const nearest = (p) => {
		let best = list[0];
		for (const e of list) if (len(sub(e.p, p)) < len(sub(best.p, p))) best = e;
		return best;
	};
	return patch(along(list, (e) => mad(e.p, e.S, -2.2)), along(list, (e) => mad(e.p, e.S, wd(e))), on, { ts: Array.from({ length: list.length * 2 - 1 }, (_, i) => i / (list.length * 2 - 2)), dir: (p) => nearest(p).N, w: (p) => lock.weight(p, nearest(p).t), ...o });
}

// ── 먹선 ────────────────────────────────────────────────
/**
 * 한 줄을 따라 양옆으로 벌어지는 띠. rows = [{ c 줄 위의 점, B 옆 방향, wide [-B쪽, +B쪽] 폭 mm, N 보는 쪽, w 무게 } | null, ...]
 * ink를 주면 먹선이다. 외곽선 메쉬에서만 벌어지므로 바탕에서는 넓이가 없고, 멀리서도 외곽선처럼 화면 굵기를 지킨다.
 */
export function ribbon(rows, { ink = null, tone = 'hairIn', name = ink ? 'HairInk' : 'HairShade' } = {}) {
	const part = new Part(name, { shade: FLAT, ink: ink || INK.hair, line: 0 });
	const H = [];
	let last = null;
	for (const row of rows) {
		if (!row) {
			last = null;
			continue;
		}
		const ends = [-1, 1].map((k, i) => mad(row.c, row.B, k * row.wide[i]));
		const ids = [-1, 1].map((k, i) => {
			H.push(mul(row.B, k));
			return part.v(m3(ink ? row.c : ends[i]), swatch(tone), { w: row.w, bias: -1, line: ink ? row.wide[i] / 1000 / LINE : 0, ink: ink ? (row.wide[0] + row.wide[1]) / 1000 / LINE : 0 });
		});
		if (last) {
			const out = dot(cross(sub(ends[1], last.ends[0]), sub(ends[0], last.ends[1])), add(row.N, last.N)) > 0;
			const [a, b, c, d] = [last.ids[0], last.ids[1], ids[1], ids[0]];
			// 외곽선 메쉬는 앞뒤를 뒤집어 그리므로 먹선은 미리 뒤집어 둔다
			out === !ink ? part.quad(a, b, c, d) : part.quad(d, c, b, a);
		}
		last = { ids, ends, N: row.N };
	}
	if (!ink) return part.normals();
	part.N = rows.filter(Boolean).flatMap((r) => [r.N, r.N]);
	part.H = H;
	return part;
}
/**
 * 가닥의 가장자리 바깥에 붙는 먹선. 굵기 표를 여럿 주면 자리마다 굵은 쪽을 쓴다.
 * 가닥과 같은 높이에 떠 있고, 이웃한 머리(on)가 그보다 높으면 그 위로 올라선다.
 */
export function rimInk(lock, side, table, on = null, o = {}) {
	const { inset = 0.35, gap = 0.7, rise = 4 } = o;
	const wds = (table.s || typeof table[0][0] === 'number' ? [table] : table).map(widths);
	const rim = lock.rim[side];
	// 끝점 가까이에서는 가늘어지다가, 끝점 너머 한 자리에서 맞은편 선과 만난다
	const wd = (e) => {
		const w = Math.max(...wds.map((f) => f(e)));
		return e.t < 1 ? w * pinch((1 - e.t) * lock.long) : w > 0.05 ? SPIKE : 0;
	};
	const line = spline(rim.map((e) => e.p));
	const list = rim.flatMap((e, i) => {
		const f = rim[i + 1];
		if (!f) return [e];
		const cut = len(sub(f.p, e.p)) > 4 ? 2 : 1; // 밑에 있는 머리의 높이를 놓치지 않을 만큼
		return Array.from({ length: cut }, (_, k) => {
			const v = k / cut;
			return { p: line.at(lerp(line.knots[i], line.knots[i + 1], v)), N: norm(mix(e.N, f.N, v)), S: i === rim.length - 2 ? e.S : norm(mix(e.S, f.S, v)), t: lerp(e.t, f.t, v), s: lerp(e.s, f.s, v) };
		});
	});
	const w = list.map(wd);
	const up = taut(list.map((e, i) => {
		if (!on || w[i] < 0.05) return 0;
		const outer = mad(e.p, e.S, w[i]);
		const hit = on(outer, e.N);
		return hit ? clamp(dot(sub(hit, outer), e.N), 0, rise) : 0;
	})).map((v, i) => v * smooth(0, 6, (1 - list[i].t) * lock.long)); // 끝점에서는 양쪽 선이 같은 높이에서 만난다
	return ribbon(list.map((e, i) => {
		if (w[i] < 0.02 && !(w[i - 1] >= 0.02) && !(w[i + 1] >= 0.02)) return null;
		const k = Math.max(w[i], 0.02);
		return { c: mad(e.p, e.N, gap + up[i]), B: e.S, wide: [Math.min(inset, k), k], N: e.N, w: lock.weight(e.p, e.t) };
	}), { ink: INK.hair });
}

/** 머리 위에 얹는 한 획. 양 끝이 뾰족하다. w = 가장 굵은 곳의 반폭 mm. on이 없으면 path 높이에 그대로 뜬다(over는 patch와, pull은 taut와 같다). tone을 주면 먹선 대신 그 색의 납작한 획이다 */
export function stroke(path, w, on, o = {}) {
	const { peak = 0.4, dir = formOut, weigh = HEAD, blunt = 0.1, gap = 0.95, over = null, pull, tone = null, ink = INK.hair } = o;
	const s = typeof path === 'function' ? path : ((e) => (t) => e.at(t))(spline(path));
	const spots = stops([s], 3.2).map((t) => {
		const c = s(t);
		const d = dir(c);
		const k = t < peak ? t / peak : (1 - t) / (1 - peak);
		const hw = w * (blunt + (1 - blunt) * Math.sin((k * Math.PI) / 2));
		const T = sub(s(Math.min(1, t + 0.01)), s(Math.max(0, t - 0.01)));
		const B = norm(cross(d, T));
		// 획의 양쪽과 가운데 중 가장 높은 데에 맞춰야 휜 면에 묻히지 않는다
		const hits = on ? [-1, 0, 1].map((e) => on(mad(c, B, e * hw), d)).filter(Boolean) : [c];
		const h = hits.length ? Math.max(...hits.map((h) => dot(sub(h, c), d))) : null;
		return { c, d, B, hw, h: over === null ? h : Math.max(0, (h ?? -1) + over) };
	});
	const known = spots.filter((e) => e.h !== null);
	const h = taut(known.map((e) => e.h), pull);
	known.forEach((e, i) => (e.h = h[i]));
	return ribbon(spots.map((e) => (e.h === null ? null : { c: mad(e.c, e.d, e.h + gap), B: e.B, wide: [e.hw, e.hw], N: e.d, w: weigh(e.c) })), tone ? { tone } : { ink });
}
