// 텍스처 한 장(2048²)을 부위별 칸으로 나눈 지도. 좌표는 왼쪽 위 기준 픽셀.
import { makeAtlas } from '../../npc_baker/src/kit/atlas.js';

export const SIZE = 2048;

export const RECT = {
	face: [0, 0, 1024, 1024],
	ear: [1024, 0, 128, 256],
	pal: [1024, 256, 128, 256],
	neck: [1152, 0, 896, 512],
	arm: [1024, 512, 512, 1024],
	leg: [1536, 512, 512, 1024],
	tank: [0, 1024, 1024, 1024],
	shorts: [1024, 1536, 1024, 512],
};

// 단색 칸(팔레트). 한 칸 32×32
export const SWATCH = {
	skin: '#fee3d0',
	skinShade: '#dcae9c',
	lash: '#26120b',
	line: '#3a211b',
	tank: '#dcdcdc',
	tankShade: '#b4b4b6',
	tankIn: '#8f8f93',
	shorts: '#58595b',
	shortsShade: '#424247',
	shortsIn: '#2c2c30',
	nail: '#fbd6c6',
	// 외곽선 색
	inkSkin: '#1d100e',
	inkCloth: '#1a1416',
	inkDark: '#150a08',
};

export const { PAD, INK, uv, px, swatchCell, swatch, inkSwatch } = makeAtlas({ SIZE, RECT, SWATCH });
