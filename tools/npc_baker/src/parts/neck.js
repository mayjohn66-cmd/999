// 목
import { thin } from '../kit/thin.js';
import { Part } from '../mesh.js';
import { uv } from '../atlas.js';
import { lerp, mul, pace, TAU } from '../util.js';
import { wNeck } from '../rig.js';
import { neck } from './shapes.js';
import { SKIN_INK, SKIN_SHADE } from './head.js';

// ── 목 ──────────────────────────────────────────────────
const NECK_TOP = 1.385;
const NECK_LOW = 1.235;
const neckUV = (a, y) => uv('neck', 0.5 + a / TAU, (NECK_TOP - y) / (NECK_TOP - NECK_LOW));

export function buildNeck() {
	const part = new Part('Neck', { shade: SKIN_SHADE, ink: SKIN_INK });
	const FINE = 300;
	const tall = (i) => lerp(NECK_LOW, NECK_TOP, i / FINE);
	const ys = pace(Array.from({ length: FINE + 1 }, (_, i) => [0, 0.5, 1].map((k) => mul(neck(k * Math.PI, tall(i)), 1000))), { tol: 0.1, longest: 16, shortest: 2.5 }).map(tall); // 어깨로 벌어지는 자리일수록 촘촘하다
	part.grid(40, ys.length - 1, (u, v, i, j) => {
		const a = (u - 0.5) * TAU;
		const p = neck(a, ys[j]);
		return { p, uv: neckUV(a, ys[j]), w: wNeck(p) };
	});
	return thin(part.normals());
}
