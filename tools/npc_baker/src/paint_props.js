// 신발과 주머니 속 소품
import { px, RECT } from './atlas.js';
import { cellPen, stage } from './project.js';
import { upper } from './parts/shoes.js';

const corner = (...pts) => ({ corner: true, pts });

export function paintShoes(at, P) {
	const [x, y, w, h] = RECT.shoe;
	at.color.fillStyle = '#765039';
	at.color.fillRect(x, y, w, h);
	// 정면·옆·뒤에서 비춰 칠한다. x는 발 가운데(74.5mm)를 0으로 본다
	const S = P.LeftShoe;
	const C = 74.5;
	const seam = '#36200f';
	const dark = '#573726';
	const lite = '#835a41';
	for (const side of ['left', 'right'])
		stage(at, S, side, 'shoe', (duo) => {
			// 옆면: 밑창을 따라가는 짙은 띠, 뒤축, 신목 테두리
			duo.fill([[[140, 24], [120, 27], [90, 25], [60, 26], [30, 30], [0, 37], [-30, 43], [-60, 52], [-80, 60]], corner([-80, 10], [140, 10])], dark, { alpha: 0.9 });
			duo.fill([[[-50, 104], [-56, 80], [-60, 60], [-58, 30]], corner([-58, 20], [-90, 20], [-90, 104])], '#4a2c20', { alpha: 0.85 });
			duo.line([[14, 62], [-6, 71], [-28, 81], [-50, 92], [-64, 98.5]], 2.6 * duo.px, seam, { ends: [1, 1], alpha: 0.9 });
			duo.line([[12, 57], [-8, 66], [-30, 76], [-50, 86]], 1.1 * duo.px, '#a27a5c', { ends: [0.4, 0.4], alpha: 0.75 });
		}, { fade: [0.12, 0.3] });
	stage(at, S, 'front', 'shoe', (duo) => {
		const m = (pts) => pts.map(([x, y]) => [C + x, y]);
		duo.fill([m([[-36, 66], [-33, 47], [-21, 38], [0, 35], [21, 38], [33, 47], [36, 66]]), m([[36, 66], [20, 74], [0, 77], [-20, 74], [-36, 66]])], lite, { alpha: 0.9 });
		duo.fill([m([[-60, 30], [-40, 27], [-20, 23], [0, 22], [20, 23], [40, 27], [60, 30]]), corner(...m([[60, 5], [-60, 5]]))], dark, { alpha: 0.9 });
		duo.fill([m([[-22, 47], [-13, 42.5], [-3, 41]]), m([[-3, 41], [-10, 46.5], [-22, 47]])], '#c39a78', { alpha: 0.85 });
		duo.fill([m([[-14, 64], [-8, 68], [0, 69]]), m([[0, 69], [-4, 61], [-14, 64]])], '#9a6f52', { alpha: 0.6 });
		// 혀: 띠 위로 올라온 부분은 그늘지고 가운데만 반짝
		duo.fill([m([[-40, 92], [0, 97], [40, 92]]), corner(...m([[40, 130], [-40, 130]]))], dark, { alpha: 0.95 });
		duo.fill([m([[-12, 113], [-13, 100], [-12, 94]]), m([[-12, 94], [-6, 95], [-5, 104], [-6, 114]])], '#8a6046', { alpha: 0.85 });
	}, { fade: [0.25, 0.45] });
	// 앞코 이음선: 표면을 따라 한 바퀴 — 칸 안에 바로 긋는다
	const cell = cellPen(at, (u, v) => px('shoe', u, v));
	const at3 = (z, yy) => {
		// 그 z 단면에서 높이가 yy인 자리(바깥쪽 절반)
		let a = 0;
		let b = 0.5;
		for (let i = 0; i < 24; i++) {
			const c = (a + b) / 2;
			if (upper(z / 1000, c)[1] * 1000 < yy) a = c;
			else b = c;
		}
		return [(z + 78) / 217, (a + b) / 2];
	};
	const seamAt = [[41, 50], [52, 47.8], [66, 46.4], [82, 45.8], [96, 45], [108, 43.4], [117, 41.4], [124, 39.6], [129.5, 38.4]];
	const run = seamAt.slice(0, 7).map(([z, yy]) => at3(z, yy));
	for (const s of [0, 1]) {
		const m = (d) => run.map(([u, v]) => [u, s ? 1 - v - d : v + d]);
		cell.line(m(0), 5, seam, { ends: [0.9, 0.3], alpha: 0.95, d: -0.9 });
		cell.line(m(0.022), 3, '#9b7052', { ends: [0.2, 0.1], alpha: 0.8, d: 0.3 });
	}
	// 코끝은 정면에서 비춰야 굵기가 고르다
	stage(at, S, 'front', 'shoe', (duo) => {
		const tip = seamAt.slice(4).map(([z, yy]) => upper(z / 1000, at3(z, yy)[1]).map((q) => q * 1000));
		const loop = [...tip.map(([x, yy]) => [x, yy]), [C, 37.6], ...tip.map(([x, yy]) => [2 * C - x, yy]).reverse()];
		duo.line(loop, 1.9 * duo.px, seam, { ends: [0.5, 0.5], alpha: 0.95, d: -0.9 });
		duo.line(loop.map(([x, yy]) => [C + (x - C) * 0.95, yy + 2.6]), 1.1 * duo.px, '#9b7052', { ends: [0.1, 0.1], alpha: 0.7, d: 0.3 });
	}, { fade: [0.15, 0.4] });
	stage(at, S, 'back', 'shoe', (duo) => {
		const m = (pts) => pts.map(([x, y]) => [C + x, y]);
		duo.fill([m([[-21, 104], [-26, 76], [-29, 40]]), m([[-29, 40], [0, 34], [29, 40]]), m([[29, 40], [26, 76], [21, 104]])], '#765039', { alpha: 1 });
		duo.fill([m([[-15, 98], [-17, 74], [-14, 58]]), m([[-14, 58], [-9, 76], [-9, 98]])], '#8f6549', { alpha: 0.8 });
		duo.line(m([[0, 104], [0, 70], [0, 34]]), 1.8 * duo.px, seam, { ends: [1, 1], alpha: 0.95, d: -0.8 });
	}, { fade: [0.3, 0.5] });
	// 발등을 가로지르는 띠
	at.color.fillStyle = '#7b543d';
	at.color.fillRect(...RECT.strap);
	const strap = cellPen(at, (f, t) => px('strap', f, t));
	for (const f of [0.05, 0.95]) strap.line([[f, 0], [f, 1]], 9, '#3a2016', { ends: [1, 1], d: -0.6 });
	for (const f of [0.16, 0.84]) strap.line([[f, 0], [f, 1]], 3, '#a27a5c', { ends: [1, 1], alpha: 0.7 });
	// 동전 넣는 자리의 갈라진 틈
	strap.fill([[[0.4, 0.3], [0.62, 0.4], [0.66, 0.5], [0.62, 0.6], [0.4, 0.7]], [[0.4, 0.7], [0.46, 0.5], [0.4, 0.3]]], '#2b160f', { d: -1 });
}

export function paintProps(at, P) {
	const [x, y, w, h] = RECT.props;
	at.color.fillStyle = '#fffdf8';
	at.color.fillRect(x, y, w, h);
	// 수첩: 줄 몇 개와 끄적임
	const note = cellPen(at, (u, v) => px('props', 0.02 + 0.46 * u, 0.98 - 0.46 * v));
	note.fill([corner([0, 1], [1, 1], [1, 0.86], [0, 0.86])], '#efe7de');
	for (const v of [0.74, 0.62, 0.5, 0.38, 0.26, 0.14]) note.line([[0.08, v], [0.92, v]], 2, '#cfc3b8', { ends: [1, 1], alpha: 0.9 });
	note.line([[0.1, 0.77], [0.3, 0.775], [0.62, 0.765]], 3, '#8d7a70', { ends: [0.6, 0.2] });
	note.line([[0.1, 0.65], [0.44, 0.65]], 3, '#8d7a70', { ends: [0.6, 0.2] });
	// 크루아상: 둘레 u, 길이 v
	const cro = cellPen(at, (u, v) => px('props', 0.55 + 0.42 * u, 0.02 + 0.44 * v));
	at.color.fillStyle = '#e3a055';
	const a = px('props', 0.52, 0);
	const b = px('props', 1, 0.5);
	at.color.fillRect(a[0], a[1], b[0] - a[0] + 3, b[1] - a[1]);
	for (let i = 0; i < 6; i++) {
		const v = (i + 0.5) / 6;
		cro.fill([[[-0.05, v - 0.02], [0.25, v - 0.07], [0.5, v - 0.02], [0.75, v - 0.07], [1.05, v - 0.02]], [[1.05, v + 0.03], [0.75, v + 0.05], [0.5, v + 0.03], [0.25, v + 0.05], [-0.05, v + 0.03]]], '#f3c27c', { alpha: 0.9, d: 0.3 });
	}
	for (let i = 1; i < 6; i++) cro.line([[-0.05, i / 6], [0.25, i / 6 - 0.03], [0.5, i / 6], [0.75, i / 6 - 0.03], [1.05, i / 6]], 4.4, '#9c5a26', { ends: [1, 1], d: -0.9 });
	cro.fill([corner([-0.05, 0], [1.05, 0], [1.05, 0.07], [-0.05, 0.07])], '#b97434', { alpha: 0.8 });
	cro.fill([corner([-0.05, 1], [1.05, 1], [1.05, 0.93], [-0.05, 0.93])], '#b97434', { alpha: 0.8 });
	void stage;
	void P;
}
