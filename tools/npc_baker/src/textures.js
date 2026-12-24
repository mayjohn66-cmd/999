// 색 텍스처와 노멀맵(각 2048²)을 캔버스에 직접 그린다.
import * as atlas from './atlas.js';
import { blank, bleed, clipCells, fillSwatches } from './kit/canvas.js';
import { paintEar } from './kit/paint_ear.js';
import { paintFace } from './paint_face.js';
import { paintHair } from './paint_hair.js';
import { paintLongHair } from './paint_hair_long.js';
import { paintApron, paintSkirt, paintSocks, paintSweater } from './paint_cloth.js';
import { paintProps, paintShoes } from './paint_props.js';
import { paintSkin } from './paint_skin.js';
import { reliefToNormal } from './project.js';

export { toTexture } from './kit/canvas.js';
const { RECT, SIZE, SWATCH } = atlas;

/**
 * @param P 이름 → 파트. 투영 채색에 실제 메쉬가 필요하다.
 * @param long 긴 머리인가. 머리결과 얼굴에 드리운 그늘이 달라진다
 * @returns {{ color: HTMLCanvasElement, normal: HTMLCanvasElement, restyle: (long: boolean) => void }} restyle은 머리 모양이 바뀔 때 그 두 칸만 다시 그린다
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
	cell(['neck', 'arm', 'leg'], () => paintSkin(at, P));
	cell(['torso', 'sleeve', 'knit'], () => paintSweater(at, P));
	cell('skirt', () => paintSkirt(at));
	cell(['apron', 'bib', 'pocket', 'cloth'], () => paintApron(at, P));
	cell(['sockA', 'sockB'], () => paintSocks(at, P));
	cell(['shoe', 'strap'], () => paintShoes(at, P));
	cell('props', () => paintProps(at, P));
	bleed(atlas, at.color);
	bleed(atlas, at.relief);
	return { restyle, color: at.color.canvas, normal: reliefToNormal(at.relief, { face: 0, hair: 0.5, neck: 0.5, arm: 0.5, leg: 0.5, pal: 0 }) };
}
