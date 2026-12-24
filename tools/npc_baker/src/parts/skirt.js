// 주름치마와 속바지.
// 주름은 정면 가운데와 뒤 가운데에서 바깥으로 겹쳐 나가는 외주름 — 옆선에서 만난다.
import { Part } from '../mesh.js';
import { swatch, uv } from '../atlas.js';
import { lerp, smooth, TAU } from '../util.js';
import { blend, wLeg, wSkirt } from '../rig.js';
import { HEM, leg, skirt } from './shapes.js';

export const PLEATS = 20;
export const SKIRT_SHADE = [0.7, 0.645, 0.69];
export const SKIRT_INK = '#21100d';
const TOP = 0.984;
const STEP = TAU / PLEATS;
export const skirtV = (y) => (TOP - y) / (TOP - HEM);

/** 겹친 천이 물러나는 깊이. 허리에서는 납작하고 밑단에서 가장 깊다. */
export const depth = (y) => 0.0008 + 0.0052 * smooth(0.985, 0.6, y);

// 한 폭 안의 정점 자리(0 = 안쪽, 이웃 밑으로 들어간 쪽 / 1 = 바깥쪽, 이웃을 덮는 쪽)
const STOPS = [0, 0.16, 0.55, 1];
const LIFT = {
	mid: (t) => 0.06 * Math.sin(Math.PI * t),
	fold: (t) => -Math.pow(1 - t, 1.25),
	side: (t) => -1 + 0.55 * Math.sin(Math.PI * t),
};

/**
 * @param shadeAt (방위각, 높이) => 0~1 앞치마가 드리운 그늘
 */
export function buildSkirt(shadeAt = () => 0, hidden = () => false) {
	const part = new Part('Skirt', { shade: SKIRT_SHADE, ink: SKIRT_INK });
	const ys = [HEM, 0.566, 0.6, 0.611, 0.63, 0.68, 0.74, 0.8, 0.85, 0.895, 0.93, 0.955, 0.972, TOP];
	const rows = ys.length - 1;
	const color = (a, y) => 1 - 0.36 * shadeAt(a, y);
	const rim = []; // 밑단 테두리(안감과 잇는다)
	for (let k = -PLEATS / 2; k < PLEATS / 2; k++) {
		const n = Math.abs(k);
		const kind = n === 0 || n === 10 ? 'mid' : n === 5 ? 'side' : 'fold';
		const col = kind === 'mid' ? 0 : kind === 'side' ? 3 : 1 + (n % 2);
		const s = k >= 0 ? 1 : -1;
		// 안쪽 모서리가 어느 방향인가(앞쪽 폭은 정면을, 뒤쪽 폭은 등을 향한다)
		const inner = kind === 'fold' ? (n < 5 ? -s : s) : -1;
		const under = (y) => 0.0046 / Math.max(0.12, Math.hypot(...skirt(k * STEP, y).filter((_, i) => i !== 1)));
		const tuck = kind === 'side';
		const place = (t, y) => {
			let a = k * STEP - inner * STEP * (t - 0.5);
			if (kind === 'fold' && t === 0) a += inner * under(y);
			if (tuck && t === 0) a -= under(y);
			if (tuck && t === 1) a += under(y);
			return { a, p: skirt(a, y, LIFT[kind](t) * depth(y)) };
		};
		const order = inner < 0 ? STOPS : [...STOPS].reverse(); // 방위각이 커지는 순서
		part.grid(order.length - 1, rows, (_, __, i, j) => {
			const t = order[i];
			const y = ys[j] + (j === 0 ? 0.0035 * (1 + Math.min(0, LIFT[kind](t))) * -1 : 0);
			const { a, p } = place(t, y);
			if (j === 0) rim.push([a, p]);
			return { p, uv: uv('skirt', (col + 0.012 + 0.976 * t) / 4, skirtV(ys[j])), w: wSkirt(p), c: color(a, ys[j]), line: hidden(a, ys[j]) ? 0 : kind === 'mid' ? 1 : smooth(0.1, 0.6, t) };
		});
		// 덮은 모서리의 옆면: 이웃 폭 밑으로 파고든다
		if (kind !== 'side')
			for (const e of kind === 'mid' ? [0, 1] : [1]) {
				const sign = kind === 'mid' ? (e ? 1 : -1) : -inner;
				part.grid(
					1,
					rows,
					(u, __, i, j) => {
						const y = ys[j];
						const edge = k * STEP + sign * STEP * 0.5;
						const a = edge - sign * under(y) * i;
						const p = skirt(a, y, -depth(y) * i);
						return { p, uv: swatch('skirtFold'), w: wSkirt(p), line: i || hidden(a, y) ? 0 : 1, bias: -0.35 };
					},
					{ flip: sign > 0 },
				);
			}
	}
	part.normals(62);
	// 안감: 밑단에서 안으로 접혀 올라간다
	const inside = new Part('SkirtIn', { shade: SKIRT_SHADE, ink: SKIRT_INK, line: 0 });
	rim.sort((p, q) => p[0] - q[0]);
	const m = rim.length;
	inside.grid(
		m,
		3,
		(_, __, i, j) => {
			const [a, p] = rim[i % m];
			const b = i === m ? a + TAU : a;
			const q = j === 0 ? p : skirt(b, [0, HEM + 0.004, 0.66, 0.8][j], -0.0165 - (j > 1 ? 0.003 : 0));
			return { p: q, uv: swatch('skirtIn'), w: wSkirt(q), bias: j ? 0.35 : 0 };
		},
		{ flip: true },
	);
	inside.normals(60);
	part.merge(inside);
	return part;
}

/** 치마 속은 짙은 속바지로 막는다. */
export function buildShorts() {
	const part = new Part('Shorts', { shade: [0.75, 0.7, 0.75], line: 0 });
	const dark = swatch('shorts');
	for (const s of [1, -1])
		part.grid(
			18,
			5,
			(u, v) => {
				const a = (u - 0.5) * TAU;
				const y = lerp(0.6, 0.87, v);
				const p = leg(a, y, 0.006 + 0.004 * v);
				p[0] *= s;
				return { p, uv: dark, w: blend(wLeg(p), [['Hips', 1]], smooth(0.8, 0.9, y)) };
			},
			{ flip: s < 0 },
		);
	// 골반을 덮는 통 — 어느 각도에서도 속이 비어 보이지 않는다
	part.grid(24, 3, (u, v) => {
		const a = (u - 0.5) * TAU;
		const y = lerp(0.8, 0.95, v);
		const p = skirt(a, y, -0.02 - 0.012 * (1 - v));
		return { p, uv: dark, w: wSkirt(p) };
	});
	part.grid(
		24,
		2,
		(u, v) => {
			const a = (u - 0.5) * TAU;
			const q = skirt(a, 0.8, -0.032);
			const p = [q[0] * v, 0.8 + (1 - v) * 0.03, q[2] * v];
			return { p, uv: dark, w: [['Hips', 1]] };
		},
		{ flip: true },
	);
	return part.normals();
}
