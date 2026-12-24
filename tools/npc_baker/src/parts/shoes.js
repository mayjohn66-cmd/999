// 갈색 페니 로퍼
import { Part } from '../mesh.js';
import { INK, swatch, uv } from '../atlas.js';
import { clamp, curve, lerp, smooth, TAU } from '../util.js';
import { wLeg } from '../rig.js';

const mm = (rows) => curve(rows.map(([y, v]) => [y / 1000, v / 1000]));
const CX = 0.0745;
// 앞뒤 위치 z → 바닥 윤곽 반폭 / 밑창 윗선 / 밑창 아랫선 / 윗면 높이
const WIDE = mm([[-76, 0], [-74.5, 13], [-71, 23], [-64, 31.8], [-52, 38], [-30, 41], [0, 41.6], [25, 42], [50, 43.4], [75, 45], [92, 44.4], [108, 40], [120, 32.4], [129, 22.6], [134.5, 12.4], [137, 0]]);
const SOLE_T = mm([[-76, 31], [-40, 29.6], [-10, 25.4], [15, 20], [40, 16.4], [70, 14.6], [105, 15.2], [125, 16.4], [137, 18]]);
const TOPH = mm([[-76, 40], [-75.4, 64], [-73.5, 84], [-70, 96], [-65, 101], [-55, 97.4], [-40, 90], [-20, 80.5], [-4, 73.4], [6, 71.5], [11, 86], [17, 104], [24, 110.4], [30, 107], [38, 98], [48, 88.6], [58, 80.4], [70, 72.4], [85, 64.4], [100, 58.6], [112, 55.2], [122, 51], [129, 45], [134, 37], [137, 24]]);
// 단면의 네모난 정도(2 = 타원). 신목 둘레는 벽이 곧게 서야 양말을 감싼다
const BOX = mm([[-76, 2200], [-70, 2300], [-60, 2900], [-45, 5000], [-10, 6000], [3, 4600], [12, 3200], [30, 3000], [48, 3300], [75, 3500], [100, 3200], [137, 2300]]);

export function upper(z, t, off = 0) {
	// t 0(바깥 밑) → 1(안쪽 밑), 0.5가 꼭대기
	const th = t * Math.PI;
	const w = WIDE(z) * 0.985 + off;
	const y0 = SOLE_T(z) - 0.002;
	const h = Math.max(0.001, TOPH(z) - y0) + off;
	const c = Math.cos(th);
	const s = Math.sin(th);
	const narrow = 1 - lerp(0.17, 0.04, smooth(-0.01, 0.05, z)) * Math.pow(Math.max(0, s), 1.4); // 뒤쪽 벽은 위로 갈수록 발목에 붙는다
	const e = 2 / BOX(z);
	return [CX + Math.sign(c) * Math.pow(Math.abs(c), e) * w * narrow, y0 + Math.pow(Math.max(0, s), e) * h, z];
}

export function buildShoes() {
	const part = new Part('LeftShoe', { shade: [0.74, 0.66, 0.67], ink: INK.dark });
	const zs = [-76, -75, -73, -69, -63, -54, -42, -28, -14, -3, 6, 10, 14, 18, 24, 30, 38, 48, 58, 68, 78, 88, 98, 107, 115, 122, 128, 132.5, 135.5, 137].map((v) => v / 1000);
	const NT = 30;
	const uvOf = (z, t) => uv('shoe', (z + 0.078) / 0.217, t);
	part.grid(zs.length - 1, NT, (u, v, i, j) => {
		const t = j / NT;
		const z = zs[i];
		const p = upper(z, t);
		return { p, uv: uvOf(z, t), w: wLeg([p[0], 0.05, 0]) };
	}, { flip: true });
	// 발등을 가로지르는 띠(페니 스트랩)
	const s = new Part('Strap', { shade: [0.74, 0.66, 0.67], ink: INK.dark });
	const NS = 30;
	const edge = (t) => {
		const k = Math.pow(Math.abs(t - 0.5) / 0.38, 1.7);
		return [lerp(0.0485, 0.0135, k), lerp(0.0745, 0.04, k)];
	};
	const T = (i) => lerp(0.14, 0.86, i / NS);
	const strip = (rows, tex) =>
		s.grid(rows.length - 1, NS, (u, v, i, j) => {
			const t = T(j);
			const [a, b] = edge(t);
			const [f, off] = rows[i];
			const z = lerp(a, b, f);
			const e = Math.min(j, NS - j) / 4.5; // 양 끝은 신발에 붙여 박은 것처럼 낮춘다
			const p = upper(z, t, off * (-0.35 + 1.35 * smooth(0, 1, e)));
			return { p, uv: tex ? tex(f, t) : uvOf(z, t), w: wLeg([p[0], 0.05, 0]) };
		}, { flip: true });
	strip([[0, 0], [0, 0.0026], [0.2, 0.0031], [0.5, 0.0031], [0.8, 0.0031], [1, 0.0026], [1, 0]], (f, t) => uv('strap', f, (t - 0.14) / 0.72));
	part.normals(60);
	s.normals(50);
	part.merge(s);

	// 밑창과 굽
	const sole = new Part('Sole', { shade: [0.84, 0.8, 0.8], ink: INK.dark });
	const dark = swatch('sole');
	const N = 56;
	const zAt = (a) => 0.0305 - 0.1065 * Math.cos(a) * 1;
	const outline = (u, grow) => {
		const a = u * TAU;
		const z = zAt(a);
		const w = Math.max(WIDE(z) + grow, WIDE(z) * 0.6); // 뾰족한 끝에서 안팎이 뒤집히지 않게
		const x = Math.sin(a) >= 0 ? w : -w;
		const stretch = 1 + (grow / 0.1065) * 0.9;
		return [CX + (Math.abs(Math.sin(a)) < 1e-6 ? 0 : x), (z - 0.0305) * stretch + 0.0305];
	};
	const low = mm([[-76, 15], [-20, 14.5], [-6, 13.5], [8, 10], [22, 5], [36, 1.2], [50, 0], [90, 0], [108, 1.3], [124, 4], [137, 7.4]]);
	const foot = (x) => wLeg([x, 0.04, 0]);
	// 바닥은 가장자리로 갈수록 둥글게 들린다. q 가로 자리(−1~1)
	const lift = (z) => Math.min(0.011, 0.58 * (SOLE_T(z) - low(z)));
	const under = (z, q) => low(z) + lift(z) * Math.max(Math.pow(Math.abs(q), 3.4), Math.pow(clamp((z - 0.09) / 0.047), 4));
	const lines = [
		(z) => [under(z, 1), 0],
		(z) => [under(z, 1) + 0.0022, 0.001],
		(z) => [SOLE_T(z) - 0.0012, 0.0016],
		(z) => [SOLE_T(z) + 0.0008, 0.0006],
		(z) => [SOLE_T(z) + 0.0006, -0.003],
	];
	sole.grid(
		N,
		lines.length - 1,
		(u, v, i, j) => {
			const [, z0] = outline(u, 0);
			const [y, g] = lines[j](z0);
			const [x, z] = outline(u, g);
			return { p: [x, y, z], uv: dark, w: foot(x) };
		},
		{ flip: true },
	);
	sole.grid(6, N / 2, (u, v, i, j) => {
		const [x, z] = outline(j / N, 0);
		const q = 1 - 2 * u;
		return { p: [CX + (x - CX) * q, under(z, q), z], uv: dark, w: foot(x) };
	}, { flip: true });
	// 굽: 뒤는 밑창과 같은 곡선, 앞은 반듯한 D자. 바닥은 밑창처럼 둥글다
	const HZ = -0.021;
	const back = 0.8;
	const a0 = Math.acos((0.0305 - HZ) / 0.1065);
	const ring = (u, g) => {
		if (u < back) return [...outline((a0 - 2 * a0 * (u / back)) / TAU, g), 1];
		const q = lerp(-1, 1, (u - back) / (1 - back));
		return [CX + q * (WIDE(HZ) + g), HZ, q];
	};
	const heelLow = (z, q) => 0.0085 * Math.max(Math.pow(Math.abs(q), 3.4), Math.pow(clamp((-z - 0.05) / 0.026), 4));
	// 벽(아래 → 위)과 바닥(테두리 → 가운데)이 같은 고리를 나눠 써서 틈이 없다. 굽은 밑창보다 조금 좁다
	const HN = 48;
	const wall = [[0, -0.0046], [0.0022, -0.0036], [null, -0.0024]];
	sole.grid(HN, wall.length - 1, (u, v, i, j) => {
		const [h, g] = wall[j];
		const [x, z, q] = ring(i / HN, g);
		return { p: [x, h === null ? under(z, q) + 0.0015 : heelLow(z, q) + h, z], uv: dark, w: foot(x), bias: -0.12 };
	});
	const inward = [1, 0.86, 0.55, 0];
	sole.grid(HN, inward.length - 1, (u, v, i, j) => {
		const [x0, z0, q0] = ring(i / HN, wall[0][1]);
		const k = inward[j];
		const [x, z] = [lerp(CX, x0, k), lerp(-0.044, z0, k)];
		return { p: [x, heelLow(z, j ? (x - CX) / Math.max(0.004, WIDE(z) - 0.0046) : q0), z], uv: dark, w: foot(CX) };
	}, { flip: true });
	sole.normals(45);
	return [part, sole].flatMap((p) => [p, p.mirror()]);
}
