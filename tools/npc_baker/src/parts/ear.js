// 사장님의 귀. 모양은 kit/ear.js, 여기에는 놓이는 자리만 있다.
import * as atlas from '../atlas.js';
import { makeEar } from '../kit/ear.js';
import * as face from './face.js';

export { EAR, earUV } from '../kit/ear.js';
export const ear = makeEar(atlas, face, { at: [75.5, 1431.5, -42], size: 1.19, open: 0.36, facing: (p) => [1, 0.08, 0.16 + p[2] * 4] });
