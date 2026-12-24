// 얼굴과 머리 — 시트에서 잰 정면 폭·옆모습 깊이로 단면을 만들고, 가운데에서 사방으로 쏘아 격자를 얻는다.
// 눈은 얼굴에 뚫린 구멍 안쪽, 눈꺼풀보다 조금 들어간 자리에 따로 놓는다.
import { Part } from '../mesh.js';
import { INK, swatch, uv } from '../atlas.js';
import { add, clamp, curve, deg, gauss, lerp, mad, mix, norm, smooth, spline, sub } from '../util.js';
import { wHead } from '../rig.js';

export const SKIN_SHADE = [0.9, 0.735, 0.715];
/** 얼굴은 옆에서 봐도 쉽게 그늘지지 않게 한다(음수일수록 밝게 남는다). */
const FACE_LIT = -0.15;
export const SKIN_INK = INK.skin;

const mm = (rows) => curve(rows.map(([y, v]) => [y / 1000, v / 1000]));

// 높이 y(mm) → 앞 윤곽 z. 코와 입술, 턱 끝은 따로 얹는다
const FRONT = mm([
	[1343.5, 78], [1344.6, 82], [1347.5, 86], [1355, 90.5], [1365, 95.5], [1375, 99.8], [1385, 102.8],
	[1395, 104.6], [1410, 105.8], [1425, 105.6], [1440, 104.3], [1455, 103.6], [1470, 103.8], [1485, 103],
	[1500, 101], [1520, 95.5], [1540, 86], [1560, 71], [1575, 54], [1586, 36], [1592, 18], [1594, 0],
]);
const BACK = mm([
	[1343.5, 78], [1345, 70], [1347.5, 60.5], [1351, 49], [1355.5, 37], [1361.5, 20], [1369, -3], [1380, -32], [1400, -58], [1420, -75],
	[1450, -92], [1480, -101], [1510, -103], [1540, -95], [1565, -75], [1582, -48], [1591, -22], [1594, 0],
]);
const WIDTH = mm([
	[1343.5, 0], [1344.6, 6.5], [1347, 12.5], [1351.5, 20.5], [1358, 32], [1363, 40], [1370, 49.5], [1379, 57.8],
	[1388, 63.4], [1396, 67.2], [1410, 72.4], [1430, 78.4], [1450, 83.2], [1470, 86], [1500, 87], [1530, 83.5],
	[1555, 73], [1575, 55], [1588, 31], [1594, 0],
]);
const WIDE_Z = mm([
	[1343.5, 78], [1348, 71.5], [1356, 60], [1370, 45], [1385, 32], [1400, 21], [1420, 11], [1450, 3], [1500, 0], [1594, 0],
]);
// 단면이 네모난 정도. 얼굴은 눈높이에서 더 평평해야 옆에서 눈이 얇게 보인다
const ROUND_HAIR = curve([[1.344, 1.9], [1.37, 1.95], [1.4, 2.02], [1.44, 1.92], [1.47, 2.0], [1.5, 2.12], [1.594, 2]]);
const ROUND = curve([[1.344, 1.9], [1.37, 1.95], [1.395, 2.03], [1.415, 2.13], [1.437, 2.25], [1.458, 2.21], [1.48, 2.13], [1.5, 2.12], [1.594, 2]]);
const NOSE_HAIR = mm([
	[1386, 0], [1395, 2], [1402, 6.5], [1407.5, 12], [1411.5, 14.8], [1415.5, 12], [1421, 7], [1429, 3], [1441, 0.6], [1452, 0],
]);
const NOSE = mm([
	[1391, 0], [1396, 0.4], [1402, 3.8], [1407.5, 11], [1411.5, 14.8], [1415.5, 12], [1421, 7], [1429, 3], [1441, 0.6], [1452, 0],
]);
// 옆모습: 살짝 팬 인중 → 윗입술 → 다문 입 → 아랫입술 → 턱 위의 오목한 자리 → 턱 끝
const MOUTH = mm([
	[1343.5, 0], [1345, 1], [1347, 2.3], [1350, 3.8], [1353.5, 4.4], [1358, 3.5], [1362, 2.2], [1366, 1.4], [1370.5, 2.1], [1374.6, 3],
	[1377.4, 2.6], [1380, 1.4], [1382.8, 2.5], [1385.8, 2.5], [1389, 0.8], [1392.6, -0.8], [1396.5, -0.6], [1403, 0],
]);
const MOUTH_W = mm([[1343.5, 14], [1358, 14], [1367, 12], [1375, 11], [1386, 11], [1394, 8], [1403, 7]]);
// 눈두덩: 콧대보다 들어가 앞을 보는 완만한 면(x mm → z mm, 높이 1437 기준).
// 얼굴 곡면을 그대로 쓰면 옆에서 볼 때 눈이 얼굴 옆면에 펴 바른 것처럼 길어진다.
const SOCKET = curve([[6, 95], [16, 92.6], [24.4, 90.8], [32, 88.8], [38, 86.8], [45, 83.8], [52, 80], [58, 75.8], [64, 70.2], [68, 65.4], [72.6, 58.4], [78, 47], [84, 32]]);
const socketZ = (ax, y) => SOCKET(ax * 1000) / 1000 + 0.06 * (y - 1.437);
const socketK = (ax, y) => smooth(0.004, 0.0255, ax) * (1 - smooth(0.0715, 0.083, ax)) * smooth(1.408, 1.427, y) * (1 - smooth(1.446, 1.467, y));

const inRange = (y) => y > 1.3436 && y < 1.5939;

function frontZ(x, y, round, nose, socket) {
	const yy = clamp(y, 1.3437, 1.5938);
	const zc = WIDE_Z(yy);
	const n = round(yy);
	const ax = Math.abs(x);
	const k = clamp(ax / Math.max(WIDTH(yy), 1e-5));
	let z = zc + (FRONT(yy) - zc) * Math.pow(1 - Math.pow(k, n), 1 / n);
	z += nose(yy) * gauss(x, 0.0046);
	// 눈두덩을 살짝 넣고, 볼은 살짝 부풀린다
	z -= socket * gauss(ax - 0.038, 0.017) * gauss(yy - 1.446, 0.013);
	z += 0.0022 * gauss(ax - 0.05, 0.016) * gauss(yy - 1.404, 0.014);
	return z;
}
/** 정면에서 본 (x, y)의 얼굴 표면 z. */
export function faceZ(x, y) {
	const ax = Math.abs(x);
	let z = frontZ(x, y, ROUND, NOSE, 0) + MOUTH(clamp(y, 1.3437, 1.403)) * gauss(x, MOUTH_W(y));
	z -= 0.003 * gauss(ax - 0.031, 0.013) * gauss(y - 1.381, 0.012); // 입꼬리는 볼 쪽으로 감겨 들어간다
	const k = socketK(ax, y);
	return k > 0 ? lerp(z, socketZ(ax, y), k) : z;
}
/** 머리카락이 기대는 얼굴 겉틀. 눈과 턱을 다듬어도 머리 모양이 따라 바뀌지 않게 따로 둔다. */
export const hairFaceZ = (x, y) => frontZ(x, y, ROUND_HAIR, NOSE_HAIR, 0.0052);

const C = [0, 1.455, 0.0];
const cast = (front) => (dir) => {
	const inside = ([x, y, z]) => {
		if (!inRange(y)) return false;
		const w = WIDTH(y);
		if (Math.abs(x) >= w) return false;
		const zc = WIDE_Z(y);
		if (z >= zc) return z < front(x, y);
		return z > zc - (zc - BACK(y)) * Math.pow(1 - Math.pow(Math.abs(x) / w, 2.2), 1 / 2.2);
	};
	let lo = 0;
	let hi = 0.24;
	for (let i = 0; i < 34; i++) {
		const m = (lo + hi) / 2;
		if (inside(mad(C, dir, m))) lo = m;
		else hi = m;
	}
	return mad(C, dir, lo);
};
const castHead = cast(faceZ);
export const castHairHead = cast(hairFaceZ);

/** 얼굴 표면의 바깥 방향(면 기울기). */
function faceDir(x, y) {
	const e = 0.0015;
	const dx = (faceZ(x + e, y) - faceZ(x - e, y)) / (2 * e);
	const dy = (faceZ(x, y + e) - faceZ(x, y - e)) / (2 * e);
	return norm([-dx, -dy, 1]);
}

function facePoint(x, y, off = 0) {
	return mad([x, y, faceZ(x, y)], faceDir(x, y), off);
}

// ── 얼굴 칸의 UV: 가로는 머리 축에서 본 각도, 세로는 높이 ──
const A_MAX = 64;
function faceUVn(p) {
	const a = (Math.atan2(p[0], p[2] + 0.03) * 180) / Math.PI;
	const s = Math.sign(a);
	const f = Math.abs(a) <= A_MAX ? (0.93 * Math.abs(a)) / A_MAX : 0.93 + (0.07 * (Math.abs(a) - A_MAX)) / (180 - A_MAX);
	const y = p[1];
	let v;
	if (y > 1.525) v = 0.03 - (0.03 * (y - 1.525)) / 0.08;
	else if (y < 1.335) v = 1;
	else v = 0.03 + (0.96 * (1.525 - y)) / 0.19;
	return [0.5 + 0.5 * s * f, clamp(v)];
}
/** 정면 좌표(mm) → 얼굴 칸 0~1 좌표. 그림 그릴 때 쓴다. */
export const faceXY = (x, y) => faceUVn([x / 1000, y / 1000, faceZ(x / 1000, y / 1000)]);

/** 얼굴용 구형 법선: 코·턱에 지저분한 그늘이 생기지 않는다. */
function faceNormal(p, n) {
	const s = norm([p[0] * 1.12, (p[1] - 1.45) * 0.42, p[2] + 0.028]);
	const k = 0.93 * smooth(-0.05, 0.02, p[2]);
	return norm(mix(n, s, k));
}

// ── 눈 ──────────────────────────────────────────────────
// 왼눈(+X) 정면 좌표, mm. 그림(paint_face.js)도 이 선들을 그대로 따라 그린다.
const k = (rows) => curve(rows);
export const EYE = {
	x: [24.4, 72.6], // 안쪽 눈꼬리, 바깥 눈꼬리
	// 구멍의 위쪽 선은 속눈썹 뒤에 숨고, 아래쪽 선이 아래 눈꺼풀이 된다
	top: k([[24.4, 1438.4], [26, 1440.4], [29, 1442], [35, 1443], [45, 1443.3], [55, 1443], [63, 1442.4], [68, 1441.7], [71, 1440.8], [72.6, 1439.4]]),
	low: k([[24.4, 1438.4], [25.6, 1435.6], [28, 1432.4], [32, 1429.4], [38, 1427.1], [45, 1426.1], [52, 1426.4], [59, 1428], [65, 1430.9], [69, 1434.2], [71.4, 1437.2], [72.6, 1439.4]]),
	// 윗속눈썹: 거의 수평으로 무겁게 내려앉은 두꺼운 선
	lashLow: k([[21.6, 1438.2], [24, 1439.4], [28, 1440.3], [35, 1440.8], [45, 1440.8], [55, 1440.5], [63, 1440], [69, 1439.6], [74, 1439.6], [79, 1440.3]]),
	lashTop: k([[21.6, 1438.5], [24, 1441.2], [28, 1443.9], [35, 1445.8], [45, 1446.4], [55, 1446.2], [63, 1445.4], [69, 1444.2], [74, 1442.8], [79, 1440.9]]),
	crease: k([[22, 1445.6], [27, 1449.6], [35, 1452], [46, 1452.8], [58, 1452.2], [67, 1450], [74, 1446.8], [79, 1443.6]]),
	// 감았을 때의 속눈썹 자리
	shutLow: k([[21.6, 1437.8], [25, 1433.9], [31, 1429.6], [38, 1426.6], [46, 1425.4], [54, 1425.9], [62, 1428.2], [69, 1431.8], [75, 1435.6], [79, 1438]]),
	shutTop: k([[21.6, 1438.2], [25, 1435.4], [31, 1432], [38, 1429.7], [46, 1428.7], [54, 1429.1], [62, 1431], [69, 1433.9], [75, 1436.8], [79, 1438.5]]),
	// 바깥 눈꼬리에서 내려오는 날개의 아랫선
	wing: [[61, 1440.1], [65, 1439.5], [67.4, 1438.5], [68.8, 1436.9], [69.5, 1434.6], [69.7, 1432.2], [69.9, 1430.4], [71.2, 1431.6], [73, 1433.8], [75, 1436.5], [77, 1438.9], [79, 1440.3]],
	iris: { x: 45, y: 1437.5, rx: 12.8, ry: 12 },
};
/** 눈알이 눈꺼풀보다 들어간 깊이(mm). 홍채에서 가장 깊고, 눈꼬리로 갈수록 눈꺼풀에 붙는다. */
const SUNK = k([[22, 0.5], [24.4, 0.7], [28, 1.8], [32, 3], [38, 4.1], [45, 4.6], [52, 4.4], [58, 3.6], [64, 2.1], [68, 1], [72.6, 0.35], [78, 0.3]]);
/** 눈알 표면의 z(m) */
function eyeZ(x, y) {
	const slope = (SOCKET(x + 0.8) - SOCKET(x - 0.8)) / 1.6;
	return socketZ(x / 1000, y / 1000) - (SUNK(x) * Math.sqrt(1 + slope * slope)) / 1000;
}
/** 눈꺼풀 둘레: 안쪽 눈꼬리에서 위로 a칸, 바깥 눈꼬리에서 아래로 b칸 */
function eyeRim(a, b) {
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

const AZ = [0, 2.6, 5.4, 8.6, 12.6, 17, 21.5, 26, 30.5, 35, 40, 45, 50.5, 56.5, 63, 71, 80, 92, 107, 125, 150, 180];
// 코와 입술, 턱의 굴곡이 뭉개지지 않게 그 높이는 촘촘히
const EL = [
	-90, -78, -68, -61, -57.5, -55, -53.4, -51.8, -50.3, -48.9, -47.5, -46, -44.4, -42.6, -41, -39.6, -38.4, -37.3, -36.3, -35.3, -34.3,
	-33.2, -32.1, -30.9, -29.4, -27.8, -26.1, -24.2, -22.3, -21, -19.8, -18.6, -17.2, -15.4,
	-13, -10.5, -8, -5.5, -3, -0.5, 2, 5, 8.5, 12.5, 17, 23, 31, 42, 56, 73, 90,
];
// 눈 둘레에서 비워 두고 고리 모양 격자로 갈아 끼우는 칸: 방위각 [8.6°, 63°], 높이각 [-22.3°, -0.5°]
const HOLE = { c: [AZ.indexOf(8.6), AZ.indexOf(63)], r: [EL.indexOf(-22.3), EL.indexOf(-0.5)], mid: EL.indexOf(-10.5) };
const RINGS = [0, 0.13, 0.32, 0.6, 1];

function skull() {
	const part = new Part('Face', { shade: SKIN_SHADE, ink: SKIN_INK });
	const az = [...AZ.slice(1).reverse().map((a) => -a), ...AZ];
	const nu = az.length - 1;
	const half = AZ.length - 1;
	const {
		c: [c0, c1],
		r: [r0, r1],
		mid,
	} = HOLE;
	const inHole = (i, j) => {
		const c = i >= half ? i - half : half - 1 - i;
		return c >= c0 && c < c1 && j >= r0 && j < r1;
	};
	const id = part.grid(
		nu,
		EL.length - 1,
		(u, v, i, j) => {
			const a = deg(az[i]);
			const e = deg(EL[j]);
			const d = [Math.sin(a) * Math.cos(e), Math.sin(e), Math.cos(a) * Math.cos(e)];
			const p = castHead(norm(d));
			const q = faceUVn(p);
			if (i === 0) q[0] = 0;
			if (i === nu) q[0] = 1;
			if (j === 0 || j === EL.length - 1) q[0] = 0.5 + az[i] / 360;
			return { p, uv: uv('face', ...q), line: 1, bias: FACE_LIT };
		},
		{ skip: inHole },
	);
	for (const s of [1, -1]) {
		// 비운 칸의 둘레를 안쪽 눈꼬리 높이에서 시작해 위 → 바깥 → 아래로 한 바퀴
		const loop = [];
		const at = (c, r) => loop.push(id[r][half + s * c]);
		for (let r = mid; r < r1; r++) at(c0, r);
		for (let c = c0; c < c1; c++) at(c, r1);
		for (let r = r1; r > mid; r--) at(c1, r);
		const up = loop.length;
		for (let r = mid; r > r0; r--) at(c1, r);
		for (let c = c1; c > c0; c--) at(c, r0);
		for (let r = r0; r < mid; r++) at(c0, r);
		const n = loop.length;
		const lid = eyeRim(up, n - up).map(([x, y]) => [(x * s) / 1000, y / 1000, faceZ(x / 1000, y / 1000)]);
		const rows = RINGS.map((t, j) =>
			loop.map((out, i) => {
				if (t === 1) return out;
				let p = lid[i];
				if (j) {
					const [a, b] = [norm(sub(lid[i], C)), norm(sub(part.P[out], C))];
					p = castHead(norm(mix(a, b, t)));
				}
				return part.v(p, uv('face', ...faceUVn(p)), { bias: FACE_LIT });
			}),
		);
		for (let j = 0; j < rows.length - 1; j++)
			for (let i = 0; i < n; i++) {
				const m = (i + 1) % n;
				const q = [rows[j][i], rows[j][m], rows[j + 1][m], rows[j + 1][i]];
				part.quad(...(s > 0 ? q : q.reverse()));
			}
	}
	part.normals();
	part.N = part.N.map((n, i) => faceNormal(part.P[i], n));
	// 미소: 입꼬리만 살짝 올린다
	part.morph.Smile = part.P.map((p) => {
		const ax = Math.abs(p[0]);
		if (p[2] < 0.03) return [0, 0, 0];
		const k = gauss(ax - 0.0165, 0.0062) * gauss(p[1] - 1.3815, 0.0072);
		const c = gauss(ax - 0.047, 0.015) * gauss(p[1] - 1.408, 0.012);
		return [Math.sign(p[0]) * 0.0012 * k, 0.0034 * k + 0.0016 * c, 0.0004 * c];
	});
	return part;
}

function ear() {
	const part = new Part('LeftEar', { shade: SKIN_SHADE, ink: SKIN_INK });
	const c = [0.0785, 1.428, -0.014];
	part.grid(12, 5, (u, v) => {
		const a = u * Math.PI * 2;
		const r = 1 - v;
		const y = Math.cos(a) * (Math.cos(a) > 0 ? 0.0235 : 0.021) * r;
		const z = -Math.sin(a) * 0.0135 * r - Math.cos(a) * 0.004;
		const rim = r > 0.99 ? 0 : 0.0085 - 0.006 * gauss(r - 0.25, 0.22);
		const p = [c[0] + rim - z * 0.35, c[1] + y, c[2] + z];
		return { p, uv: r < 0.5 ? swatch('skinShade') : swatch('skin') };
	}, { flip: true });
	return part.normals();
}

/** 눈알과 눈꺼풀 안쪽 벽. 정면에서 보이는 그림은 얼굴 칸에서 같은 (x, y) 자리를 쓴다. */
function eyeball() {
	const part = new Part('LeftEye', { shade: [0.86, 0.76, 0.79], ink: SKIN_INK, line: 0 });
	const [x0, x1] = EYE.x;
	part.grid(24, 8, (u, v) => {
		const x = lerp(x0 - 1, x1 + 1, u);
		const y = lerp(EYE.low(x) - 1.6, EYE.top(x) + 1.6, v);
		return { p: [x / 1000, y / 1000, eyeZ(x, y)], uv: uv('face', ...faceXY(x, y)), bias: FACE_LIT };
	});
	// 벽: 눈꺼풀 가장자리에서 눈알까지 곧게 들어간다. 위쪽은 속눈썹 그늘, 아래쪽은 살색
	const rim = eyeRim(19, 23);
	const n = rim.length;
	const ring = (deep) => (i) => {
		const [x, y] = rim[i % n];
		return [x / 1000, y / 1000, deep ? eyeZ(x, y) - 0.0004 : faceZ(x / 1000, y / 1000)];
	};
	const flesh = uv('face', ...faceXY(45, 1449.5)); // 눈두덩에 칠한 옅은 살구색
	const tone = (i) => (i > 1 && i < 19 ? swatch('lash') : flesh);
	for (let i = 0; i < n; i++) {
		const [front, back] = [ring(false), ring(true)];
		const t = tone(i);
		const q = [front(i), back(i), back(i + 1), front(i + 1)].map((p) => part.v(p, t, { bias: 0.05 }));
		part.quad(...q);
	}
	part.normals();
	part.N = part.P.map((p) => faceNormal(p, [0, 0, 1]));
	return part;
}

// ── 눈꺼풀과 속눈썹: Blink에서 눈을 덮는다 ──
/** 얼굴 표면에서 off만큼 뜬 자리. 단위 mm → m */
const skinPoint = (x, y, off) => facePoint(x / 1000, y / 1000, off / 1000);
/** 속눈썹은 눈꼬리 밖에서 얼굴이 급히 돌아가도 접선을 따라 곧게 뻗는다. */
function lashPoint(x, y, off) {
	const q = Math.min(x, 71);
	const p = skinPoint(q, y, off);
	return x > q ? add(p, [(x - q) / 1000, 0, (-1.35 * (x - q)) / 1000]) : p;
}
/** 평소 자리 p에서 감은 자리 q로 옮기는 모프 */
const blink = (part, shut) => (part.morph.Blink = part.P.map((p, i) => sub(shut[i], p)));

function lid() {
	const part = new Part('LeftLid', { shade: SKIN_SHADE, ink: SKIN_INK, line: 0 });
	const skin = [];
	// 눈꺼풀 살: 쌍꺼풀 선 바로 위 맨살에서 속눈썹까지. 감을 때 얼굴 그림을 그대로 물고 내려온다
	part.grid(18, 5, (u, v, i, j) => {
		const x = lerp(22, 73.5, u);
		const f = 1 - v;
		const top = EYE.crease(x) + 1.8;
		// 위 두 칸(쌍꺼풀 선 둘레 3.4mm)은 감아도 거의 늘어나지 않고, 그 아래 살만 늘어난다
		const row = (lash, soft) => (j > 2 ? top - (5 - j) * 1.7 * soft : lerp(lash, top - 3.4 * soft, j / 3));
		const yo = row(lerp(EYE.lashTop(x), EYE.lashLow(x), 0.5), Math.min(1, (EYE.crease(x) - EYE.lashTop(x)) / 5));
		const ys = row(lerp(EYE.shutTop(x), EYE.shutLow(x), 0.5), 1.2);
		const bulge = Math.sin(u * Math.PI);
		skin.push(skinPoint(x, ys, 0.45 + (0.3 + 1.2 * bulge) * f));
		const yuv = Math.max(yo, EYE.lashTop(x) + 0.8); // 눈 그림이 묻어 내려오지 않게 살색만 문다
		// 콧대 너머로 보일 때 윤곽이 끊기지 않게 바깥 절반에만 외곽선을 둔다
		return { p: skinPoint(x, yo, 0.45 + 0.4 * bulge * f), uv: uv('face', ...faceXY(x, yuv)), bias: FACE_LIT, line: smooth(0.32, 0.55, u) };
	});
	part.normals();
	part.N = part.P.map((p) => faceNormal(p, [0, 0, 1]));
	blink(part, skin);

	const lash = new Part('LeftLash', { shade: [0.8, 0.7, 0.75], line: 0 });
	const shut = [];
	const dark = swatch('lash');
	const bell = (x) => 0.12 + 0.88 * Math.pow(Math.sin(clamp((x - 19.5) / 60) * Math.PI), 0.7); // 양 끝은 얼굴에 붙는다
	const add2 = (x, y, ys, off) => {
		shut.push(lashPoint(x, ys, 0.6 + off * bell(x) + 0.9 * Math.sin(clamp((x - 21.6) / 57.4) * Math.PI)));
		return { p: lashPoint(x, y, 0.4 + off * bell(x)), uv: dark };
	};
	// 앞면. 윗선도 눈꺼풀 살보다 떠 있어야 톱니처럼 파묻히지 않는다
	const FACE = [[0, 2.5], [0.5, 2.3], [1, 1]];
	lash.grid(36, 2, (u, v, i, j) => {
		const x = lerp(21.6, 79, u);
		const [f, off] = FACE[j];
		return add2(x, lerp(EYE.lashLow(x), EYE.lashTop(x), f), lerp(EYE.shutLow(x), EYE.shutTop(x), f), off);
	});
	// 아랫면: 안쪽 끝은 눈알까지 들어가 틈을 막는다
	lash.grid(30, 1, (u, v, i, j) => {
		const x = lerp(EYE.x[0], EYE.x[1] - 0.4, u);
		if (j) return add2(x, EYE.lashLow(x), EYE.shutLow(x), 2.5);
		const y = EYE.lashLow(x) + 0.7;
		shut.push(lashPoint(x, EYE.shutLow(x) + 0.7, 0.2));
		return { p: [x / 1000, y / 1000, eyeZ(x, y) + 0.0002], uv: dark };
	});
	// 바깥 눈꼬리: 흰자의 모서리를 타고 내려오는 날개. 감으면 속눈썹 선에 접힌다
	const wing = EYE.wing;
	lash.grid(wing.length - 1, 1, (u, v, i, j) => {
		const [x, y] = wing[i];
		if (j) return add2(x, EYE.lashLow(x) + 0.4, EYE.shutLow(x) + 0.4, 0.8);
		return add2(x, y, EYE.shutLow(x) + 0.22 * (y - EYE.lashLow(x)), 0.5);
	});
	lash.normals(60);
	blink(lash, shut);
	return [part, lash];
}

export function buildHead() {
	const parts = [skull()];
	const e = ear();
	parts.push(e, e.mirror());
	for (const p of [eyeball(), ...lid()]) parts.push(p, p.mirror());
	parts.forEach((p) => p.weigh(wHead));
	return parts;
}
