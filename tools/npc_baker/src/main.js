// 빵집 사장님 미리보기 앱. 공용 부분은 kit/app.js, 여기에는 머리 모양 고르기만 있다.
import { buildClips } from './anim.js';
import { buildCharacter, buildParts } from './character.js';
import { exportGLB, FILE, NAME, TOON_FILE } from './export.js';
import { preview } from './kit/app.js';
import { paintAtlas } from './textures.js';

// 머리 모양: long 긴 머리 · bob 단발 · bun 단발과 옆머리 번
const WEAR = { Hair: ['long'], HairBob: ['bob', 'bun'], HairBun: ['bun'] };

preview({
	name: NAME,
	file: FILE,
	toonFile: TOON_FILE,
	steps: ['반죽을 빚는 중', '앞치마를 다리는 중', '손 인사를 연습하는 중'],
	state: { hair: 'long' },
	buildParts,
	paintAtlas,
	buildCharacter,
	buildClips,
	exportGLB,
	shown: (k, { hair }) => !WEAR[k] || WEAR[k].includes(hair),
	options: ({ hair }) => ({ hair }),
	ready(app) {
		const { state, art, tex, apply } = app;
		/** 머리 모양을 바꾼다. 긴 머리와 단발은 머리결 그림과 얼굴에 드리운 그늘도 다르다 */
		app.wear = (hair) => {
			const swap = (hair === 'long') !== (state.hair === 'long');
			state.hair = hair;
			if (swap) {
				art.restyle(hair === 'long');
				tex.color.needsUpdate = tex.burnt.needsUpdate = true;
			}
			apply();
		};
	},
	bind({ seg, facts, state, wear }) {
		seg('hair', () => state.hair, (v) => {
			wear(v);
			facts();
		});
	},
});
