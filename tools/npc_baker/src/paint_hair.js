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
	}
	// 천사의 고리: 물에 번진 듯 부드러운 조각들. 칸 전체에 걸쳐 크기·높이가 제각각
	let u = -0.02;
	while (u < 1) {
		const wide = 0.018 + r() * 0.045;
		const y = 1546 + (r() - 0.5) * 12;
		const tall = 9 + r() * 13;
		const c = u + wide / 2;
		pen.blot(c, y, wide * 0.72, tall, '#fffdf6', 0.95);
		pen.blot(c + wide * 0.1, y - tall * 0.4, wide * 0.4, tall * 0.9, '#fffdf6', 0.7);
		if (r() < 0.6) pen.line([[c, y - tall * 0.6], [c + 0.002, y - tall - 14 - r() * 12]], 3.4, '#fffdf6', { alpha: 0.5, ends: [1, 0], peak: 0.1 });
		u += wide + 0.012 + r() * 0.035;
	}
}
