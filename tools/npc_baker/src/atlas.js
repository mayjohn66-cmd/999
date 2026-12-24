// 텍스처 한 장(2048²)을 부위별 칸으로 나눈 지도. 좌표는 왼쪽 위 기준 픽셀.
export const SIZE = 2048;

export const RECT = {
	face: [0, 0, 1024, 1024],
	hair: [1024, 0, 512, 1024],
	neck: [1536, 0, 512, 384],
	arm: [1536, 384, 256, 640],
	leg: [1792, 384, 256, 640],
	torso: [0, 1024, 512, 512],
	sleeve: [0, 1536, 512, 512],
	apron: [512, 1024, 640, 640],
	bib: [1152, 1024, 512, 512],
	skirt: [1664, 1024, 384, 512],
	pocket: [1152, 1536, 256, 256],
	sockA: [1408, 1536, 256, 256],
	sockB: [1664, 1536, 256, 256],
	shoe: [512, 1664, 640, 384],
	cloth: [1152, 1792, 256, 256],
	knit: [1408, 1792, 256, 256],
	props: [1664, 1792, 256, 256],
	pal: [1920, 1536, 128, 256],
	strap: [1920, 1792, 128, 256],
};

const PAD = 3;

/** 칸 안의 0~1 좌표(v는 위에서 아래로) → 텍스처 UV. */
export function uv(name, u, v) {
	const [x, y, w, h] = RECT[name];
	const c = (t) => Math.min(1, Math.max(0, t)); // 옆 칸으로 새지 않게
	return [(x + PAD + c(u) * (w - PAD * 2)) / SIZE, (y + PAD + c(v) * (h - PAD * 2)) / SIZE];
}

/** 칸 안의 0~1 좌표 → 캔버스 픽셀. */
export function px(name, u, v) {
	const [x, y, w, h] = RECT[name];
	return [x + PAD + u * (w - PAD * 2), y + PAD + v * (h - PAD * 2)];
}

// 단색 칸(팔레트). 한 칸 32×32
export const SWATCH = {
	skin: '#ffe9d8',
	skinShade: '#dfaa9a',
	lash: '#2b1714',
	line: '#3a211b',
	hair: '#f3e9de',
	hairIn: '#c3b0a4',
	hairDeep: '#a8948a',
	sweater: '#745849',
	sweaterIn: '#472d28',
	apron: '#f5eada',
	apronIn: '#d9c8b5',
	linenEdge: '#6f584a',
	skirt: '#644b3f',
	skirtIn: '#35231f',
	skirtFold: '#523c32',
	shorts: '#33241f',
	shoeIn: '#3a241d',
	sole: '#48322a',
	metal: '#b9b2ae',
	metalDark: '#6d6562',
	paper: '#fffdf8',
	crust: '#e6a45a',
	pen: '#7b6a60', // metal 바로 아래 칸 — 펜촉과 몸통이 깨끗하게 갈린다
	tie: '#4a4340',
};
const KEYS = Object.keys(SWATCH);

export function swatchCell(name) {
	const i = KEYS.indexOf(name);
	if (i < 0) throw new Error('없는 색: ' + name);
	const [x, y] = RECT.pal;
	return [x + (i % 4) * 32, y + Math.floor(i / 4) * 32];
}

export function swatch(name) {
	const [x, y] = swatchCell(name);
	return [(x + 16) / SIZE, (y + 16) / SIZE];
}
