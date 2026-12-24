// 머리에 붙는 것들을 모은다. 살갗은 skull.js, 입체는 face.js, 귀는 ear.js.
// 눈을 만드는 방법은 kit/head.js, 여기에는 사장님 눈에 맞춘 값만 있다.
import * as atlas from '../atlas.js';
import { makeEyes } from '../kit/head.js';
import { wHead } from '../rig.js';
import { curve } from '../util.js';
import { ear } from './ear.js';
import * as face from './face.js';
import { faceNormal, faceXY, skull } from './skull.js';

export { EYE } from './face.js';
export { faceSide, faceXY, SKIN_INK, SKIN_SHADE } from './skull.js';

const eyes = makeEyes(atlas, face, { faceNormal, faceXY }, {
	yield: curve([[1428.5, 0.15], [1431, 0.32], [1433, 0.39], [1436, 0.47], [1439, 0.59], [1440, 0.69], [1442, 0.85], [1445, 1.08]]),
	ledge: { top: 1439, paint: [30, 1434, 27] },
	rim: { cut: [38, 46], dark: [3, 52], flesh: [45, 1449.5] },
	bend: 71,
	lid: { x: [23.4, 72.6], near: [0.3, 0.8, 1.3, 1.8], fold: [[-0.4, 0.14], [0.6, 0.9], [2.6, 0.5], [5.4, 0.1]] },
	lash: { x: [28.4, 82], shut: [25.4, 82], bell: [22, 82.4], corner: [60, 67] },
});

export function buildHead() {
	const parts = [skull()];
	const e = ear();
	parts.push(e, e.mirror(), ...eyes());
	parts.forEach((p) => p.weigh(wHead));
	return parts;
}
