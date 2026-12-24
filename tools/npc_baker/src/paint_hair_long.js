// 긴 머리의 머리결 — 세로축은 실제 높이(1.70m~1.08m). 밑색은 한 가지로 두고, 시트처럼 흰 하이라이트 조각과 끝이 뾰족한 그늘 획만 얹는다.
import { px, SWATCH } from './atlas.js';
import { Pen } from './pen.js';
import { rng } from './util.js';

const V = (y) => (1700 - y) / 620;

export function paintLongHair(ctx, [x0, y0, w, h]) {
	const pen = new Pen(ctx, (u, y) => px('hair', u, V(y)));
	ctx.fillStyle = SWATCH.hair;
	ctx.fillRect(x0, y0, w, h);
	const r = rng(47);

	// 그늘 획: 한 줄에 몇 가닥씩, 위아래가 뾰족하다
	const streaks = (top, long, n, width, alpha) => {
		for (let i = 0; i < n; i++) {
			const u = (i + 0.15 + r() * 0.7) / n;
			const y = top + (r() - 0.5) * 34;
			const len = long * (0.65 + r() * 0.7);
			const lean = (r() - 0.5) * 0.022;
			pen.line([[u, y], [u + lean * 0.35, y - len * 0.45], [u + lean, y - len]], width * (0.6 + r() * 0.8), SWATCH.hairIn, { alpha, ends: [0, 0], peak: 0.62 });
		}
	};
	streaks(1478, 84, 6, 4.6, 0.8);
	streaks(1384, 104, 6, 6, 0.85);
	streaks(1286, 104, 7, 6.6, 0.85);
	streaks(1200, 84, 9, 7, 0.85);
	streaks(1548, 40, 6, 1.6, 0.5);

	// 하이라이트: 위는 평평하고 아래가 톱니처럼 뾰족한 흰 조각이 띄엄띄엄 놓인다
	let u = -0.02;
	while (u < 1) {
		const n = 2 + Math.floor(r() * 3);
		const tooth = 0.018 + r() * 0.014;
		const wide = n * tooth;
		const y = 1556 + (r() - 0.5) * 12;
		const top = [[u, y - 3], [u + wide * 0.16, y + 3 + r() * 5], [u + wide * 0.52, y + 2 + r() * 3], [u + wide * 0.6, y + 7 + r() * 5], [u + wide, y - 1]];
		const low = [];
		for (let i = 0; i < n; i++) {
			const k = 1 - (i + 0.3 + r() * 0.4) / n;
			low.push([u + wide * k, y - 14 - r() * r() * 26]);
			if (i < n - 1) low.push([u + wide * (1 - (i + 1) / n), y - 8 - r() * 7]);
		}
		pen.area({ corner: true, pts: top }, { corner: true, pts: [top.at(-1), ...low, top[0]] }).fill('#fffdf8', 0.95);
		// 조각 옆의 가는 실금
		if (r() < 0.6) pen.line([[u + wide + 0.006, y + 4], [u + wide + 0.009, y - 8], [u + wide + 0.013, y - 18 - r() * 8]], 2.6, '#fffdf8', { alpha: 0.9, ends: [0, 0] });
		u += wide + 0.02 + r() * 0.05;
	}
}
