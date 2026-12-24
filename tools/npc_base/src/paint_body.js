// 몸과 옷의 그림: 선과 주름, 손금, 손발톱. 자리는 시트에서 잰 정면(x, y)과 왼쪽 옆면(z, y) mm 그대로다. 그늘은 여기 없고 따로 그린다(paint_shade.js).
import { brushOn, seenOn } from '../../npc_baker/src/kit/cast.js';
import { cellPen } from '../../npc_baker/src/kit/project.js';
import { lerp, spline } from '../../npc_baker/src/util.js';
import * as atlas from './atlas.js';
import { ARMHOLE, NECKLINE, RIDGE, tankHem } from './parts/edges.js';
import { footSpot } from './parts/foot.js';
import { handSpot } from './parts/hand.js';
import { jawAt } from './parts/skull.js';
import { torso } from './parts/trunk.js';

const { px, RECT, SWATCH } = atlas;
const TAU = Math.PI * 2;
const range = (n, f) => Array.from({ length: n + 1 }, (_, i) => f(i / n));
const both = (fn) => [1, -1].forEach(fn);
const turned = (s) => ([x, y]) => [x * s, y];

/** 겉면에 긋는 붓. 정면이나 옆에서 본 자리를 그대로 받는다. d만큼 노멀맵에도 골을 판다 */
function pens(at, part, cell) {
	const [color, relief] = [at.color, at.relief].map((ctx) => brushOn(atlas, ctx, part, cell));
	const line = (path, w, ink, { d = 0.3, ...o } = {}) => {
		color.line(path, w, ink, o);
		if (d) relief.line(path, w * 1.2, '#000000', { ...o, alpha: d });
	};
	/** 시트의 자리들을 잇는 매끈한 선을 촘촘히 끊어 겉면에 옮긴다 */
	const laid = (view) => {
		const seat = seenOn(part, view);
		return (pts, ...o) => {
			const s = spline(pts);
			const n = Math.max(4, Math.ceil(s.length / 2.5));
			line(range(n, (t) => seat(s.at(t))), ...o);
		};
	};
	return {
		line,
		front: laid('front'),
		left: laid('left'),
		done: () => (color.done(), relief.done()),
	};
}

/** 칸 이름 → 그리는 함수(at, P) */
export const BODY = {
	neck(at, { Neck }) {
		fill(at, 'neck', SWATCH.skin);
		const pen = pens(at, Neck, 'neck');
		both((s) => {
			const m = turned(s);
			// 빗장뼈: 가로로 뻗다가 목 아래로 꺾인다
			pen.front([[69, 1315.6], [58, 1314.6], [42, 1312.6], [29, 1310.8], [21.4, 1309.8]].map(m), 1.5, '#846a5b', { ends: [0.2, 0.7], peak: 0.7 });
			pen.front([[21.8, 1310], [16.4, 1307.4], [10.2, 1301.6]].map(m), 1.6, '#846a5b', { ends: [0.75, 0.08], peak: 0.2 });
			// 목의 힘줄
			pen.front([[22, 1341.6], [17, 1328], [11, 1312.6]].map(m), 1.3, '#c5a58e', { ends: [0.05, 0.3], peak: 0.7, d: 0 });
		});
		pen.done();
	},

	arm(at, { LeftArm }) {
		fill(at, 'arm', SWATCH.skin);
		hand(at);
		const pen = pens(at, LeftArm, 'arm');
		// 겨드랑이 앞에 접힌 선
		pen.front([[129.9, 1249.6], [126.1, 1239], [121.6, 1228.4], [118.6, 1219.3]], 1.9, '#6a4233', { ends: [0.06, 0.8], peak: 0.85 });
		// 팔꿈치 안쪽
		pen.front([[206.4, 1064.8], [212.4, 1059], [219.6, 1055.2], [223, 1055]], 1.2, '#c69d8b', { ends: [0.1, 0.4], peak: 0.7 });
		pen.front([[222.8, 1075], [224.6, 1068], [225.2, 1061]], 1.1, '#c69d8b', { ends: [0.05, 0.5], peak: 0.8 });
		pen.done();
	},

	leg(at, { LeftLeg }) {
		fill(at, 'leg', SWATCH.skin);
		foot(at);
		const pen = pens(at, LeftLeg, 'leg');
		// 무릎뼈 양옆
		pen.front([[44.6, 485.4], [49, 468], [53.6, 455], [59, 441]], 1.6, '#805b4b', { ends: [0.05, 0.3], peak: 0.7 });
		pen.front([[101, 487.6], [98, 470], [94.6, 457], [91, 445.4]], 1.6, '#805b4b', { ends: [0.05, 0.3], peak: 0.7 });
		pen.left([[-25.4, 500], [-28, 486], [-31.4, 468.6]], 1.4, '#8d6655', { ends: [0.05, 0.1], peak: 0.6 }); // 오금
		pen.left([[-30.4, 128], [-32.4, 112], [-34.6, 94], [-34.4, 82], [-29, 68]], 1.5, '#8f6656', { ends: [0.04, 0.2], peak: 0.82 }); // 복사뼈 뒤
		for (const g of GAPS) pen.front(g, 1.4, '#5f3d30', { ends: [0.06, 0.9], peak: 0.9 });
		pen.done();
	},

	tank(at, { Tank }) {
		fill(at, 'tank', SWATCH.tank);
		const pen = pens(at, Tank, 'tank');
		const flip = ([x, y, z]) => [-x, y, z];
		const [soft, sharp] = ['#a2a2a6', '#7f7f83'];
		both((s) => {
			const side = (p) => (s > 0 ? p : flip(p));
			// 가장자리를 따라 박은 선. 어깨 위는 눕는 면이라 그림이 늘어나므로 그 앞뒤에서 옅어진다
			const sewn = { ends: [1, 1], d: 0.25 };
			const run = (edge, d, from, to) => pen.line(range(40, (t) => side(edge.off(lerp(from, to, t), d, 2))), 1.2, soft, { ...sewn, ends: [1, 0.1], peak: 0.85 });
			run(NECKLINE, 6.6, 0, RIDGE - 0.03);
			run(NECKLINE, 6.6, 1, RIDGE + 0.07);
			run(ARMHOLE, 7, 0.5, 0.05);
			run(ARMHOLE, 7, 0.5, 0.91);
			pen.line(range(48, (t) => side(torso.at(Math.PI * t, tankHem(Math.PI * t) + 11.4))), 1.1, '#9e9ea1', sewn);
			// 가슴 밑 그늘의 양 끝
			pen.front([[107.4, 1134.6], [102, 1129], [95, 1125]].map(turned(s)), 1.4, '#77777b', { ends: [0.7, 0.05], peak: 0.2 });
			// 팔꿈치 옆에서 허리로 모이는 주름
			const left = ([z, y]) => side(seenOn(Tank, 'left')([z, y]));
			pen.line([[64, 1067], [60, 1061.6], [50, 1051.6], [40, 1045.6], [30, 1041.6], [14, 1037]].map(left), 1.8, sharp, { ends: [0.05, 0.3], peak: 0.62 });
			pen.line([[63, 1012.4], [50, 1019], [40, 1023], [30, 1026.4], [20, 1029.6]].map(left), 1.8, sharp, { ends: [0.05, 0.2], peak: 0.4 });
		});
		// 가슴 밑의 한 줄, 허리에서 당겨진 한 줄
		pen.front([[-33, 1128], [-18, 1132], [0, 1134], [16, 1132.4], [32, 1128.6]], 1.4, '#8f8f93', { ends: [0.05, 0.05] });
		pen.front([[-90, 1037.6], [-80, 1033], [-70, 1028.6], [-60, 1025], [-48, 1022]], 2, '#909093', { ends: [0.6, 0.05], peak: 0.3 });
		pen.done();
	},

	shorts(at, { Shorts }) {
		fill(at, 'shorts', SWATCH.shorts);
		const pen = pens(at, Shorts, 'shorts');
		const dark = '#3b3a3f';
		both((s) => {
			const m = turned(s);
			pen.front([[74, 842.6], [58, 831], [40, 818.6], [24, 807]].map(m), 1.6, dark, { ends: [0.04, 0.3], peak: 0.7 });
			pen.front([[70, 822], [58, 816], [46, 808]].map(m), 1.1, dark, { ends: [0.05, 0.05] });
		});
		pen.done();
	},
};
function fill(at, cell, color) {
	at.color.fillStyle = color;
	at.color.fillRect(...RECT[cell]);
}

/** 귓불에서 턱 모서리를 돌아 앞으로 가며 옅어지는 턱선. 얼굴 칸과 목 칸의 경계를 지난다 */
export function paintJaw(at, { Face }) {
	const edge = range(16, (t) => jawAt(lerp(88, 50, t)));
	for (const cell of ['face', 'neck']) {
		const pen = pens(at, Face, cell);
		for (const s of [1, -1]) pen.line(edge.map(([x, y, z]) => [x * s, y, z]), 2.2, '#5f3a2e', { ends: [0.8, 0.04], peak: 0.2, d: 0 });
		pen.done();
	}
}

// ── 손 ──────────────────────────────────────────────────
/** 시트의 정면 자리 → 손 좌표(u 손끝 쪽, v 엄지 쪽) */
const inHand = ([x, y]) => [(x - 313.9) * 0.352 - (y - 876.9) * 0.936, (x - 313.9) * 0.936 + (y - 876.9) * 0.352];
/** 손가락마다 끝, 뿌리 쪽의 한 점, 손톱의 옆 반폭, 옆으로 옮긴 거리 */
const TIPS = [[[140.4, 28.6], [127, 27.5], 3.2], [[147, 1.2], [130, 3.8], 3.3], [[140.6, -8.9], [126, -8.3], 3.1], [[117, -31.6], [101, -26.5], 2.6], [[82, 54.2], [63.4, 41.6], 3.4, -1.2]];
function hand(at) {
	const [palm, back] = [true, false].map((side) => cellPen(at, (u, v) => px('arm', ...handSpot([u, v], side))));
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
		const spot = ([a, b]) => [0, 1].map((k) => tip[k] - e[k] * a + s[k] * (b * w + shift));
		const nail = [[12.4, 0], [11.4, -0.72], [7, -0.94], [3, -0.72], [1.4, 0], [3, 0.72], [7, 0.94], [11.4, 0.72], [12.4, 0]].map(spot);
		back.fill([nail], SWATCH.nail);
		back.line(nail, 2, '#c48e7c', { ends: [0.8, 0.8] });
	}
	for (const [u, v] of [[80, 26.6], [83, 10], [78, -4.6], [71, -18.4]]) back.fill([[[u - 3, v], [u, v + 1.6], [u + 3, v], [u, v - 1.6], [u - 3, v]]], '#e6b9a7', { alpha: 0.8 });
}
function blush(pen, [u, v], r, alpha) {
	for (let k = 1; k > 0.3; k -= 0.1) pen.fill([range(20, (t) => [u + Math.cos(t * TAU) * r * k, v + Math.sin(t * TAU) * r * k * 0.8])], '#f0a08c', { alpha: alpha * 0.2 });
}

// ── 발 ──────────────────────────────────────────────────
/** 발가락마다 발톱의 가운데(x, y), 옆 반폭, 위아래 반폭 */
const NAILS = [[70.8, 19, 7, 2.7], [89.6, 17, 3.7, 2.1], [103.9, 15.8, 3.4, 1.9], [116.7, 14.2, 3.1, 1.8], [128.4, 12.6, 2.7, 1.6]];
/** 발가락 갈피의 선(정면 x, y). 발등에서 갈피로 내려가며 굵어진다 */
const GAPS = [[[76.4, 32], [78.6, 27], [80.6, 20]], [[91.6, 30], [93.6, 25], [95.2, 19]], [[104.2, 27.6], [106.4, 22.6], [108, 17]], [[117, 25], [119.2, 20.4], [120.8, 15]]];
function foot(at) {
	const front = cellPen(at, (x, y) => px('leg', ...footSpot('front', [x, y, 0])));
	for (const [x, y, r, h] of NAILS) {
		const round = (v, k) => Math.sign(v) * Math.abs(v) ** k;
		const rim = (from, to) => range(20, (t) => [x + round(Math.sin(lerp(from, to, t) * TAU), 0.8) * r, y + round(Math.cos(lerp(from, to, t) * TAU), 0.9) * h]);
		front.fill([rim(0, 1)], SWATCH.nail);
		front.line(rim(-0.3, 0.3), 1.6, '#bd9382', { ends: [0.2, 0.2] }); // 윗선만 또렷하다
		front.line(rim(0.36, 0.64), 1.2, '#d3ab9a', { ends: [0.2, 0.2] });
	}
}
