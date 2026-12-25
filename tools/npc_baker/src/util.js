// 공용 수학 도구 — 벡터는 전부 [x, y, z] 배열, 단위는 미터.

export const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
export const lerp = (a, b, t) => a + (b - a) * t;
export const smooth = (a, b, x) => {
	const t = clamp((x - a) / (b - a));
	return t * t * (3 - 2 * t);
};
export const gauss = (x, s) => Math.exp(-(x * x) / (2 * s * s));
/** 0→1→0→1… 반복 무늬가 이음매에서 뒤집히지 않게 접어서 쓴다 */
export const wave = (t) => 1 - Math.abs((t % 2) - 1);
export const TAU = Math.PI * 2;
export const deg = (d) => (d * Math.PI) / 180;

export const add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
export const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
export const mul = (a, k) => [a[0] * k, a[1] * k, a[2] * k];
export const mad = (a, b, k) => [a[0] + b[0] * k, a[1] + b[1] * k, a[2] + b[2] * k];
export const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
export const cross = (a, b) => [
	a[1] * b[2] - a[2] * b[1],
	a[2] * b[0] - a[0] * b[2],
	a[0] * b[1] - a[1] * b[0],
];
export const len = (a) => Math.hypot(a[0], a[1], a[2]);
export const norm = (a) => {
	const l = len(a) || 1;
	return [a[0] / l, a[1] / l, a[2] / l];
};
export const mix = (a, b, t) => [lerp(a[0], b[0], t), lerp(a[1], b[1], t), lerp(a[2], b[2], t)];

/** 정해 둔 씨앗에서 늘 같은 순서로 나오는 난수. */
export function rng(seed) {
	let s = seed >>> 0;
	return () => {
		s = (s + 0x6d2b79f5) >>> 0;
		let t = Math.imul(s ^ (s >>> 15), 1 | s);
		t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
		return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
	};
}

/**
 * [[x, y], ...] 표를 매끈한 함수로 바꾼다(단조 3차 보간).
 * 넘침(overshoot)이 없어서 시트에서 잰 폭·깊이 표를 그대로 넣을 수 있다.
 */
export function curve(table) {
	const pts = [...table].sort((a, b) => a[0] - b[0]);
	const n = pts.length;
	const x = pts.map((p) => p[0]);
	const y = pts.map((p) => p[1]);
	const d = [];
	for (let i = 0; i < n - 1; i++) d.push((y[i + 1] - y[i]) / (x[i + 1] - x[i]));
	const m = new Array(n).fill(0);
	for (let i = 1; i < n - 1; i++) {
		if (d[i - 1] * d[i] > 0) {
			const h0 = x[i] - x[i - 1];
			const h1 = x[i + 1] - x[i];
			const w1 = 2 * h1 + h0;
			const w2 = h1 + 2 * h0;
			m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i]);
		}
	}
	m[0] = d[0];
	m[n - 1] = d[n - 2];
	return (q) => {
		if (q <= x[0]) return y[0];
		if (q >= x[n - 1]) return y[n - 1];
		// q가 놓인 구간 i를 반씩 좁혀 찾는다
		let i = 0;
		for (let hi = n - 2; i < hi; ) {
			const mid = (i + hi) >> 1;
			if (q > x[mid + 1]) i = mid + 1;
			else hi = mid;
		}
		const h = x[i + 1] - x[i];
		const t = (q - x[i]) / h;
		const t2 = t * t;
		const t3 = t2 * t;
		return (
			(2 * t3 - 3 * t2 + 1) * y[i] +
			(t3 - 2 * t2 + t) * h * m[i] +
			(-2 * t3 + 3 * t2) * y[i + 1] +
			(t3 - t2) * h * m[i + 1]
		);
	};
}

/** f를 a~b에서 폭 spread만큼 고르게 평균 낸 곡선. 표의 마디마다 휜 정도가 튀는 버릇이 사라진다 */
export function even(f, a, b, spread) {
	const n = Math.ceil((b - a) / (spread / 12));
	const list = Array.from({ length: n + 1 }, (_, i) => {
		let [sum, all] = [0, 0];
		for (let k = -3; k <= 3; k += 0.25) {
			const w = gauss(k, 1);
			sum += w * f(lerp(a, b, i / n) + k * spread);
			all += w;
		}
		return sum / all;
	});
	return (x) => {
		const q = clamp((x - a) / (b - a)) * n;
		const i = Math.min(n - 1, Math.floor(q));
		return lerp(list[i], list[i + 1], q - i);
	};
}

/** 점들을 지나는 곡선(구심 Catmull–Rom). t 0~1은 길이 비율이라 간격이 고르다. */
export function spline(points, dim = 3) {
	const P = points.map((p) => p.slice(0, dim));
	const n = P.length;
	const sq = (a, b) => a.reduce((s, v, k) => s + (v - b[k]) ** 2, 0);
	const ends = (a, b) => a.map((v, k) => 2 * v - b[k]);
	const Q = [ends(P[0], P[1]), ...P, ends(P[n - 1], P[n - 2])];
	const seg = (i, u) => {
		const [p0, p1, p2, p3] = [Q[i], Q[i + 1], Q[i + 2], Q[i + 3]];
		const d1 = Math.max(1e-6, Math.pow(sq(p0, p1), 0.25));
		const d2 = Math.max(1e-6, Math.pow(sq(p1, p2), 0.25));
		const d3 = Math.max(1e-6, Math.pow(sq(p2, p3), 0.25));
		return p1.map((_, k) => {
			const m1 = d2 * ((p1[k] - p0[k]) / d1 - (p2[k] - p0[k]) / (d1 + d2) + (p2[k] - p1[k]) / d2);
			const m2 = d2 * ((p2[k] - p1[k]) / d2 - (p3[k] - p1[k]) / (d2 + d3) + (p3[k] - p2[k]) / d3);
			const u2 = u * u;
			const u3 = u2 * u;
			return (
				(2 * u3 - 3 * u2 + 1) * p1[k] + (u3 - 2 * u2 + u) * m1 + (-2 * u3 + 3 * u2) * p2[k] + (u3 - u2) * m2
			);
		});
	};
	const N = 24;
	const table = [[0, 0]];
	let L = 0;
	let prev = P[0];
	const knots = [0];
	for (let i = 0; i < n - 1; i++) {
		for (let j = 1; j <= N; j++) {
			const p = seg(i, j / N);
			L += Math.sqrt(sq(p, prev));
			prev = p;
			table.push([L, i + j / N]);
		}
		knots.push(L);
	}
	const at = (t) => {
		const s = clamp(t) * L;
		let lo = 0;
		let hi = table.length - 1;
		while (hi - lo > 1) {
			const mid = (lo + hi) >> 1;
			if (table[mid][0] <= s) lo = mid;
			else hi = mid;
		}
		const f = (s - table[lo][0]) / Math.max(1e-9, table[hi][0] - table[lo][0]);
		const g = lerp(table[lo][1], table[hi][1], f);
		const i = Math.min(n - 2, Math.floor(g));
		return seg(i, g - i);
	};
	const tangent = (t) => {
		const a = at(Math.max(0, t - 0.004));
		const b = at(Math.min(1, t + 0.004));
		return norm(b.map((v, k) => v - a[k]).concat(dim === 2 ? [0] : []));
	};
	return { at, tangent, length: L, knots: knots.map((k) => k / L) };
}

/**
 * 곡면을 어디서 끊을지 고른다. trace[i] = i번째 자리의 길잡이 점들. 이웃한 마디를 곧게 이은 변이 곡선에서 tol 넘게 벗어나지 않도록
 * 굽은 데는 촘촘히, 곧은 데는 성기게 나누고, 간격은 갑자기 바뀌지 않는다.
 * @param o tol 허용 오차, longest · shortest 가장 긴 · 짧은 간격, tight(끝까지 남은 길이) → 그 자리의 간격 상한. 길이는 전부 trace와 같은 단위
 * @returns 고른 자리들(0 ~ trace.length - 1, 소수)
 */
export function pace(trace, { tol = 0.07, longest = 13, shortest = 1.1, tight = null } = {}) {
	const n = trace.length;
	const x = [0];
	for (let i = 1; i < n; i++) x.push(x[i - 1] + Math.max(1e-6, ...trace[i].map((p, k) => len(sub(p, trace[i - 1][k])))));
	const L = x.map((v) => Math.min(longest, tight ? tight(x[n - 1] - v) : longest));
	for (let i = 1; i < n - 1; i++)
		trace[i].forEach((p, k) => {
			const a = mul(sub(p, trace[i - 1][k]), 1 / (x[i] - x[i - 1]));
			const b = mul(sub(trace[i + 1][k], p), 1 / (x[i + 1] - x[i]));
			const bend = mul(sub(b, a), 2 / (x[i + 1] - x[i - 1]));
			const T = norm(add(a, b));
			L[i] = Math.min(L[i], Math.sqrt((8 * tol) / Math.max(1e-9, len(mad(bend, T, -dot(bend, T))))));
		});
	for (let i = 0; i < n; i++) L[i] = Math.max(shortest, L[i]);
	for (let i = 1; i < n; i++) L[i] = Math.min(L[i], L[i - 1] + 0.5 * (x[i] - x[i - 1]));
	for (let i = n - 2; i >= 0; i--) L[i] = Math.min(L[i], L[i + 1] + 0.5 * (x[i + 1] - x[i]));
	const sum = [0];
	for (let i = 1; i < n; i++) sum.push(sum[i - 1] + ((x[i] - x[i - 1]) * (1 / L[i] + 1 / L[i - 1])) / 2);
	const count = Math.max(2, Math.ceil(sum[n - 1]));
	let i = 1;
	return Array.from({ length: count + 1 }, (_, j) => {
		if (j === count) return n - 1;
		const want = (sum[n - 1] * j) / count;
		while (sum[i] < want) i++;
		return i - 1 + (want - sum[i - 1]) / (sum[i] - sum[i - 1]);
	});
}
