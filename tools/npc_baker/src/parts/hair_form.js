// 긴 머리의 겉틀 — 가닥을 얹기 전의 매끈한 머리 모양. 다섯 각도 시트에서 잰 값이고 좌표는 전부 mm.
import { clamp, cross, curve, even, lerp, mad, norm, smooth, sub } from '../util.js';

// 앞쪽 뭉치(앞머리 · 옆머리)는 얼굴에 붙어 좁고, 뒷머리는 그 뒤에서 한 겹 더 부풀어 나온다.
// E = 두 뭉치가 만나는 골. 옆머리 판의 뒤 가장자리가 그 위를 덮는다.
/** 정수리(1620)에서 0으로 오므라드는 표. 꼭대기까지 남은 높이의 제곱근을 따라 이어서, 원뿔처럼 뾰족하지 않고 둥글게 닫힌다 */
const dome = (rows) => {
	const f = curve(rows.map(([y, v]) => [Math.sqrt(1620 - y), v]));
	const g = even((q) => (q < 0 ? -f(-q) : f(q)), 0, 24, 0.25);
	return (y) => g(Math.sqrt(Math.max(0, 1620 - y)));
};
const W = dome([
	[1050, 84], [1110, 110], [1150, 125], [1200, 141], [1250, 153], [1280, 160], [1310, 162], [1350, 156], [1389, 142], [1412, 133], [1446, 126], [1477, 127.5], [1500, 127.5],
	[1520, 124.5], [1535, 119.5], [1550, 113.5], [1570, 102.5], [1585, 90], [1597, 76], [1607, 59], [1614, 41], [1618.5, 20], [1620, 0],
]);
const WIDE = dome([
	[1050, -112], [1110, -118], [1150, -123], [1200, -131], [1235, -135], [1262, -132], [1290, -119], [1310, -103], [1330, -92], [1350, -86], [1400, -80], [1430, -74], [1460, -62], [1490, -48], [1520, -40], [1547, -33],
	[1574, -25], [1590, -17], [1606, -8], [1614, -4], [1620, 0],
]);
const BACK = dome([
	[1050, 130], [1110, 142], [1150, 151], [1200, 160], [1250, 166], [1280, 166.5], [1310, 165], [1350, 161], [1380, 156], [1412, 149], [1450, 140], [1490, 131], [1510, 126.5],
	[1530, 120.5], [1550, 111.5], [1570, 99], [1587, 85], [1601, 68], [1611, 49], [1617.5, 28], [1620, 0],
]);
const FACE = dome([
	[1524, 97], [1530, 102], [1538, 110], [1546, 115], [1556, 116.5], [1567, 113.5], [1583, 100.5], [1596, 83.5], [1604, 67.5], [1611, 49], [1617, 27.5], [1620, 0],
]);
const EDGE = [
	[1050, 84, -104], [1110, 98, -109], [1150, 109, -113], [1200, 121, -120], [1235, 128, -124], [1262, 131, -120], [1275, 131, -113], [1290, 130, -101], [1302, 128.5, -88], [1318, 125, -74],
	[1335, 119, -63.5], [1355, 110, -58], [1387, 100, -57], [1400, 97.5, -57.5], [1414, 93.5, -58.5], [1425, 90, -60], [1436, 88, -61], [1447, 88, -59.5], [1458, 90.5, -53], [1468, 95, -43], [1478, 101, -33], [1490, 105, -23],
	[1505, 105, -13], [1520.8, 101.5, -4], [1530, 98.5, 3], [1546.6, 91.5, 13], [1560, 83.5, 24], [1574, 73, 35.5], [1590.7, 54, 47], [1602, 28, 60], [1611, 19, 45], [1617, 11, 25], [1620, 0, 0],
];
const EX = dome(EDGE.map(([y, x]) => [y, x]));
const EZ = dome(EDGE.map(([y, , z]) => [y, z]));
// 앞쪽 단면이 뾰족한 정도(2 = 타원). 이마로 내려올수록 얼굴처럼 가운데가 앞으로 나온다
const KEEN = even(curve([[1430, 1.32], [1480, 1.38], [1510, 1.44], [1530, 1.55], [1550, 1.72], [1570, 1.95], [1580, 2]]), 1430, 1620, 6);

const pw = (v, e) => Math.pow(clamp(v), e);
/** 군더더기 없는 둥근 머리 모양: 방위각 a(앞 0, 옆 90°)에서의 반지름 */
const round = (a, y) => {
	const [s, c] = [Math.abs(Math.sin(a)), Math.cos(a)];
	const n = c >= 0 ? 1.9 : 2.3;
	return Math.pow(Math.pow(s / Math.max(W(y), 1e-3), n) + Math.pow(Math.abs(c) / Math.max((c >= 0 ? FACE : BACK)(y), 1e-3), n), -1 / n);
};
/** 정수리에서는 두 뭉치가 하나로 이어진다 */
const settleTop = ([x, z], y) => {
	const k = smooth(1588, 1606, y);
	const r = Math.hypot(x, z);
	if (k <= 0 || r < 1e-6) return [x, y, z];
	const g = lerp(r, round(Math.atan2(x, z), y), k) / r;
	return [x * g, y, z * g];
};

/** 앞 뭉치의 겉면: f 0 = 이마 가운데, 1 = 골(E). 왼쪽(+X) 반 */
export function fore(f, y) {
	const t = f * Math.PI * 0.5;
	const e = 2 / KEEN(y);
	return settleTop([EX(y) * pw(Math.sin(t), e), EZ(y) + (FACE(y) - EZ(y)) * pw(Math.cos(t), e)], y);
}

/** 뒷머리의 겉면: r 0 = 앞 가장자리(E), 1 = 뒤 가운데, 1~2 = 반대쪽 */
const TURN = 0.3;
export function mane(r, y, off = 0) {
	if (r > 1) {
		const p = mane(2 - r, y, off);
		return [-p[0], p[1], p[2]];
	}
	const [w, wz, ex, ez] = [W(y), WIDE(y), EX(y), EZ(y)];
	const lip = lerp(1.35, 1.9, smooth(1490, 1420, y));
	const m = lerp(2.7, 2.3, smooth(1540, 1600, y));
	let at;
	if (r < TURN) {
		const t = (1 - r / TURN) * Math.PI * 0.5;
		at = [ex + (w - ex) * pw(Math.cos(t), 2 / lip), wz + (ez - wz) * pw(Math.sin(t), 2 / lip)];
	} else {
		const t = ((r - TURN) / (1 - TURN)) * Math.PI * 0.5;
		at = [w * pw(Math.cos(t), 2 / m), wz - (BACK(y) + wz) * pw(Math.sin(t), 2 / m)];
	}
	const p = settleTop(at, y);
	return off ? mad(p, maneOut(r, y), off) : p;
}
export function maneOut(r, y) {
	const e = 0.004;
	const [a, b] = [mane(Math.max(0, r - e), y), mane(Math.min(1, r + e), y)];
	const [c, d] = [mane(r, y - 3), mane(r, Math.min(1619, y + 3))];
	return norm(cross(sub(b, a), sub(d, c)));
}

// 이마 앞에 드리운 앞머리의 겉면. 위쪽은 돔과 같고, 돔이 끝나는 자리 아래로는 끝이 얼굴 쪽으로 감겨 든다
const VX = curve([[1430, 97], [1500, 99], [1524, 98.5], [1546.6, 91.5], [1560, 83.5], [1574, 73], [1590.7, 54], [1602, 28], [1611, 19], [1617, 11], [1620, 0]]);
const VZ = curve([[1430, -4], [1500, 0], [1524, 1], [1530, 3], [1546.6, 13], [1560, 24], [1574, 35.5], [1590.7, 47], [1602, 60], [1611, 45], [1617, 25], [1620, 0]]);
const VC = curve([[1430, 92], [1442, 99], [1455, 105], [1470, 110.5], [1485, 114.5], [1500, 116.5], [1520, 117.5], [1540, 117.5], [1556, 116.5], [1567, 113.5], [1583, 100.5], [1596, 83.5], [1604, 67.5], [1611, 49], [1617, 27.5], [1620, 0]]);
/** 가운데 능선만 둥글린 |x| */
const soft = (x, b) => Math.hypot(x, b) - b;
export function veil(x, y) {
	const n = KEEN(y);
	const b = 12 * smooth(1572, 1540, y);
	const k = Math.min(0.999, soft(x, b) / Math.max(1e-3, soft(VX(y), b)));
	const z = VZ(y) + (VC(y) - VZ(y)) * Math.pow(1 - Math.pow(k, n), 1 / n);
	// 오른쪽(-X)은 비스듬한 평면에 가깝다. 얼굴을 왼쪽으로 돌려도 먼 쪽 앞머리가 한 줄로 뭉치지 않는다
	return x < 0 ? lerp(z, VC(y) - 0.85 * soft(x, 13), smooth(1562, 1512, y)) : z;
}

// 돔 표면을 방향으로 찾는 표 — 가닥의 뿌리를 돔에 붙일 때 쓴다
export const HEART = [0, 1500, 0];
const DOME = (() => {
	const y0 = 1528;
	const rows = [];
	for (let y = y0; y <= 1620; y++) {
		const pts = [];
		for (let i = 0; i <= 64; i++) pts.push(fore(i / 64, y));
		for (let i = 1; i <= 90; i++) pts.push(mane(i / 90, y));
		const ring = pts.map((p) => [Math.atan2(p[0], p[2]), Math.hypot(p[0], p[2])]);
		rows.push(
			Array.from({ length: 181 }, (_, k) => {
				const a = (k / 180) * Math.PI;
				let i = 0;
				while (i < ring.length - 2 && ring[i + 1][0] < a) i++;
				const [p, q] = [ring[i], ring[i + 1]];
				return lerp(p[1], q[1], clamp((a - p[0]) / Math.max(1e-6, q[0] - p[0])));
			}),
		);
	}
	const reach = (a, y) => {
		const j = clamp(y - y0, 0, rows.length - 1.001);
		const i = clamp((Math.abs(a) / Math.PI) * 180, 0, 179.999);
		const [jj, ii] = [Math.floor(j), Math.floor(i)];
		const row = (r) => lerp(r[ii], r[ii + 1], i - ii);
		return lerp(row(rows[jj]), row(rows[jj + 1]), j - jj);
	};
	return (d) => {
		let [lo, hi] = [0, 260];
		for (let k = 0; k < 24; k++) {
			const m = (lo + hi) / 2;
			const p = mad(HEART, d, m);
			if (p[1] < 1620 && Math.hypot(p[0], p[2]) < reach(Math.atan2(p[0], p[2]), p[1])) lo = m;
			else hi = m;
		}
		return lo;
	};
})();
/** p를 돔 표면(에서 off만큼 뜬 자리)으로 옮긴다. */
export const onDome = (p, off = 0) => {
	const d = norm(sub(p, HEART));
	return mad(HEART, d, DOME(d) + off);
};

/** 둥근 머리 모양의 바깥 방향 */
export const formOut = (p) => norm([p[0] / 420, (p[1] - 1468) / (p[1] > 1468 ? 552 : 2500), (p[2] + 8) / 420]);
