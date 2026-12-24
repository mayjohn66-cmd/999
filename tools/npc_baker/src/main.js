// 빵집 사장님 미리보기 앱.
import * as THREE from 'three';
import { buildClips } from './anim.js';
import { buildCharacter, buildParts } from './character.js';
import { download, exportGLB, FILE, NAME, standardMaterial, TOON_FILE, unlitMaterial } from './export.js';
import { outlineMaterial, toonMaterial } from './materials.js';
import { createStage, SHOTS } from './stage.js';
import { paintAtlas, toTexture } from './textures.js';

const $ = (id) => document.getElementById(id);
const test = new URLSearchParams(location.search).has('test'); // 자동 점검용: 스스로 움직이지 않는다
const wait = $('wait');
/** 안내 글을 바꾸고 화면에 그려질 틈을 준다. */
const say = (text) => {
	wait.querySelector('span').textContent = text;
	return new Promise((r) => setTimeout(r, test ? 0 : 30));
};

const state = { hair: 'long', clip: 'Idle', playing: !matchMedia('(prefers-reduced-motion: reduce)').matches, shade: 'toon', line: true, wire: false, bone: false, sun: -20 };

// 머리 모양: long 긴 머리 · bob 단발 · bun 단발과 옆머리 번
const WEAR = { Hair: ['long'], HairBob: ['bob', 'bun'], HairBun: ['bun'] };
/** 고른 머리 모양에서 보이는 메쉬인가 */
const shown = (k) => !WEAR[k] || WEAR[k].includes(state.hair);

async function start() {
	const t0 = performance.now();
	const stage = createStage($('view'), { test });
	const { renderer, scene, cam } = stage;
	await say('반죽을 빚는 중');
	const parts = buildParts();
	await say('앞치마를 다리는 중');
	const art = paintAtlas(Object.fromEntries(Object.values(parts).flat().map((p) => [p.name, p])));
	const tex = { color: toTexture(art.color), normal: toTexture(art.normal, false) };
	tex.color.name = 'npc_baker_color';
	tex.normal.name = 'npc_baker_normal';
	await say('손 인사를 연습하는 중');
	const paint = { toon: toonMaterial(tex.color), pbr: standardMaterial(tex.color, tex.normal, NAME), unlit: unlitMaterial(tex.color, NAME) };
	const ink = outlineMaterial();
	const baker = buildCharacter(parts, paint.toon, ink);
	scene.add(baker.root);

	// 와이어프레임은 칠한 모델 위에 겹쳐 그린다
	const mesh = new THREE.MeshBasicMaterial({ color: '#1f6f8f', wireframe: true, transparent: true, opacity: 0.42, polygonOffset: true, polygonOffsetFactor: -1, polygonOffsetUnits: -1 });
	const wires = {};
	for (const k in parts) {
		const m = baker.meshes[k];
		const w = (wires[k] = new THREE.SkinnedMesh(m.geometry, mesh));
		w.bind(baker.skeleton, new THREE.Matrix4());
		w.frustumCulled = false;
		w.visible = false;
		if (m.morphTargetInfluences) w.morphTargetInfluences = m.morphTargetInfluences;
		baker.root.add(w);
	}
	const skeleton = new THREE.SkeletonHelper(baker.root);
	skeleton.material.depthTest = false;
	skeleton.material.linewidth = 2;
	skeleton.setColors(new THREE.Color('#e4572e'), new THREE.Color('#2f7dd1'));
	skeleton.renderOrder = 10;
	skeleton.visible = false;
	scene.add(skeleton);

	// ── 동작 ──
	const clips = buildClips(baker.bones);
	const mixer = new THREE.AnimationMixer(baker.root);
	const actions = Object.fromEntries(Object.entries(clips).map(([k, c]) => [k, mixer.clipAction(c)]));
	function play(name) {
		const from = actions[state.clip];
		const to = actions[name];
		if (from === to && to.isRunning()) return;
		to.reset().play();
		if (from !== to) from.crossFadeTo(to, 0.3, false);
		state.clip = name;
	}
	actions.Idle.play();
	mixer.update(0);

	function apply() {
		for (const k in parts) {
			const on = shown(k);
			baker.meshes[k].visible = on;
			baker.meshes[k].material = paint[state.shade];
			baker.meshes[k + '_Line'].visible = on && state.line;
			wires[k].visible = on && state.wire;
		}
		skeleton.visible = state.bone;
	}
	function draw(camera = cam) {
		const light = stage.aim(state.sun);
		paint.toon.uniforms.uLight.value.copy(light).transformDirection(camera.matrixWorldInverse);
		renderer.getDrawingBufferSize(ink.uniforms.uRes.value);
		renderer.render(scene, camera);
	}
	/** 머리 모양을 바꾼다. 긴 머리와 단발은 머리결 그림과 얼굴에 드리운 그늘도 다르다 */
	function wear(hair) {
		const swap = (hair === 'long') !== (state.hair === 'long');
		state.hair = hair;
		if (swap) {
			art.restyle(hair === 'long');
			tex.color.needsUpdate = true;
		}
		apply();
	}
	const exportFile = (o) => exportGLB(parts, tex, { hair: state.hair, line: $('outLine').checked, unlit: $('outUnlit').checked, toon: $('outToon').checked, ...o });

	bindPanel({ stage, baker, parts, actions, play, apply, wear, exportFile });
	apply();
	layout(stage);
	addEventListener('resize', () => layout(stage));
	stage.look('front', true);
	wait.style.opacity = 0;
	setTimeout(() => (wait.hidden = true), 400);

	let last = performance.now();
	function tick(now) {
		const dt = Math.min(0.05, (now - last) / 1000);
		last = now;
		if (state.playing) mixer.update(dt);
		stage.step(dt);
		showTime(actions);
		draw();
		requestAnimationFrame(tick);
	}
	if (!test) requestAnimationFrame(tick);

	window.__npc = probe({ THREE, stage, scene, cam, renderer, baker, parts, clips, mixer, actions, paint, toon: paint.toon, line: ink, atlas: art.color, normal: art.normal, state, apply, wear, draw, exportFile, built: performance.now() - t0 });
	window.__npcReady = true;
}

// ── 조작판 ──
const press = (box, v) => box.querySelectorAll('button').forEach((b) => b.setAttribute('aria-pressed', String(b.dataset.v === v)));
let scrubbing = false;

function layout(stage) {
	const p = $('panel').getBoundingClientRect();
	const narrow = innerWidth <= 720;
	stage.size(narrow ? 0 : innerWidth - p.left, narrow ? innerHeight - p.top : 0);
}

function showTime(actions) {
	const a = actions[state.clip];
	const T = a.getClip().duration;
	if (!scrubbing) $('time').value = a.time / T;
	$('clock').value = a.time.toFixed(1) + '초';
}

function bindPanel({ stage, baker, parts, actions, play, apply, wear, exportFile }) {
	const count = () => Object.entries(parts).reduce((s, [k, v]) => s + (shown(k) ? [].concat(v).reduce((n, p) => n + p.tris, 0) : 0), 0);
	const facts = () => ($('facts').textContent = `삼각형 ${count().toLocaleString()} · 뼈 ${baker.bones.length} · 키 1.62 m`);
	facts();
	$('panel').hidden = false;

	const seg = (id, get, set) => {
		const box = $(id);
		press(box, get());
		box.addEventListener('click', (e) => {
			const b = e.target.closest('button');
			if (!b) return;
			set(b.dataset.v);
			press(box, get());
		});
	};
	seg('clip', () => state.clip, (v) => {
		play(v);
		if (!state.playing) toggle();
	});
	seg('shade', () => state.shade, (v) => {
		state.shade = v;
		apply();
	});
	seg('hair', () => state.hair, (v) => {
		wear(v);
		facts();
	});
	let shot = 'front';
	seg('shot', () => shot, (v) => {
		shot = v;
		stage.look(v);
	});
	stage.controls.addEventListener('start', () => press($('shot'), (shot = '')));

	const toggle = () => {
		state.playing = !state.playing;
		const b = $('play');
		b.classList.toggle('off', !state.playing);
		b.setAttribute('aria-label', state.playing ? '일시정지' : '재생');
	};
	if (!state.playing) {
		state.playing = true;
		toggle();
	}
	$('play').addEventListener('click', toggle);
	const time = $('time');
	time.addEventListener('pointerdown', () => (scrubbing = true));
	addEventListener('pointerup', () => (scrubbing = false));
	time.addEventListener('input', () => {
		if (state.playing) toggle();
		const a = actions[state.clip];
		for (const k in actions) if (actions[k] !== a) actions[k].stop();
		a.reset().setEffectiveWeight(1).play();
		a.time = Math.min(time.value, 0.9999) * a.getClip().duration;
		a.getMixer().update(0);
	});
	for (const k of ['line', 'wire', 'bone'])
		$(k).addEventListener('change', (e) => {
			state[k] = e.target.checked;
			apply();
		});
	$('sun').addEventListener('input', (e) => (state.sun = +e.target.value));

	const go = $('export');
	const note = $('note');
	const file = () => ($('outToon').checked ? TOON_FILE : FILE);
	$('outToon').addEventListener('change', (e) => {
		for (const k of ['outLine', 'outUnlit']) $(k).disabled = e.target.checked; // 셰이더가 대신 그린다
		go.textContent = 'Export ' + file();
	});
	go.addEventListener('click', async () => {
		go.disabled = true;
		note.textContent = '파일을 굽는 중입니다.';
		await new Promise((r) => setTimeout(r, 30));
		try {
			const { buffer, stats } = await exportFile();
			download(buffer, file());
			const mb = (stats.bytes / 1048576).toFixed(1);
			note.textContent = `${file()} ${mb} MB를 내려받았습니다. 삼각형 ${stats.triangles.toLocaleString()}개${stats.line ? `에 외곽선 ${stats.line.toLocaleString()}개` : ''}, 동작 ${stats.clips.length}개.`;
		} catch (e) {
			console.error(e);
			note.textContent = `내보내지 못했습니다: ${e.message}`;
		}
		go.disabled = false;
	});
}

/** 자동 점검이 쓰는 손잡이(정사영 촬영, 자세 고정, 표정). */
function probe(o) {
	const { baker, actions, mixer, renderer, stage } = o;
	const flat = new THREE.OrthographicCamera(-1, 1, 1, -1, -5, 10);
	const near = new THREE.PerspectiveCamera(24, 1, 0.05, 30);
	let active = o.cam;
	const shoot = () => {
		active.updateMatrixWorld();
		// 빛이 이 카메라를 따라 돌게 무대 카메라도 같은 쪽에 세운다
		o.cam.position.copy(active.position);
		stage.controls.target.set(0, active.position.y, 0);
		o.draw(active);
	};
	const white = () => {
		o.scene.background = new THREE.Color('#ffffff');
		stage.floor.visible = false;
	};
	return {
		...o,
		draw: shoot,
		white,
		ortho(yaw, cx, cy, h) {
			const a = (yaw * Math.PI) / 180;
			const asp = innerWidth / innerHeight;
			white();
			Object.assign(flat, { left: (-h * asp) / 2, right: (h * asp) / 2, top: h / 2, bottom: -h / 2 });
			flat.position.set(Math.sin(a) * 3 + Math.cos(a) * cx, cy, Math.cos(a) * 3 - Math.sin(a) * cx);
			flat.lookAt(Math.cos(a) * cx, cy, -Math.sin(a) * cx);
			flat.updateProjectionMatrix();
			active = flat;
			shoot();
		},
		view(yaw, pitch, dist, cy, fov = 24, cx = 0) {
			const [a, b] = [(yaw * Math.PI) / 180, (pitch * Math.PI) / 180];
			white();
			Object.assign(near, { fov, aspect: innerWidth / innerHeight });
			near.updateProjectionMatrix();
			near.position.set(Math.sin(a) * Math.cos(b) * dist + cx, cy + Math.sin(b) * dist, Math.cos(a) * Math.cos(b) * dist);
			near.lookAt(cx, cy, 0);
			active = near;
			shoot();
		},
		/** 동작의 한 순간으로 멈춘다. 이름이 없으면 기준 자세(A포즈) */
		pose(name, t = 0) {
			mixer.stopAllAction();
			if (name) {
				actions[name].reset().play();
				actions[name].time = t;
				mixer.update(0);
			}
			shoot();
		},
		morph(name, v) {
			const m = baker.meshes.Head;
			m.morphTargetInfluences[m.morphTargetDictionary[name]] = v;
			shoot();
		},
		look: (n) => (stage.look(n, true), (active = o.cam), o.draw()),
		SHOTS,
		renderer,
	};
}

start().catch((e) => {
	console.error(e);
	wait.hidden = false;
	wait.style.opacity = 1;
	wait.classList.add('bad');
	wait.querySelector('span').textContent = `모델을 만들지 못했습니다: ${e.message}`;
});
