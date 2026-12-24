// 색 텍스처와 노멀맵(각 2048²)을 캔버스에 직접 그린다.
import { blank, bleed, clipCells, fillSwatches } from '../../npc_baker/src/kit/canvas.js';
import { blankShade, burnShade, withShade } from '../../npc_baker/src/kit/cast.js';
import { makeProjector } from '../../npc_baker/src/kit/project.js';
import * as atlas from './atlas.js';
import { BODY, paintJaw } from './paint_body.js';
import { paintEar } from './paint_ear.js';
import { paintFace } from './paint_face.js';
import { paintShade } from './paint_shade.js';
import { CLOTH_SHADE, SKIN_SHADE } from './shades.js';

const { SIZE, SWATCH } = atlas;
const { reliefToNormal } = makeProjector(atlas);

/**
 * @param P 이름 → 파트. 투영 채색에 실제 메쉬가 필요하다.
 * @returns {{ color, burnt, normal }} 캔버스 셋. color는 알파에 그늘을 담은 그림(툰 셰이더용), burnt는 그늘을 색에 곱해 둔 그림(그 밖의 재질용)
 */
export function paintAtlas(P) {
	const at = { color: blank(SIZE, SWATCH.skin), relief: blank(SIZE, '#808080') };
	fillSwatches(atlas, at.color);
	const cell = (names, fn) => clipCells(atlas, at, names, fn);
	cell('face', () => paintFace(at.color));
	cell('ear', () => paintEar(at.color));
	for (const name in BODY) cell(name, () => BODY[name](at, P));
	paintJaw(at, P);
	bleed(atlas, at.color);
	bleed(atlas, at.relief);
	const board = blankShade(SIZE);
	paintShade(board, P);
	const burnt = burnShade(atlas, at.color, board, { neck: SKIN_SHADE, arm: SKIN_SHADE, leg: SKIN_SHADE, ...CLOTH_SHADE });
	return { burnt, color: withShade(at.color, board), normal: reliefToNormal(at.relief, { face: 0, ear: 0, pal: 0, neck: 0.5, arm: 0.5, leg: 0.5, tank: 0.6, shorts: 0.6 }) };
}
