// 주름치마와 안감.
// 주름은 정면 가운데와 뒤 가운데에서 바깥으로 겹쳐 나가는 외주름 — 옆선에서 만난다.
import { thin } from '../kit/thin.js';
import { Part } from '../mesh.js';
import { INK, swatch, uv } from '../atlas.js';
import { lerp, smooth, TAU } from '../util.js';
import { wSkirt } from '../rig.js';
import { HEM, skirt } from './shapes.js';

const PLEATS = 20;
export const SKIRT_SHADE = [0.7, 0.645, 0.69];
const SKIRT_INK = INK.dark;
const TOP = 0.99;
const LID = 0.6; // 안쪽을 막는 판의 높이
const STEP = TAU / PLEATS;
// 텍스처 칸: 위 3/4은 허리부터 밑단까지의 네 가지 폭, 아래 1/4은 앞치마 그늘이 지는 앞쪽 폭들의 밑부분
const STRIP = 0.68;
const SPLIT = 0.75;
export const skirtCell = (col, t, y, strip) => [(col + 0.012 + 0.976 * t) / 4, strip ? lerp(SPLIT + 0.008, 1, (STRIP - y) / (STRIP - HEM)) : ((TOP - y) / (TOP - HEM)) * (SPLIT - 0.008)];
/** 앞에서 n번째 폭이 쓰는 그림: 0 가운데 맞주름, 1·2 겹친 폭, 3 옆선 */
export const skirtArt = (n) => (n === 0 || n === 10 ? 0 : n === 5 ? 3 : 1 + (n % 2));

/** 겉면의 자리(x, z) → n 앞에서 몇 번째 폭인가, t 덮이는 쪽 0에서 덮는 쪽 1까지, arc 폭의 너비 */
export const pleatOf = (x, z) => {
	const a = Math.atan2(x, z);
	const k = Math.round(a / STEP);
	const n = Math.abs(k);
	const out = (k >= 0 ? 1 : -1) * (n < 5 ? 1 : -1); // 덮는 모서리가 있는 쪽
	return { n, t: 0.5 + (out * (a - k * STEP)) / STEP, arc: STEP * Math.hypot(x, z) };
};
/** 겹친 천이 물러나는 깊이. 허리에서는 납작하고 밑단에서 가장 깊다. */
const depth = (y) => 0.0012 + 0.0088 * smooth(0.985, 0.56, y);
/** 폭 경계(방위각 e)에서 이웃 밑으로 파고드는 각도. 양쪽 폭이 같은 값을 써야 틈이 없다. */
const under = (e, y) => 0.0052 / Math.max(0.12, Math.hypot(...skirt(e, y).filter((_, i) => i !== 1)));

// 한 폭 안의 정점 자리(0 = 안쪽, 이웃 밑으로 들어간 쪽 / 1 = 바깥쪽, 이웃을 덮는 쪽)
const STOPS = [0, 0.16, 0.5, 0.86, 0.95, 1];
/** 밑단 높이: 앞뒤 가운데가 조금 낮다. 폭마다 이웃을 덮는 쪽으로 갈수록 처져서 턱이 지고, 덮는 모서리는 둥글다 */
const hem = (a, t, kind) => {
	const ends = Math.abs(t * 2 - 1);
	const [low, edge] = { mid: [1, ends], fold: [t, t], side: [1 - ends, 0] }[kind];
	return HEM - 0.004 + 0.007 * Math.sin(a) ** 2 - 0.0062 * smooth(0, 0.8, low) + 0.0034 * smooth(0.86, 1, edge);
};
const LIFT = {
	mid: (t) => 0.06 * Math.sin(Math.PI * t),
	fold: (t) => -Math.pow(1 - t, 1.25),
	side: (t) => -1 + 0.55 * Math.sin(Math.PI * t),
};

/**
 * @param hidden (방위각, 높이) => 앞치마에 완전히 덮여 외곽선이 필요 없는 자리인가
 */
export function buildSkirt(hidden = () => false) {
	const part = new Part('Skirt', { shade: SKIRT_SHADE, ink: SKIRT_INK });
	const ys = [HEM, 0.566, 0.6, 0.611, 0.63, 0.68, 0.74, 0.8, 0.85, 0.895, 0.93, 0.955, 0.974, TOP];
	const rows = ys.length - 1;
	const rim = []; // 밑단 테두리(안감과 잇는다)
	for (let k = -PLEATS / 2; k < PLEATS / 2; k++) {
		const n = Math.abs(k);
		const kind = n === 0 || n === 10 ? 'mid' : n === 5 ? 'side' : 'fold';
		const col = skirtArt(n);
		const front = n <= 3; // 앞치마 그늘이 그려진 띠를 쓰는 폭
		const s = k >= 0 ? 1 : -1;
		// 안쪽 모서리가 어느 방향인가(앞쪽 폭은 정면을, 뒤쪽 폭은 등을 향한다)
		const inner = kind === 'fold' ? (n < 5 ? -s : s) : -1;
		const tuck = kind === 'side';
		const place = (t, y) => {
			let a = k * STEP - inner * STEP * (t - 0.5);
			// 덮는 폭의 옆면보다 조금 더 들어가야 사이가 벌어져 보이지 않는다
			if (kind === 'fold' && t === 0) a += inner * 1.6 * under(a, y);
			if (tuck && t === 0) a -= 1.6 * under(a, y);
			if (tuck && t === 1) a += 1.6 * under(a, y);
			return { a, p: skirt(a, y, LIFT[kind](t) * depth(y)) };
		};
		const order = inner < 0 ? STOPS : [...STOPS].reverse(); // 방위각이 커지는 순서
		part.grid(order.length - 1, rows, (_, __, i, j) => {
			const t = order[i];
			const y = j ? ys[j] : hem(k * STEP, t, kind);
			const { a, p } = place(t, y);
			if (j === 0) rim.push([a, p]);
			const strip = front && ys[j] <= STRIP;
			return { p, uv: uv('skirt', ...skirtCell(strip ? n : col, t, ys[j], strip)), uv2: strip && ys[j] === STRIP ? uv('skirt', ...skirtCell(col, t, STRIP)) : null, w: wSkirt(p), line: hidden(a, ys[j]) ? 0 : kind === 'fold' ? 0.8 * smooth(0.1, 0.6, t) : 1 };
		});
		// 덮은 모서리의 옆면: 이웃 폭 밑으로 파고든다
		if (kind !== 'side')
			for (const e of kind === 'mid' ? [0, 1] : [1]) {
				const sign = kind === 'mid' ? (e ? 1 : -1) : -inner;
				part.grid(
					1,
					rows,
					(u, __, i, j) => {
						const y = j ? ys[j] : hem(k * STEP, 1, kind);
						const edge = k * STEP + sign * STEP * 0.5;
						const a = edge - sign * under(edge, y) * i;
						const p = skirt(a, y, -depth(y) * i);
						return { p, uv: swatch('skirtFold'), w: wSkirt(p), line: i || hidden(a, y) ? 0 : kind === 'mid' ? 1 : 0.8, bias: -0.35 };
					},
					{ flip: sign < 0 },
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
		2,
		(_, __, i, j) => {
			const [a, p] = rim[i % m];
			const b = i === m ? a + TAU : a;
			const q = j === 0 ? p : skirt(b, j === 1 ? p[1] + 0.005 : LID + 0.006, -0.0165 - (j - 1) * 0.003);
			return { p: q, uv: swatch('skirtIn'), w: wSkirt(q), bias: j ? 0.35 : 0 };
		},
		{ flip: true },
	);
	inside.normals(60);
	part.merge(inside);
	return thin(part);
}

/** 치마 안쪽을 통째로 막는 어두운 안감 판. 어느 각도에서 봐도 속이 비어 보이지 않는다. */
export function buildLining() {
	const part = new Part('SkirtLining', { shade: [0.75, 0.7, 0.75], line: 0 });
	const each = ['Skirt_F', 'Skirt_B', 'Skirt_L', 'Skirt_R'].map((b) => [b, 0.25]);
	part.grid(24, 2, (u, v) => {
		const rimAt = skirt((u - 0.5) * TAU, LID, -0.012);
		const p = [rimAt[0] * v, LID + 0.012 * (1 - v), rimAt[2] * v];
		return { p, uv: swatch('shorts'), w: v ? wSkirt(rimAt) : each };
	});
	return part.normals();
}
