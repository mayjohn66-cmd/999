// 빛에 따라 지는 그늘의 치우침. 0이면 빛대로이고, +면 빛을 비스듬히 받는 면까지 그늘이 된다.
// 시트의 앞모습에서는 몸통 옆이, 옆모습에서는 팔다리의 뒤쪽이 둥근 기둥보다 일찍 그늘에 든다. 각은 도(0이 앞, +가 바깥쪽).
import { curve, lerp, smooth } from '../../../npc_baker/src/util.js';
import { arm, leg, torso } from './trunk.js';

export const deg = (a) => (a * 180) / Math.PI;

/** 파트의 정점마다 치우침을 매긴다. of(자리 mm, 법선)에서 x는 늘 +쪽으로 접어서 넘긴다 */
export function leanBy(part, of) {
	part.S = part.P.map(([x, y, z]) => of([Math.abs(x) * 1000, y * 1000, z * 1000]));
	return part;
}

/** 뒤통수와 목덜미: 옆모습에서 뒤통수 아래에 초승달로 지는 그늘에 맞춘 치우침. 높이마다의 값에 귀 뒤로 갈수록 더한다 */
const NAPE = curve([[1300, 0.02], [1350, 0.05], [1390, 0.08], [1420, 0.1], [1440, 0.115], [1455, 0.145], [1466, 0.165], [1620, 0.165]]);
/** front는 얼굴 쪽의 값 */
export const napeLean = ([, y, z], front) => lerp(front, NAPE(y) + 0.06 * smooth(-60, -36, z) * smooth(1440, 1460, y), smooth(8, -6, z));
/** 목. 턱 밑은 그려 둔 그늘이 맡으므로 빛 그늘이 겹쳐 더 어두워지지 않게 밝게 둔다 */
export const throatLean = (p) => napeLean(p, -0.2 * smooth(1345, 1385, p[1]));

export function tankLean(p) {
	const a = Math.abs(deg(torso.angle(p)));
	return 0.19 * smooth(22, 52, a) * smooth(140, 110, a) * smooth(1176, 1128, p[1]) + 0.14 * smooth(104, 132, a);
}
/** 옆모습에서 다리 뒤의 그늘이 시작되는 각에 맞춘 치우침 */
const CALF = curve([[80, 0.3], [110, 0.27], [130, 0.24], [210, 0.21], [330, 0.18], [390, 0.19], [450, 0.21], [510, 0.27], [550, 0.24], [670, 0.2], [800, 0.17]]);
export function legLean([x, y, z]) {
	const a = Math.abs(deg(leg.angle([x, Math.max(y, 100), z])));
	return CALF(y) * smooth(86, 124, a) * lerp(smooth(8, 40, y), 1, smooth(-20, -36, z)); // 뒤꿈치는 바닥까지 이어서 둥글게 진다
}
/** 뒤쪽 가랑이 둘레: 높이 → 치우침. 아래를 보는 면이 앞에서 비추는 빛에는 얼룩지지 않고, 등지고 섰을 때 혼자 밝아지지도 않는 값이다 */
const SEAT = curve([[745, 0.1], [752, -0.03], [760, -0.05], [776, -0.06], [784, -0.09], [792, -0.15], [800, -0.2], [808, -0.23], [816, -0.2], [824, -0.14], [832, -0.07], [840, -0.01], [848, 0.05], [860, 0.14], [868, 0.17]]);
export function shortsLean([x, y, z]) {
	const a = Math.abs(deg(torso.angle([x, Math.max(y, 850), z])));
	const round = 0.09 * smooth(30, 60, a) + 0.08 * smooth(96, 132, a);
	// 앞쪽 가랑이 둘레의 그늘은 그려 두었으므로 빛 그늘이 얼룩지지 않게 밝게 둔다
	const front = lerp(round, -0.4, smooth(74, 40, x) * smooth(752, 782, y) * smooth(868, 836, y));
	return lerp(lerp(round, SEAT(y), smooth(92, 52, x) * smooth(743, 752, y)), front, smooth(-6, 22, z));
}
export function armLean(p) {
	const [t, a] = [arm.along(p), Math.abs(deg(arm.angle(p)))];
	return 0.17 * smooth(92, 134, a) * smooth(20, 70, t) * smooth(420, 380, t);
}
