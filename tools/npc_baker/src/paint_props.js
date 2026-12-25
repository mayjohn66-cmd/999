// 신발과 주머니 속 소품
import * as atlas from './atlas.js';
import { brushOn } from './kit/cast.js';
import { CX, onSide, onToe, strapSpot, tongueSpot } from './parts/shoes.js';
import { cellPen, stage } from './project.js';

const { px, RECT } = atlas;
const corner = (...pts) => ({ corner: true, pts });

const LEATHER = '#754e3a';
const SEAM = '#36200f';
const GLOW = '#9d745b';
/** 앞코를 두르는 이음선: 옆에서 본 (z, y), 이어서 위에서 본 둘레 각마다의 높이 */
const MOC = [[45, 53.4], [53, 50.8]];
const TOE = [[90, 48.8], [74, 46.6], [60, 45], [48, 43.8], [38, 42.8], [28, 41.8], [19, 41], [9, 40.4], [0, 40.2]];

export function paintShoes(at, P) {
	at.color.fillStyle = LEATHER;
	at.color.fillRect(...RECT.shoe);
	const S = P.LeftShoe;
	const pen = brushOn(atlas, at.color, S, 'shoe');
	/** 옆에서 본 (z, y)를 이은 선을 바깥쪽과 안쪽에 하나씩 긋는다 */
	const both = (pts, width, color, o) => {
		for (const s of [1, -1]) pen.line(pts.map(([z, y]) => ((p) => [CX + p[0] * s, p[1], p[2]])(onSide(z, y))), width, color, o);
	};
	/** 옆에서 앞코로 이어 한 바퀴 */
	const round = (sides, toe) => {
		const half = [...sides.map(([z, y]) => onSide(z, y)), ...toe.map(([a, y]) => onToe(a, y))];
		return [...half.map(([x, y, z]) => [CX + x, y, z]), ...half.slice(0, -1).map(([x, y, z]) => [CX - x, y, z]).reverse()];
	};
	// 이음선 아래로 빛이 한 줄 걸리고, 그 위에 이음선이 앉는다
	const lower = (list, d) => list.map(([h, y]) => [h, y - d]);
	pen.line(round([], lower(TOE.slice(1), 5.4)), 2.4, GLOW, { alpha: 0.5, ends: [0.1, 0.1] });
	pen.line(round(MOC, TOE), 1.7, SEAM, { alpha: 0.95, ends: [0.3, 0.3] });
	// 신목 아래의 박음선, 뒤축 한가운데의 이음선
	both([[9, 60], [0, 64.6], [-18, 72], [-36, 79.6], [-50, 86.4], [-58, 91]], 1.2, '#4a2c1c', { alpha: 0.9, ends: [0.3, 0.2] });
	both([[9, 57.6], [0, 62.2], [-18, 69.6], [-36, 77.2], [-50, 84]], 1, GLOW, { alpha: 0.55, ends: [0.2, 0.2] });
	const heel = (y) => [CX, y, -71.2 + (y > 70 ? ((y - 70) / 30) ** 2 * 8 : 0)];
	pen.line([99, 88, 76, 62, 48, 36].map(heel), 1.7, SEAM, { alpha: 0.95, ends: [1, 1] });
	pen.done();
	const cell = cellPen(at, (u, v) => px('shoe', u, v));
	// 밑창과 만나는 자리와 신목 테두리
	cell.line([[0, 0.992], [1, 0.992]], 13, '#2b1710', { ends: [1, 1] });
	cell.line([[0, 0.004], [1, 0.004]], 7, '#3d2417', { ends: [1, 1] });
	stage(at, S, 'front', 'shoe', (duo) => {
		// 앞코의 둥근 윗면은 한 톤 밝고, 반짝임이 두 점 얹힌다
		duo.c.blot(CX, 60, 34, 16, '#835a45', 0.75, 0.5);
		duo.fill([[[CX - 21, 30.6], [CX - 14, 33.4], [CX - 3, 34]], [[CX - 3, 34], [CX - 9, 29.6], [CX - 21, 30.6]]], '#bd9076', { alpha: 0.85 });
		duo.fill([[[CX - 13, 47], [CX - 8, 49], [CX - 2, 49]], [[CX - 2, 49], [CX - 7, 46], [CX - 13, 47]]], '#a87f68', { alpha: 0.7 });
	}, { fade: [0.3, 0.6] });
	stage(at, S, 'back', 'shoe', (duo) => duo.fill([[[CX - 14, 95], [CX - 15.6, 76], [CX - 13, 58]], [[CX - 13, 58], [CX - 9, 76], [CX - 9, 97]]], '#8b6350', { alpha: 0.85 }), { fade: [0.4, 0.6] });

	// ── 발등의 띠와 혀 ──
	at.color.fillStyle = LEATHER;
	at.color.fillRect(...RECT.strap);
	const strap = cellPen(at, (f, q) => px('strap', ...strapSpot(f, q)));
	for (const f of [0.03, 0.97]) strap.line([[f, -1], [f, 1]], 5.5, '#33190f', { ends: [1, 1] });
	for (const f of [0.13, 0.87]) strap.line([[f, -0.86], [f, 0.86]], 3, GLOW, { ends: [0.2, 0.2], alpha: 0.7 });
	for (const q of [-0.99, 0.99]) strap.line([[0, q], [1, q]], 7, '#33190f', { ends: [1, 1] });
	for (const q of [-0.86, 0.86]) strap.line([[0.1, q], [0.9, q]], 2.6, '#4a2c1c', { ends: [0.6, 0.6], alpha: 0.9 });
	// 동전 넣는 자리의 갈라진 틈
	strap.fill([[[0.41, -0.4], [0.53, -0.2], [0.56, 0], [0.53, 0.2], [0.41, 0.4]], [[0.41, 0.4], [0.45, 0.2], [0.46, 0], [0.45, -0.2], [0.41, -0.4]]], '#2b160f', { d: -1 });
	const lip = cellPen(at, (a, t) => px('strap', ...tongueSpot(a, t)));
	lip.fill([corner([-1.1, -0.1], [1.1, -0.1], [1.1, 1.12], [-1.1, 1.12])], LEATHER);
	lip.fill([corner([-0.3, -0.1], [-0.06, -0.1], [-0.08, 1.12], [-0.26, 1.12])], '#936a56', { alpha: 0.95 });
	lip.line([[-1, 1], [1, 1]], 5, '#33190f', { ends: [1, 1] });
}

export function paintProps(at) {
	const [x, y, w, h] = RECT.props;
	at.color.fillStyle = '#fffdf8';
	at.color.fillRect(x, y, w, h);
	// 수첩: 줄 몇 개와 끄적임
	const note = cellPen(at, (u, v) => px('props', 0.02 + 0.46 * u, 0.98 - 0.46 * v));
	note.fill([corner([0, 1], [1, 1], [1, 0.86], [0, 0.86])], '#efe7de');
	for (const v of [0.74, 0.62, 0.5, 0.38, 0.26, 0.14]) note.line([[0.08, v], [0.92, v]], 2, '#cfc3b8', { ends: [1, 1], alpha: 0.9 });
	note.line([[0.1, 0.77], [0.3, 0.775], [0.62, 0.765]], 3, '#8d7a70', { ends: [0.6, 0.2] });
	note.line([[0.1, 0.65], [0.44, 0.65]], 3, '#8d7a70', { ends: [0.6, 0.2] });
	// 크루아상: 둘레 u, 길이 v
	const cro = cellPen(at, (u, v) => px('props', 0.55 + 0.42 * u, 0.02 + 0.44 * v));
	at.color.fillStyle = '#e3a055';
	const a = px('props', 0.52, 0);
	const b = px('props', 1, 0.5);
	at.color.fillRect(a[0], a[1], b[0] - a[0] + 3, b[1] - a[1]);
	for (let i = 0; i < 6; i++) {
		const v = (i + 0.5) / 6;
		cro.fill([[[-0.05, v - 0.02], [0.25, v - 0.07], [0.5, v - 0.02], [0.75, v - 0.07], [1.05, v - 0.02]], [[1.05, v + 0.03], [0.75, v + 0.05], [0.5, v + 0.03], [0.25, v + 0.05], [-0.05, v + 0.03]]], '#f3c27c', { alpha: 0.9, d: 0.3 });
	}
	for (let i = 1; i < 6; i++) cro.line([[-0.05, i / 6], [0.25, i / 6 - 0.03], [0.5, i / 6], [0.75, i / 6 - 0.03], [1.05, i / 6]], 4.4, '#9c5a26', { ends: [1, 1], d: -0.9 });
	cro.fill([corner([-0.05, 0], [1.05, 0], [1.05, 0.07], [-0.05, 0.07])], '#b97434', { alpha: 0.8 });
	cro.fill([corner([-0.05, 1], [1.05, 1], [1.05, 0.93], [-0.05, 0.93])], '#b97434', { alpha: 0.8 });
}
