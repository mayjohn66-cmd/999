// 입체 식의 겉면 위에 살갗과 옷감의 그물을 짜는 공용 도구. 길이는 mm로 다루고, 메쉬에는 m로 담는다.
import { add, clamp, cross, dot, len, mad, mix, mul, norm, pace, smooth, spline, sub } from '../util.js';

/** 입체 식이 커지는 쪽(바깥)과 그 빠르기 */
export const slope = (field, [x, y, z], h = 0.35) => mul([field(x + h, y, z) - field(x - h, y, z), field(x, y + h, z) - field(x, y - h, z), field(x, y, z + h) - field(x, y, z - h)], 0.5 / h);

/** 겉면 가까이의 점을 기울기를 따라 옮겨, 겉면에서 level만큼 떠 있는 자리에 놓는다 */
export function settle(field, p, level = 0, n = 8) {
	for (let i = 0; i < n; i++) {
		const d = field(...p) - level;
		if (Math.abs(d) < 0.004) break;
		const g = slope(field, p);
		const l = dot(g, g);
		if (l < 1e-3) break;
		p = mad(p, g, -clamp(d / l, -9, 9));
	}
	return p;
}

/**
 * 겉면 위를 지나는 선(옷 가장자리, 이음선). 가운데 면(x = 0)에서 시작하고 끝나면 거기서 좌우로 매끈하게 이어지고, 아니면 한 바퀴 도는 고리다.
 * @param away 자리 → 그 자리에서 바깥으로 볼 방향. 옆으로 옮길 때 +가 이쪽이다
 * @returns at(k) 0~1은 길이 비율, side(k) away 쪽 방향, off(k, d, lift) 선에서 겉면을 따라 그쪽으로 d, 겉면에서 lift만큼 뜬 자리, knots 넘겨준 점마다의 k
 */
export function seam(field, points, away) {
	const pts = points.map((p) => settle(field, p));
	const half = Math.abs(points[0][0]) < 1e-9; // 반쪽만 적은 선. 아니면 한 바퀴 돌아 처음 자리에서 끝나는 선
	const flip = ([x, y, z]) => [-x, y, z];
	const last = pts.length - 1;
	const s = spline(half ? [flip(pts[1]), ...pts, flip(pts[last - 1])] : [pts[last - 1], ...pts, pts[1]]);
	const [k0, k1] = [s.knots[1], s.knots[last + 1]];
	const on = (k) => clamp(k) * (k1 - k0) + k0;
	const middle = (k, p) => (half && (k <= 0 || k >= 1) ? [0, p[1], p[2]] : p);
	const at = (k) => middle(k, settle(field, s.at(on(k))));
	/** 겉면을 따라 away 쪽으로 나가는 방향 */
	function side(k, p = at(k)) {
		const v = norm(cross(norm(slope(field, p)), s.tangent(on(k))));
		const d = dot(v, away(p)) > 0 ? v : mul(v, -1);
		return half && (k <= 0 || k >= 1) ? norm([0, d[1], d[2]]) : d;
	}
	function off(k, d, lift = 0) {
		const p = at(k);
		const q = settle(field, mad(p, side(k, p), d));
		return middle(k, lift ? mad(q, norm(slope(field, q)), lift) : q);
	}
	return { at, side, off, length: s.length * (k1 - k0), knots: s.knots.slice(1, -1).map((k) => (k - k0) / (k1 - k0)) };
}

/** path(i, t)를 rows줄로 나눠 자리의 표로 만든다. at[줄][칸] */
export const lay = (path, cols, rows) => Array.from({ length: rows + 1 }, (_, j) => Array.from({ length: cols + 1 }, (_, i) => path(i, j / rows)));

/**
 * 그물 안쪽의 점들을 이웃의 가운데로 옮기고 다시 겉면에 앉히기를 되풀이한다. 몰리거나 접힌 칸이 고르게 펴진다. 위아래 가장자리 줄은 그대로 둔다.
 * @param at 자리의 표(mm). 이 표를 고친다
 * @param onto 자리 → 겉면에 앉힌 자리
 * @param o ring true면 한 바퀴 돌아 만나는 그물, false면 양 끝 줄이 가운데 면(x = 0)에 있는 왼쪽 반쪽. much(칸) → 옮기는 정도(0~1). 깊은 골에 놓인 세로줄은 옮기면 골 바닥에 몰리므로 0으로 둔다
 */
export function relax(at, onto, { ring = false, rounds = 14, much = null } = {}) {
	const n = at[0].length - 1;
	const over = ([x, y, z]) => [-x, y, z];
	for (let k = 0; k < rounds; k++)
		for (let j = 1; j < at.length - 1; j++) {
			const row = at[j];
			for (let i = 0; i < (ring ? n : n + 1); i++) {
				const l = i ? row[i - 1] : ring ? row[n - 1] : over(row[1]);
				const r = i < n ? row[i + 1] : over(row[n - 1]);
				const [u, d] = [at[j - 1][i], at[j + 1][i]];
				const k = much ? much(i) : 1;
				if (!k) continue;
				const q = [0, 1, 2].map((c) => (l[c] + r[c] + u[c] + d[c]) / 4);
				row[i] = onto(k === 1 ? q : mix(row[i], q, k));
				if (ring && i === 0) row[n] = row[0];
			}
		}
	return at;
}

/** 길을 끊을 자리들(0~1). 세로줄들이 굽은 정도를 함께 본다. path(i, t) → 자리(mm), 나머지는 pace와 같다 */
export function stops(path, cols, { probe = 2, steps = 48, tol = 0.09, longest = 12, shortest = 2 } = {}) {
	const seen = Array.from({ length: Math.floor(cols / probe) + 1 }, (_, k) => k * probe);
	const trace = Array.from({ length: steps + 1 }, (_, s) => seen.map((i) => path(i, s / steps)));
	return pace(trace, { tol, longest, shortest }).map((s) => s / steps);
}

/**
 * 그물 한 장을 짠다. 세로줄은 cols + 1개, 가로줄은 rows의 수만큼.
 * @param rows (i) → 자리(mm)들. 옷 가장자리의 줄에는 side를 달아 둔다(hem): 법선은 면에서 구하고, 외곽선은 side(i) 쪽으로 벌어진다
 * @param vert (p mm, i, j) → { uv, w, line, bias, shade, … }
 * @param normal (p mm) → 바깥 방향. 면 나눔에 그늘이 흔들리지 않게 법선으로 쓴다
 */
export function weave(part, cols, rows, vert, normal) {
	const base = part.P.length;
	const start = part.I.length;
	const at = rows.map((row) => Array.from({ length: cols + 1 }, (_, i) => row(i)));
	part.grid(cols, rows.length - 1, (u, v, i, j) => ({ ...vert(at[j][i], i, j), ...(rows[j].side && { line: rows[j].line, calm: rows[j].calm || 0 }), p: mul(at[j][i], 0.001) }));
	const fixed = (part.fixed ||= new Map());
	const wide = (part.wide ||= new Map());
	rows.forEach((row, j) => at[j].forEach((p, i) => (row.side ? wide.set(base + j * (cols + 1) + i, row.side(i)) : fixed.set(base + j * (cols + 1) + i, normal(p)))));
	// 면이 바깥을 보게 뒤집는다
	let sum = 0;
	for (let t = start; t < part.I.length; t += 3) {
		const [a, b, c] = [part.I[t], part.I[t + 1], part.I[t + 2]];
		const n = fixed.get(a) || fixed.get(b) || fixed.get(c) || wide.get(a);
		if (n) sum += dot(cross(sub(part.P[b], part.P[a]), sub(part.P[c], part.P[a])), n);
	}
	if (sum < 0) for (let t = start; t < part.I.length; t += 3) [part.I[t + 1], part.I[t + 2]] = [part.I[t + 2], part.I[t + 1]];
	return at;
}

/**
 * 법선을 계산하고, 겉면 식을 아는 정점은 식의 기울기로 바꾼다.
 * @param rounds 그늘 계산에 쓰는 법선만 이웃과 섞는 횟수. 겉면의 잔굴곡이 그늘 경계를 구불구불하게 만들지 않는다
 * @param much (자리 mm) → 섞은 법선을 쓰는 정도(0~1)
 */
export function finish(part, rounds = 0, much = () => 1) {
	part.normals();
	for (const [i, n] of part.fixed || []) part.N[i] = part.H[i] = n;
	if (rounds) blend(part, rounds, much);
	for (const [i, d] of part.wide || []) part.H[i] = d;
	delete part.fixed;
	delete part.wide;
	return part;
}
function blend(part, rounds, much) {
	const id = new Map();
	const spot = part.P.map((p, i) => {
		if (part.wide?.has(i)) return -1; // 옷 가장자리의 말린 두께는 빼 둔다
		const key = p.map((v) => Math.round(v * 2e5)).join();
		if (!id.has(key)) id.set(key, id.size);
		return id.get(key);
	});
	const near = Array.from({ length: id.size }, () => new Set());
	for (let t = 0; t < part.I.length; t += 3)
		for (let k = 0; k < 3; k++) {
			const [a, b] = [spot[part.I[t + k]], spot[part.I[t + ((k + 1) % 3)]]];
			if (a >= 0 && b >= 0 && a !== b) near[a].add(b), near[b].add(a);
		}
	const flat = new Array(id.size).fill(false); // 좌우가 만나는 가운데 면
	let now = Array.from({ length: id.size }, () => [0, 0, 0]);
	part.P.forEach((p, i) => {
		if (spot[i] < 0) return;
		now[spot[i]] = add(now[spot[i]], part.N[i]);
		flat[spot[i]] = Math.abs(p[0]) < 1e-7;
	});
	for (let r = 0; r <= rounds; r++) {
		if (r) now = now.map((n, i) => [...near[i]].reduce((s, j) => add(s, now[j]), n));
		now = now.map((n, i) => norm(flat[i] ? [0, n[1], n[2]] : n));
	}
	part.P.forEach((p, i) => {
		if (spot[i] >= 0) part.N[i] = norm(mix(part.N[i], now[spot[i]], much(mul(p, 1000))));
	});
}

/**
 * 얇은 천의 가장자리에 말린 두께와 선을 두른다. 살에 붙은 천은 두께가 선 굵기보다 얇아서, 법선대로 부풀린 외곽선은 살 속에 묻힌다.
 * 그래서 선을 살과 나란히 옆으로만 벌리고, 정면으로 보이는 두께에는 선의 색을 칠한다. 어느 쪽에서 봐도 천 끝에 제 굵기의 선이 붙는다.
 * @param spot (i) → { p 천 끝의 자리, n 바깥, side 천 끝에서 나가는 방향, up 살에서 뜬 높이, floor 천 끝이 다른 옷 위에 놓일 때 그 옷의 높이 }
 * @param vert (p mm, i, j) → { uv 선 색의 칸, w, … }
 */
export function hem(part, cols, spot, vert) {
	const row = (d, h, line) => Object.assign((i) => {
		const { p, n, side, up, floor = 0 } = spot(i);
		return mad(mad(p, side, d), n, h === null ? 0 : floor + h - up);
	}, { side: (i) => (h === null ? spot(i).n : spot(i).side), line, calm: h === null ? 2 : 0 }); // 첫 줄은 천의 마지막 줄과 같아야 선이 이어진다
	weave(part, cols, [row(0, null, 1), row(0.5, 1.5, 1), row(0, 0.8, 0.03)], vert, (p) => p);
}

/** 왼쪽 반쪽(+x)에 오른쪽 반쪽을 붙인다. flip(uv) → 오른쪽의 그림 자리 */
export function whole(half, flip) {
	const twin = half.mirror(half.name);
	twin.UV = twin.UV.map(flip);
	return half.merge(twin);
}

/**
 * 납작하게 눌린 삼각형을 없앤다: 가장 긴 변을 지우고, 맞은편 면과 함께 다른 대각선으로 다시 가른다. 자리와 법선은 그대로다.
 * 이런 면은 외곽선으로 부풀릴 때 아무 쪽으로나 벌어져서 겉면 위에 짧은 줄로 보인다.
 * @param thin 가장 긴 변에 대한 높이의 비율. 이보다 납작하면 다시 가른다
 */
export function unsliver(part, thin = 0.05) {
	const { P, I } = part;
	const flat = (t) => {
		const [a, b, c] = t.map((i) => P[i]);
		const long = Math.max(len(sub(a, b)), len(sub(b, c)), len(sub(c, a)));
		return len(cross(sub(b, a), sub(c, a))) / (long * long);
	};
	for (let round = 0; round < 6; round++) {
		const side = new Map();
		for (let t = 0; t < I.length; t += 3) for (let k = 0; k < 3; k++) side.set(`${I[t + k]}>${I[t + ((k + 1) % 3)]}`, t);
		const done = new Set();
		for (let t = 0; t < I.length; t += 3) {
			const me = [I[t], I[t + 1], I[t + 2]];
			if (done.has(t) || flat(me) >= thin) continue;
			const d = me.map((i, k) => len(sub(P[i], P[me[(k + 1) % 3]])));
			const k = d.indexOf(Math.max(...d));
			const [a, b, c] = [me[k], me[(k + 1) % 3], me[(k + 2) % 3]];
			const other = side.get(`${b}>${a}`);
			if (other === undefined || done.has(other)) continue;
			const far = [0, 1, 2].map((j) => I[other + j]).find((i) => i !== a && i !== b);
			const [one, two] = [[c, a, far], [far, b, c]];
			if (Math.min(flat(one), flat(two)) <= Math.min(flat(me), flat([b, a, far]))) continue; // 더 나아질 때만
			one.forEach((i, j) => (I[t + j] = i));
			two.forEach((i, j) => (I[other + j] = i));
			done.add(t).add(other);
		}
		if (!done.size) break;
	}
	return part;
}

/** 같은 자리의 정점을 하나로 보고 이웃을 찾는다. 그림이 갈라지는 이음새도 이어진 것으로 다룬다 */
function neighbours({ P, I }) {
	const id = new Map();
	const spot = P.map((p) => {
		const key = p.map((v) => Math.round(v * 2e5)).join();
		if (!id.has(key)) id.set(key, id.size);
		return id.get(key);
	});
	const near = Array.from({ length: id.size }, () => new Map()); // 자리 번호 → 정점 번호
	for (let t = 0; t < I.length; t += 3)
		for (let k = 0; k < 3; k++) {
			const [a, b] = [I[t + k], I[t + ((k + 1) % 3)]];
			if (spot[a] === spot[b]) continue;
			near[spot[a]].set(spot[b], b);
			near[spot[b]].set(spot[a], a);
		}
	return P.map((_, i) => [...near[spot[i]].values()]);
}

/** 두 그물을 이은 자리에서 꺾인 윤곽을 편다: 점을 이웃의 가운데로 조금씩 옮긴다. much(자리 mm) → 옮기는 정도(0~1). 법선을 구하기 전에 부른다 */
export function ease(part, much, rounds = 4) {
	const near = neighbours(part);
	const k = part.P.map((p) => much(mul(p, 1000)));
	for (let r = 0; r < rounds; r++) part.P = part.P.map((p, i) => (k[i] > 0 ? mix(p, mul(near[i].reduce((s, j) => add(s, part.P[j]), [0, 0, 0]), 1 / near[i].length), 0.5 * k[i]) : p));
	return part;
}

/**
 * 손가락 사이처럼 좁게 파인 골에서는 양쪽에서 부푼 외곽선이 서로를 뚫고 나와 검은 조각으로 보인다. 골의 선을 조금 뒤로 물려(calm: 2) 살 뒤에 숨긴다.
 * 뒤가 트인 윤곽에는 선이 그대로 남는다. 법선이 계산돼 있어야 한다.
 * @param deep [시작, 끝] 골이 굽은 정도(1/mm). 끝보다 좁게 굽었으면 다 물린다
 */
export function sinkHollows(part, deep = [0.03, 0.09]) {
	const near = neighbours(part);
	const bend = part.P.map((p, i) => Math.max(0, ...near[i].map((j) => {
		const d = mul(sub(part.P[j], p), 1000);
		return (2 * dot(d, part.H[i])) / dot(d, d);
	})));
	part.K = part.K.map((v, i) => (v > 0 ? v : Math.min(v, -2 * smooth(...deep, Math.max(bend[i], ...near[i].map((j) => bend[j] * 0.8))))));
	return part;
}
