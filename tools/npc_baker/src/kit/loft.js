// 단면을 이어 만든 덩어리를 "안쪽이 −, 바깥쪽이 +인 대략의 거리"로 다루는 공용 도구. 길이는 mm
import { clamp, norm } from '../util.js';

/** 앞뒤 깊이가 다른 둥근 단면. 가운데에서 (u, v)로 뻗은 선을 따라 잰, 겉면까지의 거리 */
function section(u, v, a, front, back, nf, nb) {
	const [d, n] = v >= 0 ? [front, nf] : [back, nb];
	const q = Math.pow(Math.pow(Math.abs(u) / a, n) + Math.pow(Math.abs(v) / d, n), 1 / n);
	return q < 1e-4 ? -Math.min(a, d) : Math.hypot(u, v) * (1 - 1 / q);
}

/**
 * 높이마다의 가로 단면으로 적은 기둥(몸통, 다리).
 * @param S 높이의 함수들: w 반폭, f 앞 z, b 뒤 z, e 가장 넓은 자리의 z, nf · nb 앞뒤 단면이 네모난 정도(2가 타원), x 가운데의 x(없으면 0). range = [아래 끝, 위 끝]
 * @returns field(x, y, z) 거리, at(a, y) 둘레 각 a(0이 앞, +가 +x쪽)의 겉면 자리, angle([x, y, z]) 그 반대
 */
export function column({ w, f, b, e, nf, nb, x = () => 0, range: [lo, hi] }) {
	const cut = (px, y, z) => {
		const c = e(y);
		return section(px - x(y), z - c, w(y), f(y) - c, c - b(y), nf(y), nb(y));
	};
	function field(px, y, z) {
		const q = clamp(y, lo, hi);
		const d = cut(px, q, z);
		if (q !== y) return Math.hypot(Math.max(0, d), y - q);
		// 어깨처럼 거의 누운 면에서는 옆으로 잰 거리가 실제보다 훨씬 길다. 비탈만큼 줄인다
		const s = cut(px, Math.min(hi, y + 0.6), z) - cut(px, Math.max(lo, y - 0.6), z);
		return d / Math.hypot(1, s / 1.2);
	}
	const pow = (v, n) => Math.sign(v) * Math.pow(Math.abs(v), 2 / n);
	function at(a, y) {
		const [s, c] = [Math.sin(a), Math.cos(a)];
		const n = c >= 0 ? nf(y) : nb(y);
		return [x(y) + w(y) * pow(s, n), y, e(y) + (c >= 0 ? f(y) - e(y) : e(y) - b(y)) * pow(c, n)];
	}
	function angle([px, y, z]) {
		const v = z - e(y);
		const n = v >= 0 ? nf(y) : nb(y);
		const inv = (t) => Math.sign(t) * Math.pow(Math.abs(t), n / 2);
		return Math.atan2(inv((px - x(y)) / w(y)), inv(v / (v >= 0 ? f(y) - e(y) : e(y) - b(y))));
	}
	return { field, at, angle };
}

/**
 * 굽은 축을 따라간 단면으로 적은 팔. 축은 xy 평면에 있다.
 * @param joints 축이 지나는 자리 [x, y]들. 마디마다 turn 길이에 걸쳐 서서히 꺾인다
 * @param S 축을 따라 잰 거리 t(첫 자리가 0)의 함수들: o 바깥쪽, i 안쪽 끝(축에서 옆으로 잰 값, 안쪽이 −), z 가운데 z, d 앞뒤 반깊이, n 네모난 정도. range = [처음, 끝]
 * @returns field(x, y, z), at(a, t) 둘레 각 a(0이 앞, +가 바깥)의 겉면 자리, locate([x, y, z]) 그 반대인 [a, t], angle과 along은 그 하나씩, axis(t), tangent(t)
 */
export function limb(joints, { o, i, z, d, n, range: [lo, hi] }, turn = 26) {
	const L = [0];
	const dirs = joints.slice(1).map((p, k) => {
		const v = [p[0] - joints[k][0], p[1] - joints[k][1]];
		const l = Math.hypot(...v);
		L.push(L[k] + l);
		return [v[0] / l, v[1] / l];
	});
	const axis = (t) => {
		let k = 0;
		while (k < dirs.length - 1 && t > L[k + 1]) k++;
		return [joints[k][0] + dirs[k][0] * (t - L[k]), joints[k][1] + dirs[k][1] * (t - L[k])];
	};
	const tangent = (t) => {
		const [a, b] = [axis(t - turn), axis(t + turn)];
		return norm([b[0] - a[0], b[1] - a[1], 0]);
	};
	/** 어느 단면에 놓인 자리인가 */
	function along(px, py) {
		let t = 0;
		for (let k = 0; k < 6; k++) {
			const [c, v] = [axis(t), tangent(t)];
			const e = (px - c[0]) * v[0] + (py - c[1]) * v[1];
			t += e;
			if (Math.abs(e) < 0.01) break;
		}
		return t;
	}
	const cut = (px, py, pz, t) => {
		const [c, v] = [axis(t), tangent(t)];
		const u = -(px - c[0]) * v[1] + (py - c[1]) * v[0]; // 바깥쪽이 +
		const [p, q] = [o(t), i(t)];
		return section(u - (p + q) / 2, pz - z(t), (p - q) / 2, d(t), d(t), n(t), n(t));
	};
	function field(px, py, pz) {
		const s = along(px, py);
		const t = clamp(s, lo, hi);
		const f = cut(px, py, pz, t);
		if (t !== s) return Math.hypot(Math.max(0, f), s - t);
		if (t > lo + 60) return f;
		// 둥근 끝에서는 축을 따라 벌어지는 비탈만큼 줄인다
		const v = tangent(t);
		const move = (k) => cut(px + v[0] * k, py + v[1] * k, pz, clamp(t + k, lo, hi));
		return f / Math.hypot(1, (move(0.6) - move(-0.6)) / 1.2);
	}
	const pow = (v, m) => Math.sign(v) * Math.pow(Math.abs(v), 2 / m);
	function at(a, t) {
		const [c, v, m, p, q] = [axis(t), tangent(t), n(t), o(t), i(t)];
		const u = (p + q) / 2 + ((p - q) / 2) * pow(Math.sin(a), m);
		return [c[0] - v[1] * u, c[1] + v[0] * u, z(t) + d(t) * pow(Math.cos(a), m)];
	}
	function locate([px, py, pz]) {
		const t = along(px, py);
		const [c, v, m, p, q] = [axis(t), tangent(t), n(t), o(t), i(t)];
		const u = -(px - c[0]) * v[1] + (py - c[1]) * v[0];
		const inv = (k) => Math.sign(k) * Math.pow(Math.abs(k), m / 2);
		return [Math.atan2(inv((u - (p + q) / 2) / ((p - q) / 2)), inv((pz - z(t)) / d(t))), t];
	}
	return { field, at, locate, angle: (p) => locate(p)[0], along: ([px, py]) => along(px, py), axis, tangent, lengths: L };
}
