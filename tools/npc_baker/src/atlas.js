// 텍스처 한 장(2048²)을 부위별 칸으로 나눈 지도. 좌표는 왼쪽 위 기준 픽셀.
import { makeAtlas } from './kit/atlas.js';

export const SIZE = 2048;

export const RECT = {
	face: [0, 0, 1024, 1024],
	ear: [884, 752, 132, 264], // 얼굴 칸에서 턱선 밖이라 아무 면도 쓰지 않는 모서리
	hair: [1024, 0, 512, 1024],
	neck: [1536, 0, 512, 320],
	hand: [1536, 320, 512, 384],
	arm: [1536, 704, 192, 320],
	leg: [1728, 704, 320, 320],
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

// 단색 칸(팔레트). 한 칸 32×32
export const SWATCH = {
	skin: '#fee3d0',
	skinShade: '#d99e95',
	lash: '#0d0605',
	line: '#3a211b',
	hair: '#f6eadf',
	hairIn: '#bfa6a3',
	hairDeep: '#a38886',
	sweater: '#745849',
	sweaterIn: '#472d28',
	apron: '#f5eada',
	apronIn: '#d9c8b5',
	linenEdge: '#6f584a',
	skirt: '#5d4639',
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
	// 외곽선 색. 어두운 칸끼리 모아 둔다
	inkHair: '#171010',
	inkSkin: '#1d100e',
	inkLinen: '#2b1d18',
	inkProp: '#261b18',
	inkCrust: '#3b1d0d',
	inkDark: '#150a08',
	sweaterShade: '#55392f', // 스웨터 색에 그 파트의 그늘색을 곱한 값. 늘 그늘인 면에 쓴다
	skinDeep: '#1b0e0c', // 턱 바로 밑, 목에 드리운 가장 짙은 그늘
};

export const { PAD, INK, uv, px, swatchCell, swatch, inkSwatch } = makeAtlas({ SIZE, RECT, SWATCH });
