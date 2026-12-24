// 그려 넣는 그늘. 빛의 방향과 상관없이 늘 그늘인 자리를 텍스처의 알파에 담아 두면, 툰 셰이더가 빛으로 생긴 그늘과 하나로 합친다.
// 색에 곱해 두는 것과 달리 두 그늘이 겹쳐도 더 어두워지지 않는다. 그림판에는 경계까지의 거리를 담아서, 가까이서 봐도 경계가 또렷하다.
import { clamp, cross, len, smooth, spline, sub } from '../util.js';

/** 경계 앞뒤로 거리를 담아 두는 폭(mm) */
const REACH = 3;
/** 이음새가 비지 않게 면 둘레로 더 칠하는 폭(px) */
const SPILL = 2;
/** 아직 어느 면도 놓이지 않은 자리 */
const BARE = 2;

/** 그늘 그림판: 1 밝은 데, 0.5 경계, 0 그늘 */
export const blankShade = (SIZE) => new Float32Array(SIZE * SIZE).fill(BARE);

/**
 * 겉면의 자리마다 그늘 속으로 얼마나 들어갔는지 물어 그림판에 옮긴다. 여러 번 부르면 그늘이 합쳐진다.
 * @param board blankShade가 만든 그림판
 * @param part 메쉬 파트. 법선이 계산돼 있어야 한다
 * @param cell 이 칸에 그림이 놓인 면만 본다
 * @param depth (자리 mm, 법선) → 경계에서 그늘 쪽으로 들어간 길이(mm). 밝은 쪽이면 음수
 */
export function castShade({ RECT, SIZE }, board, part, cell, depth) {
	const [cx, cy, cw, ch] = RECT[cell];
	const { UV, N, I } = part;
	const P = part.P.map((p) => [p[0] * 1000, p[1] * 1000, p[2] * 1000]);
	const at = P.map((p, i) => {
		const [u, v] = [UV[i][0] * SIZE - cx, UV[i][1] * SIZE - cy];
		return u >= 0 && u <= cw && v >= 0 && v <= ch ? depth(p, N[i]) : null;
	});
	const [p, n] = [[0, 0, 0], [0, 0, 0]]; // 화소마다 새로 만들지 않고 돌려쓴다
	for (let t = 0; t < I.length; t += 3) {
		const [i0, i1, i2] = [I[t], I[t + 1], I[t + 2]];
		const [d0, d1, d2] = [at[i0], at[i1], at[i2]];
		if (d0 === null || d1 === null || d2 === null) continue;
		const [a, b, c] = [P[i0], P[i1], P[i2]];
		// 면 안의 어느 자리도 가장 가까운 꼭짓점에서 가장 긴 변의 0.6배 안에 있다
		const far = REACH + 0.8 * Math.sqrt(Math.max(gap(a, b), gap(b, c), gap(c, a)));
		const flat = Math.max(d0, d1, d2) < -far ? 1 : Math.min(d0, d1, d2) > far ? 0 : null; // 경계에서 멀면 자리마다 묻지 않는다
		const [u0, v0, u1, v1, u2, v2] = [i0, i1, i2].flatMap((i) => [UV[i][0] * SIZE - 0.5, UV[i][1] * SIZE - 0.5]);
		const area = (u1 - u0) * (v2 - v0) - (v1 - v0) * (u2 - u0);
		if (Math.abs(area) < 1e-6) continue;
		// 변에서 바깥으로 SPILL만큼까지가 몫(무게)으로 얼마인가
		const out = -SPILL / Math.abs(area);
		const [s0, s1, s2] = [Math.hypot(u2 - u1, v2 - v1) * out, Math.hypot(u0 - u2, v0 - v2) * out, Math.hypot(u1 - u0, v1 - v0) * out];
		const [x0, x1] = [Math.max(cx, Math.floor(Math.min(u0, u1, u2) - SPILL)), Math.min(cx + cw - 1, Math.ceil(Math.max(u0, u1, u2) + SPILL))];
		const [y0, y1] = [Math.max(cy, Math.floor(Math.min(v0, v1, v2) - SPILL)), Math.min(cy + ch - 1, Math.ceil(Math.max(v0, v1, v2) + SPILL))];
		const [na, nb, nc] = [N[i0], N[i1], N[i2]];
		for (let y = y0; y <= y1; y++)
			for (let x = x0; x <= x1; x++) {
				const w1 = ((x - u0) * (v2 - v0) - (y - v0) * (u2 - u0)) / area;
				const w2 = ((u1 - u0) * (y - v0) - (v1 - v0) * (x - u0)) / area;
				const w0 = 1 - w1 - w2;
				if (w0 < s0 || w1 < s1 || w2 < s2) continue;
				const j = y * SIZE + x;
				if (board[j] === 0) continue;
				if (flat !== null) {
					if (flat < board[j]) board[j] = flat;
					continue;
				}
				for (let k = 0; k < 3; k++) {
					p[k] = a[k] * w0 + b[k] * w1 + c[k] * w2;
					n[k] = na[k] * w0 + nb[k] * w1 + nc[k] * w2;
				}
				const v = clamp(0.5 - depth(p, n) / (2 * REACH));
				if (v < board[j]) board[j] = v;
			}
	}
}

/** 면이 놓이지 않은 자리를 가장 가까운 면의 그늘로 채운다. 멀리서 텍스처가 줄어들 때 이음매에 밝은 줄이 섞이지 않는다 */
export function spreadShade({ RECT, SIZE }, board, cells) {
	for (const cell of cells) {
		const [x0, y0, w, h] = RECT[cell];
		const line = new Int32Array(w * h); // 채운 차례대로 줄을 세워 바깥으로 번져 나간다
		let end = 0;
		for (let y = y0; y < y0 + h; y++) for (let x = x0; x < x0 + w; x++) if (board[y * SIZE + x] !== BARE) line[end++] = y * SIZE + x;
		const spill = (from, to) => {
			if (board[to] !== BARE) return;
			board[to] = board[from];
			line[end++] = to;
		};
		for (let i = 0; i < end; i++) {
			const j = line[i];
			const x = j % SIZE;
			if (x > x0) spill(j, j - 1);
			if (x < x0 + w - 1) spill(j, j + 1);
			if (j >= (y0 + 1) * SIZE) spill(j, j - SIZE);
			if (j < (y0 + h - 1) * SIZE) spill(j, j + SIZE);
		}
	}
}
const gap = (p, q) => (p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 + (p[2] - q[2]) ** 2;

/** 색 그림에 그늘을 알파로 얹는다. 1이면 밝은 데, 0.5면 그늘(0에 가까우면 캔버스가 색을 잃는다) */
export function withShade(ctx, board) {
	const { width: w, height: h } = ctx.canvas;
	const img = ctx.getImageData(0, 0, w, h);
	for (let i = 0; i < board.length; i++) img.data[i * 4 + 3] = Math.round(127.5 + 127.5 * Math.min(1, board[i]));
	ctx.putImageData(img, 0, 0);
	return ctx.canvas;
}

/** 툰 셰이더가 없는 재질을 위해 그늘을 색에 곱한 그림을 따로 만든다. tints: 칸 이름 → 그늘에서 곱할 색 */
export function burnShade({ RECT, SIZE }, ctx, board, tints) {
	const cv = document.createElement('canvas');
	cv.width = cv.height = SIZE;
	const out = cv.getContext('2d');
	out.drawImage(ctx.canvas, 0, 0);
	for (const cell in tints) {
		const [x0, y0, w, h] = RECT[cell];
		const img = out.getImageData(x0, y0, w, h);
		for (let y = 0, i = 0; y < h; y++)
			for (let x = 0; x < w; x++, i += 4) {
				const lit = smooth(0.4, 0.6, board[(y0 + y) * SIZE + x0 + x]);
				if (lit < 1) for (let c = 0; c < 3; c++) img.data[i + c] *= tints[cell][c] * (1 - lit) + lit;
			}
		out.putImageData(img, x0, y0);
	}
	return cv;
}

/** 평면에 그린 닫힌 모양 → (u, v)에서 경계까지의 거리. 안쪽이 + */
export function region(points, round = true) {
	const s = round && spline([...points, points[0]], 2);
	const n = round ? points.length * 6 : points.length;
	const P = round ? Array.from({ length: n }, (_, i) => s.at(i / n)) : points;
	const [u0, u1, v0, v1] = [Math.min(...P.map((p) => p[0])), Math.max(...P.map((p) => p[0])), Math.min(...P.map((p) => p[1])), Math.max(...P.map((p) => p[1]))];
	return (u, v) => {
		const off = Math.hypot(Math.max(u0 - u, u - u1, 0), Math.max(v0 - v, v - v1, 0));
		if (off > REACH * 2) return -off;
		let [best, inside] = [1e9, false];
		for (let i = 0, j = n - 1; i < n; j = i++) {
			const [ax, ay, bx, by] = [P[j][0], P[j][1], P[i][0], P[i][1]];
			const [dx, dy] = [bx - ax, by - ay];
			const t = clamp(((u - ax) * dx + (v - ay) * dy) / (dx * dx + dy * dy || 1));
			best = Math.min(best, (u - ax - dx * t) ** 2 + (v - ay - dy * t) ** 2);
			if (ay > v !== by > v && u < ax + ((v - ay) / (by - ay)) * dx) inside = !inside;
		}
		return inside ? Math.sqrt(best) : -Math.sqrt(best);
	};
}

/**
 * 겉면에 대고 긋는 붓. 자리마다 붓길까지의 거리로 칠하므로, 비스듬한 면이나 그림이 갈라지는 이음새에서도 선이 끊기지 않는다.
 * @returns line(붓길, 굵기 mm, 색, { alpha, ends 양 끝 굵기의 비율, peak 가장 굵은 자리 })를 여러 번 부르고 done()으로 마친다. 붓길은 겉면 위의 점들(mm)
 */
export function brushOn({ RECT, SIZE }, ctx, part, cell) {
	const [cx, cy, cw, ch] = RECT[cell];
	const img = ctx.getImageData(cx, cy, cw, ch);
	const { P, UV, I } = part;
	const spot = UV.map(([u, v]) => [u * SIZE - cx - 0.5, v * SIZE - cy - 0.5]);
	const inCell = ([u, v]) => u >= -1 && u <= cw && v >= -1 && v <= ch;
	function line(points, width, color, { alpha = 1, ends = [0.15, 0.15], peak = 0.5 } = {}) {
		const s = spline(points);
		const n = points.length * 8;
		const path = Array.from({ length: n + 1 }, (_, i) => {
			const t = i / n;
			const k = t < peak ? t / peak : (1 - t) / (1 - peak);
			const e = ends[t < peak ? 0 : 1];
			return [...s.at(t), (width / 2) * (e + (1 - e) * Math.sin((Math.min(1, k) * Math.PI) / 2))];
		});
		const box = [0, 1, 2].map((c) => [Math.min(...path.map((p) => p[c])) - width - 2, Math.max(...path.map((p) => p[c])) + width + 2]);
		const rgb = [1, 3, 5].map((i) => parseInt(color.slice(i, i + 2), 16));
		const paint = new Map(); // 면마다 겹치는 자리는 가장 진한 값 하나만
		for (let t = 0; t < I.length; t += 3) {
			const k = [I[t], I[t + 1], I[t + 2]];
			const q = k.map((i) => P[i]);
			if (box.some(([lo, hi], c) => Math.max(q[0][c], q[1][c], q[2][c]) * 1000 < lo || Math.min(q[0][c], q[1][c], q[2][c]) * 1000 > hi)) continue;
			const uv = k.map((i) => spot[i]);
			if (!uv.every(inCell)) continue;
			const area = (uv[1][0] - uv[0][0]) * (uv[2][1] - uv[0][1]) - (uv[1][1] - uv[0][1]) * (uv[2][0] - uv[0][0]);
			if (Math.abs(area) < 1e-6) continue;
			const near = path.slice(0, n).flatMap((a, i) => {
				const [b, r] = [path[i + 1], Math.max(a[3], path[i + 1][3]) + 2.5];
				return [0, 1, 2].every((c) => Math.min(a[c], b[c]) - r < Math.max(q[0][c], q[1][c], q[2][c]) * 1000 && Math.max(a[c], b[c]) + r > Math.min(q[0][c], q[1][c], q[2][c]) * 1000) ? [[a, b]] : [];
			});
			if (!near.length) continue;
			const texel = Math.sqrt((len(cross(sub(q[1], q[0]), sub(q[2], q[0]))) * 1e6) / Math.abs(area)); // 화소 하나가 몇 mm인가
			const [x0, x1, y0, y1] = [Math.max(0, Math.floor(Math.min(...uv.map((p) => p[0])) - 1)), Math.min(cw - 1, Math.ceil(Math.max(...uv.map((p) => p[0])) + 1)), Math.max(0, Math.floor(Math.min(...uv.map((p) => p[1])) - 1)), Math.min(ch - 1, Math.ceil(Math.max(...uv.map((p) => p[1])) + 1))];
			const spill = [0, 1, 2].map((e) => -Math.hypot(uv[(e + 2) % 3][0] - uv[(e + 1) % 3][0], uv[(e + 2) % 3][1] - uv[(e + 1) % 3][1]) / Math.abs(area));
			for (let y = y0; y <= y1; y++)
				for (let x = x0; x <= x1; x++) {
					const w1 = ((x - uv[0][0]) * (uv[2][1] - uv[0][1]) - (y - uv[0][1]) * (uv[2][0] - uv[0][0])) / area;
					const w2 = ((uv[1][0] - uv[0][0]) * (y - uv[0][1]) - (uv[1][1] - uv[0][1]) * (x - uv[0][0])) / area;
					const w0 = 1 - w1 - w2;
					if (w0 < spill[0] || w1 < spill[1] || w2 < spill[2]) continue;
					const p = [0, 1, 2].map((c) => (q[0][c] * w0 + q[1][c] * w1 + q[2][c] * w2) * 1000);
					let k1 = 0;
					for (const [a, b] of near) {
						const [dx, dy, dz] = [b[0] - a[0], b[1] - a[1], b[2] - a[2]];
						const r = clamp(((p[0] - a[0]) * dx + (p[1] - a[1]) * dy + (p[2] - a[2]) * dz) / (dx * dx + dy * dy + dz * dz || 1));
						const half = a[3] + (b[3] - a[3]) * r;
						const d = Math.hypot(p[0] - a[0] - dx * r, p[1] - a[1] - dy * r, p[2] - a[2] - dz * r);
						k1 = Math.max(k1, clamp((half - d) / texel + 0.5) * Math.min(1, (2 * half) / texel));
					}
					const j = y * cw + x;
					if (k1 > (paint.get(j) || 0)) paint.set(j, k1);
				}
		}
		for (const [j, k] of paint) for (let c = 0; c < 3; c++) img.data[j * 4 + c] += (rgb[c] - img.data[j * 4 + c]) * k * alpha;
	}
	return { line, done: () => ctx.putImageData(img, cx, cy) };
}

/** 시트에서 본 자리 → 그쪽에서 볼 때 맨 앞에 놓인 겉면의 자리(mm). front는 정면의 (x, y), left는 왼쪽 옆에서 본 (z, y) */
export function seenOn(part, view) {
	const [h, d] = view === 'front' ? [0, 2] : [2, 0];
	const { P, I } = part;
	return ([u, y]) => {
		let best = -Infinity;
		for (let t = 0; t < I.length; t += 3) {
			const [a, b, c] = [P[I[t]], P[I[t + 1]], P[I[t + 2]]];
			const [px, py] = [u / 1000, y / 1000];
			const area = (b[h] - a[h]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[h] - a[h]);
			if (Math.abs(area) < 1e-12) continue;
			const w1 = ((px - a[h]) * (c[1] - a[1]) - (py - a[1]) * (c[h] - a[h])) / area;
			const w2 = ((b[h] - a[h]) * (py - a[1]) - (b[1] - a[1]) * (px - a[h])) / area;
			if (w1 >= -1e-6 && w2 >= -1e-6 && w1 + w2 <= 1 + 1e-6) best = Math.max(best, a[d] + (b[d] - a[d]) * w1 + (c[d] - a[d]) * w2);
		}
		if (best === -Infinity) throw new Error(`${part.name}: ${view}에서 본 (${u}, ${y})에 겉면이 없다`);
		return view === 'front' ? [u, y, best * 1000] : [best * 1000, y, u];
	};
}
