// 맨살: 목 · 팔 · 다리의 선과 옅은 홍조. 늘 지는 그늘은 paint_shade.js가 맡는다.
import * as atlas from './atlas.js';
import { brushOn, seenOn } from './kit/cast.js';
import { handChart } from './kit/hand.js';
import { paintHand } from './kit/paint_hand.js';
import { cellPen, stage } from './project.js';

const { px, RECT, SWATCH } = atlas;
const corner = (...pts) => ({ corner: true, pts });

export function paintSkin(at, P) {
	for (const c of ['neck', 'arm', 'hand', 'leg']) {
		at.color.fillStyle = SWATCH.skin;
		at.color.fillRect(...RECT[c]);
	}
	// ── 목 ──
	const around = cellPen(at, (deg, y) => px('neck', 0.5 + deg / 360, (1385 - y) / 150));
	const ring = (half, top) => [[...half.map(([a, y]) => [-a, y]).reverse(), ...half.slice(1)], corner([181, top], [-181, top])];
	// 턱 바로 밑에 달라붙은 검은 그늘. 턱선과 나란히 가다가 귀 밑에서 뾰족하게 끝난다
	around.fill(ring([[0, 1330.8], [11, 1333], [25, 1340], [40, 1347], [54, 1353.5], [68, 1360], [81, 1369], [92, 1383], [98, 1400]], 1400), SWATCH.skinDeep);
	stage(at, P.Neck, 'front', 'neck', (duo) => {
		for (const s of [1, -1]) {
			const m = (pts) => pts.map(([x, y]) => [x * s, y]);
			duo.c.blot(80 * s, 1296, 26, 16, '#e9a596', 0.5);
			// 쇄골: 가는 먹선 끝에 작은 그늘이 고인다
			duo.line(m([[69, 1289.4], [54, 1288], [38, 1285.4], [21.4, 1282.4]]), 1.7 * duo.px, '#3f221c', { ends: [0.1, 0.1], peak: 0.45, d: -0.4 });
			duo.c.area(m([[27, 1283.4], [17, 1282.2], [8.6, 1274.8]]), m([[8.6, 1274.8], [16, 1277.6], [27, 1283.4]])).fill('#d59a90');
		}
	}, { fade: [0, 0.2] });

	// ── 다리 ──
	stage(at, P.LeftLeg, 'front', 'leg', (duo) => {
		duo.c.blot(75, 440, 30, 40, '#f8c0a8', 0.5);
		duo.c.blot(74, 428, 20, 18, '#f5a98d', 0.14);
		duo.line([[43, 468], [48, 450], [55, 430]], 1.6 * duo.px, '#c99c8a', { alpha: 0.9, ends: [0.1, 0.1], d: -0.25 });
		duo.line([[96, 467], [92, 453], [87, 437]], 1.6 * duo.px, '#c99c8a', { alpha: 0.9, ends: [0.1, 0.1], d: -0.25 });
	}, { fade: [0.05, 0.3] });
	stage(at, P.LeftLeg, 'back', 'leg', (duo) => {
		duo.c.blot(76, 452, 30, 34, '#f9cbb5', 0.5);
		duo.line([[58, 472], [57.5, 456], [53, 440]], 1.6 * duo.px, '#cfa593', { alpha: 0.85, ends: [0.1, 0.1], d: -0.2 });
		duo.line([[96, 478], [96.5, 462], [100, 445]], 1.6 * duo.px, '#cfa593', { alpha: 0.85, ends: [0.1, 0.1], d: -0.2 });
	}, { fade: [0.05, 0.3] });

	// ── 손과 팔 ──
	paintHand(at, (q, palm) => px('hand', ...handChart(q, palm)), '#fbd6c6', false);
	const side = seenOn(P.LeftArm, 'left'); // 옆 그림의 (z, y) → 팔의 바깥쪽 겉면
	// 오븐에 덴 자국 셋
	const scars = brushOn(atlas, at.color, P.LeftArm, 'arm');
	for (const pts of [[[-11, 885], [-20, 889.6], [-30, 893]], [[-14, 893], [-25, 896.4], [-37, 898]], [[-28, 862], [-33.6, 865.4], [-39.4, 868.4]]]) scars.line(pts.map(side), 1.6, '#dba892', { alpha: 0.85, ends: [0.2, 0.2] });
	scars.done();
	// 손등의 힘줄
	const back = brushOn(atlas, at.color, P.LeftArm, 'hand');
	for (const pts of [[[-10, 820], [-22, 824.5], [-38, 825.5]], [[-14, 811.5], [-25, 816.5], [-36, 819.5]]]) back.line(pts.map(side), 1.2, '#d8a996', { alpha: 0.8 });
	back.done();
}
