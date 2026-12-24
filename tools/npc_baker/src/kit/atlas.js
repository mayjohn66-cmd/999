// 텍스처 한 장을 부위별 칸으로 나눈 지도를 만드는 공용 도구.
/**
 * @param SIZE 텍스처 한 변(px), RECT 칸 이름 → [x, y, 너비, 높이]. pal은 단색 칸들이 놓이는 자리
 * @param SWATCH 단색 이름 → 색. 이름이 ink로 시작하면 외곽선 색이다
 * @param PAD 칸 둘레 여백(px). 가장자리 색을 여기까지 늘려 두어, 멀리서 텍스처가 줄어들 때 옆 칸 색이 섞이지 않게 한다
 */
export function makeAtlas({ SIZE = 2048, RECT, SWATCH, PAD = 8 }) {
	/** 칸 안의 0~1 좌표(v는 위에서 아래로) → 텍스처 UV. */
	function uv(name, u, v) {
		const [x, y, w, h] = RECT[name];
		const c = (t) => Math.min(1, Math.max(0, t)); // 옆 칸으로 새지 않게
		return [(x + PAD + c(u) * (w - PAD * 2)) / SIZE, (y + PAD + c(v) * (h - PAD * 2)) / SIZE];
	}

	/** 칸 안의 0~1 좌표 → 캔버스 픽셀. */
	function px(name, u, v) {
		const [x, y, w, h] = RECT[name];
		return [x + PAD + u * (w - PAD * 2), y + PAD + v * (h - PAD * 2)];
	}

	const KEYS = Object.keys(SWATCH);
	/** 파트의 외곽선 색 → 팔레트 칸. 이 표에 있는 색만 쓴다. */
	const INK = Object.fromEntries(KEYS.filter((k) => k.startsWith('ink')).map((k) => [k[3].toLowerCase() + k.slice(4), SWATCH[k]]));

	/** 단색 칸의 왼쪽 위 픽셀. 한 칸 32×32 */
	function swatchCell(name) {
		const i = KEYS.indexOf(name);
		if (i < 0) throw new Error('없는 색: ' + name);
		const [x, y] = RECT.pal;
		return [x + (i % 4) * 32, y + Math.floor(i / 4) * 32];
	}

	function swatch(name) {
		const [x, y] = swatchCell(name);
		return [(x + 16) / SIZE, (y + 16) / SIZE];
	}

	const inkSwatch = (color) => swatch(KEYS.find((k) => k.startsWith('ink') && SWATCH[k] === color) || 'inkDark');

	return { SIZE, RECT, PAD, SWATCH, INK, uv, px, swatchCell, swatch, inkSwatch };
}
