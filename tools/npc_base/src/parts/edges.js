// 민소매와 반바지의 가장자리가 살 위에서 지나는 자리. 옷과 그 속으로 이어지는 살이 같은 선을 나눠 쓴다. 길이는 mm, 왼쪽 반(+x).
import { root } from '../../../npc_baker/src/kit/field.js';
import { seam } from '../../../npc_baker/src/kit/weave.js';
import { curve, TAU } from '../../../npc_baker/src/util.js';
import { body, onTorso, ridge, torso } from './trunk.js';

const at = (back) => ([x, y]) => onTorso(x, y, back);
/** 목둘레: 앞 가운데 → 어깨 끈의 안쪽 → 뒤 가운데 */
export const NECKLINE = seam(
	body,
	[
		...[[0, 1235], [10, 1235.8], [20, 1238.2], [31, 1242.8], [41.4, 1249], [53, 1259.4], [61.6, 1271.7], [66.6, 1286.3], [69.4, 1303], [70.4, 1318]].map(at(false)),
		ridge(70.5),
		...[[69, 1332.6], [64, 1332.8], [55, 1332.4], [42, 1331.4], [27, 1330.4], [13, 1329.9], [0, 1329.8]].map(at(true)),
	],
	([x, y, z]) => [x * 2, y - 1345, z * 2 + 20],
);
/** 목둘레가 어깨 능선을 넘는 자리(0~1) */
export const RIDGE = NECKLINE.knots[10];

/** 어깨둘레: 어깨 끈의 바깥쪽 → 앞 → 겨드랑이 밑 → 뒤 → 다시 어깨 */
const HOLE_MID = [-22, 1262]; // 옆에서 본 가운데(z, y)
const front = [[101, 1312], [101.6, 1299], [102.6, 1285], [104, 1270], [106.4, 1252], [110.2, 1234], [114, 1219]];
/** 겨드랑이 밑: 옆에서 본 자리(z, y) */
const pit = [[38.6, 1206.4], [32, 1197.6], [24, 1190], [14, 1185], [3, 1183.2], [-9, 1184.2], [-20, 1187.6], [-29, 1192.8]];
const beside = ([z, y]) => torso.at(root((a) => z - torso.at(a, y)[2], 0, Math.PI), y);
const rear = [[115, 1200], [108, 1214], [100, 1229], [93.6, 1245], [91, 1262], [92, 1280], [95, 1298], [98.4, 1315]];
export const ARMHOLE = seam(
	body,
	[ridge(100.6), ...front.map(at(false)), ...pit.map(beside), ...rear.map(at(true)), ridge(100.6)],
	([x, y, z]) => [x - 150, y - HOLE_MID[1], z - HOLE_MID[0]], // 팔 속의 한 점에서 멀어지는 쪽
);
/** 옆에서 본 방향(위가 0, 앞이 +). 어깨둘레의 선과 팔이 돋는 선을 이 각으로 짝짓는다 */
export const turnOf = ([, y, z]) => Math.atan2(z - HOLE_MID[0], y - HOLE_MID[1]);

/** 민소매 밑단의 높이. 앞 가운데가 처지고 옆으로 갈수록 올라간다. 앞 그림과 옆 그림이 조금 달라서 사이를 지난다. a는 둘레 각(0이 앞) */
export const tankHem = (a) => HEM_RISE((Math.abs(a) * 360) / TAU);
const HEM_RISE = curve([[0, 903.4], [10, 904], [21.6, 906.4], [33.8, 909.6], [46.8, 913.6], [61.5, 918.5], [75, 922.2], [90, 924.8], [110, 926.2], [140, 926.9], [180, 927.2]]);
/** 반바지 밑단의 높이. 앞이 살짝 낮다 */
export const shortsHem = (a) => 679 + 2.4 * Math.sin(a) ** 2;
