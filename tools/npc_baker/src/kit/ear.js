// 귀 — 귓바퀴, 안쪽 골, 안귓바퀴, 귓구멍 둘레의 오목한 자리, 이주(앞쪽 작은 돌기), 귓불.
// 귀 앞면은 판 위의 좌표로 적는다. u 뒤쪽(+), v 위쪽(+), w 머리에서 바깥쪽(+). 단위 mm
import { Part } from '../mesh.js';
import { add, lerp, mix, norm, smooth } from '../util.js';
import { carve } from './field.js';
import { FACE_LIT, SKIN_SHADE } from './skull.js';

/** 그림이 놓이는 범위 [u0, u1, v0, v1] */
const SPAN = [-15, 15.5, -26.5, 26.5];
export const earUV = (u, v) => [(u - SPAN[0]) / (SPAN[1] - SPAN[0]), (SPAN[3] - v) / (SPAN[3] - SPAN[2])];

/**
 * 둘레를 따라 14자리. 이주 → 위 → 뒤 → 귓불 → 앞.
 * 바깥선 rim, 귓바퀴 안쪽 선 helix, 골의 안쪽 선 groove, 안귓바퀴 능선 ridge, 오목한 자리의 둘레 bowl
 * tops = [귓바퀴 등, helix, groove, ridge, bowl]의 w
 */
const STATIONS = [
	{ rim: [-13.2, -5], helix: [-12.7, -5], groove: [-12.1, -5], ridge: [-11.4, -5.2], bowl: [-10.4, -5.6], tops: [0, 0.8, 1.7, 2.3, 1.2] },
	{ rim: [-12.4, 1], helix: [-11.6, 1], groove: [-10.7, 1], ridge: [-9.6, 1], bowl: [-8.2, 0.6], tops: [0, 0.4, 0.6, 0.6, 0] },
	{ rim: [-11, 8], helix: [-9.2, 7.8], groove: [-8.2, 7.2], ridge: [-7.6, 6.6], bowl: [-6.9, 5.6], tops: [1.2, 1.6, 1.1, 0.5, -0.2] },
	{ rim: [-8.2, 16.4], helix: [-5, 14.6], groove: [-4.3, 12.6], ridge: [-3.8, 10.8], bowl: [-3.1, 8.6], tops: [2.6, 1.9, 0, 0.3, -0.4] },
	{ rim: [-2.8, 22.6], helix: [-1.3, 18.8], groove: [-1.2, 16.1], ridge: [-0.8, 13], bowl: [-0.2, 10.1], tops: [3.1, 1.9, -0.6, 0.9, 0] },
	{ rim: [3.6, 24.4], helix: [2.9, 20.2], groove: [2, 17], ridge: [1.8, 14], bowl: [2, 10.5], tops: [3.1, 1.9, -0.9, 1.4, 0.4] },
	{ rim: [9.3, 21.4], helix: [6.9, 17.6], groove: [4.4, 14.6], ridge: [3.6, 11.9], bowl: [3, 8.5], tops: [3, 1.8, -0.9, 1.9, 0.6] },
	{ rim: [12.9, 14.6], helix: [9, 12], groove: [6, 9.9], ridge: [4.7, 8.3], bowl: [3.4, 5.7], tops: [2.9, 1.6, -0.8, 2.2, 0.9] },
	{ rim: [13.7, 6.4], helix: [9.2, 5.3], groove: [6.7, 4.4], ridge: [5, 3.6], bowl: [2.9, 2.5], tops: [2.7, 1.5, -0.5, 2.4, 1.2] },
	{ rim: [11.7, -2.4], helix: [7.6, -1.6], groove: [5.8, -1.7], ridge: [4, -1.8], bowl: [1.5, -2], tops: [2.4, 1.3, 0, 2.4, 1.3] },
	{ rim: [7, -11.2], helix: [4, -8.2], groove: [2.8, -7.6], ridge: [1, -6.7], bowl: [-1.5, -5.9], tops: [1.9, 1.4, 0.9, 2.1, 1.2] },
	{ rim: [0.9, -19], helix: [-1.2, -15], groove: [-2, -13.2], ridge: [-3, -11.3], bowl: [-4.8, -9.3], tops: [1.4, 1.6, 1.6, 1.7, 0.9] },
	{ rim: [-6, -24.4], helix: [-6.6, -19.6], groove: [-7, -17], ridge: [-7.4, -14.4], bowl: [-8.5, -11.1], tops: [1.1, 1.5, 1.6, 1.4, 0.5] },
	{ rim: [-11.6, -21], helix: [-11.4, -17.4], groove: [-11.3, -15.2], ridge: [-11.3, -13.2], bowl: [-10.8, -10.8], tops: [0.2, 0.9, 1.2, 1.2, 0.3] },
];
const HOLLOW = [-3.6, 0.2]; // 오목한 자리의 한가운데
const N = STATIONS.length;
/** 자리들을 닫힌 매끈한 곡선으로 잇는다 */
function loop(get) {
	const P = STATIONS.map(get);
	return (t) => {
		const i = Math.floor(t);
		const f = t - i;
		const [a, b, c, d] = [-1, 0, 1, 2].map((k) => P[(i + k + N) % N]);
		return b.map((_, k) => b[k] + 0.5 * f * (c[k] - a[k] + f * (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k] + f * (3 * (b[k] - c[k]) + d[k] - a[k]))));
	};
}
export const EAR = Object.fromEntries(['rim', 'helix', 'groove', 'ridge', 'bowl'].map((k) => [k, loop((s) => s[k])]));
const TOPS = loop((s) => s.tops);

/**
 * 귀를 만드는 함수를 돌려준다.
 * @param A 아틀라스 { INK, swatch, uv }
 * @param F 얼굴 입체 { field }
 * @param S { at: 귀 한가운데의 자리 [x, y, z] mm, size: 배율, open: 뒤쪽이 머리에서 벌어진 정도, facing(p m) → 툰 그늘에 섞을 머리 옆면의 방향 }
 *   귀가 다 드러나는 인물은 이것도 준다: front 앞쪽 반이 벌어진 정도, lean 위쪽이 벌어진 정도, lie 머리 옆면보다 안으로 들어가는 자리를 그 위로 얹는 높이(mm), fine 단면의 칸마다 곡선으로 나누는 수, bare true면 머리에 묻히는 뿌리에 외곽선이 없고 귓바퀴로 가며 살아난다
 */
export function makeEar(A, F, S) {
	const { INK, swatch, uv } = A;
	const { field } = F;
	const [X0, Y0, Z0] = S.at;
	const BIG = S.size;
	/** 귀가 놓이는 비스듬한 판: 위쪽과 뒤쪽이 머리에서 조금 벌어진다 */
	const out = (u) => (S.front === undefined ? S.open * u : 0.5 * ((S.open + S.front) * u + (S.open - S.front) * (Math.hypot(u, 3) - 3)));
	function plane(u, v, w, deep = false) {
		const [y, z] = [Y0 + BIG * (v - w * 0.27), Z0 - BIG * (u - w * 0.33)];
		if (S.lie === undefined) return [X0 + BIG * (out(u) + (S.lean ?? 0.3) * v + w * 0.92), y, z];
		const x = X0 + BIG * (out(u) + (S.lean ?? 0.3) * v);
		const on = carve(x, sideX(y, z) + S.lie, 2.5);
		// 머리에 얹힌 자리에서는 귓구멍 둘레가 살 속으로 꺼지지 않게 하고, 앞쪽 돌기는 낮춰서 정면의 볼 선을 가리지 않게 한다. deep이면 일부러 묻는 자리다
		const h = deep ? w : w < 0 ? w * smooth(2, 0, on - x) : w * lerp(0.3, 1, smooth(-12, -2, u));
		return [on + BIG * 0.92 * h, y, z];
	}
	/** 단면(뿌리 → 오목한 자리)의 점들. 귓바퀴처럼 둥근 칸은 곡선으로 더 나눈다. band는 칸의 번호 */
	const section = (row) => row.flatMap((a, k) => {
		const n = (k < row.length - 1 && S.fine?.[k]) || 1;
		const [o, b, c] = [row[k - 1] || a, row[k + 1], row[k + 2] || row[k + 1]];
		const at = (f, t) => f(a).map((v, i) => v + 0.5 * t * (f(b)[i] - f(o)[i] + t * (2 * f(o)[i] - 5 * v + 4 * f(b)[i] - f(c)[i] + t * (3 * (v - f(b)[i]) + f(c)[i] - f(o)[i]))));
		return Array.from({ length: n }, (_, s) => (s ? { p: at((r) => r.p, s / n), q: a.q && at((r) => r.q || a.q, s / n), band: k } : { ...a, band: k }));
	});
	/** 머리 옆면의 x */
	function sideX(y, z) {
		let lo = 20;
		let hi = 110;
		for (let i = 0; i < 22; i++) {
			const m = (lo + hi) / 2;
			if (field(m, y, z) < 0) lo = m;
			else hi = m;
		}
		return lo;
	}

	function ear() {
		const part = new Part('LeftEar', { shade: SKIN_SHADE, ink: INK.skin });
		const n = 64;
		const mm = (p) => p.map((v) => v / 1000);
		const rows = Array.from({ length: n }, (_, i) => {
			const t = (i / n) * N;
			const [rim, helix, groove, ridge, bowl] = ['rim', 'helix', 'groove', 'ridge', 'bowl'].map((k) => EAR[k](t));
			const tops = TOPS(t);
			// 얼굴에 붙는 앞쪽은 살 속으로 묻고, 나머지는 뒤로 말려 머리에 닿는다
			const front = Math.max(0, Math.min(1, (-7.5 - rim[0]) / 4));
			const hide = (p, w) => plane(...p, lerp(w, -2.6, front), true);
			const root = mix([...rim, 0], [-6.5, -1, 0], 0.5);
			const seat = plane(root[0], root[1], 0);
			seat[0] = sideX(seat[1], seat[2]) - 1.5;
			const back = hide(mix([...rim, 0], [-6.5, -1, 0], 0.16).slice(0, 2), -3);
			const crest = [lerp(rim[0], helix[0], 0.46), lerp(rim[1], helix[1], 0.46)];
			const mid = [lerp(bowl[0], HOLLOW[0], 0.5), lerp(bowl[1], HOLLOW[1], 0.5)];
			const row = section([
				{ p: seat }, { p: back }, { p: hide(rim, 0), q: rim },
				{ p: plane(...crest, tops[0]), q: crest }, { p: plane(...helix, tops[1]), q: helix }, { p: plane(...groove, tops[2]), q: groove },
				{ p: plane(...ridge, tops[3]), q: ridge }, { p: plane(...bowl, tops[4]), q: bowl }, { p: plane(...mid, -1.3), q: mid },
			]);
			// 볼에 묻히는 앞쪽에는 외곽선이 없다. 다 드러난 귀는 꼭대기에서 앞으로 가며 붓끝처럼 가늘어진다
			row.line = S.bare && rim[1] > 8 ? smooth(-3, 5, rim[0]) : 1 - front;
			return row;
		});
		const paint = (q) => uv('ear', ...earUV(...q));
		const last = rows[0].length - 1;
		const rise = (j) => (S.bare ? Math.min(1, Math.max(0, j - 1) / 2) : 1);
		for (let k = 0; k < last; k++) {
			const b = rows[0][k].band;
			const tone = b === 0 ? swatch('skinShade') : b === 1 ? swatch('skin') : null;
			const id = [k, k + 1].map((j) => rows.map((r) => part.v(mm(r[j].p), tone || paint(r[j].q), { line: b < 4 ? r.line * rise(j) : 0, bias: FACE_LIT })));
			for (let i = 0; i < n; i++) {
				const m = (i + 1) % n;
				part.quad(id[0][i], id[1][i], id[1][m], id[0][m]);
			}
		}
		const hub = part.v(mm(plane(...HOLLOW, -1.8)), paint(HOLLOW), { line: 0, bias: FACE_LIT });
		const ring = rows.map((r) => part.v(mm(r[last].p), paint(r[last].q), { line: 0, bias: FACE_LIT }));
		for (let i = 0; i < n; i += 2) part.quad(ring[i], hub, ring[(i + 2) % n], ring[i + 1]);
		part.normals();
		// 셀 그늘이 귓바퀴를 따라 조각나지 않게 머리 옆면의 방향을 크게 섞는다
		part.N = part.N.map((v, i) => norm(add(v.map((c) => c * 0.25), norm(S.facing(part.P[i])))));
		return part;
	}
	return ear;
}
