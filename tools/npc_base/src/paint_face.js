// 소체의 얼굴 그림 — 좌표는 시트에서 잰 정면 mm 그대로(x 가운데 0, y 바닥에서 높이). 왼눈(+X)을 그리고 뒤집어 오른눈을 그린다.
import { along, Pen, rgba } from '../../npc_baker/src/pen.js';
import { clamp, smooth } from '../../npc_baker/src/util.js';
import { px, RECT, SWATCH } from './atlas.js';
import { EYE, MOUTH } from './parts/face.js';
import { faceXY } from './parts/skull.js';

/** 시트에서 빛이 맺힌 자리는 두 눈 모두 화면의 왼쪽 위다. 그래서 눈마다 안팎이 다르다 */
const GLINT = { left: [37.9, 1484.7], right: [47.4, 1484.2] };

export function paintFace(ctx) {
	const map = (x, y) => px('face', ...faceXY(x, y));
	const pen = new Pen(ctx, map);
	ctx.fillStyle = SWATCH.skin;
	ctx.fillRect(...RECT.face);

	// 이마에 맺힌 빛
	pen.area([[-61, 1571.6], [-58.4, 1578.6], [-52.8, 1585], [-46.8, 1587.2], [-46.4, 1583], [-51, 1577], [-56.6, 1571.4], [-60.4, 1569.6], [-61, 1571.6]]).fill('#fffaf2', 0.72);

	for (const s of [1, -1]) eye(ctx, new Pen(ctx, (x, y) => map(x * s, y)), s > 0 ? GLINT.left : GLINT.right);

	// 코: 콧날 끝의 가느다란 쐐기 그늘과, 옆에서 보이는 코 밑면의 홍조
	pen.area([[1, 1452], [-0.6, 1446], [-2.8, 1441.4]], [[-2.8, 1441.4], [-0.4, 1437.6], [1.6, 1436.6]], [[1.6, 1436.6], [3.4, 1441], [2.4, 1446.6], [1, 1452]]).fill('#dba494');
	pen.line([[0.9, 1445], [1.2, 1441], [1.4, 1437]], 4.6, '#a0685a', { alpha: 0.75, ends: [0.05, 0.5], peak: 0.7 });
	for (const s of [1, -1]) pen.blot(5 * s, 1438.2, 3.4, 4.6, '#e39c88', 0.28);

	// 입: 가운데가 끊긴 두 획과 아랫입술 밑의 짧은 그늘
	for (const m of [-1, 1]) pen.line(along(MOUTH, 17, 3.6).map(([x, y]) => [x * m, y]), 7, '#7d5546', { ends: [0.35, 0.2], peak: 0.45 });
	pen.line([[-5.4, 1404.8], [0, 1404.4], [5.4, 1404.8]], 6.4, '#c08f7f', { alpha: 0.85, ends: [0.2, 0.2] });
}

/** @param glint 빛이 맺힌 자리 */
function eye(ctx, pen, glint) {
	const { top, low, lashLow, iris } = EYE;

	// 흰자. 안쪽 끝과 아랫선은 선 없이 살과 맞닿는다
	const white = [along(top, 24.3, 64.8, 3), along(low, 64.8, 24.3)];
	pen.area(...white).fill('#fefcf9');
	pen.area(...white).clip();
	pen.area(along(lashLow, 22, 70, 6), along(lashLow, 70, 22, (x) => -2.4 - 1.6 * smooth(50, 58, x))).fill('#d9d3df', 0.9); // 속눈썹이 드리운 그늘
	pen.area({ corner: true, pts: [[59.6, 1488], [68, 1488], [68, 1472], [57, 1472]] }).fill('#dcd8e6', 0.55);

	// 홍채: 짙은 테 안쪽이 위는 그늘진 밤색, 아래는 밝은 호박색
	const { x: cx, y: cy, rx, ry } = iris;
	const ring = (d) => pen.area(Array.from({ length: 41 }, (_, i) => {
		const a = (i / 40) * Math.PI * 2;
		return [cx + Math.sin(a) * (rx - d), cy + Math.cos(a) * (ry - d)];
	}));
	ring(0).fill('#3a2011');
	const at = (y) => pen.map(cx, y)[1];
	const [yt, yb] = [at(cy + ry), at(cy - ry)];
	const glow = ctx.createLinearGradient(0, yt, 0, yb);
	for (const [y, c] of [[1492, '#3f1c0b'], [1487.6, '#5e2f13'], [1483.4, '#87501f'], [1479.6, '#b27430'], [1477, '#d79a45'], [1474.4, '#f0c26c'], [1471.4, '#fcdd98'], [1468.8, '#ffecc2']]) glow.addColorStop(clamp((at(y) - yt) / (yb - yt)), c);
	ring(1.9).clip();
	ctx.fillStyle = glow;
	const [ax, bx] = [pen.map(cx - rx, cy)[0], pen.map(cx + rx, cy)[0]];
	ctx.fillRect(Math.min(ax, bx), yt, Math.abs(bx - ax), yb - yt);
	// 양옆에서 비치는 밝은 밤색과, 동공 밑에 모인 빛
	pen.blot(cx + 6.6, 1481.6, 3.6, 5, '#c07b3a', 0.75);
	pen.blot(cx - 7, 1479.4, 3, 4.6, '#c07b3a', 0.7);
	pen.blot(cx, 1471.4, 7.4, 3.6, '#fff0c4', 0.85);
	pen.unclip();
	ring(0).clip();
	pen.area(along(lashLow, 22, 70, 6), along(lashLow, 70, 22, -1.8)).fill('#2a120a', 0.72); // 속눈썹 바로 밑의 짙은 그늘
	pen.unclip();
	// 동공: 위로는 그늘에 묻히고 아래 끝이 살짝 뾰족하다
	pen.area([[cx, 1487.6], [cx + 3.6, 1486], [cx + 4.4, 1481.8], [cx + 3, 1477.8], [cx, 1475.2]], [[cx, 1475.2], [cx - 3, 1477.8], [cx - 4.4, 1481.8], [cx - 3.6, 1486], [cx, 1487.6]]).fill('#2f150a', 0.94);
	pen.unclip();
	// 맺힌 빛
	const dot = (x, y, r) => pen.area(Array.from({ length: 25 }, (_, i) => [x + Math.sin((i / 24) * Math.PI * 2) * r, y + Math.cos((i / 24) * Math.PI * 2) * r * 1.04]));
	dot(...glint, 3).fill('#fffdf7');
	dot(cx + 3.4, 1478.6, 0.85).fill('#fff6df', 0.85);

	// 아래 눈꺼풀: 안쪽은 비워 두고 바깥 눈꼬리에서 이어받아 옅게 사라진다
	pen.line(along(low, 36, 62.6, -0.3, 22), 5, '#6f4a3c', { alpha: 0.75, ends: [0.02, 0.6], peak: 0.86 });
	// 쌍꺼풀: 안쪽 절반에만 긋는다
	pen.line([[24.6, 1490.8], [27, 1493.4], [30.4, 1495.6], [34.6, 1497.2], [39, 1498], [44, 1498.2]], 6.6, '#4a2b20', { ends: [0.1, 0.02], peak: 0.4 });

	// 눈썹: 안쪽이 짙고 바깥으로 갈수록 가늘고 옅어진다
	const brow = [[18.8, 1500.8], [22.4, 1503.7], [27.4, 1506.3], [34, 1508.7], [41.4, 1510.5], [48.4, 1511.5], [55.4, 1511.9], [62.4, 1511.6], [68.4, 1510.6], [72, 1509.7]];
	pen.line(brow, 11, fade(ctx, pen), { ends: [0.16, 0.05], peak: 0.36 });
}

/** 눈썹의 색: 안쪽 끝에서 바깥 끝으로 옅어진다 */
function fade(ctx, pen) {
	const g = ctx.createLinearGradient(pen.map(18, 1508)[0], 0, pen.map(73, 1508)[0], 0);
	for (const [t, a] of [[0, 0.9], [0.12, 1], [0.6, 0.96], [0.82, 0.62], [1, 0.12]]) g.addColorStop(t, rgba('#38220f', a));
	return g;
}
