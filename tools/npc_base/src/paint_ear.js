// 소체의 귀 그림. 시트의 옆모습에서 잰 (z, y) mm 자리에 안쪽 골과 오목한 자리를 살빛과 선으로 그린다.
import { EAR, earUV } from '../../npc_baker/src/kit/ear.js';
import { Pen } from '../../npc_baker/src/pen.js';
import { lerp, mix } from '../../npc_baker/src/util.js';
import { px, RECT, SWATCH } from './atlas.js';
import { AT, BIG } from './parts/ear.js';

/** 시트의 옆 그림은 귀가 3 mm 높다. 귀 앞면은 판에서 조금 떠 있어 그만큼(뒤의 두 수) 옮긴다 */
const spot = ([z, y]) => [(AT[2] - z) / BIG + 0.5, (y - 3 - AT[1]) / BIG + 0.4];

const ARCH = [[4.9, 1472.4], [4.1, 1478.6], [2, 1482.8], [-2.1, 1487.7], [-6.3, 1491.4], [-9.6, 1492.4], [-13.2, 1490.1], [-16, 1486], [-17.7, 1481.8], [-18.5, 1478]];
const BOWL_TOP = [[4.1, 1478.4], [1.6, 1479.2], [-1.1, 1479.1], [-5.3, 1477], [-8.4, 1472.9], [-10, 1467.6], [-9, 1462.4], [-5.3, 1457.1], [-1.1, 1454.2], [3.1, 1452.9]];
const TRAGUS = [[3.1, 1452.9], [4.9, 1455], [3.6, 1459.2], [1.5, 1462.9], [0, 1466.4], [2.6, 1469.7], [4.6, 1473.6], [4.1, 1478.4]];

export function paintEar(ctx) {
	const pen = new Pen(ctx, (u, v) => px('ear', ...earUV(u, v)));
	const at = (list) => list.map(spot);
	ctx.fillStyle = SWATCH.skin;
	ctx.fillRect(...RECT.ear);
	// 귓바퀴 안쪽 골과 귓구멍 둘레
	pen.area(at(ARCH), at([[-18.5, 1478], [-14.6, 1476.6], [-11, 1477.4], [-6, 1478], [-1.1, 1479.6], [4.1, 1478.8]])).fill('#e8c0af');
	pen.area(at(BOWL_TOP), at(TRAGUS)).fill('#deb09e');
	pen.area(at([[-1.6, 1484.6], [-7, 1486.4], [-11.6, 1486], [-10.6, 1481.6], [-7, 1478.6]]), at([[-7, 1478.6], [-4, 1480.6], [-1.6, 1484.6]])).fill('#cb9a89', 0.8); // 두 갈래 능선 사이
	pen.area(at([[-7, 1461], [-3, 1456.4], [3, 1453.6]]), at([[3, 1453.6], [3.8, 1457.6], [0, 1460], [-4, 1463], [-7, 1461]])).fill('#cb9a89', 0.6);
	pen.line(at(ARCH), 3.4, '#8f6452', { ends: [0.7, 0.12], peak: 0.3 });
	pen.line(at(BOWL_TOP), 3.4, '#8f6452', { ends: [0.5, 0.6] });
	pen.line(at(TRAGUS), 3.2, '#8f6452', { ends: [0.6, 0.6] });
	// 귓바퀴의 위쪽 앞은 머리에 붙어 있어 외곽선이 가늘어진다. 시트처럼 앞까지 이어지게 그려 넣는다
	const n = 14;
	const rim = Array.from({ length: n + 1 }, (_, i) => {
		const t = lerp(2.5, 5.6, i / n);
		return mix(EAR.rim(t), EAR.helix(t), 0.07);
	});
	pen.line(rim, 5, SWATCH.inkSkin, { ends: [0.1, 0.3], peak: 0.45 });
}
