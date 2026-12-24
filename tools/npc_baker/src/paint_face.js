// 얼굴 그림 — 좌표는 시트에서 잰 정면 mm 그대로(x 가운데 0, y 바닥에서 높이).
import { px } from './atlas.js';
import { Pen, mixHex, rgba } from './pen.js';
import { faceXY } from './parts/head.js';

export const SKIN = '#ffe9d8';

export function paintFace(ctx) {
	const map = (x, y) => px('face', ...faceXY(x, y));
	const pen = new Pen(ctx, map);
	ctx.fillStyle = SKIN;
	ctx.fillRect(0, 0, 1024, 1024);

	// 앞머리 그늘 — 이마 위쪽만 발그레하게
	const g0 = map(0, 1520)[1];
	const g1 = map(0, 1464)[1];
	const g = ctx.createLinearGradient(0, g0, 0, g1);
	g.addColorStop(0, rgba('#e6ad9a', 0.85));
	g.addColorStop(0.45, rgba('#f0bfac', 0.7));
	g.addColorStop(1, rgba('#f6cdbb', 0));
	ctx.fillStyle = g;
	ctx.fillRect(0, g0, 1024, g1 - g0);
	ctx.fillStyle = rgba('#e6ad9a', 0.85);
	ctx.fillRect(0, 0, 1024, g0);

	for (const s of [-1, 1]) eye(ctx, new Pen(ctx, (x, y) => map(x * s, y)), s);

	// 코: 작은 삼각 그늘 하나
	pen.area([[-3.6, 1416.5], [0.2, 1418.2], [3.4, 1416.2]], [[3.4, 1416.2], [2, 1409], [0.2, 1403.4]], [[0.2, 1403.4], [-2.2, 1409], [-3.6, 1416.5]]).fill('#eec0aa', 0.6);
	pen.line([[-2.2, 1405.4], [0.2, 1403.6], [2.4, 1405.2]], 3, '#c98a76', { alpha: 0.7 });

	// 입: 가운데가 비어 있는 잔잔한 미소
	pen.line([[-17, 1382.9], [-13.2, 1380.5], [-8.8, 1379.5], [-4.2, 1379.6]], 5.6, '#84503f', { alpha: 0.95, ends: [0.35, 0.05], peak: 0.35 });
	pen.line([[17, 1382.9], [13.2, 1380.5], [8.8, 1379.5], [4.2, 1379.6]], 5.6, '#84503f', { alpha: 0.95, ends: [0.35, 0.05], peak: 0.35 });
	pen.line([[-4.4, 1373.4], [0, 1372.4], [4.4, 1373.4]], 3.4, '#e3ab97', { alpha: 0.55 });
}

function eye(ctx, pen, s) {
	// 볼 홍조
	pen.blot(51, 1412, 27, 15, '#f39a80', 0.42);
	pen.blot(49, 1416, 18, 8, '#f08c74', 0.2);
	for (const [x, y] of [[43, 1411], [49.5, 1412], [56, 1411]]) pen.line([[x + 2, y + 3.4], [x - 1.6, y - 3.4]], 2.6, '#e2846c', { alpha: 0.34 });

	// 눈두덩 그늘과 다크서클
	pen.area([[24, 1445], [31, 1456], [46, 1458.6], [62, 1456], [78, 1446]], [[78, 1446], [50, 1440], [24, 1445]]).fill('#f3c4b0', 0.55);
	pen.area([[27, 1434], [36, 1425.6], [48, 1423.4], [60, 1425.6], [71, 1433]], [[71, 1433], [62, 1420.6], [48, 1414.6], [35, 1418.6], [27, 1434]]).fill('#b9776c', 0.3);
	pen.area([[31, 1429], [39, 1424.8], [48, 1423.4], [58, 1424.8], [66, 1429]], [[66, 1429], [58, 1421], [48, 1418.4], [38, 1420.6], [31, 1429]]).fill('#8f5250', 0.34);

	// 흰자 — 안쪽은 선 없이 열려 있다
	const white = [
		[[25.5, 1443.4], [30, 1447], [40, 1449.2], [54, 1449], [66, 1446], [71.5, 1441]],
		[[71.5, 1441], [69, 1435.4], [62.5, 1430], [54, 1427.3], [46, 1426.8], [38, 1428.2], [31.5, 1433], [27.4, 1439], [25.5, 1443.4]],
	];
	pen.area(...white).fill('#fffaf4');
	pen.area(...white).clip();
	pen.area([[22, 1452], [50, 1456], [80, 1450]], [[80, 1440], [66, 1443.4], [52, 1445.4], [38, 1445.6], [22, 1441]]).fill('#c9b2b4', 0.75);

	// 홍채
	const cx = 45;
	const cy = 1439;
	const R = 13.4;
	const ring = (r, dx = 0, dy = 0, sx = 1) => {
		const pts = Array.from({ length: 25 }, (_, i) => {
			const a = (i / 24) * Math.PI * 2;
			return [cx + dx + Math.sin(a) * r * sx, cy + dy + Math.cos(a) * r];
		});
		return pen.area(pts);
	};
	ring(R).fill('#5a3426');
	ring(R).clip();
	const [, yTop] = pen.map(cx, cy + R);
	const [, yBot] = pen.map(cx, cy - R);
	const g = ctx.createLinearGradient(0, yTop, 0, yBot);
	g.addColorStop(0, '#4a2419');
	g.addColorStop(0.34, '#7c4320');
	g.addColorStop(0.56, '#c07a2c');
	g.addColorStop(0.78, '#eab654');
	g.addColorStop(1, '#fbe6a4');
	ring(R - 1.5).clip();
	ctx.fillStyle = g;
	const [ax, ay] = pen.map(cx - R * s, cy + R);
	const [bx, by] = pen.map(cx + R * s, cy - R);
	ctx.fillRect(Math.min(ax, bx), Math.min(ay, by), Math.abs(bx - ax), Math.abs(by - ay));
	// 방사 무늬
	for (let i = 0; i < 26; i++) {
		const a = (i / 26) * Math.PI * 2 + 0.1;
		const r0 = 5.6 + (i % 3) * 0.7;
		pen.line([[cx + Math.sin(a) * r0, cy + Math.cos(a) * r0], [cx + Math.sin(a) * (R - 2.2), cy + Math.cos(a) * (R - 2.2)]], 2.6, i % 2 ? '#fff0b8' : '#8e4f1f', { alpha: 0.26 });
	}
	// 아래쪽에 고이는 빛
	pen.area([[cx - 10.4, cy - 4.6], [cx, cy - 8.6], [cx + 10.4, cy - 4.6]], [[cx + 10.4, cy - 4.6], [cx, cy - 13], [cx - 10.4, cy - 4.6]]).fill('#fff3c4', 0.62);
	// 위쪽 속눈썹 그늘
	pen.area([[cx - 16, 1456], [cx + 16, 1456]], [[cx + 16, 1442.6], [cx + 6, 1441.4], [cx - 6, 1441.4], [cx - 16, 1442.6]]).fill('#3a1a14', 0.55);
	pen.unclip();
	pen.unclip();
	// 눈동자
	const pupil = Array.from({ length: 21 }, (_, i) => {
		const a = (i / 20) * Math.PI * 2;
		return [cx + Math.sin(a) * 4.5, cy + 0.6 + Math.cos(a) * 5.6];
	});
	pen.area(pupil).fill('#2b120e');
	// 피곤해서 옅은 반짝임 하나
	const dot = (x, y, r, a) => pen.area(Array.from({ length: 17 }, (_, i) => [x + Math.sin((i / 16) * 6.2832) * r, y + Math.cos((i / 16) * 6.2832) * r * 1.1])).fill('#fffdf2', a);
	dot(cx - 5.6 * s, 1444.6, 2.5, 0.95);
	dot(cx + 5.2 * s, 1433.8, 1.3, 0.7);
	pen.unclip();

	// 눈꼬리 쪽 속눈썹 삼각
	pen.area([[60, 1449], [70, 1448], [79, 1443.4]], { corner: true, pts: [[79, 1443.4], [72.6, 1441.6], [69.4, 1436.2], [67.6, 1441.4], [60, 1449]] }).fill('#2b1714');
	// 아래 속눈썹 — 가운데만 가늘게
	pen.line([[34, 1429.6], [40, 1426.6], [48, 1425.4], [57, 1426.6], [65, 1430.8]], 4.2, '#8a4f43', { alpha: 0.85, ends: [0.05, 0.2], peak: 0.6 });
	// 쌍꺼풀
	pen.line([[25, 1454.4], [32, 1458], [44, 1459.6], [58, 1458.6], [70, 1454.2]], 4, '#a9685a', { alpha: 0.85, ends: [0.05, 0.05] });
	// 눈썹: 힘없이 바깥이 처진다
	pen.line([[24.5, 1479], [35, 1480], [48, 1479], [60, 1476], [72, 1470.6]], 7.6, mixHex('#6b4a3e', '#8a6a5c', 0.2), { alpha: 0.95, ends: [0.3, 0.05], peak: 0.3 });
}
