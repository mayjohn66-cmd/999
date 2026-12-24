// 색 텍스처와 노멀맵(각 2048²)을 캔버스에 직접 그린다.
import * as THREE from 'three';
import { PAD, RECT, SIZE, SWATCH, swatchCell } from './atlas.js';
import { paintEar } from './paint_ear.js';
import { paintFace } from './paint_face.js';
import { paintHair } from './paint_hair.js';
import { paintLongHair } from './paint_hair_long.js';
import { paintApron, paintSkirt, paintSocks, paintSweater } from './paint_cloth.js';
import { paintProps, paintShoes } from './paint_props.js';
import { paintSkin } from './paint_skin.js';
import { reliefToNormal } from './project.js';

const blank = (fill) => {
	const cv = document.createElement('canvas');
	cv.width = cv.height = SIZE;
	const ctx = cv.getContext('2d', { willReadFrequently: true });
	ctx.fillStyle = fill;
	ctx.fillRect(0, 0, SIZE, SIZE);
	return ctx;
};

/** 칸마다 가장자리 한 줄을 여백까지 늘린다. */
function bleed(ctx, cells = Object.keys(RECT).filter((k) => k !== 'pal')) {
	const cv = ctx.canvas;
	ctx.imageSmoothingEnabled = false;
	for (const k of cells) {
		const [x, y, w, h] = RECT[k];
		for (const [from, to] of [[x + PAD, x], [x + w - PAD - 1, x + w - PAD]]) ctx.drawImage(cv, from, y, 1, h, to, y, PAD, h);
		for (const [from, to] of [[y + PAD, y], [y + h - PAD - 1, y + h - PAD]]) ctx.drawImage(cv, x, from, w, 1, x, to, w, PAD);
	}
}

/**
 * @param P 이름 → 파트. 투영 채색에 실제 메쉬가 필요하다.
 * @param long 긴 머리인가. 머리결과 얼굴에 드리운 그늘이 달라진다
 * @returns {{ color: HTMLCanvasElement, normal: HTMLCanvasElement, restyle: (long: boolean) => void }} restyle은 머리 모양이 바뀔 때 그 두 칸만 다시 그린다
 */
export function paintAtlas(P, long = true) {
	const at = { color: blank(SWATCH.skin), relief: blank('#808080') };
	for (const k in SWATCH) {
		const [x, y] = swatchCell(k);
		at.color.fillStyle = SWATCH[k];
		at.color.fillRect(x, y, 32, 32);
	}
	// 칸 밖으로 번지지 않게 가두고 그린다
	const cell = (names, fn) => {
		for (const c of [at.color, at.relief]) {
			c.save();
			c.beginPath();
			for (const n of [].concat(names)) c.rect(...RECT[n]);
			c.clip();
		}
		fn();
		for (const c of [at.color, at.relief]) c.restore();
	};
	const restyle = (isLong) => {
		cell('face', () => paintFace(at.color, isLong));
		cell('hair', () => (isLong ? paintLongHair : paintHair)(at.color, RECT.hair));
		bleed(at.color, ['face', 'hair']);
	};
	restyle(long);
	cell('ear', () => paintEar(at.color, RECT.ear));
	cell(['neck', 'arm', 'leg'], () => paintSkin(at, P));
	cell(['torso', 'sleeve', 'knit'], () => paintSweater(at, P));
	cell('skirt', () => paintSkirt(at));
	cell(['apron', 'bib', 'pocket', 'cloth'], () => paintApron(at, P));
	cell(['sockA', 'sockB'], () => paintSocks(at, P));
	cell(['shoe', 'strap'], () => paintShoes(at, P));
	cell('props', () => paintProps(at, P));
	bleed(at.color);
	bleed(at.relief);
	return { restyle, color: at.color.canvas, normal: reliefToNormal(at.relief, { face: 0, hair: 0.5, neck: 0.5, arm: 0.5, leg: 0.5, pal: 0 }) };
}

export function toTexture(canvas, srgb = true) {
	const t = new THREE.CanvasTexture(canvas);
	t.flipY = false;
	t.colorSpace = srgb ? THREE.SRGBColorSpace : THREE.NoColorSpace;
	t.anisotropy = 8;
	t.generateMipmaps = true;
	t.minFilter = THREE.LinearMipmapLinearFilter;
	return t;
}
