// 옷감 그림. 투영 채색(stage) 안의 숫자는 전부 시트에서 잰 mm 좌표다.
import { px, RECT } from './atlas.js';
import { cellPen, stage } from './project.js';
import { rgba } from './pen.js';
import { lerp, rng, smooth } from './util.js';
import { SOCK, sockSpot } from './parts/legs.js';
import { skirtArt, skirtCell } from './parts/skirt.js';
import { POCKET } from './parts/apron.js';

const LINEN = '#f5ead9';
const LINEN_SOFT = '#e6d8c3';
const LINEN_DARK = '#d6c5ae';
const EDGE = '#6f584a'; // 천 끝의 윤곽선
const INKY = '#24110d';

const base = (at, cell, color) => {
	at.color.fillStyle = color;
	at.color.fillRect(...RECT[cell]);
};
const corner = (...pts) => ({ corner: true, pts });

// ── 치마 ────────────────────────────────────────────────
export function paintSkirt(at) {
	base(at, 'skirt', '#5d4639');
	const r = rng(77);
	const [X, Y, W, H] = RECT.skirt;
	// 앞 네 칸은 허리부터 밑단까지, 뒤 네 칸은 앞치마 바로 아래에 보이는 앞쪽 폭
	for (let k = 0; k < 8; k++) {
		const strip = k > 3;
		const c = strip ? skirtArt(k - 4) : k;
		for (const x of [at.color, at.relief]) {
			x.save();
			x.beginPath();
			x.rect(X + ((k % 4) * W) / 4, Y + (strip ? H * 0.75 : 0), W / 4, H * (strip ? 0.25 : 0.75));
			x.clip();
		}
		const duo = cellPen(at, (t, y) => px('skirt', ...skirtCell(k % 4, t, y / 1000, strip)));
		const pen = duo.c;
		// 세로로 흐르는 옅은 결
		for (let i = 0; i < 9; i++) {
			const t = 0.06 + r() * 0.88;
			const y = 560 + r() * 260;
			pen.line([[t, y + 120 + r() * 90], [t + 0.01, y]], 3 + r() * 5, r() < 0.5 ? '#6a5142' : '#574135', { alpha: 0.35, ends: [0, 0] });
		}
		// 이웃 밑으로 파고드는 자리. 그늘은 paint_shade.js가 맡고 여기서는 파인 자국만 낸다
		const dip = (e, sgn, w) => duo.fill([corner([e, 990]), [[e + sgn * w, 990], [e + sgn * w * 1.1, 760], [e + sgn * w * 1.3, 520]], corner([e, 520], [e, 990])], null, { d: -0.45 });
		// 밑단에서 넓어지는 옅은 접힘
		const wedge = (e, sgn, w, top) => duo.fill([[[e + sgn * 0.12, top], [e + sgn * (0.12 + w * 0.35), 640], [e + sgn * (0.12 + w), 520]], corner([e, 520], [e + sgn * 0.12, top])], '#533d32', { alpha: 0.9, d: -0.12 });
		if (c === 0) {
			wedge(0.16, 1, 0.16, 700);
			duo.line([[0.018, 990], [0.018, 520]], 3.6, INKY, { ends: [1, 1], alpha: 0.95 });
		} else if (c === 3) {
			dip(0, 1, 0.13);
			dip(1, -1, 0.13);
		} else {
			wedge(0, 1, c === 1 ? 0.3 : 0.2, c === 1 ? 705 : 660);
			dip(0, 1, 0.13);
		}
		if (c) duo.line([[0.012, 990], [0.012, 520]], 6, INKY, { ends: [1, 1], d: -0.8 });
		if (c === 3) duo.line([[0.988, 990], [0.988, 520]], 6, INKY, { ends: [1, 1], d: -0.8 });
		else duo.line([[0.982, 990], [0.982, 520]], 3.6, INKY, { ends: [1, 1], alpha: 0.95 });
		// 밑단 박음질과 천 끝의 윤곽선
		pen.line([[0, 543], [1, 543]], 2, '#4d382e', { ends: [1, 1], alpha: 0.7 });
		pen.line([[0, 530], [1, 530]], 5.4, INKY, { ends: [1, 1], alpha: 0.95 });
		for (const x of [at.color, at.relief]) x.restore();
	}
}

// ── 앞치마 ──────────────────────────────────────────────
/** 칸마다 난수를 두고 사이를 부드럽게 잇는 2차원 노이즈(0~1). */
function noise2(r, w = 64) {
	const G = Array.from({ length: w * w }, r);
	return (x, y) => {
		const [ix, iy] = [Math.floor(x), Math.floor(y)];
		const [fx, fy] = [smooth(0, 1, x - ix), smooth(0, 1, y - iy)];
		const g = (a, b) => G[((((iy + b) % w) + w) % w) * w + ((((ix + a) % w) + w) % w)];
		return lerp(lerp(g(0, 0), g(1, 0), fx), lerp(g(0, 1), g(1, 1), fx), fy);
	};
}

/**
 * 밀가루 묻은 손을 문지른 자국. 붓털이 a에서 b로 지나가며 군데군데 끊긴다(단위 mm).
 * @param width 붓 폭, dry 마른 정도(0~1, 클수록 많이 끊긴다), round 둥글게 스러지는 자국인가
 */
function smear(duo, a, b, width, seed, dry = 0.5, alpha = 0.6, round = false) {
	const r = rng(seed);
	const wet = noise2(r);
	const { ctx, map } = duo.c;
	const L = Math.hypot(b[0] - a[0], b[1] - a[1]);
	const [ux, uy] = [(b[0] - a[0]) / L, (b[1] - a[1]) / L];
	const n = Math.round(width * 1.5);
	const m = Math.ceil(L / 1.8);
	ctx.save();
	ctx.lineCap = 'round';
	for (let k = 0; k < n; k++) {
		const o = (k + r()) / n - 0.5;
		const side = Math.pow(Math.abs(o) * 2, 2.2);
		const from = r() * 0.1 - 0.02;
		const till = 1 - r() * 0.28;
		const [ox, oy] = [-uy * o * width, ux * o * width];
		for (let j = 0; j < m; j++) {
			const t = j / m;
			if (t < from || t > till) continue;
			const tail = smooth(0.45, 1, t); // 끝으로 갈수록 마른다
			const q = wet(o * width * 0.22 + 9, (t * L) / 15) * 0.55 + wet(o * width * 0.8 + 31, (t * L) / 7) * 0.45;
			const need = dry * (0.66 + 0.4 * side + 0.32 * tail) + (round ? 0.5 * smooth(0.45, 1.05, Math.hypot(o * 2, t * 2 - 1)) : 0);
			if (q < need) continue;
			const [x, y] = [a[0] + ux * t * L + ox, a[1] + uy * t * L + oy];
			ctx.strokeStyle = rgba('#fffefa', alpha * smooth(-0.06, 0.3, q - need) * (0.6 + 0.4 * r()));
			ctx.lineWidth = (0.6 + r() * 0.8) * duo.px;
			ctx.beginPath();
			ctx.moveTo(...map(x, y));
			ctx.lineTo(...map(x + ux * 2.6, y + uy * 2.6));
			ctx.stroke();
		}
	}
	ctx.restore();
}

/** 둘레에 튄 가루 점. */
function specks(duo, x, y, rx, ry, n, seed) {
	const r = rng(seed);
	for (let i = 0; i < n; i++) {
		const a = r() * Math.PI * 2;
		const q = 0.35 + r() * 0.75;
		const d = 0.5 + r() * r() * 2;
		duo.c.blot(x + Math.cos(a) * q * rx, y + Math.sin(a) * q * ry, d, d, '#fffefa', 0.55 + 0.4 * r(), 0.5);
	}
}

export function paintApron(at, P) {
	base(at, 'apron', LINEN);
	base(at, 'bib', LINEN);
	base(at, 'pocket', LINEN);
	base(at, 'cloth', LINEN);

	const soft = (duo, curves, alpha = 0.85, d = -0.18) => duo.fill(curves, LINEN_SOFT, { alpha, d });

	stage(at, P.ApronSkirt, 'front', 'apron', (duo) => {
		// 넓게 깔린 옅은 접힘
		soft(duo, [[[-57, 818], [-34, 797], [-6, 779], [8, 770]], [[8, 770], [2, 751], [12, 726], [6, 703]], [[6, 703], [-10, 705], [-26, 731], [-42, 768], [-57, 818]]], 0.8);
		soft(duo, [[[-156, 852], [-138, 800], [-131, 750], [-126, 700], [-116, 640]], corner([-116, 640], [-200, 640], [-190, 760], [-156, 852])], 0.7);
		soft(duo, [[[122, 762], [131, 752], [134, 700], [143, 640]], corner([143, 640], [110, 640]), [[110, 640], [107, 690], [113, 728], [122, 762]]], 0.95);
		soft(duo, [[[170, 866], [158, 806], [151, 752], [147, 700], [150, 640]], corner([150, 640], [220, 640], [220, 866])], 0.75);
		for (const s of [1, -1]) soft(duo, [[[70, 976], [58, 940], [54, 905]], [[54, 905], [64, 938], [80, 972]]].map((c) => c.map(([x, y]) => [x * s, y])), 0.5);
		// 밀가루 자국
		duo.c.blot(-106, 844, 40, 50, '#fffefa', 0.6);
		smear(duo, [-124, 792], [-92, 898], 62, 5, 0.36, 0.62, true);
		smear(duo, [-142, 834], [-72, 866], 60, 6, 0.5, 0.5, true);
		specks(duo, -96, 866, 50, 50, 34, 7);
		// 오른쪽 위로 쓸어 올린 두 줄
		duo.c.blot(88, 836, 40, 20, '#fffefa', 0.3);
		smear(duo, [128, 862], [20, 802], 26, 12, 0.44, 0.7);
		smear(duo, [126, 828], [-4, 748], 24, 13, 0.42, 0.7);
		smear(duo, [96, 826], [30, 784], 30, 14, 0.56, 0.5);
		specks(duo, 70, 806, 78, 40, 16, 15);
		duo.c.blot(-108, 700, 44, 52, '#fffefa', 0.42);
		smear(duo, [-94, 646], [-120, 756], 70, 9, 0.44, 0.55, true);
		smear(duo, [-66, 724], [-148, 684], 66, 10, 0.52, 0.45, true);
		specks(duo, -108, 700, 50, 58, 44, 11);
		duo.c.blot(100, 670, 44, 22, '#fffefa', 0.4);
		smear(duo, [148, 690], [52, 654], 34, 21, 0.42, 0.65);
		smear(duo, [132, 668], [48, 636], 20, 22, 0.5, 0.5);
		specks(duo, 98, 672, 54, 34, 28, 23);
		specks(duo, 62, 908, 16, 18, 16, 33);
		specks(duo, -64, 910, 18, 12, 12, 34);
		specks(duo, 118, 756, 26, 18, 14, 35);
	}, { fade: [0.04, 0.2] });
	// 옆선과 밑단의 두 줄 박음질
	const edge = P.ApronSkirt.stitch;
	const seam = cellPen(at, (u, v) => px('apron', ...edge(u, v)));
	const st = { ends: [1, 1], alpha: 0.85, d: -0.45 };
	for (const [s, k] of [[1, 0.045], [-1, 0.045]]) {
		const u = s > 0 ? 1 - k : k;
		seam.line(Array.from({ length: 20 }, (_, i) => [u, 0.035 + (i / 19) * 0.96]), 2.2, '#b9a48e', st);
	}
	seam.line(Array.from({ length: 20 }, (_, i) => [0.045 + (i / 19) * 0.91, 0.037]), 2.2, '#b9a48e', st);
	const run = (n, f) => Array.from({ length: n + 1 }, (_, i) => f(i / n));
	const rimLine = { ends: [1, 1], alpha: 0.9 };
	for (const u of [0.0025, 0.9975]) seam.line(run(20, (t) => [u, t * 0.94]), 4.6, EDGE, rimLine);
	seam.line(run(24, (t) => [t, 0.0035]), 4.8, EDGE, rimLine);

	// 가슴판
	stage(at, P.Bib, 'front', 'bib', (duo) => {
		for (const s of [1, -1]) {
			const m = (pts) => pts.map(([x, y]) => [x * s, y]);
			soft(duo, [m([[37, 1208], [25, 1190], [13, 1172]]), m([[13, 1172], [17, 1188], [26, 1208]])], 0.9);
		}
		smear(duo, [-58, 1041], [-108, 1029], 15, 51, 0.46, 0.65);
		specks(duo, -84, 1036, 26, 13, 12, 52);
	}, { fade: [0.04, 0.2] });
	const bib = P.Bib.stitch;
	const bs = cellPen(at, (u, v) => px('bib', ...bib(u, v)));
	for (const u of [0.035, 0.965]) bs.line(Array.from({ length: 16 }, (_, i) => [u, 0.12 + (i / 15) * 0.87]), 2, '#c4b099', st);
	bs.line(Array.from({ length: 16 }, (_, i) => [0.02 + (i / 15) * 0.96, 0.958]), 2.2, '#b9a48e', st);
	for (const u of [0.003, 0.997]) bs.line(run(20, (t) => [u, 0.03 + t * 0.97]), 4.6, EDGE, rimLine);
	bs.line(run(24, (t) => [t, 0.996]), 4.8, EDGE, rimLine);

	// 주머니
	stage(at, P.Pocket, 'front', 'pocket', (duo) => {
		const inset = (k) => [[POCKET.x0 * 1000 + k, 1142], [POCKET.x0 * 1000 + k + 1.4, 1090], [POCKET.x0 * 1000 + k + 3, 1068], [POCKET.x0 * 1000 + k + 9, 1056 + k * 0.4], [POCKET.x0 * 1000 + k + 22, 1048.6 + k]];
		const L = inset(5);
		const R = L.map(([x, y]) => [1 - x, y]);
		duo.line([...L, [0, 1048 + 5], ...R.reverse()], 1.1 * duo.px, '#b7a28c', { ends: [1, 1], alpha: 0.85, d: -0.5 });
		duo.line([[-76, 1136.5], [77, 1136.5]], 1 * duo.px, '#b7a28c', { ends: [1, 1], alpha: 0.9, d: -0.5 });
		duo.line([[-76, 1130], [77, 1130]], 0.7 * duo.px, '#cbb8a3', { ends: [1, 1], alpha: 0.8 });
		duo.line([[POCKET.split * 1000 - 1.6, 1143], [POCKET.split * 1000 - 1.6, 1046]], 1 * duo.px, '#b09a84', { ends: [1, 1], alpha: 0.95, d: -0.7 });
		duo.line([[POCKET.split * 1000 + 1.8, 1143], [POCKET.split * 1000 + 1.8, 1046]], 0.6 * duo.px, '#c6b39d', { ends: [1, 1], alpha: 0.9 });
		const lip = inset(0.6);
		duo.line([...lip, [0, 1049], ...lip.map(([x, y]) => [1 - x, y]).reverse()], 1.7 * duo.px, EDGE, { ends: [1, 1], alpha: 0.95, d: -0.6 });
		duo.line([[-78, 1142], [79, 1142]], 1.7 * duo.px, EDGE, { ends: [1, 1], alpha: 0.95 });
	}, { fade: [0, 0.05] });

	// 띠: 위 칸은 허리띠, 아래 왼쪽은 끈·리본, 오른쪽은 매듭
	const cloth = cellPen(at, (u, v) => px('cloth', u, v));
	const at2 = (y) => 0.02 + 0.2 * y;
	cloth.fill([corner([0, at2(0.62)]), [[0.2, at2(0.7)], [0.5, at2(0.82)], [1, at2(0.74)]], corner([1, at2(1.05)], [0, at2(1.05)])], LINEN_DARK, { alpha: 0.7, d: -0.15 });
	cloth.fill([[[0.35, at2(0.1)], [0.7, at2(0.3)], [1, at2(0.34)]], corner([1, at2(0)], [0.35, at2(0)])], LINEN_SOFT, { alpha: 0.8 });
	cloth.line([[0, at2(0.035)], [1, at2(0.035)]], 3.6, EDGE, { ends: [1, 1], alpha: 0.95 });
	cloth.line([[0, at2(0.95)], [1, at2(0.95)]], 4, EDGE, { ends: [1, 1], alpha: 0.95 });
	for (const u of [0.062, 0.418]) cloth.line([[u, 0.3], [u, 0.97]], 2.6, '#c1ad97', { ends: [1, 1], alpha: 0.75, d: -0.35 });
	cloth.fill([[[0.12, 0.3], [0.2, 0.4], [0.24, 0.52]], [[0.24, 0.52], [0.3, 0.4], [0.3, 0.3]]], LINEN_DARK, { alpha: 0.6, d: -0.2 });
	cloth.fill([[[0.3, 0.3], [0.33, 0.42], [0.4, 0.5]], [[0.4, 0.5], [0.42, 0.4], [0.42, 0.3]]], LINEN_DARK, { alpha: 0.5, d: -0.2 });
	cloth.fill([[[0.04, 0.9], [0.2, 0.93], [0.44, 0.9]], corner([0.44, 1], [0.04, 1])], LINEN_SOFT, { alpha: 0.6 });
	for (const u of [0.05, 0.43]) cloth.line([[u, 0.29], [u, 0.98]], 3, EDGE, { ends: [1, 1], alpha: 0.7 });
	// 목끈: 목덜미로 올라갈수록 머리 그늘에 잠긴다
	const strap = cellPen(at, (u, v) => px('cloth', 0.52 + 0.44 * u, 0.64 + 0.34 * v));
	const c = at.color;
	const [, s0] = px('cloth', 0, 0.63);
	const [, s1] = px('cloth', 0, 0.63 + 0.34 * 0.62);
	const [sx] = px('cloth', 0.5, 0);
	const [ex] = px('cloth', 0.98, 0);
	const g = c.createLinearGradient(0, s0, 0, s1);
	g.addColorStop(0, rgba('#c9ae9f', 1));
	g.addColorStop(0.45, rgba('#d3bdae', 0.8));
	g.addColorStop(1, rgba('#eadccb', 0));
	c.fillStyle = g;
	c.fillRect(sx, s0, ex - sx, s1 - s0);
	for (const u of [0.02, 0.98]) strap.line([[u, 0], [u, 1]], 4, EDGE, { ends: [1, 1], alpha: 0.85 });
	for (const u of [0.12, 0.88]) strap.line([[u, 0], [u, 1]], 1.8, '#c1ad97', { ends: [1, 1], alpha: 0.8 });
	for (const u of [0.62, 0.7, 0.79, 0.87]) cloth.line([[u, 0.3], [u + 0.01, 0.45], [u - 0.005, 0.6]], 5, LINEN_DARK, { ends: [0.2, 0.2], alpha: 0.9, d: -0.5 });

	// 아마천의 거친 결(요철에만)
	for (const c of ['apron', 'bib', 'pocket', 'cloth']) weave(at.relief, RECT[c], 11);
}

function weave(ctx, [x, y, w, h], seed) {
	const r = rng(seed);
	ctx.save();
	ctx.beginPath();
	ctx.rect(x, y, w, h);
	ctx.clip();
	for (let i = 0; i < (w * h) / 210; i++) {
		const a = x + r() * w;
		const b = y + r() * h;
		const l = 6 + r() * 22;
		ctx.fillStyle = rgba(r() < 0.5 ? '#000000' : '#ffffff', 0.05 + r() * 0.06);
		if (r() < 0.5) ctx.fillRect(a, b, l, 1.4);
		else ctx.fillRect(a, b, 1.4, l);
	}
	ctx.restore();
}

// ── 양말 ────────────────────────────────────────────────
/** 접힌 골의 그늘은 paint_shade.js가 맡고, 여기서는 골지와 천이 당겨진 가는 선을 긋는다. 자리는 [둘레 각(도), 높이] */
export function paintSocks(at) {
	const sock = (cell, size, { color, rib, line, lite, ribs, pulls }) => {
		base(at, cell, color);
		const duo = cellPen(at, (d, y) => px(cell, ...sockSpot(size, d, y)));
		const { top } = size;
		const low = top - size.cuff;
		for (let i = 0; i < ribs; i++) {
			const d = ((i + 0.5) / ribs) * 360 - 180;
			duo.line([[d, top], [d, low + 1.5]], 3, rib, { ends: [0.9, 0.4], peak: 0.3, alpha: 0.75, d: -0.55, dw: 1.5 });
		}
		duo.line([[-181, top - 1], [181, top - 1]], 2.6, lite, { ends: [1, 1], alpha: 0.8 });
		for (const pts of pulls) duo.line(pts, 2.2, line, { ends: [0.05, 0.05], alpha: 0.9, d: -0.35 });
	};
	// 목단이 끝나는 자리에는 천이 한 번 접혀 토막 선이 앉는다
	const under = (y, list) => list.map(([d, w]) => [[d - w, y + 3.4], [d - w * 0.4, y + 0.4], [d + w * 0.5, y - 0.6], [d + w, y + 2]]);
	sock('sockA', SOCK.cream, { color: '#f3eada', rib: '#d8cbb8', line: '#c9b8a3', lite: '#fbf6ec', ribs: 24, pulls: [...under(271, [[31, 19], [-33, 21], [96, 20], [-104, 18], [150, 17], [-160, 14]]), [[39, 262], [28, 252], [18, 243]], [[136, 260], [149, 251], [163, 238]], [[-34, 123.6], [-14, 126.6], [6, 127], [24, 125], [44, 120]]] });
	sock('sockB', SOCK.brown, { color: '#a3745b', rib: '#875a46', line: '#7d4e39', lite: '#b8866d', ribs: 32, pulls: under(214, [[-38, 20], [60, 18], [128, 20], [-120, 18]]) });
}
