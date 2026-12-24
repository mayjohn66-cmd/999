// 게임용 npc_baker.glb 내보내기. 굽는 방법은 kit/export.js에 있다.
import { buildClips } from './anim.js';
import { inkSwatch } from './atlas.js';
import { makeExporter } from './kit/export.js';
import { join } from './mesh.js';
import { buildBones, pack } from './rig.js';

export { download, standardMaterial, unlitMaterial } from './kit/export.js';
export const NAME = 'Baker';
export const FILE = 'npc_baker.glb';
export const TOON_FILE = 'npc_baker_toon.glb';

const { buildScene, writeGLB } = makeExporter({ buildBones, pack }, inkSwatch, { name: NAME, root: 'npc_baker' });

/**
 * @param art { color, normal } 그려 둔 텍스처(THREE.Texture)
 * @param o { hair, line, unlit, toon } 머리 모양(long 긴 머리 · bob 단발 · bun 단발과 옆머리 번) · 외곽선 껍데기 · 빛을 받지 않는 재질 · 게임 툰 셰이더용(앞의 둘 대신)
 *   텍스처의 머리결은 부르는 쪽에서 같은 머리 모양으로 칠해 둔다
 * @returns {Promise<{ buffer: ArrayBuffer, stats: object }>}
 */
export async function exportGLB(parts, art, o = {}) {
	const set = { hair: 'long', line: true, unlit: false, toon: false, ...o };
	const whole = (key, from = key) => ({ key, part: join('Baker_' + from, parts[from]) });
	const list = [whole('Head'), whole('Hair', set.hair === 'long' ? 'Hair' : 'HairBob'), whole('Body')];
	const groups = [{ key: 'Line', of: ['Head', 'Hair', 'Body'] }];
	if (set.hair === 'bun') {
		list.push(whole('HairBun'));
		groups.push({ key: 'HairBun_Line', of: ['HairBun'] });
	}
	return writeGLB(buildScene(art, list, groups, (bones) => Object.values(buildClips(bones)), set), set);
}
