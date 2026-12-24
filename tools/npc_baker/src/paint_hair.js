// 머리결 — 세로축이 실제 높이(1.70m~1.30m)라서 하이라이트 띠와 밑단 그늘이 모든 가닥에서 같은 높이에 이어진다.
import { px } from './atlas.js';
import { Pen } from './pen.js';
import { rng } from './util.js';

const V = (y) => (1700 - y) / 400;

export function paintHair(ctx, [x0, y0, w, h]) {
	const at = (u, y) => px('hair', u, V(y));
	const pen = new Pen(ctx, at);
	const g = ctx.createLinearGradient(0, y0, 0, y0 + h);
	for (const [y, c] of [[1700, '#f4ebe1'], [1612, '#f1e6db'], [1575, '#f5ece2'], [1500, '#f4eae0'], [1440, '#f2e7dc'], [1405, '#ecdfd3'], [1370, '#dfcfc2'], [1335, '#cdbaad'], [1300, '#c3b0a4']]) g.addColorStop(V(y), c);
	ctx.fillStyle = g;
	ctx.fillRect(x0, y0, w, h);
	const r = rng(31);

	for (let s = 0; s < 4; s++) {
		const u = (k) => (s + k) * 0.25;
		// 밑단 그늘: 위로 뾰족한 이빨 모양
		const teeth = [];
		const n = 5;
		for (let i = 0; i <= n; i++) {
			teeth.push([u(i / n), 1362 + r() * 10]);
			if (i < n) teeth.push([u((i + 0.35 + r() * 0.3) / n), 1392 + r() * 26]);
		}
		pen.area({ corner: true, pts: teeth }, { corner: true, pts: [[u(1), 1300], [u(0), 1300], teeth[0]] }).fill('#c6b2a5', 0.8);
		// 머리결 선 — 원화처럼 드물고 옅게
		for (let i = 0; i < 2; i++) {
			const k = (i + 0.25 + r() * 0.5) / 2;
			const top = 1560 - r() * 70;
			const bot = 1415 + r() * 40;
			const d = (r() - 0.5) * 0.02;
			pen.line([[u(k), top], [u(k) + d, (top + bot) / 2], [u(k) + d * 0.3, bot]], 3, '#a8978c', { alpha: 0.4, ends: [0, 0], peak: 0.65 });
		}
		for (let i = 0; i < 2; i++) {
			const k = (i + 0.2 + r() * 0.6) / 2;
			pen.line([[u(k), 1440 - r() * 24], [u(k) + 0.004, 1405], [u(k), 1345]], 4.6, '#a08b80', { alpha: 0.55, ends: [0, 0.3], peak: 0.75 });
		}
	}
	// 천사의 고리: 아래쪽이 톱니처럼 뾰족한 흰 띠. 길이도 깊이도 제각각
	let u = -0.02;
	while (u < 1) {
		const n = 1 + Math.floor(r() * 4);
		const tooth = 0.012 + r() * 0.008;
		const wide = n * tooth * (0.85 + r() * 0.4);
		const y = 1553 + (r() - 0.5) * 7;
		const low = [];
		for (let i = 0; i < n; i++) {
			const mid = 1 - (i + 0.35 + r() * 0.3) / n;
			low.push([u + wide * mid, y - 9 - r() * r() * 26]);
			if (i < n - 1) low.push([u + wide * (1 - (i + 1) / n), y - 4 - r() * 5]);
		}
		const patch = (g) => pen.area([[u - g * 0.002, y - 4], [u + wide * 0.3, y + 1.5 + g], [u + wide * 0.7, y + 1 + g], [u + wide + g * 0.002, y - 5]], { corner: true, pts: [[u + wide + g * 0.002, y - 5], ...low.map(([a, b]) => [a, b - g]), [u - g * 0.002, y - 4]] });
		patch(1.6).fill('#fffcf4', 0.35);
		patch(0).fill('#fffcf4', 0.8);
		u += wide + 0.008 + r() * 0.035;
	}
}
