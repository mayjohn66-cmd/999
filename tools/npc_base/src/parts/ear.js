// 소체의 귀. 모양은 kit/ear.js, 여기에는 놓이는 자리와 벌어진 정도만 있다. 시트의 앞 · 옆 그림이 위아래로 어긋난 만큼은 그 사이로 맞췄다.
import { makeEar } from '../../../npc_baker/src/kit/ear.js';
import * as atlas from '../atlas.js';
import * as face from './face.js';

/** 귀 한가운데의 자리(mm)와 배율. 그림(paint_ear.js)도 이 값으로 시트의 자리를 옮긴다 */
export const [AT, BIG] = [[78.4, 1466, -7], 1.17];
export const ear = makeEar(atlas, face, {
	at: AT,
	size: BIG,
	open: 1.03,
	front: 0.3,
	lean: 0.15,
	lie: 0.6,
	fine: [1, 3, 3, 2],
	bare: true,
	facing: (p) => [1, 0.08, 0.03 + p[2] * 4],
});
