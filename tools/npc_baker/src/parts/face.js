// 얼굴 입체 — 시트에서 잰 윤곽(정면 폭, 옆모습) 위에 눈썹뼈, 눈두덩, 코, 볼, 입술, 턱을 부위별로 빚는다.
// 이 파일의 길이는 전부 mm. x는 가운데에서 좌우로(대칭), y는 바닥에서 위로, z는 앞으로.
// field(x, y, z)는 바깥이 +인 대략의 거리이고, 얼굴 표면은 이 값이 0인 자리다.
import { clamp, curve, gauss, lerp, smooth, spline } from '../util.js';

// ── 겉틀: 높이 y마다의 가로 단면 ────────────────────────
/** 앞 윤곽 z. 코와 입술, 턱 끝은 아래에서 따로 얹는다 */
export const FRONT = curve([
	[1343.5, 78], [1344.6, 82], [1347.5, 86], [1355, 90.5], [1365, 95.5], [1375, 99.8], [1385, 102.8],
	[1395, 104.6], [1410, 105.8], [1425, 105.6], [1440, 104.3], [1455, 103.6], [1470, 103.8], [1485, 103],
	[1500, 101], [1520, 95.5], [1540, 86], [1560, 71], [1575, 54], [1586, 36], [1592, 18], [1594, 0],
]);
const BACK = curve([
	[1343.5, 78], [1345, 70], [1347.5, 60.5], [1351, 49], [1355.5, 37], [1361.5, 20], [1369, -3], [1380, -32], [1400, -58], [1420, -75],
	[1450, -92], [1480, -101], [1510, -103], [1540, -95], [1565, -75], [1582, -48], [1591, -22], [1594, 0],
]);
export const WIDTH = curve([
	[1343.5, 0], [1344.6, 6.5], [1347, 12.5], [1351.5, 20.5], [1358, 32], [1363, 40], [1370, 49.5], [1379, 57.8],
	[1388, 63.4], [1396, 67.2], [1410, 72.4], [1430, 78.4], [1450, 83.2], [1470, 86], [1500, 87], [1530, 83.5],
	[1555, 73], [1575, 55], [1588, 31], [1594, 0],
]);
/** 가장 넓은 자리의 z. 턱 끝에서 귀 밑까지 곧게 올라가는 턱선이 된다 */
export const EDGE = curve([
	[1343.5, 80], [1347, 74], [1351.5, 68], [1358, 59], [1363, 52], [1370, 43], [1379, 31], [1388, 18], [1396, 7],
	[1403, -3], [1412, -9], [1425, -9], [1440, -5], [1460, 0], [1500, 0], [1594, 0],
]);
/** 앞면의 둥근 곡선이 옆면으로 넘어가는 z. 여기서 턱선(EDGE)까지는 평평한 옆면이다 */
const SIDE = curve([
	[1343.5, 80], [1348, 72], [1356, 60.5], [1370, 45.5], [1385, 32.5], [1400, 21.5], [1420, 11.5], [1440, 5.5], [1460, 1.5], [1500, 0], [1594, 0],
]);
// 단면이 네모난 정도(앞면, 턱 밑과 뒤통수). 턱 밑은 거의 곧아서 턱선이 모서리로 남는다
const SQUARE = curve([[1344, 1.9], [1370, 1.95], [1396, 2.02], [1410, 2.12], [1425, 2.36], [1440, 2.52], [1454, 2.28], [1467, 2.1], [1482, 2.1], [1500, 2.12], [1594, 2]]);
const SQUARE_BACK = curve([[1344, 1.4], [1396, 1.4], [1425, 2.2], [1594, 2.2]]);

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
		return z < zs + (FRONT(y) - zs) * Math.pow(1 - Math.pow(ax / w, n), 1 / n);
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
/** 두 덩어리를 k만큼 둥글게 이어 붙인다 */
const join = (a, b, k) => {
	const h = Math.max(k - Math.abs(a - b), 0) / k;
	return Math.min(a, b) - h * h * k * 0.25;
};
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

// ── 눈 ──────────────────────────────────────────────────
// 왼눈(+X) 정면 좌표, mm. 그림(paint_face.js)도 이 선들을 그대로 따라 그린다.
export const EYE = {
	x: [24.4, 72.6], // 안쪽 눈꼬리, 바깥 눈꼬리
	// 구멍의 위쪽 선은 속눈썹 뒤에 숨고, 아래쪽 선이 아래 눈꺼풀이 된다
	top: curve([[24.4, 1438.4], [26, 1440.4], [29, 1442], [35, 1443], [45, 1443.3], [55, 1443], [63, 1442.4], [68, 1441.7], [71, 1440.8], [72.6, 1439.4]]),
	low: curve([[24.4, 1438.4], [25.6, 1435.6], [28, 1432.4], [32, 1429.4], [38, 1427.1], [45, 1426.1], [52, 1426.4], [59, 1428], [65, 1430.9], [69, 1434.2], [71.4, 1437.2], [72.6, 1439.4]]),
	// 윗속눈썹: 거의 수평으로 무겁게 내려앉은 두꺼운 선
	lashLow: curve([[21.6, 1438.2], [24, 1439.4], [28, 1440.3], [35, 1440.8], [45, 1440.8], [55, 1440.5], [63, 1440], [69, 1439.6], [74, 1439.6], [79, 1440.5]]),
	lashTop: curve([[21.6, 1438.5], [24, 1441.2], [28, 1443.9], [35, 1445.8], [45, 1446.4], [55, 1446.2], [63, 1445.4], [69, 1444.2], [74, 1442.8], [79, 1440.7]]),
	crease: curve([[22, 1445.6], [27, 1449.6], [35, 1452], [46, 1452.8], [58, 1452.2], [67, 1450], [74, 1446.8], [79, 1443.6]]),
	// 감았을 때의 속눈썹 자리
	shutLow: curve([[21.6, 1437.8], [25, 1433.9], [31, 1429.6], [38, 1426.6], [46, 1425.4], [54, 1425.9], [62, 1428.2], [69, 1431.8], [75, 1435.6], [79, 1438]]),
	shutTop: curve([[21.6, 1438.2], [25, 1435.4], [31, 1432], [38, 1429.7], [46, 1428.7], [54, 1429.1], [62, 1431], [69, 1433.9], [75, 1436.8], [79, 1438.5]]),
	// 바깥 눈꼬리의 꼬리 [안쪽 선, 바깥 선]: 눈꼬리를 뾰족하게 감싸고 내려와 아래 눈꺼풀 선으로 가늘어진다
	tail: [
		[[72.3, 1439.4], [71.5, 1437.6], [70, 1435.6], [68, 1433.5], [65.6, 1431.5], [63, 1430], [60.6, 1428.7], [58.2, 1427.8]],
		[[78, 1440.4], [75.9, 1439], [74.1, 1437.1], [72.2, 1434.9], [69.7, 1432.5], [67, 1430.5], [63.8, 1428.9], [58.2, 1427.4]],
	],
	// 속눈썹에서 갈라져 나온 가닥 [아래쪽 뿌리, 위쪽 뿌리, 끝, 감았을 때 끝의 높이]
	hairs: [
		[[24.6, 1439.6], [22.3, 1439.4], [20.3, 1434.9], 1438.8],
		[[70.4, 1442.4], [66, 1443.3], [73.6, 1445.8], 1438.6],
	],
	iris: { x: 45, y: 1437.5, rx: 12.8, ry: 12 },
};
/** 눈꺼풀 둘레: 안쪽 눈꼬리에서 위로 a칸, 바깥 눈꼬리에서 아래로 b칸 */
export function eyeRim(a, b) {
	const [x0, x1] = EYE.x;
	const side = (f, n, from, to) => {
		// 눈꼬리 쪽을 촘촘히 재서 길이로 고르게 나눈다
		const s = spline(Array.from({ length: 25 }, (_, i) => {
			const x = lerp(from, to, 0.5 - 0.5 * Math.cos((i / 24) * Math.PI));
			return [x, f(x)];
		}), 2);
		return Array.from({ length: n }, (_, i) => s.at(i / n));
	};
	return [...side(EYE.top, a, x0, x1), ...side(EYE.low, b, x1, x0)];
}

/**
 * 코 옆에서 입꼬리로 내려오는 자리를 채우는 살. 볼과 입 둘레가 오목한 골 없이 볼록한 한 면으로 이어진다.
 * 여기가 오목하면 비스듬히 볼 때 입술 옆에 외곽선이 두 줄로 겹친다
 */
const fold = (ax, y) => swell(ax, y, 27, 1398, 8, 7);

// ── 눈두덩 ──────────────────────────────────────────────
// 눈이 놓이는 완만한 면(x → z, 높이 1437 기준). 얼굴 곡면을 그대로 쓰면 옆에서 볼 때 눈이 얼굴 옆면에 펴 바른 것처럼 길어진다
const SOCKET = curve([[6, 95], [16, 92.6], [24.4, 90.8], [32, 88.8], [38, 86.8], [45, 83.8], [52, 80], [58, 75.8], [64, 70.2], [68, 65.4], [72.6, 58.4], [78, 47], [84, 32]]);
// 아래 눈꺼풀 밑의 얕은 골에서 볼까지 완만하게 차오르는 높이
const FLOW = curve([[1380, 0.6], [1388, 1.7], [1394, 2.2], [1399, 2.2], [1404, 1.8], [1409, 1.1], [1414, 0.1], [1418, -0.8], [1421, -1.35], [1424, -1.55], [1427, -1.225]]);
export function socket(ax, y) {
	if (y >= 1427) return SOCKET(ax) + 0.06 * (y - 1437) - (y - 1437) ** 2 / 160;
	const g = FLOW(y);
	return SOCKET(ax) + (g > 0 ? g * (1 - 0.9 * smooth(36, 62, ax)) : g) + 1.8 * fold(ax, y);
}
/** 눈이 놓이는 면의 가로 기울기 */
export const socketSlope = (ax) => (SOCKET(ax + 0.8) - SOCKET(ax - 0.8)) / 1.6;
/** 눈 구멍 둘레에서 떨어진 거리에 따라 1 → 0. 눈썹뼈 쪽은 넓고 완만하게 풀린다 */
function orbit(ax, y) {
	const [u, v] = [ax - 48.5, y - 1435.2];
	const [a, b] = [24.6, 9];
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
const NOSE = curve([[1391, 0], [1396, 0.4], [1402, 3.8], [1407.5, 11], [1411.5, 14.8], [1415.5, 12], [1421, 7], [1429, 3], [1441, 0.6], [1452, 0]]);
const NOSE_W = curve([[1391, 3], [1396, 4], [1400, 5.8], [1404, 7.8], [1408, 9.6], [1411, 10], [1417, 9.4], [1426, 8.6], [1440, 8]]);
const NOSE_R = curve([[1404, 0.14], [1412, 0.16], [1420, 0.34], [1434, 0.7]]); // 콧등 모서리의 둥글기
/** 콧등의 모서리만 살짝 둥근 삼각뿔. 옆면과 밑면이 평평한 면으로 남는다 */
function nose(ax, y) {
	const e = NOSE_R(y);
	const v = 1 + e - Math.hypot(ax / NOSE_W(y), e);
	return NOSE(y) * 0.5 * (v + Math.sqrt(v * v + 0.02));
}

// ── 입 ──────────────────────────────────────────────────
/** 다문 입술이 만나는 선. 끝에서 살짝 말려 올라가는 미소는 살 위에 그림으로 잇는다 */
export const MOUTH = curve([[0, 1380.1], [3.4, 1379.9], [9, 1379.9], [12.5, 1380.4], [16, 1381.3], [22, 1383]]);
export const MOUTH_END = 15.6;
function lips(ax, y) {
	const v = y - MOUTH(ax);
	const wide = (w, p) => Math.pow(clamp(1 - (ax / w) ** 2), p);
	const up = 1.7 * wide(18, 1.6) * (1 - 0.2 * gauss(ax, 2)) * smooth(-0.2, 2, v) * (1 - smooth(2.6, 6.2, v));
	const low = 2.3 * wide(17.5, 1.9) * smooth(0.2, -3, v) * (1 - smooth(-4.2, -9, v));
	const crease = 1.5 * wide(MOUTH_END, 0.6) * gauss(v, 0.75);
	return up + low - crease;
}

// ── 옆모습 가운데 선 ────────────────────────────────────
/** 살짝 팬 인중 → 윗입술 → 다문 입 → 아랫입술 → 턱 위의 오목한 자리 → 턱 끝 */
const LIPS = curve([
	[1343.5, 0], [1345, 1], [1347, 2.3], [1350, 3.8], [1353.5, 4.4], [1358, 3.5], [1362, 2.2], [1366, 1.4], [1370.5, 2.1], [1374.6, 3],
	[1377.4, 2.6], [1380, 1.4], [1382.8, 2.5], [1385.8, 2.5], [1389, 0.8], [1392.6, -0.8], [1396.5, -0.6], [1403, 0],
]);
export const profile = (y) => FRONT(y) + NOSE(y) + LIPS(y);

/** 겉틀 앞면에 얹는 부위들의 높낮이(+가 앞으로) */
function relief(ax, y) {
	let z = 0;
	// 콧대 옆에서 볼까지 완만하게 꺼진 자리. 아래 눈꺼풀이 턱 없이 볼로 이어진다
	const v = y - 1411;
	z -= 5 * Math.exp(-((ax - 25.5) ** 2) / 480 - (v * v) / (v > 0 ? 230 : 240));
	// 눈썹뼈: 눈 위를 감싸는 활 모양 능선
	z += 0.9 * gauss(y - 1469 + (ax - 30) ** 2 / 150, 6.5) * smooth(6, 24, ax) * (1 - smooth(54, 76, ax));
	// 광대, 볼살
	z += 1.4 * swell(ax, y, 51, 1408, 11, 10) + 0.4 * swell(ax, y, 36, 1389, 14, 12) + 1.8 * fold(ax, y);
	// 입이 놓이는 완만한 언덕, 턱 위의 오목한 자리
	z += 1.6 * swell(ax, y, 0, 1385, 16, 12) - 1.2 * swell(ax, y, 0, 1366, 13, 4.5);
	// 인중
	if (ax < 9) z -= (0.6 * gauss(ax, 1.5) - 0.4 * gauss(ax - 3.1, 1.3)) * smooth(1387, 1391, y) * (1 - smooth(1398, 1404, y));
	if (ax < 22) z += lips(ax, y);
	return z + nose(ax, y);
}

// 목 단면(shapes.js의 neck과 같다). 뒤통수 밑이 목덜미로 매끈하게 이어지게 한다
const NAPE = curve([[1345, 44.2], [1360, 42], [1380, 40], [1400, 40]]);
function nape(ax, y, z) {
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
	// 턱 끝
	f = join(f, ball(ax, y, z, [0, 1356.5, 78.4], [14, 9.5, 14.2]), 6);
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
	for (let y = 1345; y <= 1470; y += 0.5) {
		const z = root((t) => raw(0, y, t, null), 50, 140);
		rows.push([y, (profile(y) - z) * smooth(1470, 1455, y)]);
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
