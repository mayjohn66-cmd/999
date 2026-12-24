// 소체 얼굴 살갗의 면. 짜는 방법은 kit/skull.js, 여기에는 이 얼굴에 맞춘 값만 있다.
import * as atlas from '../atlas.js';
import { FACE_LIT, jawline, makeSkull, smileAt } from '../../../npc_baker/src/kit/skull.js';
import { curve, lerp, mix, norm, smooth } from '../../../npc_baker/src/util.js';
import * as face from './face.js';
import { napeLean, throatLean } from './shade.js';
import { throatUV } from './throat.js';

export { FACE_LIT };

/** 턱선 아래는 목과 같은 칸을 써서, 그려 둔 턱 그늘이 목으로 끊기지 않고 이어진다 */
const THROAT = { name: 'throat', uv: throatUV, bias: throatLean, calm: 2 };

/** 옆에서 본 턱 모서리(z, y). 시트의 턱선을 따라 귓불까지 올라간다. 면이 여기서 갈려 턱선과 그늘의 경계가 된다 */
const CORNER = [[27.4, 1408], [21.6, 1412.4], [17, 1417.6], [13.6, 1424], [10.8, 1431], [7.4, 1438], [1, 1444]].map(([z, y]) => {
	const x = face.WIDTH(y);
	return [Math.atan2(x, z), Math.atan2(y - face.CORE, Math.hypot(x, z))].map((a) => (a * 180) / Math.PI);
});
/** 방위각 → 턱선의 높이각(도) */
const JAW = jawline(face, -55.8, [1380.2, 1382.4, 1386, 1391.5, 1398, 1403], [...CORNER, [104, -35], [113, -33.5], [126, -34], [146, -39], [180, -43]]);
/** 턱선 위의 자리(mm). 방위각은 도 */
export function jawAt(az) {
	const [a, e] = [az, JAW(az)].map((d) => (d * Math.PI) / 180);
	return face.ray([Math.sin(a) * Math.cos(e), Math.sin(e), Math.cos(a) * Math.cos(e)]);
}

/** 얼굴 칸에서 세로로 넉넉히 쓰는 범위(m): 턱 밑 ~ 이마의 하이라이트 위 */
const [CHIN_Y, BROW_Y] = [1.374, 1.588];

export const { faceUV, faceXY, faceSide, faceNormal, skull, rim } = makeSkull(atlas, face, {
	uv: {
		wide: [64, 0.93, 0.07],
		chin: 1386,
		v: (y) => (y > BROW_Y ? 0.03 - (0.03 * (y - BROW_Y)) / 0.034 : y < CHIN_Y ? 1 : 0.03 + (0.96 * (BROW_Y - y)) / (BROW_Y - CHIN_Y)),
	},
	depth: [1370, 126],
	/** 툰 그늘은 둥근 공의 법선으로 진다. 코·턱에 지저분한 그늘이 생기지 않고, 뒤통수의 그늘도 한 줄로 매끈하다. 턱선 뒤쪽 끝에서는 제 면으로 돌아가 목과 이어진다 */
	normal(p, n) {
		const fore = smooth(-0.03, 0.05, p[2]);
		const s = norm([p[0] * 1.12, (p[1] - 1.49) * lerp(0.95, 0.42, fore), p[2] + 0.028 * fore]);
		const k = lerp(0.85 * smooth(1.436, 1.47, p[1]), 0.93 * (1 - smooth(1.52, 1.6, p[1])), fore);
		return norm(mix(n, s, k));
	},

	az: [0, 1.2, 2.5, 3.9, 5.5, 7.5, 10.2, 12.9, 15.6, 19.5, 24, 28.5, 33, 37.5, 42, 47, 52, 57.5, 63, 67.2, 71.8, 76.4, 81, 86, 92, 99.5, 108.5, 119, 130.5, 142.5, 155, 167.5, 180],
	eyeCol: [5, 18],
	lipCol: 8,
	thin: 20, // 관자놀이 뒤
	// 가로줄: 정수리 틀 → 눈썹 → 코 밑 → 입 → 턱선. 값은 얼굴 한가운데에서의 높이각
	crown: [52, 43, 34.5, 26.5, 19, 12.5],
	eyes: [6.5, 3.4, 0.5, -2.2, -4.8, -7.3, -9.7, -12, -14.1, -16, -17.8, -19.4, -20.95, -22.4, -23.8, -25.2], // -20.95가 코끝
	lower: [-26.7, -28.2, -29.7, -31.2, -32.7, -34.2, -35.7, -37.1, -38.5, -39.9, -41.4, -43, -44.6, -46.4, -48.6, -51, -53.4],
	under: [0, 0.24, 0.48, 0.7, 0.87, 1], // 턱선에서 턱 밑면의 끝까지. 목은 parts/skin.js가 이어받는다
	lipRow: [3, 13],
	noseRow: 4,
	midRow: 6,
	jaw: JAW,
	/** 볼 위쪽 줄. 귀 쪽으로 갈수록 올라가 줄들이 귀로 고르게 모인다 */
	cheek: curve([[0, -26.7], [40, -26.7], [63, -25], [79, -21], [100, -15], [180, -15]]),
	inner: curve([[0, -65.4], [60, -64.8], [90, -63.8], [120, -62.8], [150, -62.2], [180, -62]]),
	deep: () => THROAT,

	// 머리카락에 가려지는 곳이 없으니 어디서나 윤곽이 매끈할 만큼 나눈다. 옆모습의 윤곽이 되는 가운데는 더 곱게 나눈다
	slack: ([x, y, z]) => (x < 16 && z > 50 && y < 1474 ? 0.03 : 0.07),
	hem: [1, 1], // 맨 아랫줄은 겉면에 그대로 둔다
	// 정면에서는 귀 앞을 지나는 머리 옆선의 안쪽 절반이 귀에 가린다. 그만큼 더 굵게 둔다
	tuck: ([x, y, z]) => 1 + 0.6 * smooth(-8, 0, z) * smooth(24, 14, z) * smooth(1446, 1456, y) * smooth(1493, 1486, y),
	// 콧등은 옆모습의 윤곽이 되는 한가운데에만 외곽선이 있다. 비스듬히 볼 때 콧대가 먼 쪽 눈에 줄을 긋지 않는다
	// 코 밑의 오목한 자리는 선이 굵으면 뒤집혀 살 위로 비치므로 반으로 줄인다
	// 콧대에서 눈까지의 면은 옆에서 볼 때 거의 날로 서서, 선을 두면 점선처럼 샌다. 아래 눈꺼풀 둘레도 마찬가지다
	ridge: ([x, y, z]) => (z > 72 && y < 1506 && x < 32 ? 1 - smooth(2, 4.6, x) * (1 - smooth(26, 32, x)) * smooth(1441, 1449, y) : 1) * (1 - 0.55 * smooth(18, 11, x) * smooth(1418, 1427, y) * smooth(1448, 1441, y)) * (z > 30 && x > 22 && x < 64 ? smooth(0.8, 3.4, Math.abs(y - face.EYE.low(x))) : 1),
	// 눈 · 코 · 입 둘레. 굵기가 한 자리에서 확 바뀌면 그 틈으로 선이 새므로 서서히 넘어간다. 뒤통수는 넓은 면 사이로 새지 않게 물린다
	calm: ([x, y, z]) => (z < -14 ? 2 : smooth(20, 32, z) * smooth(1400, 1412, y) * smooth(1534, 1516, y) * smooth(...(y > 1449 ? [80, 66] : [66, 52]), x)),
	bias: (p) => napeLean(p, FACE_LIT * smooth(-34, 14, p[2])),
	smile: smileAt([0.0155, 1.4142], [0.045, 1.443]),
});
