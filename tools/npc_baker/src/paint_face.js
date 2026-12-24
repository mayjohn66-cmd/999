// 얼굴 그림 — 좌표는 시트에서 잰 정면 mm 그대로(x 가운데 0, y 바닥에서 높이). 왼눈(+X)을 그리고 뒤집어 오른눈을 그린다.
import { px, SWATCH } from './atlas.js';
import { Pen, rgba } from './pen.js';
import { EYE, faceSide, faceXY } from './parts/head.js';
import { MOUTH } from './parts/face.js';
import { clamp, lerp, smooth, spline } from './util.js';

const PINK = '#dfa093'; // 머리카락이 얼굴에 드리운 그늘

/** @param long 긴 머리면 앞머리와 옆머리 판의 가장자리를 따라 그늘을 얹는다 */
export function paintFace(ctx, long = true) {
	const map = (x, y) => px('face', ...faceXY(x, y));
	const pen = new Pen(ctx, map);
	ctx.fillStyle = SWATCH.skin;
	ctx.fillRect(0, 0, 1024, 1024);

	// 앞머리 그늘 — 이마 위쪽은 발그레하고 눈썹께에서 살색으로 풀린다
	const [y0, y1] = [map(0, 1522)[1], map(0, 1462)[1]];
	const g = ctx.createLinearGradient(0, y0, 0, y1);
	g.addColorStop(0, rgba('#dda194', 1));
	g.addColorStop(0.3, rgba('#e4aa9b', 0.95));
	g.addColorStop(0.62, rgba('#f0bfae', 0.75));
	g.addColorStop(1, rgba('#f9d4c2', 0));
	ctx.fillStyle = g;
	ctx.fillRect(0, y0, 1024, y1 - y0);
	ctx.fillStyle = '#dda194';
	ctx.fillRect(0, 0, 1024, y0);

	for (const s of [-1, 1]) eye(ctx, new Pen(ctx, (x, y) => map(x * s, y)));
	// 옆머리 판이 볼에 드리운 그늘. 판 끝에서 가늘게 사라진다
	if (long) for (const s of [-1, 1]) {
		const side = new Pen(ctx, (x, y) => map(x * s, y));
		side.area([[76.4, 1443], [75.4, 1437], [72.6, 1429], [68.6, 1421], [63.6, 1414], [58.6, 1408.8]], { corner: true, pts: [[58.6, 1408.8], [70, 1409], [86, 1412], [86, 1443], [76.4, 1443]] }).fill(PINK, 0.8);
		// 끝갈래 밑의 그늘은 옆에서 본 (z, y)로 적는다. 위쪽은 가닥 밑에 숨고, 아래쪽은 가닥 밑선에 나란하다
		const jaw = new Pen(ctx, (z, y) => px('face', ...faceSide(s, z, y)));
		jaw.area([[60, 1393], [54, 1390.9], [47, 1390.4], [38, 1392.4], [30, 1395.4], [22, 1398.6], [12, 1401.4], [2, 1403]], { corner: true, pts: [[2, 1403], [2, 1420], [12, 1419], [24, 1410], [40, 1403.5], [52, 1399], [60, 1393]] }).fill(PINK, 0.8);
	}

	// 코: 콧날 아래의 작은 마름모 그늘과, 그 끝의 짧은 세로선
	pen.area([[-0.3, 1418.6], [-2.6, 1414.4], [-4, 1411]], { corner: true, pts: [[-4, 1411], [-0.6, 1405.4], [1, 1405.4], [4, 1411]] }, [[4, 1411], [2.3, 1414.6], [-0.3, 1418.6]]).fill('#d9a79c');
	pen.line([[0.2, 1408], [0.3, 1403.2]], 6.4, '#33180f', { ends: [0.2, 0.15], peak: 0.45 });

	// 입: 다문 입술 골을 따라가는 짧은 두 획. 가운데는 숨처럼 비워 둔다
	for (const m of [-1, 1]) pen.line(along(MOUTH, 16.8, 3, (x) => 0.1 + 0.5 * smooth(12, 17, x)).map(([x, y]) => [x * m, y]), 6.8, '#1b0c0a', { ends: [0.2, 0.12], peak: 0.45 });
}

/** 선 f를 a에서 b까지 따라가는 점들. d = 위(+)아래(−)로 띄우는 거리(mm) */
const along = (f, a, b, d = 0, n = 18) =>
	Array.from({ length: n + 1 }, (_, i) => {
		const x = a + ((b - a) * i) / n;
		return [x, f(x) + (typeof d === 'function' ? d(x) : d)];
	});
/** 띠 하나: 선 f에서 아래로 lo(x)만큼 떨어진 자리부터 hi(x)만큼 떨어진 자리까지 */
const belt = (pen, f, a, b, lo, hi) => pen.area(along(f, a, b, (x) => -lo(x), 30), along(f, b, a, (x) => -hi(x), 30));
const hump = (x, a, b, p = 1) => Math.pow(Math.sin(clamp((x - a) / (b - a)) * Math.PI), p);

function eye(ctx, pen) {
	const { top, low, lashLow, lashTop, crease, iris } = EYE;
	// 볼의 옅은 홍조
	pen.blot(51, 1409, 27, 14, '#f29a80', 0.3);

	// 눈두덩: 안쪽으로 갈수록 붉고, 속눈썹 바로 위에는 밝은 살이 한 줄 남는다
	pen.blot(30, 1459.5, 17, 9.5, '#d9857a', 0.5);
	pen.blot(48, 1461, 22, 6, '#eba08e', 0.3);
	pen.area(along(lashTop, 27, 68, 0, 24), along(crease, 68, 27, -1.4, 24)).fill('#ffeee4', 0.75);
	pen.line([[27, 1462.8], [31.4, 1465.4], [37, 1466.5], [45.8, 1466.1]], 6, '#6b3d35', { ends: [0.2, 0.04], peak: 0.28 });

	// 다크서클: 눈 밑에 번진 자갈색 → 가장 짙은 띠 → 아래 눈꺼풀 선
	const sag = [[27, 1430.4], [30.4, 1424.4], [36, 1419.6], [43, 1416.4], [50, 1415.2], [57, 1416.4], [62.6, 1420.2], [67, 1426.6], [70.4, 1436]];
	pen.blot(66, 1425, 14, 14, '#c9756c', 0.5);
	pen.area(along(low, 27, 69.6, 0.4), sag.slice().reverse()).fill('#b98a85');
	const lower = spline(sag, 2);
	const inner = (k) => Array.from({ length: 25 }, (_, i) => {
		const [x, y] = lower.at(i / 24);
		return [x, lerp(low(clamp(x, 25.4, 71)), y, k * hump(i / 24, -0.12, 1.1, 0.5))];
	});
	pen.area(along(low, 28, 69, 0.4), inner(0.72).reverse()).fill('#8d5f5f', 0.85);
	pen.area(along(low, 29.5, 67.5, 0.4), inner(0.5).reverse()).fill('#432527', 0.9);

	// 흰자. 안쪽 끝은 선 없이 살로 번진다
	const white = [along(top, 25.2, 71.2, 3), along(low, 71.2, 25.2)];
	pen.area(...white).fill('#fefbf9');
	pen.area(...white).clip();
	pen.line([[24.6, 1446], [24.9, 1438], [26.6, 1431]], 9, '#fbdccd', { alpha: 0.8, ends: [1, 0.6] });
	// 속눈썹이 흰자에 드리운 푸른 그늘
	pen.area({ corner: true, pts: [[57, 1450], [74, 1450], [74, 1439.4], [57, 1439.8]] }).fill('#b7bddd');
	pen.area({ corner: true, pts: [[24, 1450], [40, 1450], [40, 1440.8], [24, 1441.6]] }).fill('#cdcfe6');

	// 홍채: 굵은 테 안쪽이 위는 그늘진 갈색, 아래는 밝은 호박색
	const { x: cx, y: cy, rx, ry } = iris;
	const ring = (d) => pen.area(Array.from({ length: 41 }, (_, i) => {
		const a = (i / 40) * Math.PI * 2;
		return [cx + Math.sin(a) * (rx - d), cy + Math.cos(a) * (ry - d)];
	}));
	ring(0).fill('#0d0605');
	const at = (y) => pen.map(cx, y)[1];
	const [yt, yb] = [at(cy + ry), at(cy - ry)];
	const glow = ctx.createLinearGradient(0, yt, 0, yb);
	const stop = (y, c) => glow.addColorStop(clamp((at(y) - yt) / (yb - yt)), c);
	for (const [y, c] of [[1448, '#54433c'], [1443.6, '#5c4431'], [1440, '#7a5325'], [1439.7, '#d6a156'], [1437, '#e9c67e'], [1433.6, '#f8eab4'], [1429.6, '#fdfade']]) stop(y, c);
	ring(2).clip();
	ctx.fillStyle = glow;
	const [ax, bx] = [pen.map(cx - rx, cy)[0], pen.map(cx + rx, cy)[0]];
	ctx.fillRect(Math.min(ax, bx), yt, Math.abs(bx - ax), yb - yt);
	// 가운데가 더 밝게 트이고 양옆에 짙은 호박색이 남는다
	pen.area([[cx - 7.4, 1439.7], [cx - 6.4, 1435.8], [cx, 1433.4], [cx + 6.4, 1435.8], [cx + 7.4, 1439.7]]).fill('#f7e2a6', 0.7);
	pen.area({ corner: true, pts: [[cx - 14, 1445], [cx + 14, 1445], [cx + 14, 1443.6], [cx - 14, 1443.6]] }).fill('#8b7c80', 0.5);
	pen.unclip();
	pen.area(Array.from({ length: 29 }, (_, i) => [cx + Math.sin((i / 28) * Math.PI * 2) * 4.2, 1440.2 + Math.cos((i / 28) * Math.PI * 2) * 4.7])).fill('#0d0504');
	// 속눈썹 바로 밑의 가는 그늘
	pen.area(along(lashLow, 22, 76, 7), along(lashLow, 76, 22, -0.7)).fill('#160b0a', 0.85);
	pen.unclip();

	// 아래 눈꺼풀 선: 바깥 눈꼬리의 꼬리에서 이어받아 안쪽으로 가늘어진다
	pen.line(along(low, 27.6, 67, -0.55, 26), 8.4, '#140a09', { ends: [0.05, 0.35], peak: 0.74 });
	// 쌍꺼풀
	pen.line(along(crease, 25.6, 60, 0, 24), 9.4, '#2a130d', { ends: [0.1, 0.16], peak: 0.27 });

	// 눈썹: 짙은 윗선과 옅은 아랫선 사이를 회갈색으로 메운다. 바깥으로 힘없이 처진다
	const up = [[18.6, 1477.2], [28, 1478.7], [39, 1479], [50, 1478], [60, 1475.7], [69, 1473.1], [77, 1470.8]];
	const down = [[18.6, 1475.8], [29, 1475.9], [41, 1475.9], [51, 1475.2], [60, 1473.9], [69, 1472.3], [77, 1470.6]];
	pen.area(up, down.slice().reverse()).fill('#a98f86', 0.85);
	pen.line(up, 6.6, '#3b2a26', { ends: [0.35, 0.1], peak: 0.4 });
	pen.line(down.slice(0, 6), 3.4, '#6d5550', { ends: [0.2, 0.1], peak: 0.4 });
}
