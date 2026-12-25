// 손의 그림: 손끝의 홍조, 손금, 손톱, 손가락뼈 마디. 어느 인물이든 편 손(kit/hand.js의 FLAT) 위에 그린다. 길이는 mm.
import { TAU } from '../util.js';
import { cellPen } from './project.js';

/** 시트의 정면 자리 → 손 좌표(u 손끝 쪽, v 엄지 쪽) */
const inHand = ([x, y]) => [(x - 313.9) * 0.352 - (y - 876.9) * 0.936, (x - 313.9) * 0.936 + (y - 876.9) * 0.352];
/** 손가락마다 끝, 뿌리 쪽의 한 점, 손톱의 옆 반폭, 옆으로 옮긴 거리 */
const TIPS = [[[140.4, 28.6], [127, 27.5], 3.2], [[147, 1.2], [130, 3.8], 3.3], [[140.6, -8.9], [126, -8.3], 3.1], [[117, -31.6], [101, -26.5], 2.6], [[82, 54.2], [63.4, 41.6], 3.4, -1.2]];

/**
 * @param spot ([u, v], 손바닥인가) → 캔버스 자리(px)
 * @param nail 손톱의 색, bones 손가락뼈 마디를 그리는가
 */
export function paintHand(at, spot, nail, bones = true) {
	const [palm, back] = [true, false].map((side) => cellPen(at, (u, v) => spot([u, v], side)));
	// 손끝으로 갈수록 발그레하다
	for (const pen of [palm, back]) for (const [tip] of TIPS) for (const [d, a] of [[4, 0.3], [14, 0.16]]) blush(pen, [tip[0] - d, tip[1]], 11, a);
	// 엄지 밑의 둥근 손금과, 손바닥을 가로지르는 두 줄
	const draw = (pts, w, color, o) => palm.line(pts.map(inHand), w, color, o);
	draw([[320.7, 860.4], [324.4, 853.4], [330, 847.6], [338, 842.6], [348, 839.4], [360.4, 837.6]], 4.2, '#7a5042', { ends: [0.06, 0.35], peak: 0.62, d: -0.3 });
	draw([[320.4, 820.4], [330, 820], [340, 821.6], [350.4, 824.4]], 3, '#a98472', { ends: [0.1, 0.1], d: -0.25 });
	draw([[319, 801.6], [332, 800], [346, 802], [361, 807.6]], 2.2, '#d2a995', { ends: [0.1, 0.1] });
	// 손등: 손톱과 손가락뼈 마디
	for (const [tip, from, w, shift = 0] of TIPS) {
		const d = [tip[0] - from[0], tip[1] - from[1]];
		const l = Math.hypot(...d);
		const [e, s] = [[d[0] / l, d[1] / l], [-d[1] / l, d[0] / l]];
		const place = ([a, b]) => [0, 1].map((k) => tip[k] - e[k] * a + s[k] * (b * w + shift));
		const rim = [[12.4, 0], [11.4, -0.72], [7, -0.94], [3, -0.72], [1.4, 0], [3, 0.72], [7, 0.94], [11.4, 0.72], [12.4, 0]].map(place);
		back.fill([rim], nail);
		back.line(rim, 2, '#c48e7c', { ends: [0.8, 0.8] });
	}
	if (bones) for (const [u, v] of [[80, 26.6], [83, 10], [78, -4.6], [71, -18.4]]) back.fill([[[u - 3, v], [u, v + 1.6], [u + 3, v], [u, v - 1.6], [u - 3, v]]], '#e6b9a7', { alpha: 0.8 });
}
function blush(pen, [u, v], r, alpha) {
	for (let k = 1; k > 0.3; k -= 0.1) pen.fill([Array.from({ length: 21 }, (_, i) => [u + Math.cos((i / 20) * TAU) * r * k, v + Math.sin((i / 20) * TAU) * r * k * 0.8])], '#f0a08c', { alpha: alpha * 0.2 });
}
