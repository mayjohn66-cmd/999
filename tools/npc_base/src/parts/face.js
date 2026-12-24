// 소체의 얼굴 입체. 시트의 윤곽 위에 눈썹뼈, 눈두덩, 코, 입술, 턱을 부위별로 빚고, 높낮이는 받은 노멀맵을 따른다.
// 이 파일의 길이는 전부 mm. x는 가운데에서 좌우로(대칭), y는 바닥에서 위로, z는 앞으로.
// field(x, y, z)는 바깥이 +인 대략의 거리이고, 겉면은 이 값이 0인 자리다. 목과 한 덩어리로 이어진다.
import { carve, evened, frame, join, reachTable, root, swell } from '../../../npc_baker/src/kit/field.js';
import { eyeEdge } from '../../../npc_baker/src/kit/head.js';
import { clamp, curve, gauss, lerp, smooth } from '../../../npc_baker/src/util.js';
import { APEX, byHeight, dome, FACE_LINE, HEAD_BACK, HEAD_FRONT, HEAD_SIDE, TOP } from '../sheet.js';
import { neck } from './trunk.js';

// ── 겉틀: 높이 y마다의 가로 단면 ────────────────────────
export { TOP };
export const BOTTOM = 1378.9;
const pick = (pts, lo, hi) => pts.filter(([, y]) => y > lo && y < hi);
/** 앞 윤곽 z. 코와 입술은 아래에서 따로 얹는다 */
export const FRONT = (() => {
	const up = dome(HEAD_FRONT, APEX);
	const low = curve([
		[1378.9, 82.4], [1379.6, 87], [1380.8, 90.2], [1382.6, 93], [1385, 95], [1388.6, 96.4], [1395, 98], [1405, 102.4], [1415, 106.8], [1425, 109.6], [1434, 110.2], [1445, 109.2],
		[1455, 108], [1465, 107.2], [1474, 107.2], [1482, 108.2], [1490, 110.4], [1500, 112.9], [1512, 114.8],
	]);
	return (y) => (y < 1500 ? low(y) : lerp(low(y), up(y), smooth(1500, 1512, y)));
})();
/** 뒤 윤곽 z. 턱 밑면은 목 속으로 올라가고, 뒤통수는 목덜미로 이어진다 */
const BACK = (() => {
	const up = dome(HEAD_BACK, APEX);
	const low = curve([[1378.9, 80], [1380, 77], [1382, 70.5], [1385.5, 59.5], [1388.4, 46], [1392, 30], [1397, 12], [1403, -5], [1410, -19], [1418, -30], [1426, -37.5], [1434, -43], [1442, -49], [1450, -55.4]]);
	return (y) => (y > 1450 ? up(y) : lerp(low(y), up(y), smooth(1436, 1450, y)));
})();
export const WIDTH = (() => {
	const up = dome(pick(HEAD_SIDE, 1500, 1700));
	const low = byHeight(pick(HEAD_SIDE, 1382, 1530));
	const tip = dome([[0, BOTTOM], ...pick(HEAD_SIDE, BOTTOM + 0.2, 1400)]); // 턱 끝은 둥글게 닫힌다
	return (y) => (y < 1392 ? lerp(tip(y), low(y), smooth(1384, 1392, y)) : y < 1505 ? low(y) : lerp(low(y), up(y), smooth(1505, 1525, y)));
})();
/** 가장 넓은 자리의 z. 턱 끝에서 귀 밑까지 올라가는 턱선이 된다. 귀 높이에서는 귀보다 앞에 있어서, 정면에서 머리 옆선이 귀 앞에 그려진다 */
export const EDGE = curve([
	[1378.9, 82], [1380.4, 74], [1383, 64.5], [1387, 55.5], [1392, 48], [1398, 40.8], [1405, 32.4], [1413, 23.8], [1424, 16], [1440, 13], [1460, 12], [1490, 11], [1530, 8], [1570, 8], [1600, 9.6], [TOP, APEX],
]);
/** 앞면의 둥근 곡선이 옆면으로 넘어가는 z */
const SIDE = curve([
	[1378.9, 82], [1380.4, 78], [1383, 72], [1387, 66], [1392, 60], [1398, 54.4], [1405, 47.6], [1413, 40.4], [1424, 32], [1440, 24], [1460, 18], [1490, 14], [1530, 9.6], [1570, 8.4], [1600, 9.6], [TOP, APEX],
]);
const SQUARE = curve([[1379, 1.9], [1390, 2], [1405, 2.08], [1424, 2.2], [1445, 2.26], [1480, 2.26], [1520, 2.3], [1560, 2.24], [1600, 2.1], [TOP, 2]]);
/** 콧대에서 관자놀이까지 비스듬한 면의 기울기. 옆에서 보면 눈이 콧대보다 뒤에 놓인다 */
const SLANT = curve([[1379, 0.2], [1392, 0.46], [1405, 0.58], [1424, 0.6], [1445, 0.58], [1462, 0.62], [1480, 0.64], [1500, 0.52], [1524, 0.3], [1550, 0.12], [1580, 0], [TOP, 0]]);
const SQUARE_BACK = curve([[1379, 1.4], [1412, 1.5], [1436, 2], [1460, 2.2], [1540, 2.2], [TOP, 2]]);

/** 얼굴과 머리를 재는 가운데 점의 높이 */
export const CORE = 1498;
/** 두 면이 만나는 가운데의 둥근 폭. 입 둘레는 더 둥글게 돌아 나가서, 옆에서도 입꼬리가 보인다 */
const BLUNT = curve([[1379, 10], [1392, 7.5], [1424, 7.5], [1442, 11], [TOP, 11]]);
/** 겉틀은 앞면 가운데가 1.36 mm 낮게 나온다. 옆모습에 맞추는 보정(FIT)이 닿지 않는 이마에서만 미리 올려 둔다 */
const lifted = (y) => FRONT(y) + 1.36 * smooth(1484, 1504, y);
const inside = frame({ FRONT: lifted, BACK, WIDTH, EDGE, SIDE, SQUARE, SQUARE_BACK, SLANT, BLUNT, TOP, BOTTOM });
// 턱선과 정수리는 이웃한 값과 고르게 펴서, 표를 이은 자리가 윤곽에서 꺾이지 않게 한다
const reach = reachTable(inside, CORE, { rounds: 4, even: (e, a) => 0.5 * Math.max(smooth(-84, -72, e) * smooth(-20, -32, e) * smooth(140, 118, a), smooth(20, 40, e), smooth(100, 130, a) * smooth(-60, -40, e)) });

// ── 눈 ──────────────────────────────────────────────────
// 왼눈(+X) 정면 좌표. 그림(paint_face.js)도 이 선들을 그대로 따라 그린다.
export const EYE = {
	x: [24.3, 64.8], // 안쪽 눈꼬리, 바깥 눈꼬리
	// 구멍의 위쪽 선은 속눈썹 뒤에 숨고, 아래쪽 선이 아래 눈꺼풀이 된다
	top: curve([[24.3, 1476], [24.8, 1479.6], [26.4, 1483.4], [30, 1487.6], [36, 1490.6], [43, 1491.7], [50, 1491.3], [56, 1489.8], [60.4, 1487.4], [63.2, 1484.8], [64.8, 1481.6]]),
	low: curve([[24.3, 1476], [24.8, 1473.6], [26.6, 1471.2], [30.4, 1469], [36, 1467.7], [42.5, 1467.2], [48.6, 1467.7], [53.6, 1469.4], [57.6, 1472.2], [60.8, 1475.6], [63.2, 1478.8], [64.8, 1481.6]]),
	// 윗속눈썹: 가운데가 둥글게 솟고 바깥 끝이 살짝 들린 띠
	lashLow: curve([[22.6, 1480.4], [25, 1483.4], [28.4, 1486.2], [33, 1488.4], [40, 1489.8], [47, 1489.8], [53, 1488.6], [58, 1486.6], [62, 1484.6], [65.6, 1483.8], [69, 1484.8], [73, 1487.2]]),
	lashTop: curve([[22.6, 1480.8], [25, 1485], [28.4, 1488.8], [33, 1492], [39, 1494.1], [45, 1494.9], [51, 1494.6], [57, 1493], [62, 1490.8], [66, 1489], [70, 1487.8], [73, 1487.6]]),
	crease: curve([[23.6, 1490.4], [27, 1494.6], [32, 1497.6], [38, 1499.2], [45, 1499.4], [52, 1498.4], [58, 1496.6], [64, 1494.4], [70, 1492], [75, 1490.6]]),
	// 감았을 때의 속눈썹 자리. 아랫선은 아래 눈꺼풀 선을 덮어 흰자가 새지 않는다
	shutLow: curve([[22.6, 1477], [24.6, 1474], [27, 1471.2], [30.6, 1468.8], [35.6, 1467], [42, 1466.4], [48.6, 1466.9], [54, 1468.7], [59, 1472.2], [64, 1476.4], [69, 1480.6], [73, 1483.6]]),
	shutTop: curve([[22.6, 1477.5], [24.6, 1476.2], [27, 1474.6], [30.6, 1472.8], [35.6, 1471.2], [42, 1470.6], [48.6, 1471.1], [54, 1472.8], [59, 1475.7], [64, 1479.2], [69, 1482.2], [73, 1484]]),
	// 바깥 눈꼬리의 꼬리 [안쪽 선, 바깥 선]: 눈꼬리를 감싸고 내려와 아래 눈꺼풀 선 속으로 가늘게 스며든다
	tail: [
		[[64.4, 1484.2], [64, 1481.8], [63, 1479.4], [61.6, 1477], [59.7, 1474.6], [57.5, 1472.5], [55.2, 1470.9]],
		[[72.4, 1487.2], [69.8, 1484.6], [67.4, 1481.6], [65, 1478.6], [62.4, 1475.6], [59.2, 1472.8], [55.2, 1470.6]],
	],
	// 안쪽 눈꼬리에서 갈라져 나온 가닥 [아래쪽 뿌리, 위쪽 뿌리, 끝, 감았을 때 끝의 높이]
	hairs: [[[28.4, 1486.6], [28.8, 1489.6], [22.4, 1480.6], 1476.6]],
	iris: { x: 42.8, y: 1480.4, rx: 11.9, ry: 13.3 },
};
export const { rimAt, eyeRim } = eyeEdge(EYE);

// ── 눈두덩 ──────────────────────────────────────────────
const LEVEL = 1480; // 눈높이
// 눈이 놓이는 완만한 면(x → z, 눈높이 기준)
const SOCKET = curve([[4, 105], [12, 101], [18, 98], [24.3, 95], [32, 91.6], [40, 87.6], [46, 84], [52, 79.8], [58, 74.8], [64.8, 68], [70, 61.6], [76, 52.6], [82, 41]]);
// 아래 눈꺼풀에서 볼까지 고르게 차오르는 높이
const FLOW = curve([[1424, 9.6], [1432, 9.2], [1440, 7.6], [1448, 5], [1456, 2.2], [1462, 0.6], [1467, -0.6]]);
export function socket(ax, y) {
	if (y >= 1467) return SOCKET(ax) + 0.05 * (y - LEVEL) - (y - LEVEL) ** 2 / 220;
	return SOCKET(ax) + FLOW(y) + 0.6 - 0.65 - 0.768;
}
/** 눈이 놓이는 면의 가로 기울기 */
export const socketSlope = (ax) => (SOCKET(ax + 0.8) - SOCKET(ax - 0.8)) / 1.6;
// 눈알 앞면의 z. 홍채 자리(31~55)는 거의 정면(+Z)을 보게 나와 있고, 그 바깥의 흰자가 눈꼬리로 급히 돌아 들어간다. 시선은 머리와 함께만 돈다
const BALL = curve([[24.3, 94], [28, 93], [31, 92], [37, 90.4], [43, 88.4], [49, 86.2], [54.6, 83.6], [57.6, 81], [60, 77], [62.4, 72], [64.8, 66.6]]);
/** 아래 눈꺼풀에서 다 차오르기까지의 높이. 홍채가 닿는 자리는 곧게 서서 테두리가 휘지 않는다 */
export const RISE = curve([[26, 2.6], [30, 2.2], [34, 1.4], [38, 0.4], [41, 0.1], [45, 0.1], [48, 0.4], [51, 1.4], [53, 2.6], [56, 4.4], [59, 4.8]]);
/** 다 차오른 눈알이 눈 구멍의 면보다 앞으로 나온 정도 */
const hump = (ax) => (ax > EYE.x[0] && ax < EYE.x[1] ? Math.max(0, BALL(ax) - SOCKET(ax)) : 0);
/** 쌍꺼풀에 이르러 얼굴 면으로 돌아간다 */
const settle = (ax, y) => 1 - smooth(EYE.crease(ax) - 6, EYE.crease(ax) + 0.6, y);
/** 눈알이 앞으로 나온 정도. 아래 눈꺼풀에서 차오르고, 위로는 쌍꺼풀까지 눈꺼풀이 그 위를 감싼다 */
export function bulge(ax, y) {
	const k = clamp((y - EYE.low(ax)) / RISE(ax));
	const lift = lerp(k * (2 - k), k * k * (3 - 2 * k), smooth(50, 56, ax)); // 바깥 흰자는 눈꺼풀 선에서 미끄러지듯 떠오른다
	const round = Math.max(0, 1477 - y) ** 2 / 64; // 아래쪽은 눈알답게 살짝 물러난다
	return Math.max(0, hump(ax) - round) * lift * settle(ax, y);
}
/** 좌우로 고르게 펴 둔 hump. 표의 마디에서 꺾이지 않는다 */
const HUMP = curve(Array.from({ length: 58 }, (_, i) => {
	let [sum, all] = [0, 0];
	for (let k = -3; k <= 3; k += 0.5) {
		const w = Math.exp((-k * k) / 2);
		sum += w * hump(17 + i + 4 * k);
		all += w;
	}
	return [17 + i, sum / all];
}));
/** 감은 속눈썹이 앞으로 나온 정도. 완만하게만 휘어서, 옆에서 봐도 감은 선이 꺾이지 않는다 */
export function shutLash(ax, y) {
	const low = EYE.low(ax);
	return 0.5 * HUMP(ax) * smooth(low - 3, low + 3, y);
}
/** 감은 눈꺼풀 살이 앞으로 나온 정도. 속눈썹에서 눈알의 둥근 면으로 차오른다 */
export function shutLid(ax, y) {
	const top = EYE.shutTop(ax);
	return lerp(shutLash(ax, y), 0.95 * hump(ax), smooth(top, top + 3, y)) * settle(ax, y);
}
/** 눈 구멍 둘레에서 떨어진 거리에 따라 1 → 0. 눈썹뼈 쪽은 넓고 완만하게 풀린다 */
function orbit(ax, y) {
	const [u, v] = [ax - 44.6, y - 1480];
	const [a, b] = [22, 14.4];
	const k0 = Math.hypot(u / a, v / b);
	if (k0 < 1) return 1;
	const d = (k0 * (k0 - 1)) / Math.hypot(u / (a * a), v / (b * b));
	const r = Math.hypot(u, v);
	const up = v / r;
	const side = lerp(20, 12, 0.5 + (0.5 * u) / r); // 콧대 쪽, 관자놀이 쪽
	const far = lerp(side, up > 0 ? 24 : 26, up * up);
	return 1 - smooth(1.5, far, d);
}

// ── 코 ──────────────────────────────────────────────────
/** 옆모습 가운데 선(이마 → 턱 끝) */
const LINE = byHeight([...pick(HEAD_FRONT, 1503, 1560), ...FACE_LINE]);
/** 콧등이 얼굴 면에서 솟은 정도 */
const NOSE = (y) => Math.max(0, LINE(y) - FRONT(y)) * smooth(1427, 1433, y) * smooth(1492, 1478, y);
const NOSE_W = curve([[1427, 5], [1432, 7.4], [1437, 9.8], [1442, 11.8], [1447, 12.8], [1452, 13], [1460, 13.6], [1470, 15], [1484, 17]]);
const NOSE_R = curve([[1430, 0.5], [1438, 0.3], [1446, 0.2], [1450, 0.2], [1456, 0.42], [1466, 0.9], [1480, 1.6]]); // 콧등 모서리의 둥글기
/** 콧등의 모서리만 살짝 둥근 삼각뿔. 옆면과 밑면이 평평한 면으로 남는다 */
function nose(ax, y) {
	const e = NOSE_R(y);
	const v = 1 + e - Math.hypot(ax / NOSE_W(y), e);
	return NOSE(y) * 0.5 * (v + Math.sqrt(v * v + 0.02));
}

// ── 입 ──────────────────────────────────────────────────
/** 다문 입술이 만나는 선. 힘을 뺀 입이라 끝이 아주 조금 내려간다 */
export const MOUTH = curve([[0, 1415], [4, 1415], [9, 1414.7], [13, 1414.3], [17, 1413.7], [22, 1413]]);
export const MOUTH_END = 15.4;
function lips(ax, y) {
	const v = y - MOUTH(ax);
	const wide = (w, p) => Math.pow(clamp(1 - (ax / w) ** 2), p);
	const up = 1.2 * wide(18.5, 1.5) * smooth(-1.5, 4, v) * (1 - smooth(5, 15, v));
	const low = 1.5 * wide(18, 1.8) * smooth(1.5, -4, v) * (1 - smooth(-5, -14, v));
	const crease = 0.25 * wide(MOUTH_END + 1, 1.4) * gauss(v, 1.8);
	return up + low - crease;
}

// ── 옆모습 ──────────────────────────────────────────────
/** 높이마다 둘레와 고르게 섞는 폭. 코끝은 또렷하게 두고, 코 밑에서 턱까지는 넓게 고른다 */
const EVEN = curve([[1378, 0.5], [1384, 1.2], [1392, 2.4], [1428, 2.4], [1440, 1.2], [1449, 0.7], [1456, 1.4], [1470, 3], [1500, 4]]);
/** 코 밑에서 턱 끝까지 매끈하게 이은 가운데 선의 z */
export const profile = evened(LINE, EVEN, 1376, 0.25, 520);

/** 겉틀 앞면에 얹는 부위들의 높낮이(+가 앞으로) */
function relief(ax, y) {
	let z = 0;
	// 눈썹뼈: 눈 위를 감싸는 활 모양 능선
	z += 0.9 * gauss(y - 1508 + (ax - 34) ** 2 / 170, 6.5) * smooth(6, 24, ax) * (1 - smooth(56, 76, ax));
	// 입이 놓이는 완만한 언덕, 입술과 턱 사이의 오목한 자리
	z += 1.4 * swell(ax, y, 0, 1418, 17, 12) - 0.8 * swell(ax, y, 0, 1400, 13, 5);
	if (ax < 22) z += lips(ax, y);
	return z + nose(ax, y);
}

// ── 목 ──────────────────────────────────────────────────
/** 머리만의 거리. fit = 가운데 선을 옆모습에 맞추는 보정 */
function raw(ax, y, z, fit) {
	const fore = smooth(0, 35, z);
	const zz = fore ? z - fore * (relief(ax, y) + (fit ? fit(y) * gauss(ax, 7.5) : 0)) : z;
	const r = Math.hypot(ax, y - CORE, zz) || 1e-6;
	let f = r - reach(ax, y - CORE, zz, r);
	if (z < 0) return f;
	const k = orbit(ax, y) * smooth(15, 32, z);
	if (k > 0) {
		const s = socketSlope(ax);
		f = lerp(f, carve(f, (z - socket(ax, y) - nose(ax, y)) / Math.sqrt(1 + s * s), 2), k);
	}
	return f;
}
const FIT = (() => {
	const rows = [];
	for (let y = BOTTOM + 0.3; y <= 1512; y += 0.3) {
		// 부위들까지 얹은 뒤의 앞면이 옆모습과 맞을 때까지 조금씩 옮긴다. 둥글게 말려 들어가는 턱 밑은 겉틀을 그대로 쓴다
		let k = 0;
		for (let n = 0; n < 5; n++) k += profile(y) - root((t) => raw(0, y, t, () => k), 50, 150);
		rows.push([y, k * smooth(1512, 1492, y) * smooth(1381, 1388, y)]);
	}
	return curve(rows);
})();
/** 머리와 목을 이은 거리. 턱 밑은 좁게, 목덜미는 넓고 둥글게 이어진다 */
export function field(x, y, z) {
	const ax = Math.abs(x);
	const head = raw(ax, y, z, FIT);
	if (y > 1470) return head;
	return join(head, neck(ax, y, z), lerp(7, 15, smooth(14, -26, z)));
}

/** 정면에서 본 (x, y)의 얼굴 표면 z(mm) */
export function front(x, y) {
	const yy = clamp(y, BOTTOM + 0.2, TOP - 0.2);
	const ax = Math.abs(x);
	if (ax >= WIDTH(yy)) return EDGE(yy);
	return root((z) => raw(ax, yy, z, FIT), EDGE(yy) - 2, 140);
}
/** 머릿속 한 점에서 방향 d로 쏜 자리(mm) */
export function ray(d) {
	const t = root((s) => field(d[0] * s, CORE + d[1] * s, d[2] * s), 20, 200, 28);
	return [d[0] * t, CORE + d[1] * t, d[2] * t];
}
