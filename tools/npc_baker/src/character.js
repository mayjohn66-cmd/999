// 파트들을 모아 스킨 메쉬로 굳힌다.
import { buildFigure } from './kit/figure.js';
import { buildBones, pack } from './rig.js';
import { buildHead } from './parts/head.js';
import { buildBun, buildHair } from './parts/hair.js';
import { buildLongHair } from './parts/hair_long.js';
import { buildNeck } from './parts/neck.js';
import { buildSweater } from './parts/sweater.js';
import { buildLining, buildSkirt } from './parts/skirt.js';
import { buildApron, underApron } from './parts/apron.js';
import { buildArms } from './parts/arms.js';
import { buildLegs } from './parts/legs.js';
import { buildShoes } from './parts/shoes.js';

/** 파트를 전부 만든다. 텍스처 채색과 메쉬 조립이 같은 파트를 나눠 쓴다. */
export function buildParts() {
	const body = [buildNeck(), buildSweater()];
	return {
		Head: [].concat(buildHead()),
		Hair: buildLongHair(),
		HairBob: [].concat(buildHair()),
		HairBun: buildBun(),
		Body: [...body, ...buildArms(), ...buildLegs(), ...buildShoes(), buildLining(), buildSkirt(underApron), ...buildApron(body)],
	};
}

export const buildCharacter = (parts, material, outline) => buildFigure({ buildBones, pack }, parts, material, outline, { name: 'Baker', root: 'npc_baker' });
