// 골지 스웨터. 몸통 기둥(shapes.js의 trunk)과 비스듬히 뻗은 소매 통을 둥글게 이은 입체를 적고, 둘이 만나는 진동 둘레에서 몸통과 소매로 그물을 짠다.
// 길이는 mm. 왼쪽 반(+x)만 짜서 뒤집어 붙인다. 소매의 자리는 [둘레 각(도), 길이 t]로 적는다: 각은 0이 앞, 90이 바깥, ±180이 뒤, -90이 몸 쪽이고, t는 어깨에서 0, 소매단 밑에서 278이다.
import { INK, swatch, uv } from '../atlas.js';
import { join, root } from '../kit/field.js';
import { limb } from '../kit/loft.js';
import { thin } from '../kit/thin.js';
import { finish, lay, relax, seam, settle, sinkHollows, slope, stops, weave, whole } from '../kit/weave.js';
import { Part } from '../mesh.js';
import { blend, wArm, wTorso } from '../rig.js';
import { add, clamp, curve, even, len, lerp, mad, mix, mul, norm, pace, smooth, spline, sub, wave } from '../util.js';
import { skin, trunk } from './shapes.js';

export const KNIT_SHADE = [0.73, 0.65, 0.65];
const RAD = Math.PI / 180;

// ── 소매 통 ─────────────────────────────────────────────
const AXIS = [0.445, -0.8955];
const START = -60; // 표의 첫 자리. 어깨 위 옷깃 밑에서 몸통 속에 묻혀 시작한다
const ROOT = [107 + AXIS[0] * START, 1243 + AXIS[1] * START];
const row = (list, spread = 6) => even(((f) => (t) => f(t + START))(curve(list)), 0, 380, spread);
const tube = limb([ROOT, [ROOT[0] + AXIS[0] * 100, ROOT[1] + AXIS[1] * 100]], {
	// 정면에서 본 바깥쪽과 안쪽 윤곽(축에서 옆으로 잰 값)
	o: row([[-60, 18.5], [-45, 32], [-33, 44.2], [-22, 50.4], [-11, 54.8], [7, 57], [29, 56.4], [54, 54.7], [79, 53.4], [104, 52], [129, 50.8], [146, 51.3], [168, 54], [183, 57.7], [194, 56.8], [207, 50.2], [218, 49.3], [233, 57.4], [245, 60.1], [260, 55.2], [273, 47.6], [285, 42], [300, 40]], 4),
	i: row([[-60, -30], [0, -45], [50, -52], [100, -55.5], [148, -56.9], [165, -56.4], [188, -56.6], [213, -61.2], [230, -55.6], [244, -55.3], [259, -58.4], [273, -48.5], [285, -43], [300, -42]], 4),
	// 옆에서 본 가운데와 앞뒤 반깊이
	z: row([[-60, -40], [-30, -38.5], [0, -36.5], [60, -36], [128, -36.5], [172, -38.5], [219, -41], [247, -41.5], [268, -40.5], [285, -38], [300, -37.5]]),
	d: row([[-60, 20], [-45, 26], [-33, 33], [-20, 42], [-8, 48.5], [6, 53], [30, 56], [60, 55.5], [100, 53.2], [128, 51.6], [150, 50], [172, 49], [190, 51], [210, 55], [222, 55.6], [236, 51], [247, 49.4], [260, 55], [268, 55], [278, 46], [290, 44], [300, 44]], 4),
	// 어깨 능선은 지붕처럼 서 있다가 팔로 내려가며 둥글어진다
	n: row([[-60, 1.15], [-34, 1.2], [-10, 1.5], [20, 1.95], [60, 2.15], [300, 2.15]]),
	range: [0, 360],
});
export const sleeve = {
	field: tube.field,
	/** 둘레 각(도)과 길이 → 겉면의 자리 */
	at: (a, t) => tube.at(a * RAD, t - START),
	/** 자리 → [둘레 각(도), 길이]. 각은 텍스처가 갈라지는 몸 쪽(-90)에서 시작해 270까지 */
	locate: (p) => {
		const [q, t] = tube.locate(p);
		const a = q / RAD;
		return [a < -90 ? a + 360 : a, t + START];
	},
	angle: (p) => sleeve.locate(p)[0],
	along: (p) => tube.along(p) + START,
};

/** 몸통과 소매를 잇는 둥근 정도. 겨드랑이와 어깨 윤곽에서는 좁고, 가슴 위와 어깨뼈에서는 넓다 */
const hold = (y, z) => lerp(8, 46 * lerp(0.22, 1, smooth(6, 34, Math.abs(z + 38))), smooth(1188, 1236, y));
const hump = (d) => Math.exp(-d * d);
/** 어깨 능선의 앞뒤에 생기는 얕은 골을 메워, 옆에서 본 어깨가 한 번에 둥글게 넘어간다 */
const pad = (x, y, z) => (3.4 * hump((z + 22) / 9) + 1.6 * hump((z + 53) / 7)) * lerp(0.5, 1, smooth(90, 112, x)) * smooth(136, 108, x) * smooth(1250, 1272, y);
/** 스웨터 겉면까지의 거리 */
export const cloth = (x, y, z) => join(trunk.field(x, y, z), tube.field(x, y, z), hold(y, z)) - pad(x, y, z);
const out = (p) => norm(slope(cloth, p));
const m = (p) => mul(p, 0.001);
const girdle = (deg, y) => trunk.at(deg * RAD, y);

// ── 텍스처 자리 ─────────────────────────────────────────
const TALL = curve([[966, 1], [1180, 0.5], [1240, 0.35], [1285, 0.17], [1306, 0]]); // 거의 누운 어깨 위에 화소를 더 준다
/** 가로는 방위각이다. 몸통에서 소매로 넘어가는 앞뒤의 자락은 축에서 곧게 뻗어 나가 방위각이 거의 그대로라서, 몸통에서 떨어진 만큼 옆으로 벌려 준다 */
const torsoUV = ([x, y, z]) => {
	const flap = Math.min(24, Math.max(0, trunk.field(Math.abs(x), y, z)));
	const spread = smooth(1262, 1215, y) * smooth(0, 12, z) - smooth(1284, 1240, y) * smooth(-20, -55, z);
	return uv('torso', (Math.atan2(Math.abs(x), z) + 0.012 * flap * spread) / Math.PI, TALL(y));
};
const [S_TOP, S_LOW] = [-44, 296];
const sleeveUV = (k, t) => uv('sleeve', k, (t - S_TOP) / (S_LOW - S_TOP));

// ── 옷깃 ────────────────────────────────────────────────
export const RIDGE = -41; // 어깨 능선의 z
/** 시트에서 본 자리 → 겉면의 자리. 정면(front)과 뒷면(back)은 (x, y), 어깨 위(over)는 (x, z) */
const front = (x, y) => [x, y, root((z) => cloth(x, y, z), RIDGE, 160)];
const back = (x, y) => [x, y, -root((z) => cloth(x, y, -z), -RIDGE, 160)];
export const over = (x, z) => [x, root((y) => cloth(x, y, z), 1180, 1330), z];
const loop = (points) => {
	const s = spline([...points.slice(1, 3).reverse().map(([x, y, z]) => [-x, y, z]), ...points, ...points.slice(-3, -1).reverse().map(([x, y, z]) => [-x, y, z])]);
	const [a, b] = [s.knots[2], s.knots.at(-3)];
	return (t) => s.at(lerp(a, b, t));
};
/** 목둘레선과 목 밴드의 아래선. 앞 가운데(0)에서 왼쪽 어깨를 넘어 뒤 가운데(1)까지 */
const COLLAR_TOP = loop([front(0, 1258.2), front(18, 1260.3), front(32, 1263), front(43.3, 1266), front(56.7, 1271.4), front(67, 1276.6), front(75.6, 1281.6), front(84, 1288), front(89, 1293.6), over(92, -23), over(92.6, RIDGE), over(90.6, -52), back(84, 1298.4), back(74, 1294.6), back(63.3, 1291.2), back(50, 1287.4), back(37.8, 1285), back(21, 1282.8), back(0, 1282)]);
const COLLAR_LOW = loop([front(0, 1233.3), front(18, 1234.8), front(36.7, 1237.8), front(47, 1241), front(59, 1245.6), front(74, 1250.8), front(87.8, 1257), front(95.6, 1262.6), front(102.2, 1269.6), over(109.2, -1), over(113.4, -12), over(116.3, -23), over(118.3, -34), over(118.6, -44), over(116.6, -52), over(113, -59), back(107, 1281.4), back(100, 1277.8), back(91, 1273.6), back(79, 1268.8), back(69, 1265), back(55.6, 1261.4), back(40, 1258.2), back(21, 1256), back(0, 1255.4)]);

/** 줄마다 이웃한 자리와 섞어 잔 떨림을 없앤다. 반 바퀴의 줄이라서 두 끝은 거울에 비춘 자리와 섞는다 */
const calm = (list, rounds, flip) => {
	for (let n = 0; n < rounds; n++) list = list.map((p, i) => mad(mul(p, 0.5), add(list[i - 1] ?? flip(list[1]), list[i + 1] ?? flip(list.at(-2))), 0.25));
	return list;
};
const flip = ([x, y, z]) => [-x, y, z];
function collar() {
	const part = new Part('Sweater', { shade: KNIT_SHADE, ink: INK.dark });
	const ROUND = 48; // 반 바퀴의 칸 수
	const band = [[0.03, 0.6], [0, 1.8], [0.07, 2.6], [0.3, 2.8], [0.6, 2.6], [0.82, 1.9], [1, 0.8], [1.08, -0.9]]; // [위 0에서 아래 1로, 뜬 높이]. 아래는 몸통 속으로 잠긴다
	const ts = Array.from({ length: ROUND + 1 }, (_, i) => i / ROUND);
	const rows = band.map(([q, lift], j) => {
		const at = ts.map((t) => settle(cloth, mix(COLLAR_TOP(t), COLLAR_LOW(t), q)));
		const face = calm(at.map(out), 5, flip);
		return calm(at.map((p, i) => mad(p, norm(face[i]), lift)), 3, flip).map((p) => (q > 0.7 && lift > 0 && cloth(...p) < lift ? settle(cloth, p, lift) : p)); // 아랫선이 능선에서 깎여 몸통 속으로 잠기지 않게
	});
	// 위 끝은 안으로 접혀 살에 닿는다. 목과 옷깃 사이로 스웨터 속이 들여다보이지 않는다
	const fold = rows[0].map((p) => mad(p, out(p), -2.2));
	const touch = (p) => settle(skin, p, -1.2);
	const rim = [calm(fold.map(touch), 3, flip).map(touch), fold];
	const IN = rim.length;
	rows.unshift(...rim);
	part.grid(ROUND * 2, rows.length - 1, (u, _, i, j) => {
		const row = rows.length - 1 - j;
		const k = Math.abs(i - ROUND);
		const p = rows[row][k];
		const at = m([i < ROUND ? -p[0] : p[0], p[1], p[2]]);
		return { p: at, uv: row < IN ? swatch('sweaterIn') : uv('knit', wave((k / ROUND) * 2), 0.03 + 0.4 * clamp(band[row - IN][0], 0, 1.08)), uv2: row === IN ? swatch('sweaterIn') : null, w: wTorso(at), line: [0, 0, 1, 1, 1, 1, 1, 0.6, 0.4, 0][row], calm: row > IN + 3 ? 2 : 0 };
	});
	return thin(part.normals(80));
}

// ── 몸통과 소매 ─────────────────────────────────────────
const COLS = 64; // 진동 둘레의 칸 수. 겨드랑이에서 시작해 앞 → 어깨 위 → 뒤로 돈다
const turn = (i) => (i / COLS) * 360 - 90;
/** 진동: 몸통과 소매가 갈라지는 고리. 겨드랑이에서 시작해 앞의 접힌 골을 타고 올라가, 어깨가 꺾이는 데를 넘어 등의 골로 내려온다 */
const ARMHOLE = seam(cloth, [[120.5, 1085, -33], [123.5, 1085.6, -20], [126.5, 1092, -7], [128.6, 1104, 2.5], [130, 1120, 9.5], [131, 1139, 15], [131, 1158, 18.5], [131, 1178, 20.5], [131.6, 1200, 20.5], [133.5, 1222, 18], [137.5, 1244, 11], [143, 1262, 0], [147, 1273.6, -14], [149, 1279, -28], [149.4, 1280, -41], [147.6, 1277, -55], [143, 1267, -69], [136.6, 1251, -80], [130, 1230, -87], [125, 1206, -90], [120.5, 1181, -87], [116, 1157, -80], [113.6, 1135, -70], [114, 1115, -60], [116, 1099, -49.5], [118.4, 1089.6, -41]], () => [0, 0, 1]);
const armhole = (i) => ARMHOLE.at(i / COLS);

const LEVEL = 1060; // 겨드랑이 아래. 여기부터는 가로줄이 수평이다
const SIDE = 106; // 겨드랑이 바로 밑의 방위각(도)
const BOTTOM = 972;
const END = 293; // 소매 통이 소매단 속에서 끝나는 자리
const FREE = 164; // 소매 통이 몸통에서 다 떨어져 가로줄이 축과 직각이 되는 자리

function half() {
	const part = new Part('Sweater', { shade: KNIT_SHADE, ink: INK.dark });
	const from = Array.from({ length: COLS + 1 }, (_, i) => armhole(i % COLS));
	const vertTorso = (p) => ({ uv: torsoUV(p), w: wTorso(m(p)), calm: 2 });

	// 몸통 위쪽: 진동의 고리에서 바깥 틀(옆 → 앞 가운데 → 목둘레 → 뒤 가운데 → 옆)까지 뻗는다
	const N = { front: 9, chest: 11, collar: 23, spine: 12, back: 9 };
	const run = (n, f) => Array.from({ length: n }, (_, k) => f(k / n));
	const neckline = (t) => mix(COLLAR_LOW(t), COLLAR_TOP(t), 0.35); // 옷깃 밑에서 끝난다
	const frame = [
		...run(N.front, (t) => girdle(SIDE * (1 - t), LEVEL)),
		...run(N.chest, (t) => girdle(0, lerp(LEVEL, neckline(0)[1], t))),
		...run(N.collar, neckline),
		...run(N.spine, (t) => girdle(180, lerp(neckline(1)[1], LEVEL, t))),
		...run(N.back, (t) => girdle(lerp(180, SIDE, t), LEVEL)),
	];
	frame.push(frame[0]);
	const middle = (i) => i >= N.front && i <= N.front + N.chest || i >= N.front + N.chest + N.collar && i <= COLS - N.back; // 앞뒤 가운데 줄
	const onto = (p) => settle(cloth, p);
	const ROWS = 14;
	/** 겨드랑이의 좁은 골(0)에서는 벽을 따라 곧게 내려가고, 넓은 데(1)에서는 고르게 편다 */
	const loose = (a, b) => smooth(45, 90, len(sub(a, b)));
	const at = relax(lay((i, t) => {
		if (!t) return from[i];
		const p = onto(mix(from[i], frame[i], t));
		return t === 1 && middle(i) ? [0, p[1], p[2]] : p;
	}, COLS, ROWS), onto, { ring: true, rounds: 10, much: (i) => loose(from[i], frame[i]) });
	for (let k = 1; k < 5; k++) at[ROWS - 5 + k] = at[ROWS - 5].map((p, i) => onto(mix(p, at[ROWS][i], k / 5))); // 목둘레 가까이에서 줄이 구멍 안으로 끌려 들어가지 않게 끝의 몇 줄은 곧게 잇는다
	weave(part, COLS, at.map((r) => (i) => r[i]), vertTorso, out);

	// 몸통 아래쪽: 앞치마와 치마 속으로 들어간다
	const wide = N.front + N.back;
	const low = (i, t) => {
		const p = onto(girdle(i < N.front ? (SIDE * i) / N.front : lerp(SIDE, 180, (i - N.front) / N.back), lerp(LEVEL, BOTTOM, t)));
		const k = 1 - 0.06 * smooth(990, 976, p[1]); // 허리띠 밑에서는 치마 속으로 들어간다
		return [i % wide ? p[0] * k : 0, p[1], p[2] * k];
	};
	const rim = (i) => at[ROWS][i <= N.front ? N.front - i : COLS - (i - N.front)];
	weave(part, wide, stops(low, wide, { probe: 3, shortest: 4, longest: 12, tol: 0.12 }).map((t) => (t ? (i) => low(i, t) : rim)), vertTorso, out);

	// 소매. 몸통에서 갈라지는 동안은 고르게 펴고, 다 떨어진 뒤에는 축과 직각인 고리로 내려간다
	const ring = (t) => (i) => sleeve.at(turn(i), t);
	const end = from.map((_, i) => ring(FREE)(i));
	const born = from.map(sleeve.locate).map(([a, t], i) => [(a + (i > COLS / 2 ? 450 : 90)) % 360 - 90 + (i === COLS ? 360 : 0), t]); // 고리의 자리마다 [둘레 각, 길이]
	const near = relax(lay((i, t) => {
		if (t === 0 || t === 1) return t ? end[i] : from[i];
		return onto(mix(mix(from[i], end[i], t), sleeve.at(lerp(born[i][0], turn(i), t), lerp(born[i][1], FREE, t)), loose(from[i], end[i])));
	}, COLS, 20), onto, { ring: true, rounds: 12, much: (i) => loose(from[i], end[i]) });
	const free = from.map((p) => lerp(26, 64, smooth(1100, 1290, p[1])));
	const vertSleeve = (p, i) => {
		const t = sleeve.along(p);
		return { uv: sleeveUV(i / COLS, t), w: blend(wTorso(m(p)), wArm(m(p)), smooth(0, free[i], len(sub(p, from[i])))), calm: 2 * smooth(170, 130, t) };
	};
	weave(part, COLS, near.map((r) => (i) => r[i]), vertSleeve, out);
	const down = stops((i, t) => sleeve.at(turn(i), lerp(FREE, END, t)), COLS, { shortest: 3.2, longest: 6.5, tol: 0.12 }).map((t) => lerp(FREE, END, t));
	weave(part, COLS, down.map(ring), vertSleeve, out);
	return whole(thin(sinkHollows(finish(part, 6))), (q) => q);
}

// ── 걷어 올린 소매단 ────────────────────────────────────
// 마디마다 정면 그림의 [바깥점, 안쪽점], 옆 그림의 [가운데 z, 반깊이]. 끝에서 말려 들어가 팔뚝에 붙는다
const CUFF = [
	[[266, 1013], [198, 977.5], -37.5, 42.5],
	[[273.5, 1013], [193.5, 973.5], -37.5, 47],
	[[279, 1001], [199, 960.5], -37, 47.5],
	[[284.5, 988], [206, 947.5], -36.5, 47.5],
	[[290, 975], [213, 936.5], -36, 46.5],
	[[289.6, 968.4], [219, 931], -35.5, 44],
	[[285, 963.6], [226, 930.5], -35, 40],
	[[279, 964], [234.5, 938], -34.5, 32],
	[[272, 982], [231, 957], -35.5, 30],
	[[262, 990], [236, 972], -36, 22],
];
const IN = 7; // 여기부터 안감
const RIMS = [(r) => r[0][0], (r) => r[0][1], (r) => r[1][0], (r) => r[1][1], (r) => r[2], (r) => r[3]].map((g) => curve(CUFF.map((r, i) => [i, g(r)])));
/** 마디 k, 둘레 각(도, 소매와 같다) → 소매단 겉면의 자리 */
export const cuffAt = (k, deg) => {
	const [ox, oy, ix, iy, z, d] = RIMS.map((g) => g(k));
	const [c, s] = [Math.cos(deg * RAD), Math.sin(deg * RAD)];
	return [(ox + ix) / 2 + ((ox - ix) / 2) * s, (oy + iy) / 2 + ((oy - iy) / 2) * s, z + d * c];
};
function cuff() {
	const part = new Part('Sweater', { shade: KNIT_SHADE, ink: INK.dark });
	const joints = (lo, hi) => {
		const n = Math.round((hi - lo) * 12);
		return pace(Array.from({ length: n + 1 }, (_, i) => [-90, 0, 90, 180].map((a) => cuffAt(lerp(lo, hi, i / n), a))), { tol: 0.3, longest: 18, shortest: 2.4 }).map((i) => lerp(lo, hi, i / n));
	};
	const ks = [...joints(0, IN), ...joints(IN, CUFF.length - 1).slice(1)];
	const knit = (u, q) => uv('knit', wave(u), 0.5 + 0.47 * clamp(q / (IN - 1))); // 앞뒤가 같은 그림을 나눠 쓴다
	part.grid(40, ks.length - 1, (u, _, i, j) => {
		const k = ks[j];
		const p = m(cuffAt(k, u * 360 - 90)); // 몸 쪽에서 시작해 앞 → 바깥 → 뒤로
		return { p, uv: k > IN ? swatch('sweaterIn') : knit(u, k), uv2: k === IN ? swatch('sweaterIn') : null, w: wArm(p) };
	}, { flip: true });
	thin(part.normals(80));
	return part.merge(part.mirror('Sweater'));
}

export function buildSweater() {
	const part = half();
	for (const p of [collar(), cuff()]) part.merge(p);
	part.S = part.S.map((s) => s - 0.07); // 어깨 위에 얼룩 그늘이 끼지 않게 문턱을 조금 낮춘다
	return part;
}
