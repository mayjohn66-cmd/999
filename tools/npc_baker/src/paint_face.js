// 얼굴 그림 — 좌표는 시트에서 잰 정면 mm 그대로(x 가운데 0, y 바닥에서 높이).
import { px } from './atlas.js';
import { Pen, mixHex, rgba } from './pen.js';
import { EYE, faceXY } from './parts/head.js';
import { clamp } from './util.js';

const SKIN = '#ffe9d8';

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

	// 입: 다문 입술 골을 따라가는 잔잔한 미소. 가운데는 가늘게 이어진다
	for (const m of [-1, 1]) pen.line([[17.2 * m, 1383.1], [13.6 * m, 1380.9], [9 * m, 1379.9], [3.4 * m, 1379.9]], 6.6, '#6d3a2e', { ends: [0.3, 0.1], peak: 0.32 });
	pen.line([[-4.6, 1379.9], [0, 1380.1], [4.6, 1379.9]], 2.4, '#a8705e', { alpha: 0.7, ends: [0.6, 0.6] });
	pen.line([[-4.6, 1372.6], [0, 1371.6], [4.6, 1372.6]], 3.6, '#dba08c', { alpha: 0.6 });
}

/** 선 f를 a에서 b까지 따라가는 점들. d = 위(+)아래(−)로 띄우는 거리(mm) */
const along = (f, a, b, d = 0, n = 18) =>
	Array.from({ length: n + 1 }, (_, i) => {
		const x = a + ((b - a) * i) / n;
		return [x, f(x) + (typeof d === 'function' ? d(x) : d)];
	});
/** 양 끝이 0이고 가운데가 1인 볼록한 모양 */
const bell = (x, a, b, p = 1) => Math.pow(Math.sin(clamp((x - a) / (b - a)) * Math.PI), p);

function eye(ctx, pen, s) {
	const { top, low, lashLow, lashTop, crease, iris } = EYE;
	// 볼 홍조 — 다크서클과 떨어져 그 아래에서 따뜻하게 번진다
	pen.blot(51, 1405.5, 26, 12, '#f39a80', 0.44);
	pen.blot(49, 1407, 17, 6.5, '#f08c74', 0.2);
	for (const [x, y] of [[43, 1405.5], [49.5, 1406.5], [56, 1405.5]]) pen.line([[x + 2, y + 3.2], [x - 1.6, y - 3.2]], 2.6, '#e2846c', { alpha: 0.34 });

	// 무거운 윗눈꺼풀: 쌍꺼풀 선과 속눈썹 사이의 옅은 그늘
	const fold = (x) => (crease(x) - lashTop(x)) * Math.sqrt(clamp((x - 22.5) / 7) * clamp((72.4 - x) / 14));
	pen.area(along(lashTop, 22.5, 72.4, fold, 36), along(lashTop, 72.4, 22.5, -1.2)).fill('#eab5a4', 0.5);

	// 다크서클: 아래 눈꺼풀에 바로 붙은 차가운 자갈색 초승달. 눈꺼풀에 가까울수록 짙다
	const sag = (d, p) => (x) => 0.4 - d * bell(x, 24.5, 73, p);
	pen.area(along(low, 25.5, 72, 0.4), along(low, 72, 25.5, sag(10.4, 0.85))).fill('#ab7479', 0.42);
	pen.area(along(low, 26, 71.5, 0.4), along(low, 71.5, 26, sag(7, 0.8))).fill('#724a55', 0.5);
	pen.area(along(low, 28, 71, 0.4), along(low, 71, 28, sag(3.4, 0.7))).fill('#4b2f39', 0.55);

	// 흰자 — 안쪽은 선 없이 열려 있다
	const white = [along(top, 24.4, 72.6, 2.8), along(low, 72.6, 24.4)];
	pen.area(...white).fill('#fbf5ef');
	pen.area(...white).clip();

	// 홍채: 세로로 조금 납작하다
	const { x: cx, y: cy, rx, ry } = iris;
	const ring = (d) => pen.area(Array.from({ length: 33 }, (_, i) => {
		const a = (i / 32) * Math.PI * 2;
		return [cx + Math.sin(a) * (rx - d), cy + Math.cos(a) * (ry - d)];
	}));
	ring(0).fill('#4a281d');
	const [, yTop] = pen.map(cx, cy + ry);
	const [, yBot] = pen.map(cx, cy - ry);
	const g = ctx.createLinearGradient(0, yTop, 0, yBot);
	g.addColorStop(0, '#4a2419');
	g.addColorStop(0.4, '#8a4f22');
	g.addColorStop(0.6, '#c0822f');
	g.addColorStop(0.8, '#e3b35a');
	g.addColorStop(1, '#f4dc9c');
	ring(1.5).clip();
	ctx.fillStyle = g;
	const [ax, ay] = pen.map(cx - rx * s, cy + ry);
	const [bx, by] = pen.map(cx + rx * s, cy - ry);
	ctx.fillRect(Math.min(ax, bx), Math.min(ay, by), Math.abs(bx - ax), Math.abs(by - ay));
	// 방사 무늬
	for (let i = 0; i < 26; i++) {
		const a = (i / 26) * Math.PI * 2 + 0.1;
		const r0 = 0.44 + (i % 3) * 0.05;
		const p = (r) => [cx + Math.sin(a) * rx * r, cy + Math.cos(a) * ry * r];
		pen.line([p(r0), p(0.84)], 2.4, i % 2 ? '#fff0b8' : '#8e4f1f', { alpha: 0.24 });
	}
	// 아래쪽에 옅게 고이는 빛
	pen.area([[cx - 9.6, cy - 5], [cx, cy - 8.2], [cx + 9.6, cy - 5]], [[cx + 9.6, cy - 5], [cx, cy - 12], [cx - 9.6, cy - 5]]).fill('#fff0c0', 0.45);
	pen.unclip();
	const oval = (x, y, a, b) => pen.area(Array.from({ length: 25 }, (_, i) => [x + Math.sin((i / 24) * Math.PI * 2) * a, y + Math.cos((i / 24) * Math.PI * 2) * b]));
	oval(cx, cy - 0.4, 4.3, 5.3).fill('#26110d');

	// 눈꺼풀이 드리운 그늘: 눈꺼풀과 나란한 또렷한 띠 하나
	const shade = [along(lashLow, 22, 76, 7), along(lashLow, 76, 22, (x) => -3 - 1.5 * bell(x, 20, 78))];
	pen.area(...shade).fill('#b7a6ba', 0.72);
	ring(0).clip();
	pen.area(...shade).fill('#2c1410', 0.66);
	pen.unclip();
	oval(cx, cy - 0.4, 4.3, 5.3).fill('#1f0d0a', 0.75);
	// 마른 눈에 남은 작은 반짝임
	oval(cx - 5.2 * s, 1434.9, 1.2, 1.1).fill('#fff6e0', 0.8);
	pen.unclip();

	// 안쪽 끝에 삐친 속눈썹 한 가닥
	pen.line([[24, 1440.4], [22.9, 1438], [20.9, 1435.4]], 4.4, '#2b1714', { ends: [0.8, 0.03], peak: 0.25 });
	// 아래 속눈썹 — 바깥쪽이 조금 더 굵다
	pen.line(along(low, 30, 70.5, -0.5), 4.6, '#3d242a', { alpha: 0.95, ends: [0.05, 0.35], peak: 0.66 });
	// 쌍꺼풀
	pen.line(along(crease, 24, 72.8), 4.2, '#74402f', { ends: [0.08, 0.04], peak: 0.4 });
	// 눈썹: 힘없이 바깥이 처진다
	pen.line([[24.5, 1479], [35, 1480], [48, 1479], [60, 1476], [72, 1470.6]], 7.6, mixHex('#6b4a3e', '#8a6a5c', 0.2), { alpha: 0.95, ends: [0.3, 0.05], peak: 0.3 });
}
