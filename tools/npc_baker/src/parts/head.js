// 머리에 붙는 것들을 모은다. 살갗은 skull.js, 입체는 face.js, 귀는 ear.js.
// 눈은 얼굴에 뚫린 구멍 안쪽, 눈꺼풀보다 조금 들어간 자리에 따로 놓는다.
import { Part } from '../mesh.js';
import { swatch, uv } from '../atlas.js';
import { add, clamp, curve, lerp, mad, mix, norm, smooth, spline, sub } from '../util.js';
import { wHead } from '../rig.js';
import { ear } from './ear.js';
import { bulge, EYE, eyeRim, front, RISE, shutLash, shutLid, socket } from './face.js';
import { faceNormal, faceXY, FACE_LIT, SKIN_INK, SKIN_SHADE, skull } from './skull.js';

export { EYE } from './face.js';
export { faceSide, faceXY, SKIN_INK, SKIN_SHADE } from './skull.js';

/** 정면에서 본 (x, y)의 얼굴 표면 z(m). */
const faceZ = (x, y) => front(x * 1000, y * 1000) / 1000;

/** 얼굴 표면의 바깥 방향(면 기울기). */
function faceDir(x, y) {
	const e = 0.0015;
	const dx = (faceZ(x + e, y) - faceZ(x - e, y)) / (2 * e);
	const dy = (faceZ(x, y + e) - faceZ(x, y - e)) / (2 * e);
	return norm([-dx, -dy, 1]);
}

function facePoint(x, y, off = 0) {
	return mad([x, y, faceZ(x, y)], faceDir(x, y), off);
}

/** 눈알이 앞으로 나온 정도(mm). 속눈썹 뒤에 가려지는 위쪽은 바로 물러나서, 눈을 감을 때 눈꺼풀을 뚫지 않는다 */
const swell = (x, y) => bulge(x, y) * (1 - smooth(0.3, 2.4, y - EYE.lashLow(x)));
/** 다 감았을 때 눈알이 물러나는 비율(높이마다) */
const YIELD = curve([[1428.5, 0.15], [1431, 0.32], [1433, 0.39], [1436, 0.47], [1439, 0.59], [1440, 0.69], [1442, 0.85], [1445, 1.08]]);
/** 눈알 표면의 z(m). 둘레에서는 눈꺼풀보다 조금 들어가 있다 */
const eyeZ = (x, y) => (socket(x, y) - 0.5 + swell(x, y)) / 1000;
/** 눈알과 눈꺼풀 안쪽 벽. 정면에서 보이는 그림은 얼굴 칸에서 같은 (x, y) 자리를 쓴다. */
function eyeball() {
	const part = new Part('LeftEye', { shade: [0.86, 0.76, 0.79], ink: SKIN_INK, line: 0 });
	const [x0, x1] = EYE.x;
	// 아래 눈꺼풀에서 앞으로 차오르는 면(LEDGE까지)은 아래에서 올려다볼 때나 넓게 보인다. 흰자색을 물려, 홍채 밑으로 흰자가 드러나게 한다
	const LEDGE = [0, 0.3, 0.6, 0.95]; // RISE에 대한 비율
	const LAST = LEDGE.length;
	const rows = (x) => {
		const [low, end] = [EYE.low(x), EYE.top(x) + 1.6];
		const rise = clamp(RISE(x), 0.1, Math.max(0.1, 1439 - low)); // 위쪽 그늘 그림은 덮지 않는다
		const ledge = low + LEDGE[LAST - 1] * rise;
		const lash = Math.min(EYE.lashLow(x) + 0.3, lerp(ledge, end, 0.7)); // 여기부터 속눈썹 뒤로 물러난다
		return [low - 1.6, ...LEDGE.map((k) => low + k * rise), ...[1, 2, 3, 4, 5, 6, 7].map((k) => lerp(ledge, lash, k / 7)), lerp(lash, end, 0.3), lerp(lash, end, 0.6), end];
	};
	part.grid(60, 14, (u, v, i, j) => {
		const x = lerp(x0 - 1, x1 + 1, u);
		const y = rows(x)[j];
		// 눈꺼풀 선의 번진 가장자리를 물지 않게 조금 위의 색을 쓴다. 홍채가 닿는 자리는 그대로 둔다
		const paint = Math.max(y, j ? EYE.low(x) + 0.5 * smooth(2, 4, Math.abs(x - EYE.iris.x)) : y);
		const at = { p: [x / 1000, y / 1000, eyeZ(x, y)], uv: uv('face', ...faceXY(x, paint)), bias: FACE_LIT };
		if (j === LAST) at.uv2 = at.uv;
		if (j && j <= LAST) at.uv = uv('face', ...faceXY(Math.min(x, 30), lerp(EYE.low(x) + 0.7, 1434, smooth(27, 30, x))));
		return at;
	});
	const balls = part.P.length;
	// 벽: 눈꺼풀 가장자리에서 눈알까지 곧게 들어간다. 위쪽은 속눈썹 그늘, 아래쪽은 살색
	const OVER = 38; // 위쪽 선을 나눈 칸 수
	const rim = eyeRim(OVER, 46);
	const n = rim.length;
	const ring = (deep) => (i) => {
		const [x, y] = rim[i % n];
		return [x / 1000, y / 1000, deep ? (socket(x, y) - 0.9) / 1000 : faceZ(x / 1000, y / 1000)];
	};
	const flesh = uv('face', ...faceXY(45, 1449.5)); // 눈두덩에 칠한 옅은 살구색
	const tone = (i) => (i > 3 && i < OVER + 14 ? swatch('lash') : flesh); // 바깥 눈꼬리의 꼬리가 감싸는 자리까지
	for (let i = 0; i < n; i++) {
		const [front, back] = [ring(false), ring(true)];
		const t = tone(i);
		const q = [front(i), back(i), back(i + 1), front(i + 1)].map((p) => part.v(p, t, { bias: 0.05 }));
		part.quad(...q);
	}
	part.normals();
	part.N = part.P.map((p) => faceNormal(p, [0, 0, 1]));
	// 감을 때는 내려오는 눈꺼풀을 뚫지 않게 물러난다. 일찍 가려지는 위쪽만 많이 물러나서, 반쯤 감아도 보이는 홍채는 그대로 앞을 본다
	part.morph.Blink = part.P.map(([x, y], i) => [0, 0, i < balls ? (-YIELD(y * 1000) * swell(x * 1000, y * 1000)) / 1000 : 0]);
	return part;
}

// ── 눈꺼풀과 속눈썹: Blink에서 눈을 덮는다 ──
/** 눈알의 볼록한 면을 감싸는 눈꺼풀 자리. 얼굴 표면에서 off만큼 더 뜬다. 단위 mm → m */
const skinPoint = (x, y, off, swollen = bulge) => add(facePoint(x / 1000, y / 1000, off / 1000), [0, 0, swollen(x, y) / 1000]);
/** 속눈썹은 눈꼬리 밖에서 얼굴이 급히 돌아가도 접선을 따라 곧게 뻗는다. */
function lashPoint(x, y, off, swollen) {
	const q = Math.min(x, 71);
	const p = skinPoint(q, y, off, swollen);
	return x > q ? add(p, [(x - q) / 1000, 0, (-1.3 * (x - q)) / 1000]) : p;
}
/** 평소 자리 p에서 감은 자리 q로 옮기는 모프 */
const blink = (part, shut) => (part.morph.Blink = part.P.map((p, i) => sub(shut[i], p)));

function lid() {
	const part = new Part('LeftLid', { shade: SKIN_SHADE, ink: SKIN_INK, line: 0 });
	const skin = [];
	// 눈꺼풀 살: 속눈썹 → 눈알을 따라 볼록한 살 → 쌍꺼풀 골 → 그 위로 살짝 덮인 눈두덩 → 맨살
	const NEAR = [0.3, 0.8, 1.3, 1.8]; // 속눈썹 바로 위에 접혀 있다가 감을 때 펴지는 살(mm)
	const FOLD = [[-0.4, 0.14], [0.6, 0.9], [2.6, 0.5], [5.4, 0.1]]; // 쌍꺼풀 선에서의 높이, 뜬 정도(mm)
	const ROWS = 1 + NEAR.length + 2 + FOLD.length;
	const COLS = 40;
	part.grid(COLS, ROWS - 1, (u, v, i, j) => {
		const x = lerp(23.4, 72.6, u); // 바깥 끝은 속눈썹 밑에 숨는다
		const bell = Math.pow(Math.sin(clamp(u, 0.001, 0.999) * Math.PI), 0.6);
		const [crease, top, shutTop] = [EYE.crease(x), EYE.lashTop(x), EYE.shutTop(x)];
		const [lash, shut] = [lerp(top, EYE.lashLow(x), 0.5), lerp(shutTop, EYE.shutLow(x), 0.5)];
		const [edge, hang] = [crease - 0.4, crease - 1.8]; // 골의 밑선: 떴을 때, 감았을 때
		// 골 가까이의 그늘 그림은 늘어나지 않고 그대로 내려온다. 늘어나는 것은 속눈썹 바로 위의 고른 살색뿐이다
		const down = (y) => hang - 1.1 * (edge - y);
		const m = j - 1 - NEAR.length; // 펴지는 살을 지난 뒤의 줄
		let yo, ys, off;
		if (j === 0) [yo, ys] = [lash, shut];
		else if (m < 0) [yo, ys] = [top + NEAR[j - 1], lerp(shutTop + 0.3, down(top + 1.8), (j - 1) / (NEAR.length - 1))];
		else if (m < 2) [yo, ys] = [(yo = lerp(top + 1.8, edge, (m + 1) / 3)), down(yo)];
		else [yo, ys, off] = [crease + FOLD[m - 2][0], crease + FOLD[m - 2][0] - 1.4 * (1 - (m - 2) / 3), 0.1 + FOLD[m - 2][1] * bell];
		const [k, ks] = [(yo - lash) / (edge - lash), (ys - shut) / (hang - shut)];
		skin.push(skinPoint(x, ys, off ?? 0.45 + (0.3 + 1.2 * bell) * Math.sin(Math.PI * (0.35 + ks * 0.6)), shutLid));
		const yuv = Math.max(yo, top + 0.8); // 눈 그림이 묻어 내려오지 않게 살색만 문다
		return { p: skinPoint(x, yo, off ?? 0.45 + 0.6 * bell * Math.sin(Math.PI * (0.35 + k * 0.65))), uv: uv('face', ...faceXY(x, yuv)), bias: FACE_LIT };
	});
	part.normals();
	part.N = part.P.map((p) => faceNormal(p, [0, 0, 1]));
	// 양 끝과 윗단은 얼굴 면의 기울기로 풀어 이음매를 없앤다
	part.H = part.H.map((h, n) => {
		const [i, j] = [n % (COLS + 1), Math.floor(n / (COLS + 1))];
		const k = Math.max(1 - smooth(0, 0.15, Math.min(i, COLS - i) / COLS), j === ROWS - 1 ? 1 : 0);
		const [x, y] = part.P[n];
		return norm(mix(h, faceDir(x, y), k));
	});
	blink(part, skin);

	const lash = new Part('LeftLash', { shade: [0.8, 0.7, 0.75], line: 0 });
	const shut = [];
	const dark = swatch('lash');
	const bell = (x) => 0.12 + 0.88 * Math.pow(Math.sin(clamp((x - 22) / 60.4) * Math.PI), 0.7); // 양 끝은 얼굴에 붙는다
	/** 평소 자리 (x, y)와 감은 자리 (xs, ys). stay만큼은 감아도 제자리에 남는다 */
	const add2 = (x, y, ys, off, xs = x, stay = 0) => {
		const p = lashPoint(x, y, 0.4 + off * bell(x));
		shut.push(mix(lashPoint(xs, ys, 0.6 + off * bell(xs) + 0.9 * Math.sin(clamp((xs - 22.2) / 60) * Math.PI), shutLash), p, stay));
		return { p, uv: dark };
	};
	// 앞면. 윗선도 눈꺼풀 살보다 떠 있어야 톱니처럼 파묻히지 않는다
	const FACE = [[0, 2.5], [0.5, 2.3], [1, 1]];
	const lift = curve(FACE);
	/** 띠 위의 한 자리가 뜬 정도. 갈라져 나온 가닥의 뿌리가 띠와 층지지 않는다 */
	const seat = ([x, y]) => lift(clamp((y - EYE.lashLow(x)) / (EYE.lashTop(x) - EYE.lashLow(x))));
	lash.grid(84, 2, (u, v, i, j) => {
		const x = lerp(28.4, 82, u); // 안쪽 끝은 갈라져 나온 두 가닥 밑에 숨는다
		const [f, off] = FACE[j];
		const xs = lerp(25.4, 82, u); // 감으면 안쪽 눈꼬리까지 덮는다
		return add2(x, lerp(EYE.lashLow(x), EYE.lashTop(x), f), lerp(EYE.shutLow(xs), EYE.shutTop(xs), f), off, xs);
	});
	// 아랫면: 안쪽 끝은 눈알 속까지 들어가 틈을 막는다. 감으면 아래 눈꺼풀 선 밑으로 들어가 눈을 완전히 닫는다
	lash.grid(64, 1, (u, v, i, j) => {
		const x = lerp(EYE.x[0], EYE.x[1] - 0.4, u);
		if (j) return add2(x, EYE.lashLow(x), EYE.shutLow(x), 2.5);
		const y = EYE.lashLow(x) + 0.7;
		const [low, ys] = [EYE.low(x), EYE.shutLow(x)];
		const under = [x / 1000, Math.min(ys + 0.2, low - 0.3) / 1000, (socket(x, low) - 1.5) / 1000];
		shut.push(mix(under, lashPoint(x, ys + 0.7, 0.2, shutLash), smooth(60, 67, x))); // 눈꼬리 쪽은 속눈썹 뒤에 붙인다
		return { p: [x / 1000, y / 1000, eyeZ(x, y) - 0.0006], uv: dark };
	});
	/** 감은 속눈썹의 두께 안쪽 자리(0 아랫선, 1 윗선) */
	const within = (x, k) => lerp(EYE.shutLow(clamp(x, 22.4, 82)), EYE.shutTop(clamp(x, 22.4, 82)), k);
	// 바깥 눈꼬리의 꼬리. 감으면 내려온 속눈썹 속으로 숨고, 아래 눈꺼풀 선에 붙은 끝은 제자리에 남는다
	const [inner, outer] = EYE.tail.map((pts) => spline(pts, 2));
	lash.grid(32, 1, (u, v, i, j) => {
		const [x, y] = (j ? outer : inner).at(u);
		return add2(x, y, within(x, lerp(j ? 0.3 : 0.7, 0.5, u)), lerp(0.7, -0.25, u), x, smooth(0.4, 0.75, u)); // 끝은 아래 눈꺼풀 선에 붙는다
	});
	// 갈라져 나온 가닥: 뿌리는 속눈썹과 같은 깊이에서 갈라지고 끝은 얼굴에 붙는다
	for (const [low, high, tip, shutTip] of EYE.hairs)
		lash.grid(12, 1, (u, v, i, j) => {
			const root = j ? low : high;
			const [x, y] = [lerp(root[0], tip[0], u), lerp(root[1], tip[1], u ** 1.25)];
			return add2(x, y, lerp(within(root[0], j ? 0.1 : 0.9), shutTip, u ** 1.25), lerp(seat(root), 0.3, u * u));
		}, { flip: tip[0] > low[0] });
	lash.normals(60);
	blink(lash, shut);
	return [part, lash];
}

export function buildHead() {
	const parts = [skull()];
	const e = ear();
	parts.push(e, e.mirror());
	for (const p of [eyeball(), ...lid()]) parts.push(p, p.mirror());
	parts.forEach((p) => p.weigh(wHead));
	return parts;
}
