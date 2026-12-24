// 투영 채색 도구.
// 시트의 정면·뒷면·옆면 좌표(mm)로 그린 그림을 메쉬에 비춰서, 그 자리의 텍스처 칸으로 옮긴다.
// 덕분에 레퍼런스에서 잰 주름·그림자 모양을 UV를 신경 쓰지 않고 그대로 쓸 수 있다.
import { Pen } from '../pen.js';
import { clamp, smooth } from '../util.js';

const VIEW = {
	front: { h: 0, n: [0, 0, 1] }, // 가로 = x
	back: { h: 0, n: [0, 0, -1] },
	left: { h: 2, n: [1, 0, 0] }, // 캐릭터 왼쪽 옆 — 가로 = z
	right: { h: 2, n: [-1, 0, 0] },
};
const RES = 2.2; // 그림판 해상도(px/mm)

/** 색과 요철을 한 번에 긋는 펜. d < 0이면 파이고 d > 0이면 솟는다. */
class Duo {
	constructor(color, relief, map) {
		this.c = new Pen(color, map);
		this.r = new Pen(relief, map);
	}

	fill(curves, color, { alpha = 1, d = 0 } = {}) {
		if (color) this.c.area(...curves).fill(color, alpha);
		if (d) this.r.area(...curves).fill(d < 0 ? '#000000' : '#ffffff', Math.abs(d));
		return this;
	}

	line(pts, w, color, o = {}) {
		if (color) this.c.line(pts, w, color, o);
		if (o.d) this.r.line(pts, w * (o.dw || 1.2), o.d < 0 ? '#000000' : '#ffffff', { ...o, alpha: Math.abs(o.d) });
		return this;
	}
}

/** 칸 안에서 직접 그리는 펜(map: 임의 좌표 → 픽셀). */
export const cellPen = (at, map) => new Duo(at.color, at.relief, map);

/** @param atlas { RECT, SIZE } */
export function makeProjector({ RECT, SIZE }) {
	/**
	 * @param at   { color: ctx, relief: ctx } 아틀라스
	 * @param part 메쉬 파트(UV·법선이 계산돼 있어야 한다)
	 * @param view 'front' | 'back' | 'left' | 'right'
	 * @param cell 칠할 칸 이름
	 * @param draw (duo, ctx) => void — 단위 mm, y는 위쪽
	 * @param o    fade: [시작, 끝] 면이 보는 쪽을 향한 정도에 따른 번짐, half: ±1이면 그쪽 x만,
	 *             from / to: 칸 안에서 이 v보다 아래만 / 위만
	 */
	function stage(at, part, view, cell, draw, o = {}) {
		const { h: H, n: dir } = VIEW[view];
		const [f0, f1] = o.fade || [0.05, 0.25];
		const [cx, cy, cw, ch] = RECT[cell];
		const { P, UV, N, I } = part;
		const inCell = (i) => {
			const u = UV[i][0] * SIZE;
			const v = UV[i][1] * SIZE;
			return u >= cx && u <= cx + cw && v >= cy && v <= cy + ch;
		};
		const face = P.map((_, i) => smooth(f0, f1, N[i][0] * dir[0] + N[i][1] * dir[1] + N[i][2] * dir[2]));
		const tris = [];
		let h0 = 9, h1 = -9, y0 = 9, y1 = -9;
		for (let t = 0; t < I.length; t += 3) {
			const k = [I[t], I[t + 1], I[t + 2]];
			if (!k.every(inCell) || !k.some((i) => face[i] > 0)) continue;
			if (o.half && k.reduce((s, i) => s + P[i][0], 0) * o.half < 0) continue;
			const v = k.map((i) => (UV[i][1] * SIZE - cy) / ch);
			if (Math.min(...v) < (o.from ?? -1) || Math.max(...v) > (o.to ?? 2)) continue;
			tris.push(k);
			for (const i of k) {
				h0 = Math.min(h0, P[i][H]);
				h1 = Math.max(h1, P[i][H]);
				y0 = Math.min(y0, P[i][1]);
				y1 = Math.max(y1, P[i][1]);
			}
		}
		if (!tris.length) return;
		h0 -= 0.004; h1 += 0.004; y0 -= 0.004; y1 += 0.004;
		const W = Math.ceil((h1 - h0) * 1000 * RES);
		const Hh = Math.ceil((y1 - y0) * 1000 * RES);
		const sheet = () => {
			const c = document.createElement('canvas');
			c.width = W;
			c.height = Hh;
			return c.getContext('2d', { willReadFrequently: true });
		};
		const sc = sheet();
		const sr = sheet();
		const map = (x, y) => [(x / 1000 - h0) * 1000 * RES, (y1 - y / 1000) * 1000 * RES];
		const duo = new Duo(sc, sr, map);
		duo.px = RES;
		draw(duo, sc, map);

		// 텍셀마다 가장 안쪽에 있는 삼각형을 골라 3차원 위치를 되짚는다
		const n = cw * ch;
		const best = new Float32Array(n).fill(-1e9);
		const gh = new Float32Array(n);
		const gy = new Float32Array(n);
		const gk = new Float32Array(n);
		const PADDING = 2.2;
		for (const k of tris) {
			const p = k.map((i) => [UV[i][0] * SIZE - cx - 0.5, UV[i][1] * SIZE - cy - 0.5]);
			const area = (p[1][0] - p[0][0]) * (p[2][1] - p[0][1]) - (p[1][1] - p[0][1]) * (p[2][0] - p[0][0]);
			if (Math.abs(area) < 1e-6) continue;
			const big = Math.abs(area);
			const e = [0, 1, 2].map((q) => {
				const a = p[(q + 1) % 3];
				const b = p[(q + 2) % 3];
				return { x: a[0], y: a[1], dx: b[0] - a[0], dy: b[1] - a[1], l: Math.hypot(b[0] - a[0], b[1] - a[1]) || 1 };
			});
			const [e0, e1, e2] = e;
			const [k0, k1, k2] = k;
			const xa = Math.max(0, Math.floor(Math.min(p[0][0], p[1][0], p[2][0]) - PADDING));
			const xb = Math.min(cw - 1, Math.ceil(Math.max(p[0][0], p[1][0], p[2][0]) + PADDING));
			const ya = Math.max(0, Math.floor(Math.min(p[0][1], p[1][1], p[2][1]) - PADDING));
			const yb = Math.min(ch - 1, Math.ceil(Math.max(p[0][1], p[1][1], p[2][1]) + PADDING));
			for (let y = ya; y <= yb; y++)
				for (let x = xa; x <= xb; x++) {
					// w = 세 꼭짓점의 몫, d = 가장 가까운 변까지의 거리(밖이면 음수)
					const w0 = (e0.dx * (y - e0.y) - e0.dy * (x - e0.x)) / area;
					let d = (w0 * big) / e0.l;
					if (d < -PADDING) continue;
					const w1 = (e1.dx * (y - e1.y) - e1.dy * (x - e1.x)) / area;
					d = Math.min(d, (w1 * big) / e1.l);
					if (d < -PADDING) continue;
					const w2 = (e2.dx * (y - e2.y) - e2.dy * (x - e2.x)) / area;
					d = Math.min(d, (w2 * big) / e2.l);
					if (d < -PADDING) continue;
					const i = y * cw + x;
					if (d <= best[i]) continue;
					best[i] = d;
					gh[i] = w0 * P[k0][H] + w1 * P[k1][H] + w2 * P[k2][H];
					gy[i] = w0 * P[k0][1] + w1 * P[k1][1] + w2 * P[k2][1];
					gk[i] = clamp(w0 * face[k0] + w1 * face[k1] + w2 * face[k2]);
				}
		}
		const layers = [[at.color, sc], [at.relief, sr]].map(([ctx, src]) => ({ ctx, S: src.getImageData(0, 0, W, Hh).data, out: ctx.getImageData(cx, cy, cw, ch) }));
		for (let i = 0; i < n; i++) {
			if (best[i] < -1e8 || gk[i] <= 0) continue;
			const fx = clamp((gh[i] - h0) * 1000 * RES - 0.5, 0, W - 1.001);
			const fy = clamp((y1 - gy[i]) * 1000 * RES - 0.5, 0, Hh - 1.001);
			const ix = Math.floor(fx);
			const iy = Math.floor(fy);
			const tx = fx - ix;
			const ty = fy - iy;
			// 둘레 네 픽셀을 불투명한 만큼씩 섞는다
			const j0 = (iy * W + ix) * 4;
			const j1 = j0 + 4;
			const j2 = j0 + W * 4;
			const j3 = j2 + 4;
			for (const { S, out: { data: D } } of layers) {
				const w0 = (1 - tx) * (1 - ty) * S[j0 + 3];
				const w1 = tx * (1 - ty) * S[j1 + 3];
				const w2 = (1 - tx) * ty * S[j2 + 3];
				const w3 = tx * ty * S[j3 + 3];
				const a = w0 + w1 + w2 + w3;
				if (a < 0.5) continue;
				const k = (a / 255) * gk[i];
				for (let c = 0; c < 3; c++) {
					const j = i * 4 + c;
					D[j] += ((w0 * S[j0 + c] + w1 * S[j1 + c] + w2 * S[j2 + c] + w3 * S[j3 + c]) / a - D[j]) * k;
				}
			}
		}
		for (const { ctx, out } of layers) ctx.putImageData(out, cx, cy);
	}

	/** 요철(회색 128 = 평평)을 노멀맵으로. 파랑이 위, 초록은 텍스처 위쪽(OpenGL 방식). */
	function reliefToNormal(ctx, strength) {
		const S = SIZE;
		const src = ctx.getImageData(0, 0, S, S).data;
		let h = new Float32Array(S * S);
		for (let i = 0; i < h.length; i++) h[i] = src[i * 4] / 255 - 0.5;
		const blur = (a, r) => {
			// 상자 흐림 두 번 — 칸 경계를 넘지 않게 칸마다 따로 한다
			const o = new Float32Array(a);
			const t = new Float32Array(a.length);
			for (const k in RECT) {
				const [x0, y0, w, hh] = RECT[k];
				const x1 = x0 + w - 1;
				const y1 = y0 + hh - 1;
				const n = 2 * r + 1;
				const sum = new Float64Array(w); // 열마다의 합. 메모리 순서대로 가려고 세로 흐림도 한 줄씩 나아간다
				for (let pass = 0; pass < 2; pass++) {
					for (let y = y0; y <= y1; y++) {
						const row = y * S;
						let s = 0;
						for (let x = x0 - r; x <= x0 + r; x++) s += o[row + clamp(x, x0, x1)];
						for (let x = x0; x <= x1; x++) {
							t[row + x] = s / n;
							s += o[row + (x + r < x1 ? x + r + 1 : x1)] - o[row + (x - r > x0 ? x - r : x0)];
						}
					}
					sum.fill(0);
					for (let y = y0 - r; y <= y0 + r; y++) {
						const row = clamp(y, y0, y1) * S + x0;
						for (let i = 0; i < w; i++) sum[i] += t[row + i];
					}
					for (let y = y0; y <= y1; y++) {
						const row = y * S + x0;
						const next = (y + r < y1 ? y + r + 1 : y1) * S + x0;
						const past = (y - r > y0 ? y - r : y0) * S + x0;
						for (let i = 0; i < w; i++) {
							o[row + i] = sum[i] / n;
							sum[i] += t[next + i] - t[past + i];
						}
					}
				}
			}
			return o;
		};
		const fine = blur(h, 1);
		const soft = blur(h, 6);
		h = null;
		const cv = document.createElement('canvas');
		cv.width = cv.height = S;
		const out = cv.getContext('2d');
		const img = out.createImageData(S, S);
		const D = img.data;
		for (let i = 0; i < S * S; i++) {
			D[i * 4] = D[i * 4 + 1] = 128;
			D[i * 4 + 2] = D[i * 4 + 3] = 255;
		}
		for (const k in RECT) {
			const g = strength[k] ?? 1;
			if (!g) continue;
			const [x0, y0, w, hh] = RECT[k];
			for (let y = y0; y < y0 + hh; y++)
				for (let x = x0; x < x0 + w; x++) {
					const xa = Math.max(x0, x - 1), xb = Math.min(x0 + w - 1, x + 1);
					const ya = Math.max(y0, y - 1), yb = Math.min(y0 + hh - 1, y + 1);
					const f = (m, a) => [(m[y * S + xb] - m[y * S + xa]) * a, (m[yb * S + x] - m[ya * S + x]) * a];
					const [ax, ay] = f(fine, 1.5 * g);
					const [bx, by] = f(soft, 7 * g);
					const nx = -(ax + bx);
					const ny = ay + by;
					const l = 1 / Math.sqrt(nx * nx + ny * ny + 1);
					const j = (y * S + x) * 4;
					D[j] = 127.5 + nx * l * 127.5 + 0.5;
					D[j + 1] = 127.5 + ny * l * 127.5 + 0.5;
					D[j + 2] = 127.5 + l * 127.5 + 0.5;
				}
		}
		out.putImageData(img, 0, 0);
		return cv;
	}

	return { stage, reliefToNormal };
}
