// 목에서 발까지 드러난 살. 겉면은 trunk.js와 face.js의 식이고, 여기서는 그 위에 그물을 짠다. 길이는 mm.
// 옷에 덮이는 자리는 가장자리 속으로 조금 들어간 데까지만 있다.
import { finish, lay, relax, settle, slope, stops, unsliver, weave, whole } from '../../../npc_baker/src/kit/weave.js';
import { Part } from '../../../npc_baker/src/mesh.js';
import { cross, curve, len, lerp, mix, mul, norm, smooth, sub, TAU } from '../../../npc_baker/src/util.js';
import { INK, uv } from '../atlas.js';
import { wArm, wLeg, wNeck } from '../rig.js';
import { ARMHOLE, NECKLINE, RIDGE, turnOf } from './edges.js';
import * as face from './face.js';
import { buildFoot, footCalm, footFace, footLine, footTurn, footUV, SHANK } from './foot.js';
import { buildHand, CUFF, handLine, handOf, handUV } from './hand.js';
import { SKIN_SHADE } from '../shades.js';
import { armLean, leanBy, legLean, throatLean } from './shade.js';
import { rim } from './skull.js';
import { neckUV } from './throat.js';
import { A0, arm, body, leg, torso } from './trunk.js';

// 겉면이 살짝 겹쳐 보이는 골마다 짧은 선이 생기지 않게, 몸통 가까이의 외곽선은 조금 뒤로 물린다(calm: 2). 뒤가 트인 윤곽에는 그대로 남는다
const SKIN = { shade: SKIN_SHADE, ink: INK.skin };
/** 머리와 몸을 이은 살 전체의 거리 */
const flesh = (x, y, z) => (y > 1360 ? face.field(x, y, z) : body(x, y, z));
const out = (p) => norm(slope(flesh, p));
const m = (p) => mul(p, 0.001);
/** 옷 속으로 들어가는 길이 */
const HIDE = 11;
/** 옷 속의 살에는 외곽선이 없다. 선이 옷감 위로 비치지 않는다. end는 옷 속의 끝자리 */
const bare = (p, end) => smooth(HIDE - 1, HIDE + 5, len(sub(p, end)));

// ── 목과 가슴 위쪽 ──────────────────────────────────────
export function buildNeck() {
	const part = new Part('Neck', SKIN);
	const cols = rim.length - 1;
	const reach = curve([[0, 0], [95, RIDGE], [180, 1]]); // 머리의 세로줄(방위각) → 목둘레선의 자리
	const ways = rim.map((d) => {
		const from = face.ray(d); // 머리 맨 아랫줄에서 그대로 이어받는다
		const to = NECKLINE.off(reach((Math.atan2(d[0], d[2]) * 180) / Math.PI), HIDE);
		const a = torso.angle(from);
		return { from, to, under: torso.at(a, from[1] - 14), foot: torso.at(a, lerp(from[1], to[1], 0.55)) };
	});
	const onto = (p) => settle(flesh, p);
	// 턱 밑에서 목으로 꺾이는 자리는 촘촘하게 따로 두고, 그 아래를 고르게 편다
	const chin = [0, 0.18, 0.4, 0.68].map((t) => ways.map(({ from, under }) => (t ? onto(mix(from, under, t)) : from)));
	const at = relax(lay((i, t) => {
		const { under, foot, to } = ways[i];
		return t === 1 ? to : onto(mix(mix(under, foot, t), mix(foot, to, t), t));
	}, cols, 20), onto);
	weave(part, cols, [...chin, ...at].map((row) => (i) => row[i]), (p, i) => {
		return { uv: neckUV(Math.atan2(p[0], p[2]), p[1]), w: wNeck(m(p)), line: bare(p, ways[i].to), calm: 2 };
	}, out);
	return whole(leanBy(finish(part, 3, ([, y]) => smooth(1345, 1325, y)), throatLean), ([u, v]) => [2 * uv('neck', 0.5, 0)[0] - u, v]);
}

// ── 팔 ──────────────────────────────────────────────────
const ARM_COLS = 40; // 손의 틀이 나누는 수와 같다
const FREE = 128; // 팔이 몸통에서 다 떨어진 자리
/** 팔의 그림이 칸에서 차지하는 높이: 어깨 끝에서 몸통을 다 벗어난 자리까지, 손목까지 */
const [ARMPIT, WRIST] = [0.18, 0.5];
export function buildArm() {
	const part = new Part('LeftArm', SKIN);
	// 팔이 몸통에서 돋는 선: 팔 둘레각마다 몸통 겉면을 벗어나는 자리
	const root = [];
	for (let k = 0; k <= 144; k++) {
		const a = Math.PI / 2 - (k / 144) * TAU;
		const trunk = (t) => torso.field(...arm.at(a, t));
		let t = 150;
		while (t > A0 && trunk(t) > 0) t -= 3;
		let [lo, hi] = [Math.max(A0, t), t + 3];
		for (let n = 0; n < 14; n++) {
			const mid = (lo + hi) / 2;
			if (trunk(mid) > 0) hi = mid;
			else lo = mid;
		}
		root.push([turnOf(arm.at(a, lo)), a, lo]);
	}
	// 옆에서 본 방향이 한쪽으로만 커지게 펴서 표로 쓴다
	const turn = root.map(([f]) => f);
	for (let i = 1; i < turn.length; i++) while (turn[i] < turn[i - 1] - Math.PI) turn[i] += TAU;
	for (let i = 1; i < turn.length; i++) turn[i] = Math.max(turn[i], turn[i - 1] + 1e-4);
	const angle = curve(root.map(([, a], i) => [turn[i], a]));
	const start = curve(root.map(([, , t], i) => [turn[i], t]));
	const ways = Array.from({ length: ARM_COLS + 1 }, (_, i) => {
		const k = i / ARM_COLS;
		let f = turnOf(ARMHOLE.at(k));
		if (k > 0.5 && f < 0) f += TAU;
		return { from: ARMHOLE.off(k, HIDE), a0: angle(f), t0: start(f), a1: Math.PI / 2 - k * TAU };
	});
	ways[ARM_COLS] = { ...ways[0], a0: ways[0].a0 - TAU, a1: ways[0].a1 - TAU }; // 한 바퀴 돌아 처음 줄과 만난다
	const onto = (p) => settle(body, p);
	const over = (i, t) => {
		const { from, a0, t0, a1 } = ways[i];
		if (t < 0.25) return t ? onto(mix(from, arm.at(a0, t0), t * 4)) : from;
		const [s, u] = [(t - 0.25) / 0.75, (1 - t) / 0.75];
		const p = arm.at(u * u * a0 + (1 - u * u) * a1, u * u * t0 + 2 * u * s * (t0 + 22) + s * s * FREE);
		return t < 1 ? onto(p) : p;
	};
	const hand = buildHand(ARM_COLS);
	const down = (i, t) => (t === 1 ? hand.V[hand.rim[i]] : arm.at(ways[i].a1, lerp(FREE, CUFF, t)));
	const JOIN = 26; // 몸통에서 돋아나는 자리의 가로줄 수
	const rows = [
		...relax(lay(over, ARM_COLS, JOIN), onto, { ring: true }).map((row) => (i) => row[i]),
		...stops(down, ARM_COLS, { shortest: 4, longest: 10 }).slice(1).map((t) => (i) => down(i, t)),
	];
	// 팔과 몸통이 만나는 골은 어느 쪽에서 봐도 윤곽이 아니다. 겨드랑이 위로는 선을 지워 점선이 새지 않게 한다. 가슴과 이어지는 팔 앞쪽도 마찬가지다
	const crease = (p) => {
		const groove = 1 - smooth(1, 10, Math.abs(torso.field(...p) - arm.field(...p)));
		const front = smooth(-14, 2, p[2]) * Math.max(smooth(150, 134, p[0]) * smooth(1290, 1272, p[1]), smooth(134, 122, p[0]) * smooth(1324, 1318, p[1]));
		return 1 - Math.max(groove * smooth(1234, 1252, p[1]) * smooth(1320, 1308, p[1]), front * smooth(1216, 1238, p[1]));
	};
	// 어깨 위의 살은 옷에서 팔까지 넉넉히 늘어나고, 겨드랑이는 짧게 늘어나야 팔을 들었을 때 밑으로 처지지 않는다
	const free = (p, end) => smooth(0, lerp(32, 54, smooth(1190, 1290, end[1])), len(sub(p, end)) - HIDE);
	// 겨드랑이에서는 팔을 따라 잰 거리가 거의 같은 면이 넓어서, 그림의 높이를 줄 번호로 고르게 나눈다
	const height = (p, j) => (j <= JOIN ? (ARMPIT * j) / JOIN : lerp(ARMPIT, WRIST, (arm.along(p) - FREE) / (CUFF - FREE)));
	weave(part, ARM_COLS, rows, (p, i, j) => ({ uv: uv('arm', 1 - i / ARM_COLS, height(p, j)), w: wArm(m(p), free(p, ways[i].from)), line: bare(p, ways[i].from) * crease(p), calm: 2 * smooth(150, 120, arm.along(p)) }), out);
	// 손목 고리의 법선은 손과 이어서 구한다
	for (let i = 0; i <= ARM_COLS; i++) part.fixed.delete(part.P.length - 1 - i);
	const seat = new Map();
	const spot = (i, palm) => {
		const key = i * 2 + palm;
		if (!seat.has(key)) seat.set(key, part.v(m(hand.V[i]), handUV(handOf(hand.V[i]), palm), { w: wArm(m(hand.V[i])), line: handLine(handOf(hand.V[i])) }));
		return seat.get(key);
	};
	for (const q of hand.Q) {
		const [a, b, c, d] = q.map((i) => hand.V[i]);
		const palm = cross(sub(c, a), sub(d, b))[2] > 0 ? 1 : 0;
		part.quad(...q.map((i) => spot(i, palm)));
	}
	return leanBy(finish(unsliver(part), 5, (p) => smooth(430, 370, arm.along(p))), armLean);
}

// ── 다리 ────────────────────────────────────────────────
const LEG_COLS = 48; // 발의 틀이 나누는 수와 같다
const THIGH = 692;
/** 다리의 그림 자리: 둘레 각(0이 앞, +가 바깥)과 높이 */
const legUV = (a, y) => uv('leg', 0.5 + a / TAU, (0.5 * (THIGH - y)) / (THIGH - SHANK));
export function buildLeg() {
	const part = new Part('LeftLeg', SKIN);
	const foot = buildFoot(LEG_COLS);
	const turn = (i) => (i / LEG_COLS - 0.5) * TAU;
	const path = (i, t) => (t === 1 ? foot.V[foot.rim[i]] : leg.at(turn(i), lerp(THIGH, SHANK, t)));
	weave(part, LEG_COLS, stops(path, LEG_COLS, { shortest: 4, longest: 11 }).map((t) => (i) => path(i, t)), (p, i) => ({ uv: legUV(turn(i), p[1]), w: wLeg(m(p)), line: smooth(682, 678, p[1]) }), out);
	for (let i = 0; i <= LEG_COLS; i++) part.fixed.delete(part.P.length - 1 - i);
	const seat = new Map();
	for (const q of foot.Q) {
		const pts = q.map((i) => foot.V[i]);
		const n = norm(cross(sub(pts[2], pts[0]), sub(pts[3], pts[1])));
		const mid = mix(pts[0], pts[2], 0.5);
		const [face, about] = [footFace(mid, n), footTurn(mid)];
		part.quad(...q.map((i) => {
			let a = footTurn(foot.V[i]);
			if (Math.abs(a - about) > TAU / 2) a += a < about ? TAU : -TAU; // 뒤꿈치 한가운데의 이음매
			const spot = footUV(face, foot.V[i], a);
			const key = `${i}:${face}:${Math.round(spot[0] * 4096)}`;
			if (!seat.has(key)) seat.set(key, part.v(m(foot.V[i]), spot, { w: wLeg(m(foot.V[i])), line: footLine(foot.V[i]), calm: footCalm(foot.V[i]) }));
			return seat.get(key);
		}));
	}
	return leanBy(finish(unsliver(part), 5, ([, y]) => smooth(100, 160, y)), legLean);
}
