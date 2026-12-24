// 파트들을 모아 스킨 메쉬로 굳힌다.
import { buildFigure } from '../../npc_baker/src/kit/figure.js';
import { NAME, ROOT } from './name.js';
import { buildShorts, buildTank } from './parts/clothes.js';
import { buildHead } from './parts/head.js';
import { buildArm, buildLeg, buildNeck } from './parts/skin.js';
import { buildBones, pack } from './rig.js';

/** 파트를 전부 만든다. 텍스처 채색과 메쉬 조립이 같은 파트를 나눠 쓴다. */
export function buildParts() {
	const both = (p) => [p, p.mirror()];
	return { Head: buildHead(), Skin: [buildNeck(), ...both(buildArm()), ...both(buildLeg())], Cloth: [buildTank(), buildShorts()] };
}

export const buildCharacter = (parts, material, outline) => buildFigure({ buildBones, pack }, parts, material, outline, { name: NAME, root: ROOT });
