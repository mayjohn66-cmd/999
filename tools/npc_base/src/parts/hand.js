// 왼손. 손바닥이 앞을 보고 엄지가 바깥쪽에 있다(시트의 정면 그림). 길이는 mm.
// 손의 치수와 짜는 방법은 kit/hand.js에 있다. 앞뒤 두께는 시트에 없어서 손 너비에 맞춰 정했다.
import { FLAT, handChart, makeHand, RING } from '../../../npc_baker/src/kit/hand.js';
import { curve, dot, mad, sub, TAU } from '../../../npc_baker/src/util.js';
import { uv } from '../atlas.js';
import { arm } from './trunk.js';

export { webLine as handLine } from '../../../npc_baker/src/kit/hand.js';

const WRIST = [313.9, 876.9, 0]; // 손목 가운데
const U = [0.352, -0.936, 0]; // 시트에서 가운뎃손가락이 뻗은 방향
const V = [0.936, 0.352, 0];
/** 손 한가운데의 앞뒤 자리. 손가락 쪽은 살짝 앞으로 굽는다 */
const DEEP = curve([[-20, 5], [10, 7], [40, 9], [84, 9.5], [150, 10]]);
const world = ([u, v, w]) => mad(mad(mad(WRIST, U, u), V, v), [0, 0, 1], DEEP(u) + w);
/** 몸 좌표 → 손 좌표(w는 앞이 +) */
export const handOf = (p) => {
	const d = sub(p, WRIST);
	const u = dot(d, U);
	return [u, dot(d, V), p[2] - DEEP(u)];
};
/** 팔의 관이 손으로 넘어가는 자리(팔을 따라 잰 거리) */
export const CUFF = 415;

/** 손목은 팔의 관이 끝난 자리를 그대로 이어받는다. 팔의 세로줄은 바깥 → 앞 → 안 → 뒤로 돈다 */
export const buildHand = (cols) => makeHand({ ...FLAT, wrist: RING.map((a) => handOf(arm.at(TAU / 4 - a, CUFF))) }, world, { from: arm.at(TAU / 4, CUFF), toward: [0, 0, 1], cols });

/** 팔 칸에서 손의 그림이 놓이는 자리 */
export const handSpot = (q, palm) => {
	const [x, y] = handChart(q, palm);
	return [x, 0.53 + 0.46 * y];
};
export const handUV = (q, palm) => uv('arm', ...handSpot(q, palm));
