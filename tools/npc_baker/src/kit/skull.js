// 얼굴 살갗의 면을 짜는 공용 도구 — 눈과 입은 고리 모양으로 감싸고, 턱선에는 면의 모서리를 맞춘다.
// 머릿속 한 점에서 본 방향(방위각, 높이각)으로 판을 짠 뒤 얼굴 입체 위에 내려놓는다.
// 오른쪽 절반(+x)만 짜서 뒤집어 붙인다.
import { Part } from '../mesh.js';
import { clamp, cross, curve, deg, dot, gauss, len, lerp, mix, norm, smooth, sub } from '../util.js';

export const SKIN_SHADE = [0.855, 0.697, 0.715];
/** 얼굴은 옆에서 봐도 쉽게 그늘지지 않게 한다(음수일수록 밝게 남는다). */
export const FACE_LIT = -0.15;

/**
 * 얼굴 하나를 메쉬로 만드는 함수들을 돌려준다.
 * @param A 아틀라스 { INK, swatch, uv }
 * @param F 얼굴 입체 { CORE, FRONT, MOUTH, MOUTH_END, field, front, ray, rimAt, ... } (face.js의 함수들)
 * @param S 얼굴마다 다른 값. 길이는 mm, 각도는 도
 *   uv      { wide: [각도, 그 안쪽의 몫, 바깥쪽의 몫], chin: 턱 밑으로는 이 높이의 깊이를 쓴다, v(y m) → 세로 0~1 }
 *   depth   [시작 높이, 줄 수] 2 mm 간격 깊이 표의 범위
 *   normal  (p m, n) → 툰 그늘에 쓸 법선
 *   az, eyeCol, lipCol, thin      세로줄의 방위각, 눈·입 고리의 바깥 틀이 놓이는 세로줄, 가로줄을 셋에 하나만 남기기 시작하는 세로줄
 *   crown, eyes, lower, under     가로줄의 높이각: 정수리 틀, 눈썹 ~ 코 밑, 코 밑 ~ 턱선, 턱선에서 맨 아랫줄까지의 비율
 *   lipRow  [위, 아래] 입 고리의 틀이 놓이는 lower의 줄, noseRow 콧대로 보고 움직이지 않는 첫 줄, midRow 눈꼬리 높이의 줄(눈썹 줄부터 센다)
 *   jaw, cheek, inner             방위각 → 턱선, 볼 위쪽 줄, 맨 아랫줄의 높이각
 *   deep(방위각, 턱선 아래 몇째 줄) → 단색 칸 이름, null(얼굴 그림을 그대로 쓴다), 또는 다른 칸에 그린 그림 { name, uv(p m), bias 그늘 문턱(값 또는 (p) → 값), calm }
 *   slack(p)  변의 가운데가 실제 얼굴 면에서 떨어져도 되는 거리
 *   hem     [높이, 둘레] 맨 아랫줄을 머릿속 한 점 쪽으로 당기는 비율. 1이면 겉면에 그대로 둔다
 *   tuck(p), ridge(p), calm(p), bias(p)   외곽선 굵기 배율 둘, 멀리서 덜 굵어지는 정도, 그늘 문턱
 *   smile(p m) → 미소 모프의 이동(m)
 */
export function makeSkull(A, F, S) {
	const { INK, swatch, uv } = A;
	const { CORE, field, front, MOUTH, MOUTH_END, ray, rimAt } = F;

	// ── 얼굴 칸의 UV: 가로는 머리 축에서 본 각도, 세로는 높이 ──
	/** 얼굴 가운데는 매끈한 겉틀의 깊이로 대신한다. 코와 입술의 높낮이에 그림이 구겨지지 않는다 */
	function plain(x, y, z) {
		const ax = Math.abs(x);
		const k = z < 40 ? 1 : smooth(14, 34, ax);
		return k === 1 ? z : lerp(F.FRONT(Math.max(y, S.uv.chin)) - (ax * ax) / 95, z, k);
	}
	function faceUV(p) {
		const a = (Math.atan2(p[0] * 1000, plain(p[0] * 1000, p[1] * 1000, p[2] * 1000) + 30) * 180) / Math.PI;
		const s = Math.sign(a);
		const [wide, near, far] = S.uv.wide;
		const f = Math.abs(a) <= wide ? (near * Math.abs(a)) / wide : near + (far * (Math.abs(a) - wide)) / (180 - wide);
		return [0.5 + 0.5 * s * f, clamp(S.uv.v(p[1]))];
	}
	// 그림은 점을 수만 개 찍으므로 표면 깊이를 2 mm 간격 표로 만들어 두고 읽는다
	const [DW, DH] = [46, S.depth[1]];
	const DEPTH = Array.from({ length: DW * DH }, (_, i) => front((i % DW) * 2, S.depth[0] + Math.floor(i / DW) * 2));
	function depth(x, y) {
		const u = clamp(Math.abs(x) / 2, 0, DW - 1.001);
		const v = clamp((y - S.depth[0]) / 2, 0, DH - 1.001);
		const [i, j] = [Math.floor(u), Math.floor(v)];
		const at = (a, b) => DEPTH[b * DW + a];
		return lerp(lerp(at(i, j), at(i + 1, j), u - i), lerp(at(i, j + 1), at(i + 1, j + 1), u - i), v - j);
	}
	/** 정면 좌표(mm) → 얼굴 칸 0~1 좌표. 그림 그릴 때 쓴다. */
	const faceXY = (x, y) => faceUV([x / 1000, y / 1000, depth(x, y) / 1000]);
	/** 옆에서 본 (z, y)(mm) → 얼굴 칸 0~1 좌표. s = +1이면 캐릭터의 왼쪽 볼 */
	function faceSide(s, z, y) {
		let [lo, hi] = [40, 88];
		for (let i = 0; i < 20; i++) {
			const x = (lo + hi) / 2;
			if (depth(x, y) > z) lo = x;
			else hi = x;
		}
		return faceUV([(s * lo) / 1000, y / 1000, z / 1000]);
	}

	// ── 판 짜기 ─────────────────────────────────────────────
	const AZ = S.az;
	const NC = AZ.length - 1;
	const EYE_COL = S.eyeCol;
	const LIP_COL = S.lipCol;
	const THIN = S.thin;
	const [CROWN, EYES, LOWER, UNDER] = [S.crown, S.eyes, S.lower, S.under];
	const CHIN = UNDER.length - 1;
	const NOSE = CROWN.length + EYES.length;
	const J = { brow: CROWN.length, nose: NOSE, lip: S.lipRow.map((r) => NOSE + r), jaw: NOSE + LOWER.length };
	J.end = J.jaw + CHIN;
	const EYE_MID = J.brow + S.midRow; // 눈꼬리 높이의 줄

	function height(j, az) {
		if (j < J.brow) return CROWN[j];
		const [top, mid, low] = [EYES[0], S.cheek(az), S.jaw(az)];
		if (j < J.nose) return lerp(top, mid, (top - EYES[j - J.brow]) / (top - LOWER[0]));
		if (j < J.jaw) return lerp(mid, low, (LOWER[0] - LOWER[j - J.nose]) / (LOWER[0] - S.jaw(0)));
		return lerp(low, S.inner(az), UNDER[j - J.jaw]);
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
				const deep = j < J.jaw ? null : S.deep(AZ[i], j - J.jaw);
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
		const lids = (k) => aim(...rimAt(k, over, eye.length - over));
		const rim = rings(eye.map((_, k) => lids(k)), eye, [0, 0.09, 0.21, 0.37, 0.58, 0.79, 1], true)[0];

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
		const seam = rings(line, lip, [0, 0.08, 0.19, 0.34, 0.54, 0.77, 1], false)[0];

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
		for (let j = J.brow + S.noseRow; j <= J.lip[0]; j++) for (let i = 0; i <= EYE_COL[0]; i++) if (id[j][i] >= 0) nose.add(id[j][i]);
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
		// 두 점 사이의 가운데. 눈꺼풀 둘레와 다문 입은 제 곡선 위에 남는다
		const turn = new Map(rim.map((v, k) => [v, k]));
		const shut = new Set(seam);
		const between = (a, b) => {
			if (turn.has(a) && turn.has(b)) {
				const [s, t] = [turn.get(a), turn.get(b)].sort((p, q) => p - q);
				const k = t - s > eye.length / 2 ? (s + t + eye.length) / 2 : (s + t) / 2;
				return { d: lids(k), mark: (v) => turn.set(v, k) };
			}
			if (shut.has(a) && shut.has(b)) {
				const x = [a, b].reduce((n, v) => n + ray(D[v])[0], 0) / 2;
				return { d: aim(x, MOUTH(x)), mark: (v) => shut.add(v) };
			}
			return { d: norm(mix(D[a], D[b], 0.5)) };
		};
		return { D, Q, hem: new Set(id[J.end]), between, seam: shut };
	}

	// ── 휜 자리만 더 나누기 ─────────────────────────────────
	/** 판을 삼각형으로 바꾸고 많이 휜 변만 반으로 나눈다. 새 점은 얼굴 입체 위에 다시 내려놓는다 */
	function refine({ D, Q, hem, between, seam }) {
		const at = D.map((d) => ray(d)); // 겉면에 놓인 자리(mm)
		let tris = Q.flatMap(({ q: [a, b, c, d], deep }) => (len(sub(at[a], at[c])) <= len(sub(at[b], at[d])) ? [[a, b, c], [a, c, d]] : [[a, b, d], [b, c, d]]).map((v) => ({ v, deep })));
		const key = (a, b) => (a < b ? a * 1e5 + b : b * 1e5 + a);
		const seen = new Map();
		/** 변의 가운데: { d 방향, p 겉면의 자리, off 변에서 벗어난 거리 } */
		const middle = (a, b) => {
			const k = key(a, b);
			if (!seen.has(k)) {
				const m = between(a, b);
				m.p = ray(m.d);
				const e = sub(at[b], at[a]);
				m.off = len(cross(sub(m.p, at[a]), e)) / Math.max(1e-9, len(e));
				seen.set(k, m);
			}
			return seen.get(k);
		};
		const long = (a, b) => len(sub(at[a], at[b]));
		const sides = ([a, b, c]) => [[a, b], [b, c], [c, a]];
		const sharp = ([a, b, c]) => {
			// 가장 뾰족한 각의 sin
			const [u, v, w] = [long(b, c), long(c, a), long(a, b)];
			return len(cross(sub(at[b], at[a]), sub(at[c], at[a]))) / Math.max(1e-9, (u * v * w) / Math.min(u, v, w));
		};
		const facing = ([a, b, c]) => norm(cross(sub(at[b], at[a]), sub(at[c], at[a])));
		/** 마주 붙은 두 삼각형은 덜 벗어나는 쪽 대각선으로 가른다 */
		const flip = () => {
			const edge = new Map();
			tris.forEach((t, i) => {
				for (const [a, b] of sides(t.v)) {
					const k = key(a, b);
					if (edge.has(k)) edge.get(k).push(i);
					else edge.set(k, [i]);
				}
			});
			const done = new Set();
			for (const [k, pair] of edge) {
				if (pair.length !== 2 || pair.some((i) => done.has(i))) continue;
				const [s, t] = pair.map((i) => tris[i]);
				const [a, b] = [Math.floor(k / 1e5), k % 1e5];
				if (s.deep !== t.deep || hem.has(a) || hem.has(b) || (seam.has(a) && seam.has(b))) continue;
				const [i, j] = [s, t].map((e) => e.v.find((v) => v !== a && v !== b));
				if (hem.has(i) || hem.has(j) || middle(a, b).off < 0.012 || middle(i, j).off > middle(a, b).off * 0.6) continue;
				// s의 도는 방향을 지켜 새 두 장을 만든다
				const [p, q] = s.v[(s.v.indexOf(a) + 1) % 3] === b ? [a, b] : [b, a];
				const next = [[i, p, j], [i, j, q]];
				if (Math.min(...next.map(sharp)) < Math.max(0.2, Math.min(sharp(s.v), sharp(t.v)) * 0.6)) continue;
				const n = facing(s.v);
				if (next.some((v) => dot(facing(v), n) < 0.6)) continue;
				next.forEach((v, m) => (tris[pair[m]] = { v, deep: s.deep }));
				pair.forEach((e) => done.add(e));
			}
		};
		for (let n = 0; n < 6; n++) {
			const cut = new Map();
			const mark = (a, b) => cut.set(key(a, b), -1);
			for (const { v } of tris) for (const [a, b] of sides(v)) if (!hem.has(a) && !hem.has(b) && !cut.has(key(a, b)) && middle(a, b).off > S.slack(middle(a, b).p)) mark(a, b);
			if (!cut.size) break;
			// 길쭉한 조각이 생기지 않게, 나뉘는 변보다 훨씬 긴 변은 함께 나눈다
			for (let more = true; more; ) {
				more = false;
				for (const { v } of tris) {
					const e = sides(v).filter(([a, b]) => !hem.has(a) && !hem.has(b));
					const split = e.filter(([a, b]) => cut.has(key(a, b)));
					if (!split.length) continue;
					const limit = 1.7 * Math.max(...split.map(([a, b]) => long(a, b)));
					for (const [a, b] of e) if (!cut.has(key(a, b)) && long(a, b) > limit) mark(a, b), (more = true);
				}
			}
			for (const k of cut.keys()) {
				const m = middle(Math.floor(k / 1e5), k % 1e5);
				D.push(m.d);
				at.push(m.p);
				cut.set(k, D.length - 1);
				m.mark?.(D.length - 1);
			}
			tris = tris.flatMap(({ v, deep }) => {
				const [x, y, z] = sides(v).map(([a, b]) => cut.get(key(a, b)));
				const [a, b, c] = v;
				const list = [];
				const put = (...f) => list.push({ v: f, deep });
				const count = [x, y, z].filter((e) => e !== undefined).length;
				if (!count) put(a, b, c);
				else if (count === 3) put(a, x, z), put(x, b, y), put(z, y, c), put(x, y, z);
				else {
					// 나뉘지 않는 변(둘일 때) 또는 나뉘는 변(하나일 때)이 a-b에 오게 돌린다
					const r = [x, y, z].findIndex((e) => (count === 1 ? e !== undefined : e === undefined));
					const [p, q, s] = [v[r], v[(r + 1) % 3], v[(r + 2) % 3]];
					const [m0, m1, m2] = [[x, y, z][r], [x, y, z][(r + 1) % 3], [x, y, z][(r + 2) % 3]];
					if (count === 1) put(p, m0, s), put(m0, q, s);
					else {
						put(m2, m1, s);
						if (long(p, m1) < long(q, m2)) put(p, q, m1), put(p, m1, m2);
						else put(p, q, m2), put(q, m1, m2);
					}
				}
				return list;
			});
			flip();
		}
		return { at, tris };
	}

	function skull() {
		const part = new Part('Face', { shade: SKIN_SHADE, ink: INK.skin });
		const board = layout();
		const { at: seen, tris } = refine(board); // seen = 겉면에 놓인 자리(mm)
		const { hem } = board;
		const open = S.hem[0] === 1 && S.hem[1] === 1 ? hem : new Set(); // 목의 면이 그대로 이어받는 줄
		const P = seen.map((p, v) => p.map((c, k) => (hem.has(v) ? (k === 1 ? CORE + (c - CORE) * S.hem[0] : c * S.hem[1]) : c) / 1000));
		const from = []; // 메쉬 정점 → 판의 점
		for (const s of [1, -1]) {
			const seat = new Map();
			const at = (v, dark) => {
				const key = `${dark?.name || dark || ''}${v}`;
				if (!seat.has(key)) {
					const p = [P[v][0] * s, P[v][1], P[v][2]];
					if (dark?.uv) {
						from.push(v);
						seat.set(key, part.v(p, dark.uv(p), { bias: typeof dark.bias === 'function' ? dark.bias(seen[v]) : dark.bias, line: S.tuck(seen[v]), calm: dark.calm }));
						return seat.get(key);
					}
					const q = faceUV([P[v][0], p[1], p[2]]);
					if (P[v][0] < 1e-9 && p[2] < 0) q[0] = 1; // 뒤통수 가운데의 이음매
					from.push(v);
					seat.set(key, dark ? part.v(p, swatch(dark), { shade: [1, 1, 1], line: S.tuck(seen[v]) }) : part.v(p, uv('face', s > 0 ? q[0] : 1 - q[0], q[1]), { line: S.tuck(seen[v]) * S.ridge(seen[v]), calm: S.calm(seen[v]), bias: S.bias(seen[v]) }));
				}
				return seat.get(key);
			};
			for (const { v, deep: dark } of tris) {
				const f = v.map((e) => at(e, dark));
				part.tri(...(s > 0 ? f : f.reverse()));
			}
		}
		part.normals();
		// 넓은 면은 면 나눔에 흔들리지 않게 입체 식의 기울기를 법선으로 쓴다. 촘촘한 코와 입은 면에서 얻은 값이 더 곱다
		part.H = part.H.map((h, n) => {
			const [x, y, z] = seen[from[n]];
			const q = [Math.sign(part.P[n][0]) * x, y, z];
			const ax = x;
			const corner = 1 - smooth(1.5, 4, Math.hypot(ax - MOUTH_END, q[1] - MOUTH(MOUTH_END))); // 입꼬리
			const wide = q[2] < 40 || open.has(from[n]) ? 1 : Math.max(corner, smooth(18, 30, ax));
			if (!wide) return h;
			const slope = norm([0, 1, 2].map((k) => {
				const [a, b] = [-0.35, 0.35].map((e) => field(...q.map((v, i) => (i === k ? v + e : v))));
				return b - a;
			}));
			return norm(mix(h, slope, wide));
		});
		part.N = part.H.map((n, i) => (part.T[i] ? n : S.normal(part.P[i], n)));
		part.morph.Smile = part.P.map(S.smile);
		return part;
	}

	/** 맨 아랫줄의 방향들(앞 → 뒤) */
	const rim = AZ.map((a) => toDir(a, S.inner(a)));

	return { faceUV, faceXY, faceSide, faceNormal: S.normal, skull, rim };
}

/** 입꼬리(mouth)와 볼(cheek)만 살짝 올리는 미소. 자리는 [x, y] m */
export const smileAt = (mouth, cheek) => (p) => {
	const ax = Math.abs(p[0]);
	if (p[2] < 0.03) return [0, 0, 0];
	const k = gauss(ax - mouth[0], 0.0062) * gauss(p[1] - mouth[1], 0.0072);
	const c = gauss(ax - cheek[0], 0.015) * gauss(p[1] - cheek[1], 0.012);
	return [Math.sign(p[0]) * 0.0012 * k, 0.0034 * k + 0.0016 * c, 0.0004 * c];
};

const angle = (y, r) => (Math.atan2(y, r) * 180) / Math.PI;
/** 방위각 → 턱선의 높이각. 턱 끝(chin)에서 시작해 높이 ys의 턱선 자리를 지나고, 귀 뒤로는 뒤통수 밑선(back)을 따라간다 */
export const jawline = ({ CORE, WIDTH, EDGE }, chin, ys, back) =>
	curve([[0, chin], ...ys.map((y) => [angle(WIDTH(y), EDGE(y)), angle(y - CORE, Math.hypot(WIDTH(y), EDGE(y)))]), ...back]);
