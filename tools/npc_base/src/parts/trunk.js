// 목부터 발목까지의 살. 시트의 앞 · 옆 윤곽으로 단면을 세우고 부드럽게 이어 붙인다. 길이는 전부 mm.
// 옷(민소매, 반바지)은 이 면에서 조금 띄워 만든다. 옷 속은 만들지 않으므로 몸통 단면은 옷의 겉모양을 따른다.
import { faired, join, root } from '../../../npc_baker/src/kit/field.js';
import { column, limb } from '../../../npc_baker/src/kit/loft.js';
import { curve, gauss, lerp, smooth } from '../../../npc_baker/src/util.js';
import { ARM_DEPTH, ARM_IN, ARM_JOINTS, ARM_OUT, ARM_Z, byHeight, LEG_BACK, LEG_FRONT, LEG_IN, LEG_OUT, TRUNK_BACK, TRUNK_FRONT, TRUNK_SIDE, under } from '../sheet.js';

/** 표의 마디에서 꺾이지 않게 고르게 편 곡선. y 두 줄마다 하나씩 표로 만든다 */
const even = (f, lo, hi, spread) => faired(f, typeof spread === 'function' ? spread : () => spread, lo - 1, 0.5, Math.ceil((hi - lo + 2) / 0.5));

// ── 몸통 ────────────────────────────────────────────────
const CROTCH = 796.4;
/** 아랫배에서 가랑이까지 둥글게 닫힌다. 옆은 넓적다리가 채운다 */
const closing = (rows, at, side) => {
	const f = byHeight(at);
	const g = curve(rows);
	return (y) => (y < side[0] ? g(y) : lerp(g(y), f(y), smooth(side[0], side[1], y)));
};
const [T0, T1] = [CROTCH, 1468];
/** 고르게 펴는 폭(mm). 좁게 꺾이는 어깨와 목만 작게 둔다 */
const calm = curve([[800, 4], [850, 5], [880, 14], [1100, 15], [1130, 10], [1190, 9], [1250, 8], [1290, 5], [1325, 1.6], [1350, 2], [1376, 2.4], [1400, 5], [1470, 7]]);
const W = even(closing([[CROTCH, 2], [798, 15], [801, 28], [806, 45], [814, 68], [824, 98], [836, 130], [848, 148.5], [860, 152.3]], TRUNK_SIDE, [846, 860]), T0, T1, calm);
const FRONT = even(closing([[CROTCH, 14], [798, 24], [801, 34], [806, 47], [814, 63], [824, 79], [836, 94], [848, 102.4], [860, 107]], TRUNK_FRONT, [846, 860]), T0, T1, calm);
const BACK = even(closing([[CROTCH, 2], [798, -8], [801, -18], [806, -31], [814, -47], [824, -63], [836, -77], [848, -84.6], [860, -87]], TRUNK_BACK, [846, 860]), T0, T1, calm);
const MID = even(curve([[CROTCH, 8], [850, 9], [910, 16], [960, 24], [1050, 26], [1110, 20], [1150, 12], [1190, 4], [1240, -8], [1290, -19], [1320, -26], [1336, -26], [1344, -19], [1352, -11], [1362, -4], [1376, 0], [1470, 0]]), T0, T1, 4);
const NF = even(curve([[800, 2], [860, 2.2], [920, 2.3], [1050, 2.25], [1120, 2.3], [1165, 2.15], [1196, 2], [1218, 1.9], [1250, 1.86], [1280, 1.86], [1310, 1.74], [1332, 1.6], [1346, 1.8], [1360, 2.05], [1470, 2.1]]), T0, T1, 5); // 민소매 어깨둘레의 앞선이 두 시점의 그림과 함께 맞는 값
const NB = even(curve([[800, 2], [860, 2.3], [920, 2.4], [1050, 2.4], [1200, 2.6], [1280, 2.5], [1325, 2.1], [1345, 2], [1470, 2.1]]), T0, T1, 5);
/** 가운데의 천이 양쪽 가슴에 걸려 살짝 들어간 정도 */
const DIP = curve([[1112, 0], [1130, 1.4], [1150, 5], [1168, 7.6], [1186, 8.4], [1204, 7], [1222, 4], [1240, 1.4], [1256, 0]]);
/** 옆에서 본 앞 윤곽은 가장 나온 자리다. 가운데가 들어간 만큼 양쪽이 그 선에 닿게 단면을 키운다 */
const FULL = (() => {
	const at = (y, f, ax) => MID(y) + (f - MID(y)) * Math.pow(1 - Math.pow(ax / W(y), NF(y)), 1 / NF(y)) - DIP(y) * gauss(ax, 27);
	const rows = [];
	for (let y = T0; y <= T1; y += 2) {
		let k = 0;
		if (DIP(y) > 0) for (let n = 0; n < 6; n++) k += FRONT(y) - Math.max(...Array.from({ length: 36 }, (_, i) => at(y, FRONT(y) + k, i * 2)));
		rows.push([y, FRONT(y) + k]);
	}
	return even(curve(rows), T0, T1, 2);
})();
/** 정면(뒤는 back)에서 본 자리 (x, y)에 놓인 몸통 겉면의 자리 */
export function onTorso(x, y, back = false) {
	const n = (back ? NB : NF)(y);
	const a = Math.asin(Math.pow(Math.min(1, x / W(y)), n / 2));
	return torso.at(back ? Math.PI - a : a, y);
}
/** 어깨 능선(한가운데 옆선)에서 반폭이 x인 자리 */
export function ridge(x, lo = 1200, hi = 1345) {
	return torso.at(Math.PI / 2, root((y) => x - W(y), lo, hi));
}
export const torso = column({ w: W, f: FULL, b: BACK, e: MID, nf: NF, nb: NB, range: [T0, T1] });
/** 앞면에 얹는 높낮이: 가슴 사이, 빗장뼈, 목 아래의 오목한 자리 */
function relief(ax, y) {
	let z = -DIP(y) * gauss(ax, 27);
	if (y > 1270 && y < 1350) {
		const bone = 1303.5 + 13 * smooth(6, 66, ax); // 빗장뼈가 지나는 높이
		z += 1.4 * gauss(y - bone, 5) * smooth(5, 16, ax) * (1 - smooth(46, 70, ax));
		z -= 1.2 * gauss(y - bone - 11, 6) * smooth(14, 30, ax) * (1 - smooth(32, 52, ax));
		z -= 2.2 * gauss(ax, 8) * gauss(y - 1312, 7);
	}
	return z;
}
const trunk = (ax, y, z) => torso.field(ax, y, z > 10 ? z - relief(ax, y) * smooth(10, 34, z) : z);
/** 턱 밑으로 이어지는 목 */
export const neck = (ax, y, z) => trunk(ax, y, z);

// ── 팔 ──────────────────────────────────────────────────
// 팔의 위쪽 끝은 어깨 끈 밑에 있다. 끈과 선의 두께만큼 낮은 곳에서 둥글게 닫는다
export const [A0, A1] = [-57.4, 470];
const along = (rows, spread) => even(curve(rows), A0, A1, spread);
/** 축을 따라 적은 윤곽을 선 굵기만큼 안으로. core는 팔 속의 값, tip은 끝에서 닫히는 값 */
const inked = (rows, core, tip) => [[A0, tip], ...under(rows.map(([t, v]) => [v, t]), core).slice(1).map(([v, t]) => [t, v])];
export const arm = limb(ARM_JOINTS, {
	o: along(inked(ARM_OUT, -20, -22.4), 2.6),
	i: along(inked(ARM_IN, -20, -24.6), 2.6),
	d: along(inked(ARM_DEPTH, 0, 2), 2.6),
	z: along(ARM_Z, 14),
	n: along([[A0, 2], [100, 2.05], [240, 2.1], [330, 2.1], [400, 2.3], [440, 2.4]], 8),
	range: [A0, A1],
});

// ── 다리 ────────────────────────────────────────────────
const [L0, L1] = [84, 907];
const slack = curve([[84, 4], [125, 6], [170, 14], [740, 14], [790, 7], [907, 6]]);
const side = (rows, spread = slack) => even(byHeight(rows), L0, L1, spread);
const [OUT, IN] = [side(LEG_OUT), side(LEG_IN)];
export const leg = column({
	x: (y) => (OUT(y) + IN(y)) / 2,
	w: (y) => (OUT(y) - IN(y)) / 2,
	f: side(LEG_FRONT),
	b: side(LEG_BACK),
	e: even(curve([[84, -10], [120, -14], [170, -18], [300, -24], [360, -22], [430, -8], [490, 6], [560, 12], [700, 18], [820, 8], [913, 6]]), L0, L1, 8),
	nf: even(curve([[84, 2], [110, 2], [160, 2], [300, 1.95], [430, 2.1], [500, 2.3], [560, 2.15], [700, 2.15], [913, 2.1]]), L0, L1, 8),
	nb: even(curve([[84, 2], [150, 1.95], [340, 2.1], [430, 2.2], [490, 2.3], [560, 2.2], [913, 2.15]]), L0, L1, 8),
	range: [L0, L1],
});

/** 팔과 몸통을 둥글게 잇는 폭. 겨드랑이 밑은 좁아서, 팔과 옆구리 사이가 막히지 않는다 */
const HOLD = curve([[1205, 4], [1232, 7], [1262, 13], [1296, 14], [1316, 8], [1326, 5]]);
/** 머리를 뺀 몸 전체의 거리 */
export function body(x, y, z) {
	const ax = Math.abs(x);
	let f = y > CROTCH - 60 ? trunk(ax, y, z) : 1e3;
	// 가랑이 가운데에서 두 다리가 둥글게 만난다
	if (y < 930) f = join(f, leg.field(Math.hypot(ax, 4 * smooth(735, 790, y)), y, z), lerp(lerp(12, 34, smooth(798, 850, y)), 9, smooth(50, 130, ax)));
	if (ax > 60 && y > 700) f = join(f, arm.field(ax, y, z), HOLD(y));
	return f;
}
