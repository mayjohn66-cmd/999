// 눈알, 눈꺼풀, 속눈썹을 만드는 공용 도구. 왼눈(+x)만 만들어 뒤집어 붙인다.
// 눈은 얼굴에 뚫린 구멍 안쪽, 눈꺼풀보다 조금 들어간 자리에 따로 놓는다.
import { Part } from '../mesh.js';
import { add, clamp, lerp, mad, mix, norm, smooth, spline, sub, curve } from '../util.js';
import { FACE_LIT, SKIN_SHADE } from './skull.js';

/** 눈꺼풀 둘레를 길이로 고르게 나누는 함수들. EYE = { x: [안쪽 눈꼬리, 바깥 눈꼬리], top 위쪽 선, low 아래쪽 선 } */
export function eyeEdge(EYE) {
	// 위쪽 선(안쪽 → 바깥 눈꼬리)과 아래쪽 선(바깥 → 안쪽). t = 0~1
	const RIM = [[EYE.top, 0, 1], [EYE.low, 1, 0]].map(([f, a, b]) => {
		// 눈꼬리 쪽을 촘촘히 재서 길이로 고르게 나눈다
		const s = spline(Array.from({ length: 25 }, (_, i) => {
			const x = lerp(EYE.x[a], EYE.x[b], 0.5 - 0.5 * Math.cos((i / 24) * Math.PI));
			return [x, f(x)];
		}), 2);
		return s.at;
	});
	/** 위쪽 선을 a칸, 아래쪽 선을 b칸으로 나눴을 때 k번째 자리(소수도 된다) */
	const rimAt = (k, a, b) => (k < a ? RIM[0](k / a) : RIM[1]((k - a) / b));
	/** 눈꺼풀 둘레: 안쪽 눈꼬리에서 위로 a칸, 바깥 눈꼬리에서 아래로 b칸 */
	const eyeRim = (a, b) => Array.from({ length: a + b }, (_, k) => rimAt(k, a, b));
	return { rimAt, eyeRim };
}

/**
 * 눈을 이루는 파트들(눈알, 눈꺼풀, 속눈썹)을 만드는 함수를 돌려준다.
 * @param A 아틀라스 { INK, swatch, uv }
 * @param F 얼굴 입체 { EYE, bulge, eyeRim, front, RISE, shutLash, shutLid, socket }
 * @param K makeSkull이 돌려준 { faceNormal, faceXY }
 * @param S 얼굴마다 다른 값(mm)
 *   yield   높이 → 다 감았을 때 눈알이 물러나는 비율
 *   ledge   { top: 이 높이 위로는 아래 눈꺼풀에서 차오르는 면을 두지 않는다, paint: [x, y, 섞이기 시작하는 x] 그 면이 물 흰자 그림의 자리 }
 *   rim     { cut: [위쪽, 아래쪽 선을 나눈 칸 수], dark: [처음, 끝] 속눈썹 색으로 막을 칸, flesh: [x, y] 나머지 벽이 물 살색의 자리 }
 *   bend    속눈썹이 얼굴을 따라 굽기를 멈추고 곧게 뻗기 시작하는 x
 *   lid     { x: [안쪽 끝, 바깥 끝], near: 속눈썹 바로 위에 접힌 살의 높이들, fold: [[쌍꺼풀 선에서의 높이, 뜬 정도], ...] }
 *   lash    { x: 앞면의 두 끝, shut: 감았을 때의 두 끝, bell: 양 끝이 얼굴에 붙는 자리, corner: 바깥 눈꼬리로 넘어가는 두 x }
 */
export function makeEyes(A, F, K, S) {
	const { INK, swatch, uv } = A;
	const { bulge, EYE, eyeRim, front, RISE, shutLash, shutLid, socket } = F;
	const { faceNormal, faceXY } = K;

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
	/** 눈알 표면의 z(m). 둘레에서는 눈꺼풀보다 조금 들어가 있다 */
	const eyeZ = (x, y) => (socket(x, y) - 0.5 + swell(x, y)) / 1000;

	/** 눈알과 눈꺼풀 안쪽 벽. 정면에서 보이는 그림은 얼굴 칸에서 같은 (x, y) 자리를 쓴다. */
	function eyeball() {
		const part = new Part('LeftEye', { shade: [0.86, 0.76, 0.79], ink: INK.skin, line: 0 });
		const [x0, x1] = EYE.x;
		// 아래 눈꺼풀에서 앞으로 차오르는 면(LEDGE까지)은 아래에서 올려다볼 때나 넓게 보인다. 흰자색을 물려, 홍채 밑으로 흰자가 드러나게 한다
		const LEDGE = [0, 0.3, 0.6, 0.95]; // RISE에 대한 비율
		const LAST = LEDGE.length;
		const rows = (x) => {
			const [low, end] = [EYE.low(x), EYE.top(x) + 1.6];
			const rise = clamp(RISE(x), 0.1, Math.max(0.1, S.ledge.top - low)); // 위쪽 그늘 그림은 덮지 않는다
			const ledge = low + LEDGE[LAST - 1] * rise;
			const lash = Math.min(EYE.lashLow(x) + 0.3, lerp(ledge, end, 0.7)); // 여기부터 속눈썹 뒤로 물러난다
			return [low - 1.6, ...LEDGE.map((k) => low + k * rise), ...[1, 2, 3, 4, 5, 6, 7].map((k) => lerp(ledge, lash, k / 7)), lerp(lash, end, 0.3), lerp(lash, end, 0.6), end];
		};
		const [px, py, from] = S.ledge.paint;
		part.grid(60, 14, (u, v, i, j) => {
			const x = lerp(x0 - 1, x1 + 1, u);
			const y = rows(x)[j];
			// 눈꺼풀 선의 번진 가장자리를 물지 않게 조금 위의 색을 쓴다. 홍채가 닿는 자리는 그대로 둔다
			const paint = Math.max(y, j ? EYE.low(x) + 0.5 * smooth(2, 4, Math.abs(x - EYE.iris.x)) : y);
			const at = { p: [x / 1000, y / 1000, eyeZ(x, y)], uv: uv('face', ...faceXY(x, paint)), bias: FACE_LIT };
			if (j === LAST) at.uv2 = at.uv;
			if (j && j <= LAST) at.uv = uv('face', ...faceXY(Math.min(x, px), lerp(EYE.low(x) + 0.7, py, smooth(from, px, x))));
			return at;
		});
		const balls = part.P.length;
		// 벽: 눈꺼풀 가장자리에서 눈알까지 곧게 들어간다. 위쪽은 속눈썹 그늘, 아래쪽은 살색
		const rim = eyeRim(...S.rim.cut);
		const n = rim.length;
		const ring = (deep) => (i) => {
			const [x, y] = rim[i % n];
			return [x / 1000, y / 1000, deep ? (socket(x, y) - 0.9) / 1000 : faceZ(x / 1000, y / 1000)];
		};
		const flesh = uv('face', ...faceXY(...S.rim.flesh)); // 눈두덩에 칠한 옅은 살구색
		const tone = (i) => (i > S.rim.dark[0] && i < S.rim.dark[1] ? swatch('lash') : flesh); // 바깥 눈꼬리의 꼬리가 감싸는 자리까지
		for (let i = 0; i < n; i++) {
			const [front, back] = [ring(false), ring(true)];
			const t = tone(i);
			const q = [front(i), back(i), back(i + 1), front(i + 1)].map((p) => part.v(p, t, { bias: 0.05 }));
			part.quad(...q);
		}
		part.normals();
		part.N = part.P.map((p) => faceNormal(p, [0, 0, 1]));
		// 감을 때는 내려오는 눈꺼풀을 뚫지 않게 물러난다. 일찍 가려지는 위쪽만 많이 물러나서, 반쯤 감아도 보이는 홍채는 그대로 앞을 본다
		part.morph.Blink = part.P.map(([x, y], i) => [0, 0, i < balls ? (-S.yield(y * 1000) * swell(x * 1000, y * 1000)) / 1000 : 0]);
		return part;
	}

	// ── 눈꺼풀과 속눈썹: Blink에서 눈을 덮는다 ──
	/** 눈알의 볼록한 면을 감싸는 눈꺼풀 자리. 얼굴 표면에서 off만큼 더 뜬다. 단위 mm → m */
	const skinPoint = (x, y, off, swollen = bulge) => add(facePoint(x / 1000, y / 1000, off / 1000), [0, 0, swollen(x, y) / 1000]);
	/** 속눈썹은 눈꼬리 밖에서 얼굴이 급히 돌아가도 접선을 따라 곧게 뻗는다. */
	function lashPoint(x, y, off, swollen) {
		const q = Math.min(x, S.bend);
		const p = skinPoint(q, y, off, swollen);
		return x > q ? add(p, [(x - q) / 1000, 0, (-1.3 * (x - q)) / 1000]) : p;
	}
	/** 평소 자리 p에서 감은 자리 q로 옮기는 모프 */
	const blink = (part, shut) => (part.morph.Blink = part.P.map((p, i) => sub(shut[i], p)));

	function lid() {
		const part = new Part('LeftLid', { shade: SKIN_SHADE, ink: INK.skin, line: 0 });
		const skin = [];
		// 눈꺼풀 살: 속눈썹 → 눈알을 따라 볼록한 살 → 쌍꺼풀 골 → 그 위로 살짝 덮인 눈두덩 → 맨살
		const NEAR = S.lid.near; // 속눈썹 바로 위에 접혀 있다가 감을 때 펴지는 살(mm)
		const FOLD = S.lid.fold; // 쌍꺼풀 선에서의 높이, 뜬 정도(mm)
		const ROWS = 1 + NEAR.length + 2 + FOLD.length;
		const LAST = NEAR[NEAR.length - 1];
		const COLS = 40;
		part.grid(COLS, ROWS - 1, (u, v, i, j) => {
			const x = lerp(...S.lid.x, u); // 바깥 끝은 속눈썹 밑에 숨는다
			const bell = Math.pow(Math.sin(clamp(u, 0.001, 0.999) * Math.PI), 0.6);
			const [crease, top, shutTop] = [EYE.crease(x), EYE.lashTop(x), EYE.shutTop(x)];
			const [lash, shut] = [lerp(top, EYE.lashLow(x), 0.5), lerp(shutTop, EYE.shutLow(x), 0.5)];
			const [edge, hang] = [crease - 0.4, crease - 1.8]; // 골의 밑선: 떴을 때, 감았을 때
			// 골 가까이의 그늘 그림은 늘어나지 않고 그대로 내려온다. 늘어나는 것은 속눈썹 바로 위의 고른 살색뿐이다
			const down = (y) => hang - 1.1 * (edge - y);
			const m = j - 1 - NEAR.length; // 펴지는 살을 지난 뒤의 줄
			let yo, ys, off;
			if (j === 0) [yo, ys] = [lash, shut];
			else if (m < 0) [yo, ys] = [top + NEAR[j - 1], lerp(shutTop + 0.3, down(top + LAST), (j - 1) / (NEAR.length - 1))];
			else if (m < 2) [yo, ys] = [(yo = lerp(top + LAST, edge, (m + 1) / 3)), down(yo)];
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
		const { x: LX, shut: SX, bell: [bell0, bell1], corner } = S.lash;
		const bell = (x) => 0.12 + 0.88 * Math.pow(Math.sin(clamp((x - bell0) / (bell1 - bell0)) * Math.PI), 0.7); // 양 끝은 얼굴에 붙는다
		/** 평소 자리 (x, y)와 감은 자리 (xs, ys). stay만큼은 감아도 제자리에 남는다 */
		const add2 = (x, y, ys, off, xs = x, stay = 0) => {
			const p = lashPoint(x, y, 0.4 + off * bell(x));
			shut.push(mix(lashPoint(xs, ys, 0.6 + off * bell(xs) + 0.9 * Math.sin(clamp((xs - bell0 - 0.2) / (bell1 - bell0 - 0.4)) * Math.PI), shutLash), p, stay));
			return { p, uv: dark };
		};
		// 앞면. 윗선도 눈꺼풀 살보다 떠 있어야 톱니처럼 파묻히지 않는다
		const FACE = [[0, 2.5], [0.5, 2.3], [1, 1]];
		const lift = curve(FACE);
		/** 띠 위의 한 자리가 뜬 정도. 갈라져 나온 가닥의 뿌리가 띠와 층지지 않는다 */
		const seat = ([x, y]) => lift(clamp((y - EYE.lashLow(x)) / (EYE.lashTop(x) - EYE.lashLow(x))));
		lash.grid(84, 2, (u, v, i, j) => {
			const x = lerp(...LX, u); // 안쪽 끝은 갈라져 나온 두 가닥 밑에 숨는다
			const [f, off] = FACE[j];
			const xs = lerp(...SX, u); // 감으면 안쪽 눈꼬리까지 덮는다
			return add2(x, lerp(EYE.lashLow(x), EYE.lashTop(x), f), lerp(EYE.shutLow(xs), EYE.shutTop(xs), f), off, xs);
		});
		// 아랫면: 안쪽 끝은 눈알 속까지 들어가 틈을 막는다. 감으면 아래 눈꺼풀 선 밑으로 들어가 눈을 완전히 닫는다
		lash.grid(64, 1, (u, v, i, j) => {
			const x = lerp(EYE.x[0], EYE.x[1] - 0.4, u);
			if (j) return add2(x, EYE.lashLow(x), EYE.shutLow(x), 2.5);
			const y = EYE.lashLow(x) + 0.7;
			const [low, ys] = [EYE.low(x), EYE.shutLow(x)];
			const under = [x / 1000, Math.min(ys + 0.2, low - 0.3) / 1000, (socket(x, low) - 1.5) / 1000];
			shut.push(mix(under, lashPoint(x, ys + 0.7, 0.2, shutLash), smooth(...corner, x))); // 눈꼬리 쪽은 속눈썹 뒤에 붙인다
			return { p: [x / 1000, y / 1000, eyeZ(x, y) - 0.0006], uv: dark };
		});
		/** 감은 속눈썹의 두께 안쪽 자리(0 아랫선, 1 윗선) */
		const [end0, end1] = [bell0 + 0.4, bell1 - 0.4];
		const within = (x, k) => lerp(EYE.shutLow(clamp(x, end0, end1)), EYE.shutTop(clamp(x, end0, end1)), k);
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

	/** 두 눈의 파트 전부 */
	return () => [eyeball(), ...lid()].flatMap((p) => [p, p.mirror()]);
}
