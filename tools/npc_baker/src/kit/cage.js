// 굵은 틀(사각형 그물)을 짜고 Catmull–Clark로 부드럽게 나누는 공용 도구. 손과 발에 쓴다. 길이 단위는 넘겨주는 대로 따른다
import { add, mix, mul, norm, sub } from '../util.js';

/** 사각형 그물을 한 번 부드럽게 나눈다(열린 가장자리 지원). */
export function catmullClark(V, Q) {
	const key = (a, b) => (a < b ? a + '_' + b : b + '_' + a);
	const F = Q.map((q) => mul(q.reduce((s, i) => add(s, V[i]), [0, 0, 0]), 0.25));
	const E = new Map();
	Q.forEach((q, f) =>
		q.forEach((a, k) => {
			const b = q[(k + 1) % 4];
			const e = E.get(key(a, b)) || { a, b, f: [] };
			e.f.push(f);
			E.set(key(a, b), e);
		}),
	);
	const vf = V.map(() => []);
	Q.forEach((q, f) => q.forEach((i) => vf[i].push(f)));
	const ve = V.map(() => []);
	for (const e of E.values()) {
		ve[e.a].push(e);
		ve[e.b].push(e);
	}
	const out = V.map((p, i) => {
		const edge = ve[i].filter((e) => e.f.length === 1);
		if (edge.length) {
			let s = mul(p, 6);
			for (const e of edge) s = add(s, V[e.a === i ? e.b : e.a]);
			return mul(s, 1 / (6 + edge.length));
		}
		const n = vf[i].length;
		const f = mul(vf[i].reduce((s, k) => add(s, F[k]), [0, 0, 0]), 1 / n);
		const r = mul(ve[i].reduce((s, e) => add(s, mix(V[e.a], V[e.b], 0.5)), [0, 0, 0]), 1 / ve[i].length);
		return mul(add(add(f, mul(r, 2)), mul(p, n - 3)), 1 / n);
	});
	const fi = F.map((p) => out.push(p) - 1);
	for (const e of E.values()) {
		const m = mix(V[e.a], V[e.b], 0.5);
		e.i = out.push(e.f.length === 1 ? m : mul(add(mul(m, 2), add(F[e.f[0]], F[e.f[1]])), 0.25)) - 1;
	}
	const R = [];
	Q.forEach((q, f) =>
		q.forEach((a, k) => {
			const e1 = E.get(key(a, q[(k + 1) % 4])).i;
			const e0 = E.get(key(q[(k + 3) % 4], a)).i;
			R.push([a, e1, fi[f], e0]);
		}),
	);
	return [out, R];
}

/** 틀을 짜는 도구: V 꼭짓점, Q 사각형 */
export function makeCage() {
	const V = [];
	const Q = [];
	const vert = (p) => V.push(p) - 1;
	/** 두 고리를 사각형으로 잇는다. hole번째 칸은 비워 둔다(엄지가 나오는 구멍) */
	function link(a, b, hole = -1) {
		for (let k = 0; k < a.length; k++) {
			if (hole === k) continue;
			const e = (k + 1) % a.length;
			Q.push([a[k], b[k], b[e], a[e]]);
		}
	}
	/**
	 * 네모난 뿌리에서 손가락 하나를 뽑아낸다.
	 * @param base 뿌리의 네 점
	 * @param stations [가운데 자리, 옆 반폭, 앞뒤 반폭(없으면 같음)]들. 마지막 자리에서 막는다
	 * @param frame (진행 방향, 몇째 자리) → [옆 방향, 앞뒤 방향]
	 */
	function digit(base, stations, frame) {
		let prev = base;
		stations.forEach(([c, s, s2 = s], j) => {
			const a = j ? stations[j - 1][0] : null;
			const b = stations[Math.min(j + 1, stations.length - 1)][0];
			const [e1, e2] = frame(norm(sub(b, a || c)), j);
			const corner = (x, y) => vert(add(c, add(mul(e1, x * s), mul(e2, y * s2))));
			const ring = [corner(1, 1), corner(-1, 1), corner(-1, -1), corner(1, -1)];
			link(prev, ring);
			prev = ring;
		});
		Q.push([prev[0], prev[3], prev[2], prev[1]]);
	}
	return { V, Q, vert, link, digit };
}

/** 틀을 n번 나누고, 꼭짓점을 한 번 더 나눴을 때의 자리로 옮긴다. 나온 사각형은 처음 사각형마다 4ⁿ개씩 차례로 놓인다 */
export function soften({ V, Q }, n = 2) {
	let [P, F] = [V, Q];
	for (let i = 0; i < n; i++) [P, F] = catmullClark(P, F);
	return { V: catmullClark(P, F)[0].slice(0, P.length), Q: F, each: 4 ** n };
}

/**
 * 나눈 뒤의 겉면이 적어 둔 꼭짓점 자리를 지나가도록 틀을 미리 부풀린다. 시트에서 잰 자리를 그대로 적을 수 있다.
 * @param rounds 되풀이하는 횟수. 적을수록 매끈하고 많을수록 정확하다
 */
export function fitted({ V, Q }, rounds = 4) {
	let P = V;
	for (let k = 0; k < rounds; k++) {
		const [A, B] = catmullClark(P, Q);
		const now = catmullClark(A, B)[0];
		P = P.map((p, i) => add(p, sub(V[i], now[i])));
	}
	return { V: P, Q };
}

/** 열린 가장자리의 꼭짓점들을 이어진 순서대로 늘어놓는다. 가장자리가 하나인 그물에 쓴다 */
export function rimOf(Q) {
	const next = new Map();
	const twin = new Set(Q.flatMap((q) => q.map((a, k) => a + '_' + q[(k + 1) % 4])));
	for (const q of Q) q.forEach((a, k) => !twin.has(q[(k + 1) % 4] + '_' + a) && next.set(a, q[(k + 1) % 4]));
	const first = next.keys().next().value;
	const out = [first];
	while (next.get(out[out.length - 1]) !== first) out.push(next.get(out[out.length - 1]));
	return out;
}
