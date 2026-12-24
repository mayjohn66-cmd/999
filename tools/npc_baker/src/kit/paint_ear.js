// 귀 그림(공용) — 귓바퀴 안쪽 골의 초승달 그늘과, 귓구멍 둘레의 짙은 자리.
import { Pen } from '../pen.js';
import { lerp } from '../util.js';
import { EAR, earUV } from './ear.js';

/** 귀 둘레의 자리 a에서 b까지 곡선 f를 따라가는 점들. f는 자리 → [u, v] */
const along = (f, a, b, n = 22) => Array.from({ length: n + 1 }, (_, i) => f(lerp(a, b, i / n), i / n));
const between = (p, q, k) => [lerp(p[0], q[0], k), lerp(p[1], q[1], k)];

/** 첫 인자는 아틀라스. ear 칸에 그린다 */
export function paintEar({ px, RECT, SWATCH }, ctx) {
	const pen = new Pen(ctx, (u, v) => px('ear', ...earUV(u, v)));
	ctx.fillStyle = SWATCH.skin;
	ctx.fillRect(...RECT.ear);
	const { rim, helix, groove, ridge, bowl } = EAR;
	const bell = (k) => Math.sin(k * Math.PI) ** 0.55;

	// 귓불 아래쪽과 귓바퀴 바깥 가장자리: 옅게 돌아가는 면
	pen.area(along((t) => rim(t), 9.2, 12.9), along((t, k) => between(rim(t), helix(t), 0.42 * bell(k)), 12.9, 9.2)).fill('#f3c4b2', 0.75);
	// 귓바퀴 안쪽 골
	pen.area(along((t) => between(helix(t), groove(t), 0.12), 2.1, 9.3), along((t, k) => between(helix(t), ridge(t), 0.12 + 0.62 * bell(k)), 9.3, 2.1)).fill('#dfa190', 1);
	// 안귓바퀴와 귓구멍 사이의 턱
	pen.area(along((t) => bowl(t), 4, 9.6), along((t, k) => between(bowl(t), ridge(t), 0.4 * bell(k)), 9.6, 4)).fill('#f3c4b2', 0.8);
	// 귓구멍 둘레의 오목한 자리
	const hollow = along((t) => bowl(t), 0, 14, 44);
	pen.area(hollow).fill('#cd8676');
	pen.area(hollow).clip();
	pen.area([[-13, -4.6], [-8.6, -3.6], [-5.6, 0.4], [-6.2, 4.6], [-9, 7]], { corner: true, pts: [[-9, 7], [-14, 7], [-13, -4.6]] }).fill('#b56b5d', 0.75); // 이주 뒤로 들어가는 구멍
	pen.unclip();

	pen.line(along((t) => bowl(t), 11.6, 16.2), 3.2, '#9d5648', { alpha: 0.85, ends: [0.1, 0.1] });
	pen.line(along((t) => helix(t), 2.2, 9.6), 2.8, '#b2705f', { alpha: 0.75, ends: [0.1, 0.1] });
}
