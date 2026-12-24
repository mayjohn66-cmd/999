// 얼굴 살갗의 면 — 눈과 입은 고리 모양으로 감싸고, 턱선에는 면의 모서리를 맞춘다.
// 머릿속 한 점에서 본 방향(방위각, 높이각)으로 판을 짠 뒤 얼굴 입체(face.js) 위에 내려놓는다.
// 오른쪽 절반(+x)만 짜서 뒤집어 붙인다.
import { Part } from '../mesh.js';
import { INK, swatch, uv } from '../atlas.js';
import { clamp, curve, deg, gauss, lerp, mix, norm, smooth } from '../util.js';
import { CORE, EDGE, eyeRim, field, FRONT, front, MOUTH, MOUTH_END, ray, WIDTH } from './face.js';

export const SKIN_SHADE = [0.855, 0.697, 0.715];
/** 얼굴은 옆에서 봐도 쉽게 그늘지지 않게 한다(음수일수록 밝게 남는다). */
export const FACE_LIT = -0.15;
export const SKIN_INK = INK.skin;

// ── 얼굴 칸의 UV: 가로는 머리 축에서 본 각도, 세로는 높이 ──
const A_MAX = 64;
/** 얼굴 가운데는 매끈한 겉틀의 깊이로 대신한다. 코와 입술의 높낮이에 그림이 구겨지지 않는다 */
function plain(x, y, z) {
	const ax = Math.abs(x);
	const k = z < 40 ? 1 : smooth(14, 34, ax);
	return k === 1 ? z : lerp(FRONT(Math.max(y, 1350)) - (ax * ax) / 95, z, k);
}
export function faceUV(p) {
	const a = (Math.atan2(p[0] * 1000, plain(p[0] * 1000, p[1] * 1000, p[2] * 1000) + 30) * 180) / Math.PI;
	const s = Math.sign(a);
	const f = Math.abs(a) <= A_MAX ? (0.93 * Math.abs(a)) / A_MAX : 0.93 + (0.07 * (Math.abs(a) - A_MAX)) / (180 - A_MAX);
	const y = p[1];
	let v;
	if (y > 1.525) v = 0.03 - (0.03 * (y - 1.525)) / 0.08;
	else if (y < 1.335) v = 1;
	else v = 0.03 + (0.96 * (1.525 - y)) / 0.19;
	return [0.5 + 0.5 * s * f, clamp(v)];
}
// 그림은 점을 수만 개 찍으므로 표면 깊이를 2 mm 간격 표로 만들어 두고 읽는다
const [DW, DH] = [46, 96];
const DEPTH = Array.from({ length: DW * DH }, (_, i) => front((i % DW) * 2, 1340 + Math.floor(i / DW) * 2));
function depth(x, y) {
	const u = clamp(Math.abs(x) / 2, 0, DW - 1.001);
	const v = clamp((y - 1340) / 2, 0, DH - 1.001);
	const [i, j] = [Math.floor(u), Math.floor(v)];
	const at = (a, b) => DEPTH[b * DW + a];
	return lerp(lerp(at(i, j), at(i + 1, j), u - i), lerp(at(i, j + 1), at(i + 1, j + 1), u - i), v - j);
}
/** 정면 좌표(mm) → 얼굴 칸 0~1 좌표. 그림 그릴 때 쓴다. */
export const faceXY = (x, y) => faceUV([x / 1000, y / 1000, depth(x, y) / 1000]);
/** 옆에서 본 (z, y)(mm) → 얼굴 칸 0~1 좌표. s = +1이면 캐릭터의 왼쪽 볼 */
export function faceSide(s, z, y) {
	let [lo, hi] = [40, 88];
	for (let i = 0; i < 20; i++) {
		const x = (lo + hi) / 2;
		if (depth(x, y) > z) lo = x;
		else hi = x;
	}
	return faceUV([(s * lo) / 1000, y / 1000, z / 1000]);
}

/** 얼굴용 구형 법선: 코·턱에 지저분한 그늘이 생기지 않는다. */
export function faceNormal(p, n) {
	const s = norm([p[0] * 1.12, (p[1] - 1.45) * 0.42, p[2] + 0.028]);
	const k = 0.93 * smooth(-0.05, 0.02, p[2]);
	return norm(mix(n, s, k));
}

// ── 판 짜기 ─────────────────────────────────────────────
const AZ = [0, 1.2, 2.5, 3.9, 5.5, 7.5, 10.2, 12.9, 15.6, 19.5, 24, 28.5, 33, 37.5, 42, 47, 52, 57.5, 63, 70.5, 79, 89, 100, 112, 125, 139, 153, 166.5, 180];
const NC = AZ.length - 1;
const EYE_COL = [5, 18]; // 눈 고리의 바깥 틀이 놓이는 세로줄
const LIP_COL = 8; // 입 고리의 바깥 틀
const THIN = 19; // 이 줄 뒤(관자놀이 뒤)로는 가로줄을 셋에 하나만 남긴다

// 가로줄: 정수리 틀 → 눈썹 → 코 밑 → 입 → 턱선 → 목 안쪽. 값은 얼굴 한가운데에서의 높이각
const CROWN = [52, 43, 34.5, 26.5, 19, 12.5];
const EYES = [6.5, 3.2, 0.2, -2.6, -5.2, -7.6, -9.8, -11.8, -13.6, -15.2, -16.8, -18.4, -19.75, -20.9, -22, -23.2]; // -19.75가 코끝
const LOWER = [-24.5, -25.9, -27.4, -29, -30.6, -32.2, -33.8, -35.4, -37.1, -38.8, -40.4, -42.1, -43.8, -45.5, -47.6, -49.8, -52.1];
const UNDER = [0, 0.2, 0.4, 0.6, 0.79, 0.95, 1]; // 턱선에서 목 안쪽까지의 가로줄
const CHIN = UNDER.length - 1;
const J = { brow: CROWN.length, nose: CROWN.length + EYES.length, lip: [CROWN.length + EYES.length + 3, CROWN.length + EYES.length + 13], jaw: CROWN.length + EYES.length + LOWER.length };
J.end = J.jaw + CHIN;
const EYE_MID = J.brow + 6; // 눈꼬리 높이의 줄

const angle = (y, r) => (Math.atan2(y, r) * 180) / Math.PI;
/** 방위각 → 턱선의 높이각. 귀 뒤로는 뒤통수 밑선을 따라간다 */
const JAW = curve([
	[0, -54.8],
	...[1344.6, 1347, 1351.5, 1358, 1363, 1370, 1379, 1388, 1396].map((y) => [angle(WIDTH(y), EDGE(y)), angle(y - CORE, Math.hypot(WIDTH(y), EDGE(y)))]),
	[104, -36], [113, -32.5], [126, -31.5], [146, -35], [180, -37],
]);
/** 볼 위쪽 줄. 귀 쪽으로 갈수록 올라가 줄들이 귀로 고르게 모인다 */
const CHEEK = curve([[0, -24.5], [40, -24.5], [63, -23], [79, -19.5], [100, -14], [180, -14]]);
const INNER = curve([[0, -77], [60, -73], [90, -69], [120, -67.5], [150, -65.5], [180, -64.5]]);

function height(j, az) {
	if (j < J.brow) return CROWN[j];
	const [top, mid, low] = [EYES[0], CHEEK(az), JAW(az)];
	if (j < J.nose) return lerp(top, mid, (top - EYES[j - J.brow]) / (top - LOWER[0]));
	if (j < J.jaw) return lerp(mid, low, (LOWER[0] - LOWER[j - J.nose]) / (LOWER[0] - JAW(0)));
	return lerp(low, INNER(az), UNDER[j - J.jaw]);
}
/** 이마 위로 갈수록 세로줄 간격을 고르게 편다. 정수리를 네모난 판으로 덮기 위해서다 */
const spread = (i, j) => (j >= J.brow ? AZ[i] : lerp(AZ[i], (i * 180) / NC, smooth(EYES[0], CROWN[0], CROWN[j])));
const toDir = (az, el) => {
	const [a, e] = [deg(az), deg(el)];
	return [Math.sin(a) * Math.cos(e), Math.sin(e), Math.cos(a) * Math.cos(e)];
};

/** 절반의 판: 점(방향)과 사각형 */
function layout() {
	const D = []; // 방향
	const fixed = []; // 고정된 점은 고르게 펼 때 움직이지 않는다
	const Q = [];
	const put = (d, hold = false) => {
		D.push(d);
		fixed.push(hold);
		return D.length - 1;
	};
	const face = (a, b, c, d, deep = null) => Q.push({ q: [a, b, c, d], deep });
	const soft = new Set();

	const inEye = (i, j) => i > EYE_COL[0] && i < EYE_COL[1] && j > J.brow && j < J.nose;
	const inLip = (i, j) => i < LIP_COL && j > J.lip[0] && j < J.lip[1];
	const thin = (i, j) => i > THIN && j > J.brow && j < J.jaw && (j - J.brow) % 3 !== 0;
	const id = [];
	for (let j = 0; j <= J.end; j++) {
		id.push([]);
		for (let i = 0; i <= NC; i++) {
			if (inEye(i, j) || inLip(i, j) || thin(i, j)) {
				id[j].push(-1);
				continue;
			}
			id[j].push(put(toDir(spread(i, j), height(j, AZ[i])), true));
		}
	}
	const cell = (i, j) => (i >= EYE_COL[0] && i < EYE_COL[1] && j >= J.brow && j < J.nose) || (i < LIP_COL && j >= J.lip[0] && j < J.lip[1]);
	for (let j = 0; j < J.end; j++)
		for (let i = 0; i < NC; i++) {
			if (cell(i, j)) continue;
			const deep = j < J.jaw ? null : AZ[i] < 40 && j > J.jaw + 2 ? 'skinDeep' : 'skinShade'; // 턱 밑은 목에 닿는 안쪽만 검다
			if (i >= THIN && j >= J.brow && j < J.jaw) {
				const m = (j - J.brow) % 3;
				if (m) continue;
				if (i > THIN) {
					face(id[j + 3][i], id[j + 3][i + 1], id[j][i + 1], id[j][i]);
					continue;
				}
				// 세 칸을 한 칸으로 줄이는 이음
				const [a, b, c, d, e, f] = [id[j][i], id[j + 1][i], id[j + 2][i], id[j + 3][i], id[j][i + 1], id[j + 3][i + 1]];
				const at = (k, t) => norm(mix(mix(D[a], D[d], k), mix(D[e], D[f], k), t));
				const [u, v] = [put(at(0.36, 0.46)), put(at(0.64, 0.46))];
				face(b, u, e, a);
				face(c, v, u, b);
				face(d, f, v, c);
				face(v, f, e, u);
				continue;
			}
			face(id[j + 1][i], id[j + 1][i + 1], id[j][i + 1], id[j][i], deep);
		}

	/** 안쪽 고리(점 목록)와 바깥 틀 사이를 고리로 채운다. closed면 한 바퀴를 닫는다 */
	const rings = (inner, loop, ts, closed) => {
		const n = loop.length;
		const rows = ts.map((t, k) => loop.map((out, i) => (t === 1 ? out : put(norm(mix(inner[i], D[out], t)), k < (closed ? 1 : 3)))));
		if (!closed) for (let i = 0; i < n >> 1; i++) rows[0][n - 1 - i] = rows[0][i]; // 다문 입은 틈 없이 맞물린다
		for (let k = 0; k < ts.length - 1; k++)
			for (let i = 0; i < (closed ? n : n - 1); i++) {
				const m = (i + 1) % n;
				face(rows[k][i], rows[k][m], rows[k + 1][m], rows[k + 1][i]);
			}
		loop.forEach((v) => soft.add(v));
		return rows;
	};
	const aim = (x, y) => norm([x, y - CORE, front(x, y)]);

	// 눈: 안쪽 눈꼬리 높이에서 시작해 위 → 바깥 → 아래로 한 바퀴
	const eye = [];
	const [e0, e1] = EYE_COL;
	for (let j = EYE_MID; j > J.brow; j--) eye.push(id[j][e0]);
	for (let i = e0; i < e1; i++) eye.push(id[J.brow][i]);
	for (let j = J.brow; j < EYE_MID; j++) eye.push(id[j][e1]);
	const over = eye.length;
	for (let j = EYE_MID; j < J.nose; j++) eye.push(id[j][e1]);
	for (let i = e1; i > e0; i--) eye.push(id[J.nose][i]);
	for (let j = J.nose; j > EYE_MID; j--) eye.push(id[j][e0]);
	rings(eyeRim(over, eye.length - over).map(([x, y]) => aim(x, y)), eye, [0, 0.09, 0.21, 0.37, 0.58, 0.79, 1], true);

	// 입: 가운데 위에서 입꼬리를 돌아 가운데 아래까지. 안쪽 고리는 다문 입술이 만나는 선이다
	const lip = [];
	const [l0, l1] = J.lip;
	for (let i = 0; i < LIP_COL; i++) lip.push(id[l0][i]);
	for (let j = l0; j < l1; j++) lip.push(id[j][LIP_COL]);
	for (let i = LIP_COL; i >= 0; i--) lip.push(id[l1][i]);
	const half = (lip.length - 1) / 2;
	const line = lip.map((_, i) => {
		const x = MOUTH_END * (1 - Math.abs(i / half - 1) ** 1.25);
		return aim(x, MOUTH(x));
	});
	rings(line, lip, [0, 0.08, 0.19, 0.34, 0.54, 0.77, 1], false);

	// 정수리: 네모난 판 하나로 덮는다
	const side = NC / 4; // 한 변의 절반
	const top = [];
	for (let r = 0; r <= side * 2; r++) {
		top.push([]);
		for (let c = 0; c <= side; c++) {
			if (r === 0) top[r].push(id[0][c]);
			else if (r === side * 2) top[r].push(id[0][NC - c]);
			else if (c === side) top[r].push(id[0][side + r]);
			else {
				const [f, b] = [D[id[0][c]], D[id[0][NC - c]]];
				const [w, o] = [D[id[0][side + r]], r / (side * 2)];
				const p = mix(f, b, o);
				top[r].push(put(norm([lerp(p[0], (w[0] * c) / side, 0.7), 1.05, lerp(p[2], w[2], 0.6)])));
			}
		}
	}
	for (let r = 0; r < side * 2; r++) for (let c = 0; c < side; c++) face(top[r][c], top[r][c + 1], top[r + 1][c + 1], top[r + 1][c]);

	// 고르게 펴기: 고리와 그 바깥 틀 한 칸, 이음새만 이웃의 가운데로 조금씩 옮긴다
	const near = D.map(() => new Set());
	for (const { q } of Q) for (let k = 0; k < 4; k++) near[q[k]].add(q[(k + 1) % 4]), near[q[(k + 1) % 4]].add(q[k]);
	const hold = (v) => D[v][0] < 1e-9; // 가운데 줄은 가운데에 남는다
	const nose = new Set();
	for (let j = J.brow + 4; j <= J.lip[0]; j++) for (let i = 0; i <= EYE_COL[0]; i++) if (id[j][i] >= 0) nose.add(id[j][i]);
	const jaw = new Set(id[J.jaw]);
	const crown = new Set(top.flat());
	for (let j = 0; j < J.brow; j++) id[j].forEach((v) => crown.add(v));
	const move = D.map((_, v) => crown.has(v) || ((!fixed[v] || soft.has(v)) && !nose.has(v) && !jaw.has(v)));
	for (let n = 0; n < 60; n++) {
		const next = D.map((d, v) => {
			if (!move[v] || (n > 13 && !crown.has(v))) return d;
			let m = [0, 0, 0];
			for (const w of near[v]) m = m.map((c, k) => c + D[w][k]);
			const o = norm(mix(d, norm(hold(v) ? [0, m[1], m[2]] : m), 0.5));
			return hold(v) ? norm([0, o[1], o[2]]) : o;
		});
		next.forEach((d, v) => (D[v] = d));
	}
	return { D, Q, hem: new Set(id[J.end]) };
}

export function skull() {
	const part = new Part('Face', { shade: SKIN_SHADE, ink: SKIN_INK });
	const { D, Q, hem } = layout();
	// 맨 아랫줄은 목 안으로 숨겨서, 두 겉면이 나란히 만나는 선만 보이게 한다
	const seen = D.map((d) => ray(d)); // 겉면에 놓인 자리(mm)
	const P = seen.map((p, v) => p.map((c, k) => (hem.has(v) ? (k === 1 ? CORE + (c - CORE) * 0.95 : c * 0.8) : c) / 1000));
	const from = []; // 메쉬 정점 → 판의 점
	const nook = (v) => Math.hypot(Math.max((seen[v][0] - MOUTH_END) * 0.62, seen[v][0] - MOUTH_END - 1.5), seen[v][1] - MOUTH(MOUTH_END), Math.min(0, seen[v][2] - 40)); // 입꼬리까지의 거리. 입 안쪽으로는 더 멀리까지 친다
	// 콧등은 옆모습의 윤곽이 되는 한가운데에만 외곽선이 있다. 비스듬히 볼 때 콧대가 먼 쪽 눈에 줄을 긋지 않는다
	const ridge = (v) => (seen[v][2] > 78 && seen[v][1] < 1462 && seen[v][0] < 18 ? 1 - smooth(0.8, 3.2, seen[v][0]) * smooth(1391, 1402, seen[v][1]) : 1);
	const calm = (v) => (seen[v][0] < (seen[v][1] > 1408 ? 70 : 56) && seen[v][1] > 1366 && seen[v][1] < 1480 && seen[v][2] > 30 ? 1 : 0); // 눈 · 코 · 입 둘레
	for (const s of [1, -1]) {
		const seat = new Map();
		const at = (v, dark) => {
			const key = `${dark || ''}${v}`;
			if (!seat.has(key)) {
				const p = [P[v][0] * s, P[v][1], P[v][2]];
				const q = faceUV([P[v][0], p[1], p[2]]);
				if (P[v][0] < 1e-9 && p[2] < 0) q[0] = 1; // 뒤통수 가운데의 이음매
				from.push(v);
				seat.set(key, dark ? part.v(p, swatch(dark), { shade: [1, 1, 1] }) : part.v(p, uv('face', s > 0 ? q[0] : 1 - q[0], q[1]), { line: smooth(3, 9.5, nook(v)) * ridge(v), calm: calm(v), bias: FACE_LIT })); // 입꼬리의 골에는 외곽선 조각이 비치지 않게, 완만하게 없앤다
			}
			return seat.get(key);
		};
		for (const { q, deep: dark } of Q) {
			const f = q.map((v) => at(v, dark));
			part.quad(...(s > 0 ? f : f.reverse()));
		}
	}
	part.normals();
	// 넓은 면은 면 나눔에 흔들리지 않게 입체 식의 기울기를 법선으로 쓴다. 촘촘한 코와 입은 면에서 얻은 값이 더 곱다
	part.H = part.H.map((h, n) => {
		const [x, y, z] = seen[from[n]];
		const q = [Math.sign(part.P[n][0]) * x, y, z];
		const ax = x;
		const corner = 1 - smooth(1.5, 4, Math.hypot(ax - MOUTH_END, q[1] - MOUTH(MOUTH_END))); // 입꼬리
		const wide = q[2] < 40 ? 1 : Math.max(corner, smooth(18, 30, ax));
		if (!wide) return h;
		const slope = norm([0, 1, 2].map((k) => {
			const [a, b] = [-0.35, 0.35].map((e) => field(...q.map((v, i) => (i === k ? v + e : v))));
			return b - a;
		}));
		return norm(mix(h, slope, wide));
	});
	part.N = part.H.map((n, i) => (part.T[i] ? n : faceNormal(part.P[i], n)));
	// 미소: 입꼬리만 살짝 올린다
	part.morph.Smile = part.P.map((p) => {
		const ax = Math.abs(p[0]);
		if (p[2] < 0.03) return [0, 0, 0];
		const k = gauss(ax - 0.0165, 0.0062) * gauss(p[1] - 1.3815, 0.0072);
		const c = gauss(ax - 0.047, 0.015) * gauss(p[1] - 1.408, 0.012);
		return [Math.sign(p[0]) * 0.0012 * k, 0.0034 * k + 0.0016 * c, 0.0004 * c];
	});
	return part;
}
