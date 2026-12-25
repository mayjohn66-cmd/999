// 팔뚝과 손. 손은 공용 소체의 편 손(kit/hand.js)을 시트의 크기로 줄여, 손가락을 구부리고 엄지를 손바닥 쪽으로 모은 것이다. 길이는 mm.
// 소매 속은 만들지 않는다. 살은 소매단 속으로 조금 들어간 데까지만 있다.
import { uv } from '../atlas.js';
import { faired } from '../kit/field.js';
import { FLAT, handChart, makeHand, RING, webLine } from '../kit/hand.js';
import { limb } from '../kit/loft.js';
import { thin } from '../kit/thin.js';
import { ease, finish, sinkHollows, slope, stops, unsliver, weave } from '../kit/weave.js';
import { Part } from '../mesh.js';
import { wArm } from '../rig.js';
import { cross, curve, dot, gauss, lerp, mad, mix, mul, norm, smooth, sub, TAU } from '../util.js';
import { SKIN_INK, SKIN_SHADE } from './head.js';

// ── 팔뚝 ────────────────────────────────────────────────
/** 팔을 따라 잰 거리 t: 팔꿈치가 0, 소매단 끝이 94, 손목이 212 */
export const [SLEEVE_END, CUFF] = [94, 204];
const HIDE = 15; // 소매단 속으로 들어가는 길이
const table = (rows, spread = 5) => faired(curve(rows), () => spread, 60, 0.5, 316);
export const forearm = limb([[215.5, 1033], [313.5, 848]], {
	o: table([[60, 28], [75, 26.6], [90, 25.2], [99, 24.5], [108, 23.7], [116, 22.9], [125, 22.1], [134, 21.5], [142, 20.7], [151, 20.3], [160, 19.7], [169, 19.4], [178, 19.1], [187, 18.8], [196, 18.8], [206, 18.8], [216, 19.2]]),
	i: table([[60, -33], [75, -31], [90, -28.6], [100, -27], [111, -25.3], [121, -23.7], [131, -22], [141, -20.4], [150, -19.1], [160, -17.9], [170, -17], [179, -16.3], [189, -15.8], [195, -16.2], [200, -17.2], [205, -19], [210, -21.2], [216, -23.6]]),
	z: table([[60, -36.5], [85, -35.2], [100, -34.2], [117, -32.5], [130, -31.3], [145, -29.3], [160, -27.1], [175, -24.6], [190, -21.9], [197, -20.9], [205, -19.7], [212, -18.4], [218, -17.4]]),
	d: table([[60, 30.5], [85, 29.4], [100, 28.4], [117, 27], [130, 25.6], [145, 24], [160, 22.6], [175, 21.4], [190, 20.5], [197, 20.4], [205, 20.7], [212, 21.2], [218, 21.8]]),
	n: () => 2.1,
	range: [70, 214],
});

// ── 손 ──────────────────────────────────────────────────
// 팔을 내린 자세에서 손등은 바깥, 엄지는 앞, 손바닥은 허벅지를 본다. u와 w는 시트의 정면에서, v는 옆에서 쟀다
const WRIST = [315.5, 845.5, -21];
const U = [0.515, -0.857, 0];
export const THUMB = [0, 0, 1]; // 엄지 쪽(v)
const PALM = [-0.857, -0.515, 0]; // 왼손바닥이 보는 쪽(w)
const place = ([u, v, w]) => mad(mad(mad(WRIST, U, u), THUMB, v), PALM, w);
export const toHand = (p) => {
	const d = sub(p, WRIST);
	return [dot(d, U), dot(d, THUMB), dot(d, PALM)];
};
/** 고리마다 한 줄: u, 그다음은 꼭짓점 열 개의 [v, w]. 손등의 엄지 쪽에서 시작해 새끼 쪽을 돌아 손바닥의 엄지 쪽에서 끝난다 */
const ring = ([u, ...at]) => at.map(([v, w]) => [u, v, w]);
export const HAND = {
	palm: [
		[4, [25, -4.4], [17.4, -14.6], [3.4, -18.9], [-11.4, -15.2], [-18.4, -5.6], [-18.5, 7.4], [-11.6, 15.2], [3, 21.8], [16.4, 24], [24.4, 13.4]],
		[13, [28.6, 1.2], [19.6, -13.4], [4.6, -19.2], [-11, -14.6], [-18.8, -4.6], [-18.9, 7.8], [-11.6, 14.8], [4.4, 21.4], [17.6, 27.2], [27.2, 20]],
		[25, [35, 8], [24, -11], [6.6, -18.8], [-10.8, -13.6], [-21, -3.4], [-21.2, 8.6], [-12.2, 14.4], [3.6, 18.4], [18, 28.4], [31.6, 27.6]],
		[47, [31.4, -5], [20.4, -16.8], [3, -16.6], [-14, -11], [-24.8, -2], [-25, 9.4], [-14.6, 12.6], [2, 11.4], [16, 13], [27, 14.6]],
		[60, [30.6, -13], [21, -18], [3, -15], [-14.2, -8.8], [-26.4, 0], [-26.6, 11.4], [-15, 12.6], [2, 8.8], [17.6, 5], [29.4, 2]],
	].map(ring),
	back: [[76.5, 30.6, -14.4], [79, 13.4, -15.6], [75.5, -3.4, -12], [71, -16.6, -7], [67.4, -27.6, 0.4]],
	front: [[78, 30.6, -1.6], [80.6, 13.4, 0.6], [77, -3.4, 4.6], [72.4, -16.6, 10], [68.6, -27.6, 14]],
	fingers: [
		[[[90, 22.3, -7.2], 6.2, 6.8], [[104, 22, -5.8], 5.6, 6], [[116, 21.6, -5.4], 4.8, 5.2], [[123.5, 21.3, -5.8], 3.7, 3.9], [[127, 21.2, -6.4], 1.7, 1.9]],
		[[[92, 5.4, -2.6], 6.3, 7], [[106, 5.2, 3.2], 5.7, 6.2], [[118.5, 5, 8.4], 5, 5.3], [[127.5, 5, 11.6], 3.9, 4.1], [[132, 5, 13], 1.8, 2]],
		[[[87.5, -9.8, 4], 5.6, 6.6], [[100.5, -9.3, 10.6], 5.1, 5.9], [[111.5, -8.6, 16], 4.6, 5], [[118.5, -8.2, 19.4], 3.6, 3.8], [[122, -8, 21], 1.7, 1.9]],
		[[[78, -22.2, 11.6], 4.9, 5.6], [[88, -21.8, 17.4], 4.3, 4.8], [[94.6, -21.4, 21.6], 3.6, 3.9], [[98.4, -21.2, 24.2], 2.7, 2.9], [[101, -21, 26], 1.3, 1.5]],
	],
	thumb: [[[42.5, 35.4, 26], 7, 7.4], [[58, 38.8, 30.6], 5.9, 6.2], [[68.4, 40, 34.8], 5.1, 5.4], [[74.4, 40.6, 37.6], 3.5, 3.8], [[77.2, 40.9, 39.2], 1.6, 1.8]],
	roll: 0.7,
};

const COLS = 40; // 손의 틀이 나누는 수와 같다
/** 팔의 세로줄: 안쪽에서 시작해 앞 → 바깥 → 뒤로 돈다. 그림의 이음매가 몸에 가린다 */
const turn = (i) => (i / COLS - 0.25) * TAU;
const T0 = SLEEVE_END - HIDE;

export function buildArms() {
	const part = new Part('LeftArm', { shade: SKIN_SHADE, ink: SKIN_INK });
	const hand = makeHand({ ...HAND, wrist: RING.map((a) => toHand(forearm.at(-a, CUFF))) }, place, { from: forearm.at(turn(0), CUFF), toward: [0, 0, 1], cols: COLS });
	// 그림은 편 손 위에 그린다. 두 손은 꼭짓점의 차례가 같아서 번호로 짝짓는다
	const flat = makeHand({ ...FLAT, wrist: RING.map((a) => [-23, 0.4 + 19.8 * Math.cos(a), 14.8 * Math.sin(a)]) }, (p) => p, { from: [-23, 0, 14.8], toward: [0, 1, 0], cols: COLS });
	const down = (i, t) => (t === 1 ? hand.V[hand.rim[i]] : forearm.at(turn(i), lerp(T0, CUFF, t)));
	const m = (p) => mul(p, 0.001);
	const out = (p) => norm(slope(forearm.field, p));
	weave(part, COLS, stops(down, COLS, { shortest: 4, longest: 10 }).map((t) => (i) => down(i, t)), (p, i) => {
		const t = forearm.along(p);
		return { uv: uv('arm', i / COLS, (t - T0) / (CUFF - T0)), w: wArm(m(p)), line: smooth(SLEEVE_END - 2, SLEEVE_END + 6, t) };
	}, out);
	// 손목 고리의 법선은 손과 이어서 구한다
	for (let i = 0; i <= COLS; i++) part.fixed.delete(part.P.length - 1 - i);
	const seat = new Map();
	hand.Q.forEach((q, k) => {
		const [a, b, c, d] = flat.Q[k].map((i) => flat.V[i]);
		const palm = cross(sub(c, a), sub(d, b))[2] > 0;
		part.quad(...q.map((i) => {
			const key = i * 2 + palm;
			if (!seat.has(key)) seat.set(key, part.v(m(hand.V[i]), uv('hand', ...handChart(flat.V[i], palm)), { w: wArm(m(hand.V[i])), line: webLine(flat.V[i]) }));
			return seat.get(key);
		}));
	});
	const past = (p) => forearm.along(p) - CUFF; // 손목 고리를 지나온 거리
	ease(unsliver(part), (p) => gauss(past(p), 6));
	finish(part, 5, (p) => smooth(14, -40, past(p)));
	sinkHollows(part);
	part.P.forEach((p, i) => {
		const [q, n] = [mul(p, 1000), part.N[i]];
		const side = smooth(0.1, 0.5, dot(n, PALM)) * smooth(-10, 14, past(q));
		// 손바닥의 잔굴곡에 그늘이 얼룩지지 않게 한 판처럼 빛을 받는다
		part.N[i] = norm(mix(n, PALM, 0.7 * side * smooth(84, 66, past(q))));
		// 손바닥 쪽은 조금만 빛을 비켜도 그늘이 진다. 팔을 내리면 시트처럼 발그레한 그늘에 들고, 손을 흔들 때는 환하다
		part.S[i] = 0.1 * side;
	});
	thin(part);
	return [part, part.mirror()];
}
