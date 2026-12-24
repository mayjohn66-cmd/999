// 투영 채색(kit/project.js)을 사장님 아틀라스에 묶는다.
import { RECT, SIZE } from './atlas.js';
import { makeProjector } from './kit/project.js';

export { cellPen } from './kit/project.js';
export const { stage, reliefToNormal } = makeProjector({ RECT, SIZE });
