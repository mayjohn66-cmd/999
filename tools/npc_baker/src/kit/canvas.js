// 텍스처를 그릴 캔버스를 다루는 공용 도구.
import * as THREE from 'three';

/** 한 가지 색으로 채운 정사각 캔버스의 그리기 도구 */
export const blank = (SIZE, fill) => {
	const cv = document.createElement('canvas');
	cv.width = cv.height = SIZE;
	const ctx = cv.getContext('2d', { willReadFrequently: true });
	ctx.fillStyle = fill;
	ctx.fillRect(0, 0, SIZE, SIZE);
	return ctx;
};

/** 칸마다 가장자리 한 줄을 여백까지 늘린다. 첫 인자는 아틀라스 */
export function bleed({ RECT, PAD }, ctx, cells = Object.keys(RECT).filter((k) => k !== 'pal')) {
	// 캔버스를 제 위에 겹쳐 그리면(drawImage) 그때마다 2048²이 통째로 복사되므로, 한 줄만 읽어서 옮긴다
	const read = (...box) => new Uint32Array(ctx.getImageData(...box).data.buffer);
	const put = (x, y, w, h, pick) => {
		const out = ctx.createImageData(w, h);
		const to = new Uint32Array(out.data.buffer);
		for (let j = 0, i = 0; j < h; j++) for (let q = 0; q < w; q++) to[i++] = pick(q, j);
		ctx.putImageData(out, x, y);
	};
	for (const k of cells) {
		const [x, y, w, h] = RECT[k];
		for (const [from, to] of [[x + PAD, x], [x + w - PAD - 1, x + w - PAD]]) {
			const line = read(from, y, 1, h);
			put(to, y, PAD, h, (_, j) => line[j]);
		}
		for (const [from, to] of [[y + PAD, y], [y + h - PAD - 1, y + h - PAD]]) {
			const line = read(x, from, w, 1);
			put(x, to, w, PAD, (q) => line[q]);
		}
	}
}

/** 단색 칸들을 칠한다 */
export function fillSwatches({ SWATCH, swatchCell }, ctx) {
	for (const k in SWATCH) {
		const [x, y] = swatchCell(k);
		ctx.fillStyle = SWATCH[k];
		ctx.fillRect(x, y, 32, 32);
	}
}

/** 칸 밖으로 번지지 않게 가두고 그린다. at = { color, relief } */
export function clipCells({ RECT }, at, names, fn) {
	for (const c of [at.color, at.relief]) {
		c.save();
		c.beginPath();
		for (const n of [].concat(names)) c.rect(...RECT[n]);
		c.clip();
	}
	fn();
	for (const c of [at.color, at.relief]) c.restore();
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
