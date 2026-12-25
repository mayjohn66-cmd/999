// 스웨터 그림: 골지의 결, 어깨 이음선, 옷깃과 소매단의 골. 길이는 mm.
// 골은 텍스처 칸이 아니라 겉면의 자리로 정한다. 몸통 칸과 소매 칸이 어디서 갈라져도 줄이 그대로 이어진다.
import * as atlas from './atlas.js';
import { px, RECT } from './atlas.js';
import { brushOn, chart, stripes } from './kit/cast.js';
import { root } from './kit/field.js';
import { settle } from './kit/weave.js';
import { cellPen } from './project.js';
import { trunk } from './parts/shapes.js';
import { cloth, cuffAt, over, RIDGE, sleeve } from './parts/sweater.js';
import { clamp, curve, len, lerp, smooth, spline, sub } from './util.js';

const KNIT = '#745849';
const RIB = '#533a30';
const SEAM = '#3f251c';
const INK = '#22110d';
const RAD = Math.PI / 180;

// ── 골의 자리 ───────────────────────────────────────────
// 자리마다 앞 가운데에서부터 몇 번째 골인지(소수)를 돌려준다. 정수 + 0.5인 자리에 줄이 놓인다.
const BODY = 31; // 몸통 반 바퀴의 골 수. 간격은 시트에서 잰 12~13 mm
/** 몸통의 골: 높이마다 둘레를 같은 간격으로 나눈다. 허리에서는 골이 함께 모인다. (방위각(라디안), y) → 골 수 */
const around = (() => {
	const [LO, STEP, ROWS, N] = [960, 10, 30, 180];
	const rows = Array.from({ length: ROWS + 1 }, (_, j) => {
		const at = Array.from({ length: N + 1 }, (_, i) => trunk.at((i / N) * Math.PI, LO + j * STEP));
		const run = at.reduce((s, p, i) => [...s, i ? s[i - 1] + len(sub(p, at[i - 1])) : 0], []);
		return run.map((v) => (v / run[N]) * BODY);
	});
	return (a, y) => {
		const [u, v] = [clamp(a / Math.PI) * N, clamp((y - LO) / STEP, 0, ROWS)];
		const [i, j] = [Math.min(N - 1, Math.floor(u)), Math.min(ROWS - 1, Math.floor(v))];
		return lerp(lerp(rows[j][i], rows[j][i + 1], u - i), lerp(rows[j + 1][i], rows[j + 1][i + 1], u - i), v - j);
	};
})();

/** 어깨 능선의 높이. 가슴 위의 골은 정면에서 곧게 올라가 이 능선을 넘어 등으로 이어진다 */
const ridge = curve([84, 92, 100, 108, 116, 124, 132, 140, 148, 155, 161, 167, 172, 177, 182, 187, 192].map((x) => [x, over(x, RIDGE)[1]]));
const LEAN = curve([[60, 0], [95, 0], [128, 0.1], [150, 0.2], [165, 0.35], [180, 0.72], [192, 1]]);
/** 겉면의 자리를 지나는 골이 능선의 어디를 넘는가(x) */
function crossing(x, y, z) {
	const bow = 8 * (1 - Math.exp(-Math.abs(z - RIDGE) / 16)); // 능선 앞뒤로 산 모양으로 벌어진다
	const miss = (r) => r + bow * smooth(45, 95, r) - (r > 60 ? LEAN(r) * Math.max(0, ridge(Math.max(84, r)) - y) : 0) - x;
	let [lo, hi] = [0, 192];
	for (let i = 0; i < 22; i++) {
		const r = (lo + hi) / 2;
		if (miss(r) < 0) lo = r;
		else hi = r;
	}
	return (lo + hi) / 2;
}
/** 능선을 넘는 자리(x) → 골 수. 옷깃까지는 가슴(앞)과 등(뒤)의 골을 그대로 잇고, 그 바깥은 능선을 따라 같은 간격으로 놓는다. 앞뒤의 골이 능선에서 만난다 */
const [CHEST, BACK] = (() => {
	const [Y, NEAR] = [1195, 90];
	/** 높이 Y의 단면을 a0에서 a1까지 훑어, 능선을 넘는 자리와 그 골 수를 적는다 */
	const level = (a0, a1, count) => curve(Array.from({ length: 41 }, (_, i) => {
		const a = lerp(a0, a1, i / 40);
		return [i ? crossing(...trunk.at(a, Y)) : 0, count(around(a, Y))];
	}));
	const front = level(0, Math.PI * 0.42, (q) => q);
	const back = level(Math.PI, Math.PI * 0.6, (q) => BODY - q);
	const slip = Math.round(front(NEAR) - back(NEAR)) - (front(NEAR) - back(NEAR)); // 앞뒤의 골 수가 정수만큼 차이 나게 앞을 조금 늘이거나 줄인다
	const rows = [[], []];
	for (let x = 0, run = 0; x <= 192; x += 3) {
		rows[0].push([x, front(Math.min(x, NEAR)) + slip * smooth(10, NEAR, x) + run]);
		rows[1].push([x, back(Math.min(x, NEAR)) + run]);
		if (x >= NEAR) run += (1.12 * Math.hypot(3, ridge(x + 3) - ridge(x))) / 12.6;
	}
	return rows.map((r) => curve(r));
})();
const bodyRib = ([x, y, z]) => {
	const up = Math.max(smooth(1115, 1210, y), smooth(2, 26, trunk.field(x, y, z))); // 겨드랑이 위에서 천천히 갈아탄다
	const low = up < 1 ? around(trunk.angle([x, y, z]), y) : 0;
	if (!up) return low;
	const r = crossing(x, y, z);
	return lerp(low, z > RIDGE ? CHEST(r) : BODY - BACK(r), up);
};

// ── 어깨 이음선 ─────────────────────────────────────────
/** 둘레 각 → 소매를 이어 붙인 선의 길이 t. 앞의 접힌 골에서 올라가 어깨 바깥을 넘어 등으로 내려간다 */
const SEAM_AT = curve([[-90, 147], [-68, 139], [-47, 129], [-24, 107], [-9, 89], [10, 79], [32, 72], [56, 65], [79, 60], [95, 56], [108, 58], [121, 63], [145, 70], [166, 77], [187, 87], [201, 96], [226, 127], [248, 140], [270, 147]]);
/** 소매의 골: 팔을 따라 곧게 내려간다. 이음선 위는 몸통의 골이 이어지는 자리라서 null */
const ARM = 28;
const armRib = (p) => {
	const [a, t] = sleeve.locate(p);
	return t < SEAM_AT(a) || trunk.field(...p) < 1.5 ? null : ((a + 90) / 360) * ARM;
};

export function paintSweater(at, P) {
	for (const cell of ['torso', 'sleeve', 'knit']) {
		at.color.fillStyle = KNIT;
		at.color.fillRect(...RECT[cell]);
	}
	const S = P.Sweater;
	const rib = (cell, value) => {
		stripes(atlas, at.relief, cell, value, { width: 5, color: '#000000', alpha: 0.55 });
		stripes(atlas, at.color, cell, value, { width: 2.9, color: RIB, alpha: 0.66 });
	};
	const left = (ask) => ([x, y, z]) => ask([Math.abs(x), y, z]); // 좌우가 같은 칸을 나눠 쓴다
	const [body, arm] = ['torso', 'sleeve'].map((cell) => chart(atlas, S, cell));
	rib('torso', body(left(bodyRib)));
	rib('sleeve', arm(left((p) => (armRib(p) === null ? bodyRib(p) : null))));
	rib('sleeve', arm(left(armRib)));

	// 이음선과 그 위의 나란한 박음선, 옷깃에서 이음선까지 어깨 가운데를 지나는 선
	const seam = (lift, from, to) => Array.from({ length: 25 }, (_, i) => {
		const a = lerp(from, to, i / 24);
		return settle(cloth, sleeve.at(a, SEAM_AT(a) - lift(a)));
	});
	const crest = Array.from({ length: 7 }, (_, i) => {
		const [x, z] = [lerp(117, 178.5, i / 6), lerp(-38.6, -44, i / 6)];
		return over(x, z);
	});
	// 팔이 몸통에 붙는 앞뒤의 골. 정면과 뒷면에서 본 [x, y]
	const [pit, pitBack] = [[[133.5, 1229], [130.5, 1215], [128, 1200], [127.5, 1184], [128.4, 1166], [130, 1148], [129.8, 1130], [127.6, 1111], [124.2, 1093], [122.4, 1084]], [[138, 1222], [135, 1206], [132, 1187], [129, 1167], [125.6, 1146], [122.4, 1124], [120.4, 1104], [119.4, 1086]]].map((path, i) => {
		const at = spline(path, 2);
		const [a, b] = [at.knots[0], at.knots.at(-1)];
		return Array.from({ length: 25 }, (_, k) => {
			const [x, y] = at.at(lerp(a, b, k / 24));
			return i ? [x, y, -root((z) => cloth(x, y, -z), -RIDGE, 160)] : [x, y, root((z) => cloth(x, y, z), RIDGE, 160)];
		});
	});
	// 소매가 소매단 속으로 들어가는 선. 굵기의 반은 소매단에 가린다
	const tuck = Array.from({ length: 27 }, (_, i) => {
		const a = -104 + (388 * i) / 26;
		let k = 0;
		while (k < 3 && cloth(...cuffAt(k, a)) < 0) k += 0.02;
		return cuffAt(k, a);
	});
	for (const cell of ['torso', 'sleeve']) {
		const pen = brushOn(atlas, at.color, S, cell);
		const dent = brushOn(atlas, at.relief, S, cell);
		const line = (path, w, o) => {
			pen.line(path, w, SEAM, o);
			dent.line(path, w * 1.6, '#000000', { ...o, alpha: 0.7 });
		};
		line(seam(() => 0, -62, 242), 1.9, { alpha: 0.95, ends: [0.3, 0.3] });
		line(seam((a) => 5 + 3 * Math.max(0, Math.sin((a + 5) * RAD)), -40, 222), 1.4, { alpha: 0.8, ends: [0.2, 0.2] });
		line(crest, 1.5, { alpha: 0.75, ends: [0.8, 0.6] });
		for (const path of [pit, pitBack]) pen.line(path, 3, INK, { ends: [0.1, 0.3], peak: 0.72, alpha: 0.95 });
		if (cell === 'sleeve') pen.line(tuck, 5, INK, { ends: [1, 1], alpha: 0.95 });
		pen.done();
		dent.done();
	}

	// 옷깃의 골(위쪽 절반)과 소매단의 골(아래쪽 절반)
	const knit = cellPen(at, (u, v) => px('knit', u, v));
	for (let i = 0; i <= 6; i++) knit.line([[i / 6, 0.045], [i / 6, 0.42]], 8, RIB, { alpha: 0.72, ends: [0.7, 0.9], d: -0.6, dw: 1.5 });
	knit.line([[0, 0.436], [1, 0.436]], 16, SEAM, { ends: [1, 1], alpha: 0.95, d: -0.8 }); // 옷깃 밑의 이음선. 아래쪽은 몸통에 잠겨 있다
	for (let i = 0; i < 14; i++) knit.line([[(i + 0.5) / 14, 0.515], [(i + 0.5) / 14, 0.965]], 3.4, RIB, { alpha: 0.72, ends: [0.85, 0.85], d: -0.6, dw: 1.6 });
}
