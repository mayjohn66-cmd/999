// 얼굴 입체 — 시트에서 잰 윤곽(정면 폭, 옆모습) 위에 눈썹뼈, 눈두덩, 코, 볼, 입술, 턱을 부위별로 빚는다.
// 이 파일의 길이는 전부 mm. x는 가운데에서 좌우로(대칭), y는 바닥에서 위로, z는 앞으로.
// field(x, y, z)는 바깥이 +인 대략의 거리이고, 얼굴 표면은 이 값이 0인 자리다.
import { clamp, curve, gauss, lerp, smooth, spline } from '../util.js';

// ── 겉틀: 높이 y마다의 가로 단면 ────────────────────────
/** 앞 윤곽 z. 코와 입술, 턱 끝은 아래에서 따로 얹는다 */
export const FRONT = curve([
	[1343.5, 74], [1344.6, 78], [1347.5, 82], [1355, 85.8], [1365, 90.6], [1375, 95.4], [1385, 100.8],
	[1395, 103.8], [1410, 104], [1425, 101.6], [1440, 98.2], [1455, 96.4], [1470, 96], [1485, 95],
	[1500, 93], [1520, 88], [1540, 80], [1560, 67], [1575, 52], [1586, 35], [1592, 18], [1594, 0],
]);
const BACK = curve([
	[1343.5, 73], [1344.2, 65], [1347, 50.5], [1350.6, 39], [1357, 24], [1364, 7], [1371.5, -10], [1380, -32], [1400, -58], [1420, -75],
	[1450, -92], [1480, -101], [1510, -103], [1540, -95], [1565, -75], [1582, -48], [1591, -22], [1594, 0],
]);
export const WIDTH = curve([
	[1343.5, 0], [1344.4, 4.6], [1346.4, 9.4], [1351.5, 18], [1358, 28.8], [1363, 36.8], [1370, 46.4], [1379, 54.9],
	[1388, 61.2], [1396, 65.8], [1410, 71.8], [1430, 78.2], [1450, 83.2], [1470, 86], [1500, 87], [1530, 83.5],
	[1555, 73], [1575, 55], [1588, 31], [1594, 0],
]);
/** 가장 넓은 자리의 z. 턱 끝에서 귀 밑까지 곧게 올라가는 턱선이 된다 */
export const EDGE = curve([
	[1343.5, 76], [1346, 64.5], [1349, 54.5], [1353, 45], [1358, 36.5], [1363, 29.5], [1370, 21], [1379, 10.5], [1388, 1.5], [1396, -4.5],
	[1404, -8], [1412, -9.5], [1425, -9], [1440, -5], [1460, 0], [1500, 0], [1594, 0],
]);
/** 앞면의 둥근 곡선이 옆면으로 넘어가는 z. 여기서 턱선(EDGE)까지는 평평한 옆면이다 */
const SIDE = curve([
	[1343.5, 76], [1348, 71], [1356, 60.5], [1370, 45.5], [1385, 33], [1400, 23], [1420, 15], [1440, 11], [1460, 9], [1500, 6], [1540, 3], [1594, 0],
]);
// 단면이 네모난 정도(앞면, 턱 밑과 뒤통수). 턱 밑은 거의 곧아서 턱선이 모서리로 남는다
const SQUARE = curve([[1344, 1.9], [1370, 1.95], [1396, 2.02], [1425, 2.12], [1440, 2.16], [1460, 2.12], [1500, 2.12], [1594, 2]]);
/** 콧대에서 관자놀이까지 거의 평평하게 비스듬한 면의 기울기. 옆에서 보면 눈이 콧대보다 한참 뒤에 놓인다 */
const SLANT = curve([[1344, 0.2], [1370, 0.46], [1384, 0.62], [1396, 0.72], [1410, 0.77], [1425, 0.785], [1440, 0.79], [1470, 0.79], [1500, 0.72], [1530, 0.55], [1560, 0.3], [1594, 0]]);
/** 비스듬한 두 면이 만나는 가운데는 이 폭만큼 둥글다 */
const BLUNT = 11;
const SQUARE_BACK = curve([[1344, 1.4], [1396, 1.4], [1425, 2.2], [1594, 2.2]]);

/** 두 덩어리를 k만큼 둥글게 이어 붙인다 */
const join = (a, b, k) => {
	const h = Math.max(k - Math.abs(a - b), 0) / k;
	return Math.min(a, b) - h * h * k * 0.25;
};

export const TOP = 1593.9;
export const BOTTOM = 1343.6;
/** 겉틀 단면 안쪽인가 */
function inside(ax, y, z) {
	if (y <= BOTTOM || y >= TOP) return false;
	const w = WIDTH(y);
	if (ax >= w) return false;
	const zc = EDGE(y);
	if (z >= zc) {
		const zs = Math.max(SIDE(y), zc);
		const n = SQUARE(y);
		const bow = zs + (FRONT(y) - zs) * Math.pow(1 - Math.pow(ax / w, n), 1 / n);
		return z < join(bow, FRONT(y) + 2 - SLANT(y) * (Math.hypot(ax, BLUNT) - BLUNT), 9);
	}
	const n = SQUARE_BACK(y);
	return z > zc - (zc - BACK(y)) * Math.pow(1 - Math.pow(ax / w, n), 1 / n);
}

// 머릿속 한 점에서 사방으로 쏜 거리를 표로 만들어 두고 부드럽게 잇는다
export const CORE = 1455;
const STEP = 1.5;
const [NA, NE] = [180 / STEP, 180 / STEP];
const TABLE = (() => {
	const t = new Float64Array((NA + 1) * (NE + 1));
	for (let j = 0; j <= NE; j++)
		for (let i = 0; i <= NA; i++) {
			const a = (i * STEP * Math.PI) / 180;
			const e = ((j * STEP - 90) * Math.PI) / 180;
			const d = [Math.sin(a) * Math.cos(e), Math.sin(e), Math.cos(a) * Math.cos(e)];
			let lo = 0;
			let hi = 240;
			for (let k = 0; k < 20; k++) {
				const m = (lo + hi) / 2;
				if (inside(Math.abs(d[0] * m), CORE + d[1] * m, d[2] * m)) lo = m;
				else hi = m;
			}
			t[j * (NA + 1) + i] = lo;
		}
	// 턱선 둘레는 이웃한 값의 가운데로 두 번 당겨, 표를 이은 자리가 윤곽에서 꺾이지 않게 한다(라플라시안)
	const at = (a, b) => t[clamp(b, 0, NE) * (NA + 1) + (a < 0 ? -a : a > NA ? 2 * NA - a : a)];
	for (let n = 0; n < 2; n++) {
		const even = t.map((v, k) => {
			const [i, j] = [k % (NA + 1), Math.floor(k / (NA + 1))];
			const e = j * STEP - 90;
			const w = 0.5 * smooth(-82, -70, e) * smooth(-14, -26, e) * smooth(126, 104, i * STEP);
			return w ? lerp(v, (at(i - 1, j) + at(i + 1, j) + at(i, j - 1) + at(i, j + 1)) / 4, w) : v;
		});
		t.set(even);
	}
	return t;
})();
const cubic = (a, b, c, d, t) => b + 0.5 * t * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a)));
function reach(ax, dy, z, r) {
	const u = (Math.atan2(ax, z) * 180) / Math.PI / STEP;
	const v = ((Math.asin(clamp(dy / r, -1, 1)) * 180) / Math.PI + 90) / STEP;
	const i = Math.min(NA - 1, Math.floor(u));
	const j = Math.min(NE - 1, Math.floor(v));
	const at = (a, b) => TABLE[clamp(b, 0, NE) * (NA + 1) + (a < 0 ? -a : a > NA ? 2 * NA - a : a)];
	const row = (b) => cubic(at(i - 1, b), at(i, b), at(i + 1, b), at(i + 2, b), u - i);
	return cubic(row(j - 1), row(j), row(j + 1), row(j + 2), v - j);
}

// ── 덩어리 도구 ─────────────────────────────────────────
/** a에서 b 바깥쪽을 둥글게 깎아 낸다 */
const carve = (a, b, k) => -join(-a, -b, k);
const ball = (x, y, z, c, r) => {
	const [a, b, d] = [(x - c[0]) / r[0], (y - c[1]) / r[1], (z - c[2]) / r[2]];
	const k0 = Math.hypot(a, b, d);
	const k1 = Math.hypot(a / r[0], b / r[1], d / r[2]);
	return k1 < 1e-9 ? -Math.min(...r) : (k0 * (k0 - 1)) / k1;
};
/** 살을 살짝 올리거나(+) 파는(−) 자리. 정면에서 본 가운데와 퍼진 정도 */
const swell = (ax, y, cx, cy, sx, sy) => Math.exp(-((ax - cx) ** 2) / (2 * sx * sx) - (y - cy) ** 2 / (2 * sy * sy));
/** 콧방울 옆에서 볼로 넘어가는 자리를 메운 두께. 층이 지면 고개를 45°쯤 돌렸을 때 접힌 선이 얼굴 안쪽에 뜬다 */
const fill = (ax, y) => 5.4 * swell(ax, y, 29, 1402, ax < 29 ? 8.5 : 12, 7.5);

// ── 눈 ──────────────────────────────────────────────────
// 왼눈(+X) 정면 좌표, mm. 그림(paint_face.js)도 이 선들을 그대로 따라 그린다.
export const EYE = {
	x: [25.2, 71.2], // 안쪽 눈꼬리, 바깥 눈꼬리
	// 구멍의 위쪽 선은 속눈썹 뒤에 숨고, 아래쪽 선이 아래 눈꺼풀이 된다
	top: curve([[25.2, 1438], [25.6, 1441], [26.6, 1444], [28.6, 1446.4], [33, 1447.8], [45, 1448.4], [56, 1448.2], [63, 1447.4], [67.5, 1446], [70, 1444.5], [71.2, 1442.2]]),
	low: curve([[25.2, 1438], [25.6, 1434.8], [26.8, 1432.2], [29.5, 1430], [34, 1428.4], [39, 1427.4], [45, 1427], [52, 1427.2], [57, 1428.2], [62, 1430.3], [66, 1433.4], [68.4, 1436.6], [70.2, 1439.8], [71.2, 1442.2]]),
	// 윗속눈썹: 거의 수평으로 무겁게 내려앉은 두꺼운 띠
	lashLow: curve([[22.4, 1444.5], [25, 1444.9], [28, 1445.4], [33, 1445.4], [45, 1445.5], [57, 1445.3], [63, 1444.7], [68, 1443.6], [71, 1443.1], [75, 1443.8], [82, 1446.4]]),
	lashTop: curve([[22.4, 1444.9], [24.6, 1447.6], [28, 1449.9], [33, 1451.6], [40, 1452.5], [50, 1452.5], [58, 1451.7], [66, 1450], [72, 1448.4], [77, 1447.2], [82, 1446.8]]),
	crease: curve([[24, 1453.2], [28, 1455.1], [33, 1456.7], [40, 1457.3], [50, 1457], [58, 1456.2], [66, 1454.4], [74, 1451.2], [82, 1448]]),
	// 감았을 때의 속눈썹 자리. 아랫선은 아래 눈꺼풀 선을 덮어 흰자가 새지 않는다
	shutLow: curve([[22.4, 1439.4], [24.8, 1435], [27, 1431.8], [30, 1429.3], [34, 1427.8], [40, 1426.7], [47, 1426.3], [55, 1426.6], [63, 1428.8], [70, 1433.4], [76, 1438.2], [82, 1442.4]]),
	shutTop: curve([[22.4, 1439.9], [24.8, 1437], [27, 1434.9], [30, 1433.1], [34, 1431.8], [40, 1430.7], [47, 1430.2], [55, 1430.5], [63, 1432.6], [70, 1436.2], [76, 1439.8], [82, 1442.9]]),
	// 바깥 눈꼬리의 꼬리 [안쪽 선, 바깥 선]: 눈꼬리를 뾰족하게 감싸고 내려와, 그려 둔 아래 눈꺼풀 선 속으로 가늘게 스며든다
	tail: [
		[[71, 1443.2], [70.4, 1441.2], [69.4, 1438.9], [68.2, 1436.6], [66.8, 1434.6], [65.2, 1432.95], [63.4, 1431.4], [61.4, 1430], [59.6, 1428.9], [57.8, 1428]],
		[[81.6, 1446.5], [79.2, 1444.9], [76.4, 1442.2], [73.6, 1439.1], [70.8, 1436.3], [68.2, 1434], [65.2, 1431.8], [61.6, 1429.6], [59.8, 1428.6], [57.8, 1427.9]],
	],
	// 안쪽 눈꼬리에서 갈라져 나온 가닥 [아래쪽 뿌리, 위쪽 뿌리, 끝, 감았을 때 끝의 높이]
	hairs: [
		[[28.4, 1445.4], [28.8, 1448.4], [21.8, 1444.1], 1440],
		[[28.8, 1447.9], [31.6, 1451.3], [23.6, 1449.2], 1441.5],
	],
	iris: { x: 48, y: 1442, rx: 13.9, ry: 14.7 }, // 정면에서 보이는 흰자의 한가운데
};
/** 눈꺼풀 둘레의 위쪽 선(안쪽 → 바깥 눈꼬리)과 아래쪽 선(바깥 → 안쪽). t = 0~1 */
const RIM = [[EYE.top, 0, 1], [EYE.low, 1, 0]].map(([f, a, b]) => {
	// 눈꼬리 쪽을 촘촘히 재서 길이로 고르게 나눈다
	const s = spline(Array.from({ length: 25 }, (_, i) => {
		const x = lerp(EYE.x[a], EYE.x[b], 0.5 - 0.5 * Math.cos((i / 24) * Math.PI));
		return [x, f(x)];
	}), 2);
	return s.at;
});
/** 위쪽 선을 a칸, 아래쪽 선을 b칸으로 나눴을 때 k번째 자리(소수도 된다) */
export const rimAt = (k, a, b) => (k < a ? RIM[0](k / a) : RIM[1]((k - a) / b));
/** 눈꺼풀 둘레: 안쪽 눈꼬리에서 위로 a칸, 바깥 눈꼬리에서 아래로 b칸 */
export const eyeRim = (a, b) => Array.from({ length: a + b }, (_, k) => rimAt(k, a, b));

// ── 눈두덩 ──────────────────────────────────────────────
// 눈이 놓이는 완만한 면(x → z, 높이 1437 기준). 얼굴 곡면을 그대로 쓰면 옆에서 볼 때 눈이 얼굴 옆면에 펴 바른 것처럼 길어진다
const SOCKET = curve([[6, 88], [16, 81.6], [24.4, 77.4], [32, 74], [38, 71], [45, 67.4], [52, 63.4], [58, 59.6], [64, 55.2], [68, 51.8], [72.6, 47.2], [78, 40.6], [84, 31]]);
// 아래 눈꺼풀에서 볼까지 고르게 차오르는 높이. 눈에서 코 밑까지 턱진 데 없이 한 면으로 이어진다
const FLOW = curve([[1380, 7.4], [1390, 7.8], [1400, 6.6], [1410, 4.2], [1418, 1.6], [1423, 0], [1427, -1.225]]);
export function socket(ax, y) {
	if (y >= 1427) return SOCKET(ax) + 0.06 * (y - 1437) - (y - 1437) ** 2 / 160;
	return SOCKET(ax) + FLOW(y) + fill(ax, y);
}
/** 눈이 놓이는 면의 가로 기울기 */
export const socketSlope = (ax) => (SOCKET(ax + 0.8) - SOCKET(ax - 0.8)) / 1.6;
// 눈알 앞면의 z. 눈 구멍은 바깥으로 33°쯤 기울어 있어서, 눈알도 같은 면이면 옆에서 볼 때 홍채가 늘 눈 한가운데에 남아 보는 사람을 쳐다보는 것 같다.
// 그래서 홍채 자리(34~62)는 거의 정면(+Z)을 보게 앞으로 나와 있고, 그 바깥의 흰자가 눈꼬리로 급히 돌아 들어간다. 시선은 머리와 함께만 돈다
const BALL = curve([[25.2, 76.6], [30, 76.6], [34.1, 75.9], [36.5, 75.2], [42, 74.2], [48, 72.6], [54, 70.5], [59.5, 67.9], [62.4, 65.8], [65, 61.8], [68, 55.6], [71.2, 48]]);
// 아래 눈꺼풀에서 다 차오르기까지의 높이. 홍채가 닿는 자리는 곧게 서서 테두리가 휘지 않고, 바깥 흰자는 완만해서 내려다볼 때 눈꺼풀 선을 덮지 않는다
export const RISE = curve([[30, 3], [34, 2.8], [38, 2.2], [41, 1.4], [44, 0.4], [46.5, 0.1], [49.5, 0.1], [52, 0.4], [55, 1.4], [57, 2.4], [60, 4.6], [62, 5]]);
/** 다 차오른 눈알이 눈 구멍의 면보다 앞으로 나온 정도(mm) */
const hump = (ax) => (ax > 25.2 && ax < 71.2 ? Math.max(0, BALL(ax) - SOCKET(ax)) : 0);
/** 쌍꺼풀에 이르러 얼굴 면으로 돌아간다 */
const settle = (ax, y) => 1 - smooth(1448, EYE.crease(ax) + 0.6, y);
/** 눈알이 앞으로 나온 정도(mm). 아래 눈꺼풀에서 차오르고, 위로는 쌍꺼풀까지 눈꺼풀이 그 위를 감싼다 */
export function bulge(ax, y) {
	const k = clamp((y - EYE.low(ax)) / RISE(ax));
	const lift = lerp(k * (2 - k), k * k * (3 - 2 * k), smooth(55, 61, ax)); // 바깥 흰자는 눈꺼풀 선에서 미끄러지듯 떠오른다
	const round = Math.max(0, 1439 - y) ** 2 / 64; // 아래쪽은 눈알답게 살짝 물러난다
	return Math.max(0, hump(ax) - round) * lift * settle(ax, y);
}
/** 좌우로 고르게 펴 둔 hump. 표의 마디에서 꺾이지 않는다 */
const HUMP = curve(Array.from({ length: 61 }, (_, i) => {
	let [sum, all] = [0, 0];
	for (let k = -3; k <= 3; k += 0.5) {
		const w = Math.exp((-k * k) / 2);
		sum += w * hump(18 + i + 4 * k);
		all += w;
	}
	return [18 + i, sum / all];
}));
/** 감은 속눈썹이 앞으로 나온 정도(mm). 완만하게만 휘어서, 옆에서 봐도 감은 선이 꺾이지 않는다 */
export function shutLash(ax, y) {
	const low = EYE.low(ax);
	return 0.5 * HUMP(ax) * smooth(low - 3, low + 3, y);
}
/** 감은 눈꺼풀 살이 앞으로 나온 정도(mm). 속눈썹에서 눈알의 둥근 면으로 차오른다 */
export function shutLid(ax, y) {
	const top = EYE.shutTop(ax);
	return lerp(shutLash(ax, y), 0.95 * hump(ax), smooth(top, top + 3, y)) * settle(ax, y);
}
/** 눈 구멍 둘레에서 떨어진 거리에 따라 1 → 0. 눈썹뼈 쪽은 넓고 완만하게 풀린다 */
function orbit(ax, y) {
	const [u, v] = [ax - 48.3, y - 1438];
	const [a, b] = [24.4, 11.4];
	const k0 = Math.hypot(u / a, v / b);
	if (k0 < 1) return 1;
	const d = (k0 * (k0 - 1)) / Math.hypot(u / (a * a), v / (b * b));
	const r = Math.hypot(u, v);
	const up = v / r;
	const side = lerp(19, 10, 0.5 + (0.5 * u) / r); // 콧대 쪽, 관자놀이 쪽
	const far = lerp(side, up > 0 ? 29 : 20, up * up);
	// 눈 밑에서 볼까지는 한 면으로 이어진다
	const cheek = (1 - smooth(0.3, 1, Math.hypot((ax - 35) / 27, (y - 1412) / 33))) * (1 - smooth(1418, 1436, y));
	return 1 - smooth(1.5, far, d) * (1 - cheek);
}

// ── 코 ──────────────────────────────────────────────────
/** 콧등에서 코끝, 코 밑으로 떨어지는 옆모습 */
const NOSE = curve([[1391, 0], [1396, 0.8], [1401, 3.2], [1406.5, 7.8], [1411.5, 12.4], [1415.5, 15.6], [1419, 13.6], [1424, 10.2], [1431, 6.2], [1438, 2.9], [1446, 0.6], [1454, 0]]);
const NOSE_W = curve([[1391, 4], [1396, 5.4], [1401, 7.6], [1406, 9.8], [1411, 11.4], [1415, 12], [1421, 13], [1430, 15], [1444, 17]]);
const NOSE_R = curve([[1404, 0.24], [1412, 0.2], [1416, 0.22], [1424, 0.6], [1438, 1.4]]); // 콧등 모서리의 둥글기
/** 콧등의 모서리만 살짝 둥근 삼각뿔. 옆면과 밑면이 평평한 면으로 남는다 */
function nose(ax, y) {
	const e = NOSE_R(y);
	const v = 1 + e - Math.hypot(ax / NOSE_W(y), e);
	return NOSE(y) * 0.5 * (v + Math.sqrt(v * v + 0.02));
}

// ── 입 ──────────────────────────────────────────────────
/** 다문 입술이 만나는 선. 끝에서 살짝 말려 올라가는 미소는 살 위에 그림으로 잇는다 */
export const MOUTH = curve([[0, 1378.6], [3.4, 1378.6], [9, 1379.1], [12.5, 1379.8], [16, 1380.9], [22, 1382.6]]);
export const MOUTH_END = 15.6;
function lips(ax, y) {
	const v = y - MOUTH(ax);
	const wide = (w, p) => Math.pow(clamp(1 - (ax / w) ** 2), p);
	const up = wide(18, 1.6) * smooth(-1.5, 3.5, v) * (1 - smooth(4, 14, v));
	const low = 1.4 * wide(17.5, 1.9) * smooth(1.5, -4, v) * (1 - smooth(-4.5, -13, v));
	const crease = 0.15 * wide(MOUTH_END + 1, 1.4) * gauss(v, 1.8); // 입꼬리에서 층이 지지 않게 스르르 얕아진다
	return up + low - crease;
}

// ── 옆모습 가운데 선 ────────────────────────────────────
/** 코 밑에서 턱 끝까지의 윤곽 z. 두 입술은 코 밑과 턱을 이은 선에서 2 mm 남짓만 나와, 돌기 없이 한 줄기로 흐른다 */
const CHIN = curve([
	[1340, 62], [1343, 72.6], [1343.6, 75.4], [1344.6, 78.5], [1346, 81.5], [1348, 84.5], [1350.5, 86.5], [1353.5, 88], [1357, 89.2], [1361, 90.7], [1365, 92.35], [1369, 94.2], [1373, 96.2],
	[1376.5, 98.05], [1379.4, 99.65], [1382, 101.5], [1384.4, 103.2], [1386.6, 104.28], [1389, 104.65], [1392, 104.75], [1395, 105.05], [1398, 105.95], [1401, 107.35], [1404, 109.55],
]);
/** 높이마다 둘레와 고르게 섞는 폭(mm). 코끝은 또렷하게 두고, 코 밑에서 턱까지는 넓게 고른다 */
const EVEN = curve([[1342, 0.4], [1348, 1], [1356, 2], [1396, 2], [1408, 1.1], [1415.5, 0.6], [1424, 1.2], [1440, 3]]);
/** 표를 잇는 마디마다 꺾이지 않게, 촘촘히 읽어 가우스 평균을 낸 매끈한 곡선 */
export const profile = (() => {
	const [lo, step, n] = [1338, 0.25, 560];
	const rows = Array.from({ length: n + 1 }, (_, i) => {
		const y = lo + i * step;
		let [sum, all] = [0, 0];
		for (let k = -3; k <= 3; k += 0.25) {
			const [q, w] = [y + k * EVEN(y), Math.exp((-k * k) / 2)];
			sum += w * (q < 1404 ? CHIN(q) : FRONT(q) + NOSE(q));
			all += w;
		}
		return sum / all;
	});
	return (y) => {
		const u = clamp((y - lo) / step, 1, n - 2.001);
		const i = Math.floor(u);
		return cubic(rows[i - 1], rows[i], rows[i + 1], rows[i + 2], u - i);
	};
})();

/** 겉틀 앞면에 얹는 부위들의 높낮이(+가 앞으로) */
function relief(ax, y) {
	let z = 0;
	// 눈썹뼈: 눈 위를 감싸는 활 모양 능선
	z += 0.9 * gauss(y - 1469 + (ax - 30) ** 2 / 150, 6.5) * smooth(6, 24, ax) * (1 - smooth(54, 76, ax));
	// 입이 놓이는 완만한 언덕, 턱 위의 오목한 자리
	z += 1.6 * swell(ax, y, 0, 1385, 16, 12) - 0.7 * swell(ax, y, 0, 1366, 13, 5.5);
	if (ax < 22) z += lips(ax, y);
	return z + fill(ax, y) + nose(ax, y);
}

// 목 단면(shapes.js의 neck과 같다). 뒤통수 밑이 목덜미로 매끈하게 이어지게 한다
const NAPE = curve([[1345, 44.2], [1360, 42], [1380, 40], [1400, 40]]);
export function nape(ax, y, z) {
	const r = Math.hypot(ax, z) || 1e-6;
	return r - Math.pow(Math.pow(ax / r / 32.8, 2.2) + Math.pow(Math.abs(z) / r / NAPE(y), 2.2), -1 / 2.2) - 0.4;
}

/** 부위를 전부 모은 거리. fit = 가운데 선을 옆모습에 맞추는 보정 */
function raw(ax, y, z, fit) {
	const fore = smooth(0, 35, z);
	const zz = fore ? z - fore * (relief(ax, y) + (fit ? fit(y) * gauss(ax, 7.5) : 0)) : z;
	const r = Math.hypot(ax, y - CORE, zz) || 1e-6;
	let f = r - reach(ax, y - CORE, zz, r);
	if (z < 4 && y < 1430) f = join(f, nape(ax, y, z), 0.1 + 16 * smooth(4, -24, z));
	if (z < 0) return f;
	// 턱 끝. 이음을 넓게 잡아 턱선에서 모서리 없이 흘러든다
	f = join(f, ball(ax, y, z, [0, 1356.5, 72], [10, 6, 8]), 14);
	const k = orbit(ax, y) * smooth(15, 32, z);
	if (k > 0) {
		const s = socketSlope(ax);
		f = lerp(f, carve(f, (z - socket(ax, y) - nose(ax, y)) / Math.sqrt(1 + s * s), 2), k);
	}
	return f;
}

/** 부호가 바뀌는 자리를 찾는다. at(t)는 t가 커질수록 바깥 */
function root(at, lo, hi, n = 26) {
	for (let i = 0; i < n; i++) {
		const m = (lo + hi) / 2;
		if (at(m) < 0) lo = m;
		else hi = m;
	}
	return (lo + hi) / 2;
}
const FIT = (() => {
	const rows = [];
	for (let y = 1343.8; y <= 1470; y += 0.2) {
		// 턱 끝의 덩어리까지 얹은 뒤의 앞면이 옆모습과 맞을 때까지 조금씩 옮긴다
		let k = 0;
		for (let n = 0; n < 5; n++) k += profile(y) - root((t) => raw(0, y, t, () => k), 50, 140);
		rows.push([y, k * smooth(1470, 1455, y)]);
	}
	return curve(rows);
})();
export const field = (x, y, z) => raw(Math.abs(x), y, z, FIT);

/** 정면에서 본 (x, y)의 표면 z(mm) */
export function front(x, y) {
	const yy = clamp(y, BOTTOM + 0.2, TOP - 0.2);
	const ax = Math.abs(x);
	if (ax >= WIDTH(yy)) return EDGE(yy);
	return root((z) => raw(ax, yy, z, FIT), EDGE(yy) - 2, 128);
}
/** 머릿속 한 점에서 방향 d로 쏜 자리(mm) */
export function ray(d) {
	const ax = Math.abs(d[0]);
	const t = root((s) => raw(ax * s, CORE + d[1] * s, d[2] * s, FIT), 20, 180, 28);
	return [d[0] * t, CORE + d[1] * t, d[2] * t];
}
