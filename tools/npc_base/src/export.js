// 게임용 .glb 내보내기. 굽는 방법은 npc_baker의 kit/export.js에 있다.
import { makeExporter } from '../../npc_baker/src/kit/export.js';
import { join } from '../../npc_baker/src/mesh.js';
import { buildClips } from './anim.js';
import { inkSwatch } from './atlas.js';
import { NAME, ROOT } from './name.js';
import { buildBones, pack } from './rig.js';

const { buildScene, writeGLB } = makeExporter({ buildBones, pack }, inkSwatch, { name: NAME, root: ROOT });

/**
 * @param art { color, burnt, normal } 그려 둔 텍스처(THREE.Texture)
 * @param o { line, unlit, toon } 외곽선 껍데기 · 빛을 받지 않는 재질 · 게임 툰 셰이더용(앞의 둘 대신)
 * @returns {Promise<{ buffer: ArrayBuffer, stats: object }>}
 */
export async function exportGLB(parts, art, o = {}) {
	const set = { line: true, unlit: false, toon: false, ...o };
	const of = Object.keys(parts);
	const list = of.map((key) => ({ key, part: join(`${NAME}_${key}`, parts[key]) }));
	return writeGLB(buildScene(art, list, [{ key: 'Line', of }], (bones) => Object.values(buildClips(bones)), set), set);
}
