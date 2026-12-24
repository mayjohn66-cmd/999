// 민소매와 반바지. 살에서 조금 띄운 면이고, 가장자리마다 안으로 말린 두께가 있다. 길이는 mm.
// 왼쪽 반(+x)만 짜서 뒤집어 붙인다.
import { root } from '../../../npc_baker/src/kit/field.js';
import { finish, hem, lay, relax, settle, slope, stops, weave, whole } from '../../../npc_baker/src/kit/weave.js';
import { Part } from '../../../npc_baker/src/mesh.js';
import { curve, len, lerp, mix, mul, norm, smooth, sub, TAU } from '../../../npc_baker/src/util.js';
import { INK, RECT, SIZE, swatch, uv } from '../atlas.js';
import { wLeg, wTorso } from '../rig.js';
import { COVER } from '../sheet.js';
import { ARMHOLE, NECKLINE, shortsHem, tankHem } from './edges.js';
import { CLOTH_SHADE } from '../shades.js';
import { leanBy, shortsLean, tankLean } from './shade.js';
import { body, leg, torso } from './trunk.js';

const out = (p) => norm(slope(body, p));
const m = (p) => mul(p, 0.001);
/** 오른쪽 반의 그림 자리: 칸 안에서는 좌우로 뒤집고, 단색 칸은 그대로 둔다 */
const over = (cell) => ([u, v]) => (inside(cell, u, v) ? [2 * uv(cell, 0.5, 0)[0] - u, v] : [u, v]);
const inside = (cell, u, v) => {
	const [x, y, w, h] = RECT[cell].map((k) => k / SIZE);
	return u >= x && u <= x + w && v >= y && v <= y + h;
};
/** 선 위의 자리마다 천 끝이 놓인 모양. seam의 away 반대쪽이 천의 바깥이다 */
const edge = (line, k, p) => (i) => ({ p: p(i), n: out(p(i)), side: mul(line.side(k(i)), -1), up: COVER });
/** 아래로 끝나는 천 끝 */
const hemmed = (p, up, floor = 0) => (i) => ({ p: p(i), n: norm([out(p(i))[0], 0, out(p(i))[2]]), side: [0, -1, 0], up, floor });

// ── 민소매 ──────────────────────────────────────────────
/** 어깨 끈의 바깥 끝이 지나는 x (어깨 위에서, 옆에서 본 z → x) */
const STRAP = curve([[-63, 94], [-59, 95.1], [-54, 96.8], [-48, 98.2], [-41, 99.4], [-34, 100.6], [-26, 101.4], [30, 101.6]]);
/** 천이 살에서 뜬 높이. 밑단으로 갈수록 반바지 위로 조금 뜨고, 어깨 끈은 목과 어깨 사이의 옴폭한 자리를 팽팽하게 건너간다 */
function lift([x, y, z]) {
	const inset = STRAP(z) - x;
	return COVER + 1.8 * smooth(962, 925, y) + 1.8 * smooth(1284, 1306, y) * smooth(0, 10, inset) * smooth(30, 16, inset);
}
const LEVEL = 1118; // 가슴 아래, 여기부터는 가로줄이 수평이다
const SHOULDER = 0.62; // 목둘레선에서 어깨 꼭대기와 마주 보는 자리
const TANK = { shade: CLOTH_SHADE.tank, ink: INK.cloth };
const [T_TOP, T_LOW] = [1338, 900];
const tankUV = ([x, y, z]) => uv('tank', 0.5 + torso.angle([Math.abs(x), y, z]) * (Math.sign(x) || 1) / TAU, (T_TOP - y) / (T_TOP - T_LOW));

export function buildTank() {
	const part = new Part('Tank', TANK);
	// 어깨둘레를 한 바퀴 도는 세로줄들이 바깥 틀(목둘레 → 뒤 가운데 → 수평선 → 앞 가운데)까지 뻗는다
	const N = { front: 20, back: 14, spine: 12, level: 36, chest: 16 }; // 틀의 변마다 세로칸 수
	const run = (n, f) => Array.from({ length: n }, (_, i) => f(i / n));
	const frame = [
		...run(N.back, (t) => NECKLINE.at(lerp(SHOULDER, 1, t))),
		...run(N.spine, (t) => torso.at(Math.PI, lerp(NECKLINE.at(1)[1], LEVEL, t))),
		...run(N.level, (t) => torso.at(Math.PI * (1 - t), LEVEL)),
		...run(N.chest, (t) => torso.at(0, lerp(LEVEL, NECKLINE.at(0)[1], t ** 0.94))),
		...run(N.front, (t) => NECKLINE.at(lerp(0, SHOULDER, t))),
	];
	const cols = frame.length;
	frame.push(frame[0]);
	// 틀의 모서리마다 어깨둘레의 어느 자리와 마주 보는가. 어깨 꼭대기에서 뒤쪽으로 돈다
	const [c1, c2, c3, c4] = [N.back, N.back + N.spine, N.back + N.spine + N.level, N.back + N.spine + N.level + N.chest];
	// 목둘레가 둥글게 파여서, 앞 가운데 모서리의 줄은 거의 수평으로 뻗어야 목둘레를 가로지르지 않는다
	const facing = curve([[0, 1], [c1, 0.86], [c2, 0.615], [(c2 + c3) / 2, 0.505], [c3, 0.42], [c4, 0.3], [cols, 0]]);
	const flat = (p) => [torso.angle(p), p[1]];
	const ways = frame.map((p, i) => ({ to: flat(p), from: flat(ARMHOLE.at(facing(i))), k: facing(i), start: ARMHOLE.at(facing(i)), end: p }));
	const onto = (p) => settle(body, p, lift(p));
	const at = relax(lay((i, t) => {
		const { from, to, start, end } = ways[i];
		const p = onto(t === 1 ? end : t ? torso.at(lerp(from[0], to[0], t), lerp(from[1], to[1], t)) : start);
		return t === 1 && end[0] === 0 ? [0, p[1], p[2]] : p;
	}, cols, 16), onto, { ring: true });
	const vert = (p) => ({ uv: tankUV(p), w: wTorso(m(p)), calm: 2 });
	const trim = (p) => ({ uv: swatch('inkCloth'), w: wTorso(m(p)) });
	weave(part, cols, at.map((row) => (i) => row[i]), vert, out);
	hem(part, cols, edge(ARMHOLE, (i) => ways[i].k, (i) => at[0][i]), trim);
	// 목둘레: 뒤 가운데에서 어깨를 넘어 앞 가운데까지
	const ring = [...Array.from({ length: N.front + 1 }, (_, i) => c4 + i), ...Array.from({ length: N.back }, (_, i) => i + 1)];
	const along = ring.map((i) => (i >= c4 ? lerp(0, SHOULDER, (i - c4) / N.front) : lerp(SHOULDER, 1, i / N.back)));
	const top = (j) => at[at.length - 1][ring[j] % cols];
	hem(part, ring.length - 1, edge(NECKLINE, (j) => along[j], top), trim);
	// 가슴 아래의 통
	const low = (i, t) => {
		const a = Math.PI * (1 - i / N.level);
		const y = lerp(LEVEL, tankHem(a), t);
		const p = settle(body, torso.at(a, y), lift([0, y, 0]));
		return i === 0 || i === N.level ? [0, p[1], p[2]] : p;
	};
	weave(part, N.level, [...stops(low, N.level, { probe: 3, shortest: 4, longest: 13, tol: 0.1 }).map((t) => (i) => low(i, t))], vert, out);
	hem(part, N.level, hemmed((i) => low(i, 1), lift([0, 900, 0]), COVER), trim); // 밑단은 반바지 위에 놓인다
	return whole(leanBy(finish(part, 10), tankLean), over('tank'));
}

// ── 반바지 ──────────────────────────────────────────────
const SHORTS = { shade: CLOTH_SHADE.shorts, ink: INK.dark };
const WAIST = 946;
/** 두 다리 사이의 둥근 자리 말고는 가랑이에 외곽선이 없다. 비스듬히 볼 때 토막 선이 되기 때문이다. 둥근 자리에서도 앞뒤로 갈수록 가늘어진다 */
function crease([x, y, z]) {
	const side = smooth(11, 15, x) * smooth(52, 40, x) * smooth(786, 791, y);
	const above = smooth(795.4, 798, y) * smooth(836, 822, y) * smooth(60, 46, x);
	const rim = smooth(12, 19, Math.abs(z - 6)) * smooth(782, 790, y) * smooth(836, 822, y) * smooth(60, 46, x);
	return 1 - Math.max(side, above, rim);
}
export function buildShorts() {
	const part = new Part('Shorts', SHORTS);
	const cols = 48;
	const ANGLE = (i) => (i / cols) * TAU - Math.PI / 2; // 안쪽(-90°)에서 앞 → 바깥 → 뒤로
	// 위쪽 틀: 가랑이 → 앞 가운데 → 허리 → 뒤 가운데 → 가랑이. 가운데 선은 골반 속 한 점에서 쏜 자리다. 길이로 고르게 나눈다
	const [CY, CZ] = [868, 8];
	const middle = (a) => {
		const r = root((s) => body(0, CY - Math.cos(a) * s, CZ + Math.sin(a) * s) - COVER, 10, 170); // a: 0이 아래, 90°가 앞
		return [0, CY - Math.cos(a) * r, CZ + Math.sin(a) * r];
	};
	const waist = (a) => settle(body, torso.at(a, WAIST), COVER);
	const tilt = (a) => Math.atan2(waist(a)[2] - CZ, CY - WAIST);
	const loop = [];
	for (let k = 0; k < 40; k++) loop.push(middle((k / 40) * tilt(0)));
	for (let k = 0; k <= 60; k++) loop.push(k % 60 ? waist((k / 60) * Math.PI) : [0, ...waist((k / 60) * Math.PI).slice(1)]);
	for (let k = 39; k >= 0; k--) loop.push(middle((k / 40) * tilt(Math.PI)));
	const sum = loop.reduce((s, p, i) => (i ? [...s, s[i - 1] + len(sub(p, loop[i - 1]))] : [0]), []);
	const upper = (t) => {
		const q = t * sum[sum.length - 1];
		let i = 0;
		while (i < loop.length - 2 && sum[i + 1] < q) i++;
		return mix(loop[i], loop[i + 1], (q - sum[i]) / Math.max(1e-9, sum[i + 1] - sum[i]));
	};
	const TOP = 768; // 두 다리가 나뉘는 자리의 조금 아래
	const legs = (i, t) => settle(body, leg.at(ANGLE(i), lerp(shortsHem(ANGLE(i)), TOP, t)), COVER);
	const seat = Array.from({ length: cols + 1 }, (_, i) => [legs(i, 1), upper(i / cols)]);
	const onto = (p) => settle(body, p, COVER);
	const hips = relax(lay((i, t) => {
		const [a, b] = seat[i];
		return t === 1 ? b : t ? onto(mix(a, b, t)) : a;
	}, cols, 24), onto, { ring: true });
	const rows = [
		...stops(legs, cols, { shortest: 4, longest: 9 }).map((t) => (i) => legs(i, t)),
		...hips.slice(1).map((row) => (i) => row[i]),
	];
	// 앞뒤 가운데 이음매를 텍스처의 맨 아래 끝에 둔다. 살색 칸과 맞닿으면 멀리서 이음매에 살색이 비친다
	weave(part, cols, rows, (p, i, j) => ({ uv: uv('shorts', 0.5 + 0.5 * (i / cols), j / (rows.length - 1)), w: wLeg(m(p)), calm: 2, line: crease(p) }), out);
	hem(part, cols, hemmed((i) => legs(i, 0), COVER), (p) => ({ uv: swatch('inkDark'), w: wLeg(m(p)) }));
	return whole(leanBy(finish(part, 10), shortsLean), over('shorts'));
}

