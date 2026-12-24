// 옷감 그림. 투영 채색(stage) 안의 숫자는 전부 시트에서 잰 mm 좌표다.
import { px, RECT } from './atlas.js';
import { cellPen, stage } from './project.js';
import { mixHex, rgba } from './pen.js';
import { lerp, rng } from './util.js';
import { torsoV } from './parts/body.js';
import { torso } from './parts/shapes.js';
import { skirtArt, skirtCell, STRIP } from './parts/skirt.js';
import { POCKET } from './parts/apron.js';

const KNIT = '#745849';
const KNIT_DARK = '#54392f';
const KNIT_RIB = '#533a30';
const LINEN = '#f5ead9';
const LINEN_SOFT = '#e6d8c3';
const LINEN_DARK = '#d6c5ae';
const LINEN_LINE = '#8d7665';
const EDGE = '#6f584a'; // 천 끝의 윤곽선

const base = (at, cell, color) => {
	at.color.fillStyle = color;
	at.color.fillRect(...RECT[cell]);
};
const corner = (...pts) => ({ corner: true, pts });

/** 골지: 어두운 골 한 줄과 그 옆의 옅은 결. */
function rib(duo, pts, w, a = 0.62) {
	duo.line(pts, w, KNIT_RIB, { alpha: a, ends: [0.9, 0.9], d: -0.55, dw: 1.7 });
}

// ── 스웨터 ──────────────────────────────────────────────
export function paintSweater(at, P) {
	base(at, 'torso', KNIT);
	base(at, 'sleeve', KNIT);
	base(at, 'knit', KNIT);
	const S = P.Sweater;

	// 몸통 골: 가로 단면(타원)에서 같은 간격이 되도록 각도를 고른다
	const half = 0.5;
	const N = 38;
	const body = cellPen(at, (u, v) => px('torso', u, v));
	const RX = 0.1285;
	const angle = (k) => {
		// 둘레 길이 비율 → 방위각
		let L = 0;
		const n = 300;
		const pt = (t) => [Math.sin(t) * RX, Math.cos(t) * (t < Math.PI / 2 ? 0.13 : 0.09)];
		const seg = [];
		for (let i = 0; i < n; i++) {
			const [a, b] = [pt((i / n) * Math.PI), pt(((i + 1) / n) * Math.PI)];
			const d = Math.hypot(a[0] - b[0], a[1] - b[1]);
			seg.push(d);
			L += d;
		}
		let s = 0;
		for (let i = 0; i < n; i++) {
			if (s + seg[i] >= k * L) {
				const [x, z] = pt(((i + (k * L - s) / seg[i]) / n) * Math.PI);
				return Math.atan2(x, z);
			}
			s += seg[i];
		}
		return Math.PI;
	};
	const REF = 1.12;
	const wide = (y) => torso(Math.PI / 2, y)[0];
	for (let i = 0; i < N; i++) {
		const a = angle((i + half) / N);
		const x = torso(a, REF)[0];
		const line = [];
		for (let j = 0; j <= 26; j++) {
			const y = lerp(0.972, 1.3, j / 26);
			// 허리에서는 몸을 따라 모이고, 가슴 위로는 정면에서 봤을 때 곧게 올라간다
			let q = a;
			if (y > REF) {
				if (x > Math.min(0.1195, wide(y) * 0.985)) break; // 소매에 가려지는 옆줄은 겨드랑이에서 끝낸다
				let [lo, hi] = a < Math.PI / 2 ? [0, Math.PI / 2] : [Math.PI, Math.PI / 2];
				for (let k = 0; k < 22; k++) {
					q = (lo + hi) / 2;
					if (torso(q, y)[0] < x) lo = q;
					else hi = q;
				}
			}
			line.push([q / Math.PI, torsoV(y)]);
		}
		rib(body, line, 3.1);
	}

	// 소매 골 — 팔을 따라 곧게
	const sleeve = cellPen(at, (u, v) => px('sleeve', u, v));
	for (let i = 0; i < 31; i++) {
		const u = (i + 0.5) / 31;
		rib(sleeve, [[u, 0.225 - 0.05 * Math.sin(u * Math.PI * 2) ** 2], [u, 0.6], [u, 1]], 3.1);
	}
	// 어깨 위: 이음선과 나란한 산 모양 골
	const seam = (v0) => Array.from({ length: 25 }, (_, i) => {
		const u = i / 24;
		return [u, v0 - 0.062 * Math.pow(Math.abs(Math.sin(u * Math.PI)), 0.9) * (v0 / 0.235)];
	});
	for (const v of [0.045, 0.092, 0.139]) rib(sleeve, seam(v), 3);
	sleeve.line([[0, 0], [0, 0.22]], 4.2, KNIT_RIB, { ends: [1, 1], alpha: 0.8, d: -0.6 });
	sleeve.line([[1, 0], [1, 0.22]], 4.2, KNIT_RIB, { ends: [1, 1], alpha: 0.8, d: -0.6 });
	sleeve.line(seam(0.235), 4.6, '#3f2822', { ends: [1, 1], alpha: 0.9, d: -0.9, dw: 1.6 });
	sleeve.line(seam(0.2), 3.2, '#4a3029', { ends: [1, 1], alpha: 0.75, d: -0.6 });

	// 옷깃 골(위쪽 절반) · 소매단 골(아래쪽 절반)
	const knit = cellPen(at, (u, v) => px('knit', u, v));
	for (let i = 0; i < 8; i++) knit.line([[(i + 0.5) / 8, 0.05], [(i + 0.5) / 8, 0.41]], 4.4, KNIT_RIB, { alpha: 0.7, ends: [0.5, 0.8], d: -0.6, dw: 1.6 });
	knit.line([[0, 0.425], [1, 0.425]], 9, '#432b24', { ends: [1, 1], alpha: 0.85, d: -0.8 });
	knit.line([[0, 0.032], [1, 0.032]], 5, '#866a59', { ends: [1, 1], alpha: 0.8 });
	for (let i = 0; i < 22; i++) knit.line([[(i + 0.5) / 22, 0.52], [(i + 0.5) / 22, 0.96]], 2.8, KNIT_RIB, { alpha: 0.72, ends: [0.8, 0.8], d: -0.6, dw: 1.6 });
	// 소매단에서 몸을 향한 쪽 그늘
	knit.fill([[[0.6, 0.5], [0.66, 0.6], [0.7, 0.76], [0.64, 0.9], [0.6, 1]], { corner: true, pts: [[0.6, 1], [1, 1], [1, 0.5], [0.6, 0.5]] }], KNIT_DARK, { alpha: 0.8, d: -0.2 });

	// ── 접힌 그늘 ──
	const dark = (duo, curves, alpha = 0.9, d = -0.35) => duo.fill(curves, KNIT_DARK, { alpha, d });
	const armFront = (duo) => {
		// 겨드랑이에서 안쪽으로 흐르는 큰 그늘(밝은 섬 하나를 남긴다)
		dark(duo, [[[136, 1233], [141, 1214], [137, 1192], [141, 1172], [148, 1150]], [[148, 1150], [146, 1126], [148, 1104], [156, 1092]], [[156, 1092], [161, 1108], [158, 1128], [161, 1141]], [[161, 1141], [169, 1127], [171, 1108], [167, 1080], [163, 1056], [167, 1038], [181, 1027]], [[181, 1027], [184, 1008], [193, 990], [198, 978]], corner([198, 978], [150, 960], [100, 1040], [122, 1150]), [[122, 1150], [125, 1190], [130, 1218], [136, 1233]]]);
		// 팔꿈치에서 접힌 고리
		dark(duo, [[[178, 1024], [190, 1043], [203, 1063], [215, 1080], [228, 1086], [239, 1081], [246, 1070]], [[246, 1070], [240, 1056], [228, 1047], [210, 1040], [196, 1033], [178, 1024]]]);
		duo.fill([[[211, 1049], [217, 1062], [226, 1070], [233, 1066], [231, 1056], [222, 1050], [211, 1049]]], mixHex(KNIT, KNIT_DARK, 0.35), { alpha: 0.95, d: 0.2 });
		// 소매단 위에 고이는 주름
		dark(duo, [[[196, 980], [208, 997], [222, 1012], [236, 1023], [250, 1030]], [[250, 1030], [240, 1019], [230, 1010]], [[230, 1010], [246, 1016], [262, 1020], [280, 1022]], corner([280, 1022], [280, 1010], [196, 970])]);
		// 바깥 윤곽 쪽 얕은 주름
		dark(duo, [[[200, 1158], [208, 1138], [226, 1112]], [[226, 1112], [214, 1122], [205, 1138], [200, 1158]]], 0.7);
	};
	stage(at, S, 'front', 'sleeve', armFront, { half: 1, fade: [0.12, 0.3] });
	stage(at, S, 'back', 'sleeve', armFront, { half: 1, fade: [0.12, 0.3] });
	stage(at, S, 'left', 'sleeve', (duo) => {
		// 옆에서 본 소매: 앞쪽 비스듬한 그늘, 가운데 소시지 주름, 뒤 윤곽 그늘
		dark(duo, [[[-26, 1172], [-17, 1140], [-6, 1106], [4, 1078], [14, 1058]], [[14, 1058], [20, 1080], [12, 1100], [2, 1112], [-10, 1138], [-26, 1172]]]);
		dark(duo, [[[10, 1026], [-6, 1042], [-22, 1057], [-38, 1067], [-49, 1068], [-53, 1061]], [[-53, 1061], [-46, 1053], [-30, 1046], [-14, 1035], [0, 1026], [10, 1026]]], 0.95, -0.5);
		dark(duo, [[[-60, 1040], [-74, 1047], [-88, 1044], [-104, 1046]], [[-104, 1046], [-104, 1026], [-84, 1022], [-68, 1028], [-60, 1040]]], 0.8);
		dark(duo, [[[16, 982], [-6, 998], [-30, 1006], [-56, 1007], [-80, 998], [-100, 984]], corner([-100, 984], [-100, 960], [16, 960])], 0.9);
		dark(duo, [[[-90, 1244], [-80, 1206], [-69, 1172], [-66, 1142], [-72, 1112], [-83, 1082], [-100, 1054]], corner([-100, 1054], [-125, 1100], [-120, 1230], [-90, 1244])], 0.75);
	}, { half: 1, fade: [0.4, 0.6], from: 0.1 });

	// 몸통: 앞치마 옆으로 보이는 옆구리와 등
	stage(at, S, 'left', 'torso', (duo) => {
		dark(duo, [[[70, 1136], [58, 1112], [44, 1096], [38, 1112], [31, 1140], [34, 1166], [38, 1184], [30, 1206], [20, 1226]], corner([20, 1226], [-40, 1226], [-40, 990], [120, 990], [90, 1100])]);
	}, { half: 1, fade: [0.2, 0.4] });
	stage(at, S, 'back', 'torso', (duo) => {
		dark(duo, [[[-62, 1068], [-34, 1056], [0, 1051], [34, 1056], [62, 1070]], [[62, 1070], [36, 1041], [0, 1031], [-36, 1041], [-62, 1068]]], 0.75);
		dark(duo, [[[128, 1240], [123, 1180], [120, 1110], [111, 1062], [92, 1028], [66, 1017], [34, 1021], [0, 1012], [-20, 1014]], corner([-20, 1014], [-20, 940], [150, 940], [150, 1200]), [[150, 1200], [140, 1222], [128, 1240]]], 0.88);
		dark(duo, [[[2, 1026], [30, 1033], [58, 1032]], [[58, 1032], [32, 1024], [2, 1026]]], 0.6);
	}, { half: 1, fade: [0.05, 0.3] });
}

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
		const dark = '#432f28';
		// 세로로 흐르는 옅은 결
		for (let i = 0; i < 9; i++) {
			const t = 0.06 + r() * 0.88;
			const y = 560 + r() * 260;
			pen.line([[t, y + 120 + r() * 90], [t + 0.01, y]], 3 + r() * 5, r() < 0.5 ? '#6e5445' : '#5a4337', { alpha: 0.35, ends: [0, 0] });
		}
		const stripe = (e, sgn, w0, w1) =>
			duo.fill([corner([e, 990]), [[e + sgn * w0, 990], [e + sgn * lerp(w0, w1, 0.35), 800], [e + sgn * lerp(w0, w1, 0.8), 640], [e + sgn * w1, 520]], corner([e, 520], [e, 990])], dark, { d: -0.45 });
		const wedge = (e, sgn, w, top) => duo.fill([[[e + sgn * 0.12, top], [e + sgn * (0.12 + w * 0.35), 640], [e + sgn * (0.12 + w), 520]], corner([e, 520], [e + sgn * 0.12, top])], '#533d32', { alpha: 0.9, d: -0.12 });
		if (c === 0) {
			wedge(0.16, 1, 0.16, 700);
			duo.line([[0.016, 990], [0.016, 520]], 3, '#2f1a15', { ends: [1, 1], alpha: 0.9 });
		} else if (c === 3) {
			stripe(0, 1, 0.12, 0.2);
			stripe(1, -1, 0.12, 0.2);
		} else {
			wedge(0, 1, c === 1 ? 0.3 : 0.2, c === 1 ? 705 : 660);
			stripe(0, 1, 0.13, c === 1 ? 0.17 : 0.2);
		}
		if (c) duo.line([[0.012, 990], [0.012, 520]], 6, '#24110d', { ends: [1, 1], d: -0.8 });
		if (c !== 0 || true) {
			duo.line([[0.985, 990], [0.985, 520]], 3.4, '#33201a', { ends: [1, 1], alpha: 0.95 });
			pen.line([[0.945, 960], [0.945, 530]], 3, '#7a5e4e', { ends: [0.2, 1], alpha: 0.75 });
		}
		if (c === 3) duo.line([[0.988, 990], [0.988, 520]], 6, '#24110d', { ends: [1, 1], d: -0.8 });
		// 허리띠가 드리운 그늘과 허릿단
		pen.area(corner([0, 1000], [1, 1000], [1, 964.5], [0, 964.5])).fill('#3a2620', 0.85);
		// 밑단 박음질
		pen.line([[0, 541], [1, 541]], 2, '#4d382e', { ends: [1, 1], alpha: 0.8 });
		if (strip) {
			// 앞치마 밑단이 치마에 드리운 그늘. 주름 턱마다 조금씩 어긋난다
			const low = [606, 607, 610, 616][k - 4];
			const top = STRIP * 1000 + 5;
			pen.area(corner([-0.05, top], [1.05, top], [1.05, low + 3]), [[1.05, low + 3], [0.6, low + 0.5], [0.2, low - 2], [-0.05, low - 1]]).fill('#21100d', 0.34);
		}
		for (const x of [at.color, at.relief]) x.restore();
	}
}

// ── 앞치마 ──────────────────────────────────────────────
function flour(duo, x, y, rx, ry, seed, tilt = 0, n = 46) {
	// 밀가루가 묻은 자국: 가운데는 뽀얗고 가장자리는 붓 자국처럼 갈라진다
	const r = rng(seed);
	const c = Math.cos(tilt);
	const s = Math.sin(tilt);
	for (let i = 0; i < 5; i++) duo.c.blot(x + (r() - 0.5) * rx, y + (r() - 0.5) * ry * 0.8, rx * (0.5 + r() * 0.35), ry * (0.5 + r() * 0.35), '#fffdf8', 0.5);
	for (let i = 0; i < n; i++) {
		const a = r() * Math.PI * 2;
		const q = Math.pow(r(), 0.6);
		const u = Math.cos(a) * q * rx;
		const v = Math.sin(a) * q * ry;
		const k = (1 - q) * 0.75 + 0.2;
		const l = (0.25 + r() * 0.5) * rx;
		const X = x + u * c - v * s;
		const Y = y + u * s + v * c;
		duo.c.line([[X - l * 0.5 * c, Y - l * 0.5 * s], [X + l * 0.5 * c, Y + l * 0.5 * s]], (2 + r() * 5) * 1.6, '#fffdf8', { alpha: 0.26 * k + 0.1, ends: [0, 0] });
	}
	for (let i = 0; i < n * 0.7; i++) {
		const a = r() * Math.PI * 2;
		const q = 0.5 + r() * 0.75;
		duo.c.blot(x + Math.cos(a) * q * rx, y + Math.sin(a) * q * ry, 1 + r() * 2.2, 1 + r() * 2.2, '#fffdf8', 0.8 * r());
	}
}

export function paintApron(at, P) {
	base(at, 'apron', LINEN);
	base(at, 'bib', LINEN);
	base(at, 'pocket', LINEN);
	base(at, 'cloth', LINEN);

	const soft = (duo, curves, alpha = 0.85, d = -0.18) => duo.fill(curves, LINEN_SOFT, { alpha, d });
	const dark = (duo, curves, alpha = 0.9, d = -0.3) => duo.fill(curves, LINEN_DARK, { alpha, d });

	stage(at, P.ApronSkirt, 'front', 'apron', (duo) => {
		// 넓게 깔린 옅은 접힘
		soft(duo, [[[-57, 818], [-34, 797], [-6, 779], [8, 770]], [[8, 770], [2, 751], [12, 726], [6, 703]], [[6, 703], [-10, 705], [-26, 731], [-42, 768], [-57, 818]]], 0.8);
		soft(duo, [[[-156, 852], [-138, 800], [-131, 750], [-126, 700], [-116, 640]], corner([-116, 640], [-200, 640], [-190, 760], [-156, 852])], 0.7);
		soft(duo, [[[122, 762], [131, 752], [134, 700], [143, 640]], corner([143, 640], [110, 640]), [[110, 640], [107, 690], [113, 728], [122, 762]]], 0.95);
		soft(duo, [[[160, 822], [152, 760], [146, 700], [150, 640]], corner([150, 640], [210, 640], [190, 822])], 0.75);
		// 허리에서 잡힌 주름
		for (const s of [1, -1]) {
			const m = (pts) => pts.map(([x, y]) => [x * s, y]);
			dark(duo, [m([[104, 990], [101, 962], [93, 922], [83, 882]]), m([[83, 882], [92, 896], [101, 922], [112, 950]]), m([[112, 950], [124, 930], [138, 898], [150, 862]]), m([[150, 862], [150, 884], [138, 920], [124, 958], [118, 990]])]);
			dark(duo, [m([[96, 978], [76, 958], [52, 944], [24, 935]]), m([[24, 935], [50, 938], [74, 949], [92, 966], [98, 974]])], 0.8);
			soft(duo, [m([[70, 976], [58, 940], [54, 905]]), m([[54, 905], [64, 938], [80, 972]])], 0.5);
		}
		dark(duo, [[[-62, 990], [-30, 972], [0, 970], [30, 972], [62, 990]], [[62, 990], [44, 968], [0, 961.5], [-44, 968], [-62, 990]]], 0.6);
		// 밀가루 자국
		flour(duo, -104, 852, 34, 34, 5, 0.6, 60);
		flour(duo, -98, 700, 34, 42, 9, 1.2, 60);
		flour(duo, 78, 826, 74, 17, 12, 0.66, 70);
		flour(duo, 50, 790, 52, 8, 13, 0.66, 30);
		flour(duo, 96, 670, 40, 20, 21, 0.4, 44);
		flour(duo, 62, 918, 16, 14, 33, 0.9, 14);
		flour(duo, -62, 912, 14, 10, 34, 0.9, 10);
		flour(duo, 108, 742, 12, 12, 35, 0.9, 10);
	}, { fade: [0.04, 0.2] });
	for (const side of ['left', 'right'])
		stage(at, P.ApronSkirt, side, 'apron', (duo) => {
			dark(duo, [[[20, 985], [44, 955], [62, 920], [88, 884]], [[88, 884], [74, 926], [58, 958], [48, 990]]], 0.75);
			dark(duo, [[[44, 982], [76, 962], [116, 942]], [[116, 942], [78, 957], [44, 975]]], 0.7);
		}, { fade: [0.6, 0.8] });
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
			dark(duo, [m([[114, 1138], [97, 1122], [78, 1112]]), m([[78, 1112], [77, 1086], [71, 1062], [80, 1042]]), m([[80, 1042], [88, 1064], [98, 1086], [104, 1062], [110, 1046]]), corner(...m([[110, 1046], [130, 1046], [130, 1138]]))], 0.72);
			// 허리띠 위로 부푼 주름
			dark(duo, [m([[130, 1038], [112, 1022], [92, 1014], [74, 1021], [58, 1019], [42, 1009], [24, 1000], [0, 997]]), corner(...m([[0, 997], [0, 985], [140, 985], [130, 1038]]))], 0.95);
		}
		// 주머니 아래 그늘
		dark(duo, [corner([-66, 1052], [70, 1052]), [[70, 1052], [50, 1042], [0, 1039], [-46, 1042], [-66, 1052]]], 0.75);
		flour(duo, -86, 1036, 18, 10, 51, 0.2, 20);
	}, { fade: [0.04, 0.2] });
	for (const side of ['left', 'right'])
		stage(at, P.Bib, side, 'bib', (duo) => {
			dark(duo, [[[92, 1130], [80, 1112], [70, 1080], [58, 1052], [40, 1034]], [[40, 1034], [30, 1040], [54, 1086], [68, 1130]]], 0.75);
			dark(duo, [[[128, 1012], [98, 1023], [70, 1014], [40, 1020], [16, 1018]], corner([16, 1018], [16, 985], [128, 985])], 0.95);
		}, { fade: [0.65, 0.85] });
	const bib = P.Bib.stitch;
	const bs = cellPen(at, (u, v) => px('bib', ...bib(u, v)));
	for (const u of [0.035, 0.965]) bs.line(Array.from({ length: 16 }, (_, i) => [u, 0.12 + (i / 15) * 0.87]), 2, '#c4b099', st);
	bs.line(Array.from({ length: 16 }, (_, i) => [0.02 + (i / 15) * 0.96, 0.958]), 2.2, '#b9a48e', st);
	for (const u of [0.003, 0.997]) bs.line(run(20, (t) => [u, 0.03 + t * 0.97]), 4.6, EDGE, rimLine);
	bs.line(run(24, (t) => [t, 0.996]), 4.8, EDGE, rimLine);

	// 주머니
	stage(at, P.Pocket, 'front', 'pocket', (duo) => {
		dark(duo, [[[-80, 1112], [-52, 1097], [-28, 1078]], [[-28, 1078], [-27, 1092], [-35, 1104]], [[-35, 1104], [-20, 1094], [-6, 1079], [2, 1071], [14, 1069]], corner([14, 1069], [17, 1040], [-80, 1040])], 0.78);
		dark(duo, [[[18, 1072], [27, 1082], [32, 1096]], [[32, 1096], [38, 1080], [50, 1069], [80, 1064]], corner([80, 1064], [80, 1040], [17, 1040])], 0.66);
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
export function paintSocks(at, P) {
	const sock = (cell, color, line, shade, top, cuff, n) => {
		base(at, cell, color);
		const duo = cellPen(at, (u, y) => px(cell, u, (top - y) / (top - 70)));
		for (let i = 0; i < n; i++) {
			const u = (i + 0.5) / n;
			duo.line([[u, top], [u, top - cuff + 2]], 3.2, line, { ends: [0.9, 0.5], alpha: 0.75, d: -0.55, dw: 1.5 });
		}
		duo.line(Array.from({ length: 21 }, (_, i) => [i / 20, top - cuff - 0.8 + Math.sin(i * 1.7) * 0.7]), 4, shade, { ends: [1, 1], alpha: 0.9, d: -0.5 });
		duo.line([[0, top - 1.4], [1, top - 1.4]], 3, mixHex(color, '#ffffff', 0.3), { ends: [1, 1], alpha: 0.8 });
	};
	sock('sockA', '#f2e9da', '#cfc1ae', '#cfc1ae', 317, 42, 22);
	sock('sockB', '#a1705660'.slice(0, 7), '#7d523d', '#7d523d', 251, 33, 24);

	const A = '#d3c6b3';
	const B = '#7f543f';
	const cream = (duo, m) => {
		const f = (...c) => duo.fill(c.map((q) => q.map(([x, y]) => [m(x), y])), A, { alpha: 0.9, d: -0.35 });
		f([[104, 262], [97, 253], [90, 243]], [[90, 243], [98, 249], [104, 262]]);
		f([[74, 220], [62, 206], [47, 194]], [[47, 194], [46, 186], [58, 192], [68, 203], [74, 220]]);
		f([[93, 207], [87, 194], [78, 186]], [[78, 186], [90, 188], [93, 207]]);
		f([[94, 168], [78, 171], [60, 170]], [[60, 170], [72, 161], [84, 158], [94, 168]]);
		f([[42, 172], [56, 164], [71, 151]], [[71, 151], [56, 145], [42, 143], [42, 172]]);
		f([[106, 162], [96, 154], [83, 149]], [[83, 149], [94, 142], [106, 138], [106, 162]]);
		f([[90, 136], [74, 140], [52, 130]], [[52, 130], [72, 134], [90, 136]]);
		f([[100, 126], [84, 124], [70, 116]], [[70, 116], [88, 117], [104, 114], [100, 126]]);
	};
	const brown = (duo, m) => {
		const f = (...c) => duo.fill(c.map((q) => q.map(([x, y]) => [m(x), y])), B, { alpha: 0.88, d: -0.35 });
		f([[42, 196], [54, 183], [72, 182], [97, 197]], [[97, 197], [82, 181], [64, 171], [40, 170], [42, 196]]);
		f([[110, 192], [92, 176], [72, 162]], [[72, 162], [92, 159], [110, 166], [110, 192]]);
		f([[62, 158], [79, 159], [96, 152]], [[96, 152], [78, 150], [62, 158]]);
		f([[40, 152], [56, 147], [71, 143]], [[71, 143], [56, 138], [40, 135], [40, 152]]);
		f([[84, 144], [100, 149], [112, 151]], [[112, 151], [112, 136], [96, 139], [84, 144]]);
		f([[57, 126], [75, 131], [92, 124]], [[92, 124], [75, 126], [57, 126]]);
		f([[42, 122], [56, 116], [68, 108]], [[68, 108], [42, 104], [42, 122]]);
		f([[104, 126], [92, 116], [82, 109]], [[82, 109], [108, 104], [104, 126]]);
	};
	const F = { fade: [0.15, 0.35] };
	stage(at, P.SockCreamR, 'front', 'sockA', (d) => cream(d, (x) => -x), F);
	stage(at, P.SockCreamR, 'back', 'sockA', (d) => cream(d, (x) => x - 149), F);
	stage(at, P.SockBrown, 'front', 'sockB', (d) => brown(d, (x) => x), F);
	stage(at, P.SockBrown, 'back', 'sockB', (d) => brown(d, (x) => 149 - x), F);
	// 옆면은 정면 무늬를 z축으로 옮겨 어긋나지 않게 채운다
	const G = { fade: [0.62, 0.8] };
	for (const v of ['left', 'right']) {
		stage(at, P.SockCreamR, v, 'sockA', (d) => cream(d, (x) => (v === 'left' ? 1 : -1) * (x - 76) * 1.05 - 26), G);
		stage(at, P.SockBrown, v, 'sockB', (d) => brown(d, (x) => (v === 'left' ? -1 : 1) * (x - 76) * 1.05 - 26), G);
	}
}
