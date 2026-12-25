// 눈에 안 띄는 만큼만 점을 걷어 내는 정리 도구.
// 점 하나를 이웃한 점으로 끌어다 합치는 일을 되풀이한다. 걷어 낸 점은 그 자리를 덮은 면에 달아 두었다가, 다음에 합칠 때마다 새 면이
// 처음의 자리 · 그림 자리 · 법선 · 뼈 무게에서 얼마나 벌어지는지 다시 잰다. 그래서 몇 번을 합쳐도 오차가 쌓이지 않는다.
// 남은 점은 모두 처음의 점 그대로다. 그림이 갈라지는 이음새와 열린 가장자리는 그 선을 따라서만 합친다.

const spotKey = (p) => `${Math.round(p[0] * 2e5)},${Math.round(p[1] * 2e5)},${Math.round(p[2] * 2e5)}`;
const same = (a, b, eps) => a === b || (Array.isArray(a) && Array.isArray(b) && a.length === b.length && a.every((v, i) => (Array.isArray(v) ? same(v, b[i], eps) : typeof v === 'number' ? Math.abs(v - b[i]) <= eps : v === b[i])));

/** 삼각형 abc에서 점 p에 가장 가까운 자리의 무게를 out에 적고, 거리의 제곱을 돌려준다. X는 자리 표, 나머지는 번호 */
function nearest(X, p, a, b, c, out) {
	p *= 3, a *= 3, b *= 3, c *= 3;
	const ax = X[a], ay = X[a + 1], az = X[a + 2];
	const ux = X[b] - ax, uy = X[b + 1] - ay, uz = X[b + 2] - az;
	const vx = X[c] - ax, vy = X[c + 1] - ay, vz = X[c + 2] - az;
	const px = X[p] - ax, py = X[p + 1] - ay, pz = X[p + 2] - az;
	const uu = ux * ux + uy * uy + uz * uz, uv = ux * vx + uy * vy + uz * vz, vv = vx * vx + vy * vy + vz * vz;
	const d1 = ux * px + uy * py + uz * pz, d2 = vx * px + vy * py + vz * pz;
	const d3 = d1 - uu, d4 = d2 - uv, d5 = d1 - uv, d6 = d2 - vv; // b와 c에서 잰 값
	const va = d3 * d6 - d5 * d4, vb = d5 * d2 - d1 * d6, vc = d1 * d4 - d3 * d2;
	let v = 0, w = 0;
	if (d1 <= 0 && d2 <= 0) v = 0;
	else if (d3 >= 0 && d4 <= d3) v = 1;
	else if (d6 >= 0 && d5 <= d6) w = 1;
	else if (vc <= 0 && d1 >= 0 && d3 <= 0) v = d1 / (d1 - d3);
	else if (vb <= 0 && d2 >= 0 && d6 <= 0) w = d2 / (d2 - d6);
	else if (va <= 0 && d4 - d3 >= 0 && d5 - d6 >= 0) w = (d4 - d3) / (d4 - d3 + (d5 - d6)), v = 1 - w;
	else v = vb / (va + vb + vc), w = vc / (va + vb + vc);
	out[0] = 1 - v - w, out[1] = v, out[2] = w;
	const x = px - ux * v - vx * w, y = py - uy * v - vy * w, z = pz - uz * v - vz * w;
	return x * x + y * y + z * z;
}

/**
 * @param near 겉면에서 벌어져도 되는 거리(mm)
 * @param spot 그림 자리가 밀려도 되는 거리(텍스처 전체를 1로 본 길이)
 * @param turn 법선이 틀어져도 되는 각(도)
 * @param weight 뼈 무게가 달라져도 되는 몫
 */
export function thin(part, { near = 0.2, spot = 5e-4, turn = 4, weight = 0.03 } = {}) {
	const { P, UV, N, H, L, K, S, W, T, SH, IK } = part;
	const n = P.length;

	// ── 같은 자리의 점을 묶고, 내용까지 같은 점은 하나로 합친다
	const ids = new Map();
	const node = new Int32Array(n); // 점 → 자리
	const twin = new Int32Array(n); // 점 → 대신 쓸 점
	const homes = [];
	for (let i = 0; i < n; i++) {
		const key = spotKey(P[i]);
		if (!ids.has(key)) ids.set(key, homes.push([]) - 1);
		node[i] = ids.get(key);
		const home = homes[node[i]];
		const like = home.find((j) => same(UV[i], UV[j], 1e-6) && same(N[i], N[j], 1e-3) && same(H[i], H[j], 1e-3) && Math.abs(L[i] - L[j]) + Math.abs(K[i] - K[j]) + Math.abs(S[i] - S[j]) < 1e-3 && same(W[i], W[j], 1e-4) && same(T[i], T[j], 0) && same(SH?.[i], SH?.[j], 0) && IK?.[i] === IK?.[j]);
		twin[i] = like ?? i;
		if (like === undefined) home.push(i);
	}
	const X = new Float64Array(n * 3);
	P.forEach((p, i) => p.forEach((v, c) => (X[i * 3 + c] = v * 1000)));
	// 한 줄로 편 성질들과 저마다의 허용치: 그림 자리 2, 법선 3, 외곽선 방향 3, 선 굵기, 물러남, 문턱, 뼈들
	const bones = [...new Set(W.flatMap((w) => (w || []).map(([b]) => b)))];
	const M = 11 + bones.length;
	const A = new Float32Array(n * M);
	const rad = (turn * Math.PI) / 180;
	for (let i = 0; i < n; i++) {
		const o = i * M;
		A.set([UV[i][0] / spot, UV[i][1] / spot, ...N[i].map((v) => v / rad), ...H[i].map((v) => v / rad / 2), L[i] / 0.08, K[i] / 0.4, S[i] / 0.02], o);
		const sum = (W[i] || []).reduce((s, [, k]) => s + k, 0);
		for (const [b, k] of W[i] || []) A[o + 11 + bones.indexOf(b)] += k / sum / weight;
	}
	const bar = new Float64Array(3);
	const GROUPS = [2, 3, 3, ...new Array(M - 8).fill(1)]; // 한 묶음은 길이로 잰다
	/** 점 w가 면 abc에서 벌어진 정도의 제곱. 1이면 허용치. best보다 나빠지면 그만둔다 */
	const gap = (w, a, b, c, best) => {
		let worst = nearest(X, w, a, b, c, bar) / (near * near);
		let o = w * M, p = a * M, q = b * M, r = c * M;
		const x = bar[0], y = bar[1], z = bar[2];
		for (let g = 0; g < GROUPS.length && worst < best; g++) {
			let s = 0;
			for (let k = GROUPS[g]; k > 0; k--) {
				const d = A[o++] - A[p++] * x - A[q++] * y - A[r++] * z;
				s += d * d;
			}
			if (s > worst) worst = s;
		}
		return worst;
	};

	// ── 면과 이웃
	const I = [];
	for (let t = 0; t < part.I.length; t += 3) {
		const f = [0, 1, 2].map((k) => twin[part.I[t + k]]);
		if (node[f[0]] !== node[f[1]] && node[f[1]] !== node[f[2]] && node[f[2]] !== node[f[0]]) I.push(...f);
	}
	const alive = new Uint8Array(I.length / 3).fill(1);
	const held = Array.from(alive, () => []); // 면 → 그 면이 덮고 있는 걷어 낸 점들
	const fans = homes.map(() => []); // 자리 → 둘러싼 면들
	I.forEach((w, k) => fans[node[w]].push((k / 3) | 0));
	const corner = (t, v) => (node[I[t * 3]] === v ? 0 : node[I[t * 3 + 1]] === v ? 1 : node[I[t * 3 + 2]] === v ? 2 : -1);
	/** 자리 v를 두른 이웃 → 그 변을 함께 쓰는 면의 수 */
	const rings = homes.map(() => null);
	const ringOf = (v) => {
		if (rings[v]) return rings[v];
		const ring = new Map();
		for (const t of fans[v]) for (let k = 0; k < 3; k++) {
			const u = node[I[t * 3 + k]];
			if (u !== v) ring.set(u, (ring.get(u) || 0) + 1);
		}
		return (rings[v] = ring);
	};
	/** 면의 [넓이 방향 × 2, 그 길이, 가름한 정도]를 out에 적는다. 가름한 정도는 정삼각형이 1 */
	const plane = (a, b, c, out, o) => {
		a *= 3, b *= 3, c *= 3;
		const ux = X[b] - X[a], uy = X[b + 1] - X[a + 1], uz = X[b + 2] - X[a + 2];
		const vx = X[c] - X[a], vy = X[c + 1] - X[a + 1], vz = X[c + 2] - X[a + 2];
		const x = uy * vz - uz * vy, y = uz * vx - ux * vz, z = ux * vy - uy * vx;
		const size = Math.sqrt(x * x + y * y + z * z);
		const sides = 2 * (ux * ux + uy * uy + uz * uz + vx * vx + vy * vy + vz * vz - ux * vx - uy * vy - uz * vz);
		out[o] = x, out[o + 1] = y, out[o + 2] = z, out[o + 3] = size, out[o + 4] = (2 * Math.sqrt(3) * size) / (sides || 1);
	};
	const planes = new Float64Array(alive.length * 5);
	const survey = (t) => plane(I[t * 3], I[t * 3 + 1], I[t * 3 + 2], planes, t * 5);
	alive.forEach((_, t) => survey(t));
	const next = new Float64Array(5);
	/** 면이 세 점의 법선과 나란한 정도 */
	const lean = ([a, b, c], from, o) => {
		const x = N[a][0] + N[b][0] + N[c][0], y = N[a][1] + N[b][1] + N[c][1], z = N[a][2] + N[b][2] + N[c][2];
		return (x * from[o] + y * from[o + 1] + z * from[o + 2]) / (Math.sqrt(x * x + y * y + z * z) * from[o + 3] || 1);
	};
	const flatArea = (a, b, c) => (UV[b][0] - UV[a][0]) * (UV[c][1] - UV[a][1]) - (UV[b][1] - UV[a][1]) * (UV[c][0] - UV[a][0]);

	/** 자리 v를 이웃 u로 합치면 가장 많이 벌어지는 정도. 합칠 수 없으면 무한대. limit보다 나쁘면 끝까지 재지 않는다 */
	function judge(v, u, ring, open, limit, plan = null) {
		const shared = ring.get(u);
		if (open ? shared !== 1 : shared !== 2) return Infinity;
		const seats = new Map(); // v의 점 → 합쳐질 u의 점
		const others = [];
		for (const t of fans[v]) {
			const k = corner(t, u);
			if (k < 0) {
				others.push(t);
				continue;
			}
			const [w, x] = [I[t * 3 + corner(t, v)], I[t * 3 + k]];
			if ((seats.get(w) ?? x) !== x || !same(SH?.[w], SH?.[x], 0) || !same(T[w], T[x], 0) || IK?.[w] !== IK?.[x]) return Infinity;
			seats.set(w, x);
		}
		let both = 0;
		for (const x of ringOf(u).keys()) if (ring.has(x)) both++;
		if (both !== shared || !others.length) return Infinity;
		const faces = [];
		let shape = 1;
		for (const t of others) {
			const f = [I[t * 3], I[t * 3 + 1], I[t * 3 + 2]];
			const k = corner(t, v);
			if (!seats.has(f[k])) return Infinity;
			const g = [...f];
			g[k] = seats.get(f[k]);
			plane(g[0], g[1], g[2], next, 0);
			const o = t * 5;
			if (planes[o] * next[0] + planes[o + 1] * next[1] + planes[o + 2] * next[2] < 0.6 * planes[o + 3] * next[3] || (next[4] < 0.06 && next[4] < planes[o + 4])) return Infinity;
			if (lean(g, next, 0) < Math.min(0.8, lean(f, planes, o))) return Infinity;
			const [s, r] = [flatArea(...f), flatArea(...g)];
			if (Math.abs(s) > 1e-9 && s * r <= 0) return Infinity;
			shape = Math.min(shape, next[4]);
			faces.push(g);
		}
		const tax = 0.12 * (1 - shape); // 가름한 면이 생기는 짝은 뒤로 미룬다
		if (tax >= limit) return Infinity;
		const most = (limit - tax) ** 2;
		let worst = 0;
		const look = (w) => {
			let best = Infinity, at = 0;
			for (let k = 0; k < faces.length; k++) {
				const f = faces[k];
				const g = gap(w, f[0], f[1], f[2], best);
				if (g < best) best = g, at = k;
			}
			plan?.push([w, others[at]]);
			if (best > worst) worst = best;
			return worst < most;
		};
		for (const w of seats.keys()) if (!look(w)) return Infinity;
		for (const t of fans[v]) for (const w of held[t]) if (!look(w)) return Infinity;
		if (plan) plan.seats = seats;
		return Math.sqrt(worst) + tax;
	}
	/** 자리 v를 합칠 가장 좋은 짝. 없으면 null */
	function offer(v) {
		if (fans[v].length < 1) return null;
		const ring = ringOf(v);
		let open = 0;
		for (const k of ring.values()) {
			if (k > 2) return null;
			open += k === 1;
		}
		if (open && open !== 2) return null;
		let [best, to] = [1, -1];
		for (const u of ring.keys()) {
			const cost = judge(v, u, ring, open, best);
			if (cost < best) [best, to] = [cost, u];
		}
		return to < 0 ? null : [best, v, to, ring, open];
	}
	function merge([, v, u, ring, open]) {
		const plan = [];
		judge(v, u, ring, open, Infinity, plan);
		for (const x of ring.keys()) rings[x] = null;
		for (const t of fans[v]) {
			held[t] = [];
			if (corner(t, u) < 0) {
				const k = t * 3 + corner(t, v);
				I[k] = plan.seats.get(I[k]);
				survey(t);
				fans[u].push(t);
			} else {
				alive[t] = 0;
				for (let k = 0; k < 3; k++) {
					const x = node[I[t * 3 + k]];
					if (x !== v) fans[x] = fans[x].filter((s) => s !== t);
				}
			}
		}
		fans[v] = [];
		rings[v] = null;
		for (const [w, t] of plan) held[t].push(w);
	}

	// ── 벌어짐이 작은 짝부터 합친다. 한 바퀴에는 서로 떨어진 자리만 고르고, 둘레가 바뀐 자리만 다시 잰다
	let ask = homes.map((_, v) => v);
	const bids = new Map();
	while (ask.length) {
		for (const v of ask) {
			const bid = offer(v);
			if (bid) bids.set(v, bid);
			else bids.delete(v);
		}
		const busy = new Set();
		for (const bid of [...bids.values()].sort((a, b) => a[0] - b[0])) {
			const [, v, , ring] = bid;
			if (busy.has(v) || [...ring.keys()].some((x) => busy.has(x))) continue;
			merge(bid);
			bids.delete(v);
			busy.add(v);
			for (const x of ring.keys()) busy.add(x);
		}
		ask = [...busy].filter((v) => fans[v].length);
	}

	// ── 남은 점만 추려 파트에 돌려놓는다
	const seat = new Map();
	const order = [];
	part.I = [];
	for (let t = 0; t < alive.length; t++) if (alive[t]) for (let k = 0; k < 3; k++) {
		const w = I[t * 3 + k];
		if (!seat.has(w)) seat.set(w, order.push(w) - 1);
		part.I.push(seat.get(w));
	}
	for (const k of ['P', 'UV', 'N', 'H', 'L', 'K', 'S', 'W', 'T', 'SH', 'IK']) if (part[k]) part[k] = order.map((w) => part[k][w]);
	for (const k in part.morph) part.morph[k] = order.map((w) => part.morph[k][w]);
	return part;
}
