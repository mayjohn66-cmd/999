// 얼굴과 머리 — 시트에서 잰 정면 폭·옆모습 깊이로 단면을 만들고, 가운데에서 사방으로 쏘아 격자를 얻는다.
import { Part } from '../mesh.js';
import { INK, swatch, uv } from '../atlas.js';
import { clamp, curve, deg, gauss, lerp, mad, mix, norm, smooth } from '../util.js';
import { wHead } from '../rig.js';

export const SKIN_SHADE = [0.9, 0.735, 0.715];
/** 얼굴은 옆에서 봐도 쉽게 그늘지지 않게 한다(음수일수록 밝게 남는다). */
const FACE_LIT = -0.15;
export const SKIN_INK = INK.skin;

const mm = (rows) => curve(rows.map(([y, v]) => [y / 1000, v / 1000]));

// 높이 y(mm) → 앞 윤곽 z. 코는 따로 얹는다
const FRONT = mm([
	[1343.5, 64], [1344.6, 78], [1347.5, 86], [1355, 90.5], [1365, 95.5], [1375, 99.8], [1385, 102.8],
	[1395, 104.6], [1410, 105.8], [1425, 105.6], [1440, 104.3], [1455, 103.6], [1470, 103.8], [1485, 103],
	[1500, 101], [1520, 95.5], [1540, 86], [1560, 71], [1575, 54], [1586, 36], [1592, 18], [1594, 0],
]);
const BACK = mm([
	[1343.5, 64], [1346, 52], [1350, 38], [1356, 20], [1365, -4], [1380, -32], [1400, -58], [1420, -75],
	[1450, -92], [1480, -101], [1510, -103], [1540, -95], [1565, -75], [1582, -48], [1591, -22], [1594, 0],
]);
const WIDTH = mm([
	[1343.5, 0], [1344.6, 6.5], [1347, 12.5], [1351.5, 20.5], [1358, 32], [1363, 40], [1370, 49.5], [1379, 57.8],
	[1388, 63.4], [1396, 67.2], [1410, 72.4], [1430, 78.4], [1450, 83.2], [1470, 86], [1500, 87], [1530, 83.5],
	[1555, 73], [1575, 55], [1588, 31], [1594, 0],
]);
const WIDE_Z = mm([
	[1343.5, 64], [1348, 66], [1356, 58], [1370, 45], [1385, 32], [1400, 21], [1420, 11], [1450, 3], [1500, 0], [1594, 0],
]);
const ROUND = curve([[1.344, 1.9], [1.37, 1.95], [1.4, 2.02], [1.44, 1.92], [1.47, 2.0], [1.5, 2.12], [1.594, 2]]);
const NOSE = mm([
	[1386, 0], [1395, 2], [1402, 6.5], [1407.5, 12], [1411.5, 14.8], [1415.5, 12], [1421, 7], [1429, 3], [1441, 0.6], [1452, 0],
]);

const inRange = (y) => y > 1.3436 && y < 1.5939;

/** 정면에서 본 (x, y)의 얼굴 표면 z. */
export function faceZ(x, y) {
	const yy = clamp(y, 1.3437, 1.5938);
	const w = WIDTH(yy);
	const zc = WIDE_Z(yy);
	const zf = FRONT(yy);
	const n = ROUND(yy);
	const k = clamp(Math.abs(x) / Math.max(w, 1e-5));
	let z = zc + (zf - zc) * Math.pow(1 - Math.pow(k, n), 1 / n);
	const ax = Math.abs(x);
	z += NOSE(yy) * gauss(x, 0.0046);
	// 눈두덩을 살짝 넣고, 볼은 살짝 부풀린다
	z -= 0.0052 * gauss(ax - 0.038, 0.017) * gauss(yy - 1.446, 0.013);
	z += 0.0022 * gauss(ax - 0.05, 0.016) * gauss(yy - 1.404, 0.014);
	return z;
}

function inside(p) {
	const [x, y, z] = p;
	if (!inRange(y)) return false;
	const w = WIDTH(y);
	if (Math.abs(x) >= w) return false;
	const zc = WIDE_Z(y);
	if (z >= zc) return z < faceZ(x, y);
	return z > zc - (zc - BACK(y)) * Math.pow(1 - Math.pow(Math.abs(x) / w, 2.2), 1 / 2.2);
}

const C = [0, 1.455, 0.0];

export function castHead(dir) {
	let lo = 0;
	let hi = 0.24;
	for (let i = 0; i < 34; i++) {
		const m = (lo + hi) / 2;
		if (inside(mad(C, dir, m))) lo = m;
		else hi = m;
	}
	return mad(C, dir, lo);
}

/** 얼굴 표면의 바깥 방향(면 기울기). */
export function faceDir(x, y) {
	const e = 0.0015;
	const dx = (faceZ(x + e, y) - faceZ(x - e, y)) / (2 * e);
	const dy = (faceZ(x, y + e) - faceZ(x, y - e)) / (2 * e);
	return norm([-dx, -dy, 1]);
}

export function facePoint(x, y, off = 0) {
	return mad([x, y, faceZ(x, y)], faceDir(x, y), off);
}

// ── 얼굴 칸의 UV: 가로는 머리 축에서 본 각도, 세로는 높이 ──
const A_MAX = 64;
export function faceUVn(p) {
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
export const faceUV = (p) => uv('face', ...faceUVn(p));
/** 정면 좌표(mm) → 얼굴 칸 0~1 좌표. 그림 그릴 때 쓴다. */
export const faceXY = (x, y) => faceUVn([x / 1000, y / 1000, faceZ(x / 1000, y / 1000)]);

/** 얼굴용 구형 법선: 코·턱에 지저분한 그늘이 생기지 않는다. */
export function faceNormal(p, n) {
	const s = norm([p[0] * 1.12, (p[1] - 1.45) * 0.42, p[2] + 0.028]);
	const k = 0.93 * smooth(-0.05, 0.02, p[2]);
	return norm(mix(n, s, k));
}

const AZ = [0, 2.6, 5.4, 8.6, 12.6, 17, 21.5, 26, 30.5, 35, 40, 45, 50.5, 56.5, 63, 71, 80, 92, 107, 125, 150, 180];
// 콧등이 뭉개지지 않게 코 높이는 촘촘히
const EL = [
	-90, -78, -68, -61, -57, -53.6, -50.5, -47, -43.5, -40, -36.5, -33, -30, -27.2, -24.6, -22.4, -20.6, -19.2, -17.6, -15.4,
	-13, -10.5, -8, -5.5, -3, -0.5, 2, 5, 8.5, 12.5, 17, 23, 31, 42, 56, 73, 90,
];

function skull() {
	const part = new Part('Face', { shade: SKIN_SHADE, ink: SKIN_INK });
	const az = [...AZ.slice(1).reverse().map((a) => -a), ...AZ];
	const nu = az.length - 1;
	part.grid(nu, EL.length - 1, (u, v, i, j) => {
		const a = deg(az[i]);
		const e = deg(EL[j]);
		const d = [Math.sin(a) * Math.cos(e), Math.sin(e), Math.cos(a) * Math.cos(e)];
		const p = castHead(norm(d));
		const q = faceUVn(p);
		if (i === 0) q[0] = 0;
		if (i === nu) q[0] = 1;
		if (j === 0 || j === EL.length - 1) q[0] = 0.5 + az[i] / 360;
		return { p, uv: uv('face', ...q), line: 1, bias: FACE_LIT };
	});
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

// ── 눈꺼풀과 속눈썹: 평소엔 위에 접혀 있다가 Blink에서 눈을 덮는다 ──
const k = (rows) => curve(rows);
export const LID = {
	crease: k([[22, 1452], [27, 1457.6], [36, 1459.8], [50, 1460], [62, 1458], [72, 1453.6], [80, 1447]]),
	lashTop: k([[22, 1442.6], [26, 1446.6], [32, 1449.9], [40, 1451.2], [52, 1451.2], [62, 1450], [70, 1447.6], [76, 1444.8], [80, 1442.4]]),
	lashLow: k([[22, 1442.4], [26, 1444], [32, 1446.2], [40, 1447.3], [52, 1447], [62, 1445.6], [70, 1443.2], [76, 1442.4], [80, 1442.2]]),
	shutTop: k([[22, 1443.4], [26, 1440.4], [32, 1434.6], [40, 1430], [48, 1428.6], [56, 1429.4], [64, 1432.6], [71, 1437.4], [76, 1441.4], [80, 1443.4]]),
	shutLow: k([[22, 1443.2], [26, 1438.8], [32, 1432.2], [40, 1427.2], [48, 1425.6], [56, 1426.4], [64, 1429.8], [71, 1435], [76, 1440.2], [80, 1443.2]]),
};

function lid() {
	const part = new Part('LeftLid', { shade: SKIN_SHADE, ink: SKIN_INK, line: 0 });
	const move = [];
	const pt = (x, y, off) => facePoint(x / 1000, y / 1000, off / 1000);
	const NX = 16;
	const NY = 4;
	const xs = (u) => lerp(22, 78, u);
	// 눈꺼풀 살: 접힌 상태의 얼굴 그림을 그대로 물고 내려온다
	part.grid(NX, NY, (u, v) => {
		const x = xs(u);
		const f = 1 - v;
		const top = LID.crease(x);
		const yo = lerp(top, lerp(LID.lashTop(x), LID.lashLow(x), 0.5), f);
		const ys = lerp(top, lerp(LID.shutTop(x), LID.shutLow(x), 0.5), f);
		const o = 0.35 + 0.5 * Math.sin(u * Math.PI) * f;
		const p = pt(x, yo, o);
		move.push([p, pt(x, ys, 0.6 + 1.2 * Math.sin(u * Math.PI))]);
		const yuv = Math.max(yo, LID.lashTop(x) + 1.4) / 1000; // 눈 그림이 묻어 내려오지 않게 살색만 문다
		return { p, uv: uv('face', ...faceUVn([p[0], yuv, faceZ(p[0], yuv)])), bias: FACE_LIT };
	});
	part.normals();
	part.N = part.P.map((p) => faceNormal(p, faceDir(p[0], p[1])));
	part.morph.Blink = part.P.map((p, i) => move[i][1].map((v, c) => v - p[c]));

	const lash = new Part('LeftLash', { shade: [0.8, 0.7, 0.75], line: 0 });
	const lm = [];
	const dark = swatch('lash');
	const strip = (rows) =>
		lash.grid(NX * 2, rows.length - 1, (u, v, i, j) => {
			const x = xs(u);
			const [f, off] = rows[j];
			const bell = 0.25 + 0.75 * Math.pow(Math.sin(Math.min(1, u * 0.9 + 0.1) * Math.PI), 0.6);
			const o = 0.5 + off * bell;
			const p = pt(x, lerp(LID.lashLow(x), LID.lashTop(x), f), o);
			lm.push([p, pt(x, lerp(LID.shutLow(x), LID.shutTop(x), f), o + 0.9 * Math.sin(u * Math.PI))]);
			return { p, uv: dark };
		});
	strip([[0, 0.2], [0, 2.4]]); // 아랫면
	strip([[0, 2.4], [0.45, 1.8], [1, 0.3]]); // 앞면
	lash.normals(60);
	lash.morph.Blink = lash.P.map((p, i) => lm[i][1].map((v, c) => v - p[c]));
	return [part, lash];
}

export function buildHead() {
	const parts = [skull()];
	const e = ear();
	parts.push(e, e.mirror());
	for (const p of lid()) parts.push(p, p.mirror());
	parts.forEach((p) => p.weigh(wHead));
	return parts;
}
