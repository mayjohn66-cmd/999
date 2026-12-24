// 머리에 붙는 것들을 모은다. 살갗은 skull.js, 입체는 face.js, 귀는 ear.js.
// 눈을 만드는 방법은 kit/head.js, 여기에는 이 눈에 맞춘 값만 있다.
import { makeEyes } from '../../../npc_baker/src/kit/head.js';
import { SKIN_SHADE as BAKER_SHADE } from '../../../npc_baker/src/kit/skull.js';
import { unsliver } from '../../../npc_baker/src/kit/weave.js';
import { curve } from '../../../npc_baker/src/util.js';
import * as atlas from '../atlas.js';
import { wHead } from '../rig.js';
import { SKIN_SHADE } from '../shades.js';
import { ear } from './ear.js';
import * as face from './face.js';
import { faceNormal, faceXY, skull } from './skull.js';

const eyes = makeEyes(atlas, face, { faceNormal, faceXY }, {
	yield: curve([[1468.6, 0.15], [1471, 0.32], [1473.4, 0.42], [1476.5, 0.52], [1480, 0.64], [1484, 0.8], [1488, 1.0], [1490, 1.08]]),
	ledge: { top: 1480, paint: [29.4, 1474.4, 27] },
	rim: { cut: [38, 46], dark: [2, 47], flesh: [45, 1504] },
	bend: 70,
	lid: { x: [22.8, 73.6], near: [0.3, 0.7, 1.1, 1.5], fold: [[-0.4, 0.12], [0.6, 0.7], [2.6, 0.4], [5.4, 0.08]] },
	lash: { x: [23, 73], shut: [23, 73], bell: [20.6, 73.6], corner: [56, 63] },
});

export function buildHead() {
	const parts = [unsliver(skull())];
	const e = ear();
	parts.push(e, e.mirror(), ...eyes());
	for (const p of parts) {
		p.weigh(wHead);
		if (p.shade === BAKER_SHADE) p.shade = SKIN_SHADE; // 얼굴과 귀의 그늘을 몸과 같은 색으로
	}
	return parts;
}
