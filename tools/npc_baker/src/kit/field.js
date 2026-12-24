// 입체를 "안쪽이 −, 바깥쪽이 +인 대략의 거리"로 다루는 공용 도구. 겉면은 그 값이 0인 자리다. 길이는 mm
import { clamp, lerp } from '../util.js';

/** 두 덩어리를 k만큼 둥글게 이어 붙인다 */
export const join = (a, b, k) => {
	const h = Math.max(k - Math.abs(a - b), 0) / k;
	return Math.min(a, b) - h * h * k * 0.25;
};
/** a에서 b 바깥쪽을 둥글게 깎아 낸다 */
export const carve = (a, b, k) => -join(-a, -b, k);
/** 타원체. c 가운데, r 세 방향의 반지름 */
export const ball = (x, y, z, c, r) => {
	const [a, b, d] = [(x - c[0]) / r[0], (y - c[1]) / r[1], (z - c[2]) / r[2]];
	const k0 = Math.hypot(a, b, d);
	const k1 = Math.hypot(a / r[0], b / r[1], d / r[2]);
	return k1 < 1e-9 ? -Math.min(...r) : (k0 * (k0 - 1)) / k1;
};
/** 살을 살짝 올리거나(+) 파는(−) 자리. 정면에서 본 가운데와 퍼진 정도 */
export const swell = (ax, y, cx, cy, sx, sy) => Math.exp(-((ax - cx) ** 2) / (2 * sx * sx) - (y - cy) ** 2 / (2 * sy * sy));

/**
 * 높이마다의 가로 단면으로 적은 머리 겉틀. 넘겨주는 값은 TOP, BOTTOM 말고는 전부 높이의 함수다(mm). BLUNT는 수 하나로 적어도 된다.
 * @param S FRONT 앞 윤곽 z, BACK 뒤 윤곽 z, WIDTH 반폭, EDGE 가장 넓은 자리의 z, SIDE 앞면의 둥근 곡선이 평평한 옆면으로 넘어가는 z,
 *   SQUARE · SQUARE_BACK 앞뒤 단면이 네모난 정도, SLANT 콧대에서 관자놀이까지 비스듬한 면의 기울기, BLUNT 그 두 면이 만나는 가운데의 둥근 폭.
 *   앞면은 두 곡면을 둥글게 이으므로 가운데(x = 0)가 FRONT보다 1.36 mm 낮다
 * @returns (|x|, y, z) → 안쪽인가
 */
export const frame = ({ FRONT, BACK, WIDTH, EDGE, SIDE, SQUARE, SQUARE_BACK, SLANT, BLUNT, TOP, BOTTOM }) => (ax, y, z) => {
	if (y <= BOTTOM || y >= TOP) return false;
	const w = WIDTH(y);
	if (ax >= w) return false;
	const zc = EDGE(y);
	if (z >= zc) {
		const zs = Math.max(SIDE(y), zc);
		const n = SQUARE(y);
		const bow = zs + (FRONT(y) - zs) * Math.pow(1 - Math.pow(ax / w, n), 1 / n);
		const r = typeof BLUNT === 'function' ? BLUNT(y) : BLUNT;
		return z < join(bow, FRONT(y) + 2 - SLANT(y) * (Math.hypot(ax, r) - r), 9);
	}
	const n = SQUARE_BACK(y);
	return z > zc - (zc - BACK(y)) * Math.pow(1 - Math.pow(ax / w, n), 1 / n);
};

/** 네 값 a b c d의 b와 c 사이를 매끈하게 잇는다 */
export const cubic = (a, b, c, d, t) => b + 0.5 * t * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a)));

/** 부호가 바뀌는 자리를 찾는다. at(t)는 t가 커질수록 바깥 */
export function root(at, lo, hi, n = 26) {
	for (let i = 0; i < n; i++) {
		const m = (lo + hi) / 2;
		if (at(m) < 0) lo = m;
		else hi = m;
	}
	return (lo + hi) / 2;
}

/**
 * 겉틀 하나를 한 점에서 사방으로 쏜 거리의 표로 바꿔 매끈하게 잇는다. 좌우가 대칭인 덩어리에 쓴다.
 * @param inside (|x|, y, z) → 안쪽인가
 * @param core 쏘는 점의 높이. x와 z는 0
 * @param even (높이각, 방위각)° → 이웃한 값의 가운데로 당기는 정도 0~1. 표를 이은 자리가 윤곽에서 꺾이지 않게 한다(라플라시안)
 * @returns (|x|, dy, z, r) → 그 방향의 겉면까지의 거리. dy는 core에서 잰 높이, r = hypot(|x|, dy, z)
 */
export function reachTable(inside, core, { step = 1.5, far = 240, even = null, rounds = 2 } = {}) {
	const [NA, NE] = [180 / step, 180 / step];
	const t = new Float64Array((NA + 1) * (NE + 1));
	for (let j = 0; j <= NE; j++)
		for (let i = 0; i <= NA; i++) {
			const a = (i * step * Math.PI) / 180;
			const e = ((j * step - 90) * Math.PI) / 180;
			const d = [Math.sin(a) * Math.cos(e), Math.sin(e), Math.cos(a) * Math.cos(e)];
			let lo = 0;
			let hi = far;
			for (let k = 0; k < 20; k++) {
				const m = (lo + hi) / 2;
				if (inside(Math.abs(d[0] * m), core + d[1] * m, d[2] * m)) lo = m;
				else hi = m;
			}
			t[j * (NA + 1) + i] = lo;
		}
	const at = (a, b) => t[clamp(b, 0, NE) * (NA + 1) + (a < 0 ? -a : a > NA ? 2 * NA - a : a)];
	for (let n = 0; even && n < rounds; n++)
		t.set(
			t.map((v, k) => {
				const [i, j] = [k % (NA + 1), Math.floor(k / (NA + 1))];
				const w = even(j * step - 90, i * step);
				return w ? lerp(v, (at(i - 1, j) + at(i + 1, j) + at(i, j - 1) + at(i, j + 1)) / 4, w) : v;
			}),
		);
	return (ax, dy, z, r) => {
		const u = (Math.atan2(ax, z) * 180) / Math.PI / step;
		const v = ((Math.asin(clamp(dy / r, -1, 1)) * 180) / Math.PI + 90) / step;
		const i = Math.min(NA - 1, Math.floor(u));
		const j = Math.min(NE - 1, Math.floor(v));
		const row = (b) => cubic(at(i - 1, b), at(i, b), at(i + 1, b), at(i + 2, b), u - i);
		return cubic(row(j - 1), row(j), row(j + 1), row(j + 2), v - j);
	};
}

/** f를 lo에서 step 간격으로 n칸 읽어, 자리마다 다른 폭 spread(y)로 고르게 평균 낸 매끈한 곡선 */
export function evened(f, spread, lo, step, n) {
	const rows = Array.from({ length: n + 1 }, (_, i) => {
		const y = lo + i * step;
		let [sum, all] = [0, 0];
		for (let k = -3; k <= 3; k += 0.25) {
			const [q, w] = [y + k * spread(y), Math.exp((-k * k) / 2)];
			sum += w * f(q);
			all += w;
		}
		return sum / all;
	});
	return (y) => {
		const u = clamp((y - lo) / step, 1, n - 2.001);
		const i = Math.floor(u);
		return cubic(rows[i - 1], rows[i], rows[i + 1], rows[i + 2], u - i);
	};
}

/** evened로 편 다음, 깎여 나간 만큼을 한 번 더 펴서 보탠다. 잔물결은 없어지고 굵은 굴곡의 높이는 남는다 */
export function faired(f, spread, lo, step, n) {
	const base = evened(f, spread, lo, step, n);
	const lost = evened((y) => f(y) - base(y), spread, lo, step, n);
	return (y) => base(y) + lost(y);
}
