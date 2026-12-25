// 색 텍스처와 노멀맵(각 2048²)을 캔버스에 직접 그린다.
import * as atlas from './atlas.js';
import { blank, bleed, clipCells, fillSwatches } from './kit/canvas.js';
import { blankShade, burnShade, withShade } from './kit/cast.js';
import { paintEar } from './kit/paint_ear.js';
import { paintFace } from './paint_face.js';
import { paintHair } from './paint_hair.js';
import { paintLongHair } from './paint_hair_long.js';
import { paintApron, paintSkirt, paintSocks } from './paint_cloth.js';
import { paintProps, paintShoes } from './paint_props.js';
import { paintShade, TINTS } from './paint_shade.js';
import { paintSkin } from './paint_skin.js';
import { paintSweater } from './paint_sweater.js';
import { reliefToNormal } from './project.js';

export { toTexture } from './kit/canvas.js';
const { RECT, SIZE, SWATCH } = atlas;

/**
 * @param P 이름 → 파트. 투영 채색에 실제 메쉬가 필요하다.
 * @param long 긴 머리인가. 머리결과 얼굴에 드리운 그늘이 달라진다
 * @returns {{ color, burnt, normal, restyle: (long: boolean) => void }} 캔버스 셋과 함수 하나. color는 알파에 그늘을 담은 그림(툰 셰이더용), burnt는 그늘을 색에 곱해 둔 그림(그 밖의 재질용),
 *   restyle은 머리 모양이 바뀔 때 얼굴과 머리 칸만 다시 그린다
 */
export function paintAtlas(P, long = true) {
	const at = { color: blank(SIZE, SWATCH.skin), relief: blank(SIZE, '#808080') };
	fillSwatches(atlas, at.color);
	const cell = (names, fn) => clipCells(atlas, at, names, fn);
	const restyle = (isLong) => {
		cell('face', () => paintFace(at.color, isLong));
		cell('ear', () => paintEar(atlas, at.color)); // 얼굴 칸 안에 있어서 얼굴을 다시 칠하면 함께 지워진다
		cell('hair', () => (isLong ? paintLongHair : paintHair)(at.color, RECT.hair));
		bleed(atlas, at.color, ['face', 'ear', 'hair']);
	};
	restyle(long);
	cell(['neck', 'arm', 'hand', 'leg'], () => paintSkin(at, P));
	cell(['torso', 'sleeve', 'knit'], () => paintSweater(at, P));
	cell('skirt', () => paintSkirt(at));
	cell(['apron', 'bib', 'pocket', 'cloth'], () => paintApron(at, P));
	cell(['sockA', 'sockB'], () => paintSocks(at));
	cell(['shoe', 'strap'], () => paintShoes(at, P));
	cell('props', () => paintProps(at));
	bleed(atlas, at.color);
	bleed(atlas, at.relief);
	const board = blankShade(SIZE);
	paintShade(board, P);
	const burnt = burnShade(atlas, at.color, board, TINTS);
	/** 얼굴과 머리에는 그려 둔 그늘이 없으므로 다시 그린 칸을 그대로 옮긴다 */
	const wear = (isLong) => {
		restyle(isLong);
		for (const k of ['face', 'hair']) {
			const [x, y, w, h] = RECT[k];
			burnt.getContext('2d').drawImage(at.color.canvas, x, y, w, h, x, y, w, h);
		}
	};
	return { restyle: wear, color: withShade(at.color, board), burnt, normal: reliefToNormal(at.relief, { face: 0, hair: 0.5, neck: 0.5, arm: 0.5, hand: 0.5, leg: 0.5, pal: 0 }) };
}
