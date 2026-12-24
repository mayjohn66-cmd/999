// 머리결 — 세로축이 실제 높이(1.70m~1.30m)라서 하이라이트 띠와 밑단 그늘이 모든 가닥에서 같은 높이에 이어진다.
import { px } from './atlas.js';
import { Pen, rgba } from './pen.js';
import { rng } from './util.js';

const V = (y) => (1700 - y) / 400;

export function paintHair(ctx, [x0, y0, w, h]) {
	const at = (u, y) => px('hair', u, V(y));
	const pen = new Pen(ctx, at);
	const g = ctx.createLinearGradient(0, y0, 0, y0 + h);
	for (const [y, c] of [[1700, '#f4ebe1'], [1612, '#f1e6db'], [1575, '#f5ece2'], [1500, '#f4eae0'], [1440, '#f1e6db'], [1405, '#eaddd1'], [1370, '#dccbbf'], [1335, '#cbb8ac'], [1300, '#c3b0a4']]) g.addColorStop(V(y), c);
	ctx.fillStyle = g;
	ctx.fillRect(x0, y0, w, h);
	const r = rng(31);

	for (let s = 0; s < 4; s++) {
		const u = (k) => (s + k) * 0.25;
		// 밑단 그늘: 위로 뾰족한 이빨 모양
		const teeth = [];
		const n = 5;
		for (let i = 0; i <= n; i++) {
			teeth.push([u(i / n), 1352 + r() * 10]);
			if (i < n) teeth.push([u((i + 0.35 + r() * 0.3) / n), 1392 + r() * 32]);
		}
		pen.area({ corner: true, pts: teeth }, { corner: true, pts: [[u(1), 1300], [u(0), 1300], teeth[0]] }).fill('#c2ada1', 0.42);
		// 머리결 선
		const lines = 5;
		for (let i = 0; i < lines; i++) {
			const k = (i + 0.3 + r() * 0.4) / lines;
			const top = 1590 - r() * 60;
			const bot = 1400 + r() * 60 - (i % 2) * 50;
			const d = (r() - 0.5) * 0.03;
			pen.line([[u(k), top], [u(k) + d, (top + bot) / 2], [u(k) + d * 0.4, bot]], 2.6 + r() * 1.6, '#a8958a', { alpha: 0.42, ends: [0, 0], peak: 0.6 });
		}
		for (let i = 0; i < 3; i++) {
			const k = (i + 0.2 + r() * 0.6) / 3;
			pen.line([[u(k), 1470 - r() * 30], [u(k) + 0.004, 1420], [u(k), 1345]], 4.4, '#a08b80', { alpha: 0.5, ends: [0, 0.3], peak: 0.8 });
		}
		// 천사의 고리: 크기도 높이도 제각각인 조각들
		let k = 0.02 + r() * 0.1;
		while (k < 0.9) {
			const wide = 0.07 + r() * 0.2;
			const a = u(k);
			const b = u(Math.min(0.99, k + wide));
			const c = a + (b - a) * (0.35 + r() * 0.3);
			const y = 1545 + (r() - 0.5) * 9;
			const hi = 3 + wide * 32 * (0.6 + r() * 0.6);
			const lo = 5 + wide * 50 * (0.5 + r() * 0.8);
			pen.area({ corner: true, pts: [[a, y + 1], [(a + c) / 2, y + hi * 0.35], [c, y + hi], [(b + c) / 2, y + hi * 0.5], [b, y + 1.5], [(b + c) / 2, y - lo * 0.45], [c + (b - c) * 0.1, y - lo], [(a + c) / 2, y - lo * 0.4], [a, y + 1]] }).fill('#fffdf7', 0.8);
			if (r() < 0.55) pen.line([[c, y - lo * 0.7], [c + 0.002, y - lo - 12 - r() * 10]], 3, '#fffdf7', { alpha: 0.6, ends: [1, 0], peak: 0.1 });
			k += wide + 0.03 + r() * 0.12;
		}
	}
	// 가마 쪽 옅은 결
	ctx.fillStyle = rgba('#cbb9ad', 0);
	for (let i = 0; i < 22; i++) pen.line([[r(), 1622], [r() * 0.02 + i / 22, 1592 + r() * 8]], 2.4, '#b8a69b', { alpha: 0.28, ends: [0.6, 0], peak: 0.1 });
}
