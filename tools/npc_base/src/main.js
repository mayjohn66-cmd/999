// 공용 소체 미리보기 앱. 공용 부분은 npc_baker의 kit/app.js, 여기에는 A자세와 실측 표 겹치기만 있다.
import { preview } from '../../npc_baker/src/kit/app.js';
import { restClip } from '../../npc_baker/src/kit/motion.js';
import { buildClips } from './anim.js';
import { buildCharacter, buildParts } from './character.js';
import { chart } from './chart.js';
import { exportGLB } from './export.js';
import { FACES, FILE, NAME, TOON_FILE } from './name.js';
import { paintAtlas } from './textures.js';

const $ = (id) => document.getElementById(id);

preview({
	name: NAME,
	file: FILE,
	toonFile: TOON_FILE,
	steps: ['몸을 빚는 중', '살빛을 칠하는 중', '손 인사를 연습하는 중'],
	state: { clip: 'Rest', sun: -8 },
	buildParts,
	paintAtlas,
	buildCharacter,
	buildClips: (bones) => ({ Rest: restClip(bones, FACES), ...buildClips(bones) }),
	exportGLB,
	ready(app) {
		app.scene.add((app.chart = chart()));
	},
	bind({ chart }) {
		$('table').addEventListener('change', (e) => {
			chart.visible = e.target.checked;
			if (chart.visible) $('clip').querySelector('[data-v=Rest]').click(); // 표는 A자세를 잰 값이다
		});
	},
});
