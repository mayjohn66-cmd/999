// 맨살: 목·팔·다리. 단단한 경계의 그늘과 옅은 홍조만 얹는다.
import { px, RECT, SWATCH } from './atlas.js';
import { cellPen, stage } from './project.js';

const SHADE = '#dba398';
const LINE = '#b98672';
const corner = (...pts) => ({ corner: true, pts });

export function paintSkin(at, P) {
	for (const c of ['neck', 'arm', 'leg']) {
		at.color.fillStyle = SWATCH.skin;
		at.color.fillRect(...RECT[c]);
	}
	// ── 목 ──
	const around = cellPen(at, (deg, y) => px('neck', 0.5 + deg / 360, (1385 - y) / 150));
	// 턱과 머리카락이 드리운 그늘: 앞에서는 턱 밑으로 뾰족하게 내려오고 옆과 뒤는 귀 밑까지 올라간다
	const ring = (half, top) => [[...half.map(([a, y]) => [-a, y]).reverse(), ...half.slice(1)], corner([181, top], [-181, top])];
	around.fill(ring([[0, 1305.6], [14, 1306.8], [27, 1310.4], [45, 1319.6], [67, 1331.5], [84, 1341], [108, 1350], [140, 1347], [181, 1345]], 1400), SWATCH.skinShade);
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
	// 목끈 바깥쪽을 따라 드리운 그늘 — 끈이 얹힌 자리를 눌러 준다
	const hem = P.NeckStrap.hem.map((pair) => pair.map(([x, y, z]) => [(Math.atan2(x, z) * 180) / Math.PI, y * 1000]));
	const mid = (hem.length - 1) / 2; // 목덜미 한가운데
	for (const half of [hem.slice(0, mid), hem.slice(mid + 1).reverse()]) {
		const back = hem[mid].map(([, y]) => [181 * Math.sign(half[0][0][0]), y]);
		around.fill([[...half.map((v) => v[0]), back[0]], [back[1], ...half.map((v) => v[1]).reverse()]], SHADE);
	}

	// ── 다리 ──
	const wrap = cellPen(at, (deg, y) => px('leg', 0.5 + deg / 360, (620 - y) / 560));
	wrap.fill([corner([-181, 640]), [[-181, 487], [-150, 490], [-115, 484], [-90, 488], [-62, 491], [-30, 489], [0, 492], [32, 492], [62, 497], [90, 492], [120, 489], [150, 491], [181, 487]], corner([181, 640])], SHADE);
	stage(at, P.LeftLeg, 'front', 'leg', (duo) => {
		duo.c.blot(75, 440, 30, 40, '#f8c0a8', 0.5);
		duo.c.blot(74, 428, 20, 18, '#f5a98d', 0.14);
		duo.line([[43, 468], [48, 450], [55, 430]], 2.2 * duo.px, '#c99c8a', { alpha: 0.85, ends: [0.1, 0.1], d: -0.25 });
		duo.line([[96, 467], [92, 453], [87, 437]], 2.2 * duo.px, '#c99c8a', { alpha: 0.85, ends: [0.1, 0.1], d: -0.25 });
	}, { fade: [0.05, 0.3] });
	stage(at, P.LeftLeg, 'back', 'leg', (duo) => {
		duo.c.blot(76, 452, 30, 34, '#f9cbb5', 0.5);
		duo.line([[58, 472], [57.5, 456], [53, 440]], 2.2 * duo.px, '#cfa593', { alpha: 0.75, ends: [0.1, 0.1], d: -0.2 });
		duo.line([[96, 478], [96.5, 462], [100, 445]], 2.2 * duo.px, '#cfa593', { alpha: 0.75, ends: [0.1, 0.1], d: -0.2 });
	}, { fade: [0.05, 0.3] });

	// ── 팔 ── u: 0.5 바깥(손등), 0.75 앞, v: 팔을 따라
	const arm = cellPen(at, (u, v) => px('arm', u, v));
	arm.fill([corner([0, -0.02]), [[0, 0.165], [0.12, 0.185], [0.25, 0.165], [0.38, 0.12], [0.5, 0.098], [0.62, 0.12], [0.75, 0.165], [0.88, 0.185], [1, 0.165]], corner([1, -0.02])], '#e7b5a4');
	stage(at, P.LeftArm, 'left', 'arm', (duo) => {
		// 흐릿한 화상 자국들 — 오븐 앞에서 오래 일한 손
		for (const [a, b, c] of [[[-11, 885], [-20, 889], [-30, 893]], [[-14, 893], [-26, 896], [-37, 898]], [[-28, 862], [-38, 866], [-48, 871]], [[-6, 829], [-16, 832], [-29, 831.5]], [[-10, 818.5], [-19, 822], [-29, 826]]]) duo.line([a, b, c], 1.5 * duo.px, '#dba892', { alpha: 0.8, ends: [0.1, 0.1] });
	}, { fade: [0.05, 0.3] });
	stage(at, P.LeftArm, 'right', 'arm', (duo) => {
		duo.c.blot(-18, 790, 30, 26, '#f1b29f', 0.45); // 손바닥
	}, { fade: [0.05, 0.3] });
	// 손끝으로 갈수록 발그레하게
	const [x, y0] = px('arm', 0, 0.76);
	const [x1, y1] = px('arm', 1, 0.985);
	const g = at.color.createLinearGradient(0, y0, 0, y1);
	g.addColorStop(0, 'rgba(240,164,144,0)');
	g.addColorStop(0.55, 'rgba(240,164,144,0.28)');
	g.addColorStop(1, 'rgba(236,150,130,0.62)');
	at.color.fillStyle = g;
	at.color.fillRect(x - 4, y0, x1 - x + 8, RECT.arm[1] + RECT.arm[3] - y0);
}
