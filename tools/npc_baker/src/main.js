import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { buildCharacter, buildParts } from './character.js';
import { outlineMaterial, toonMaterial } from './materials.js';
import { paintAtlas, toTexture } from './textures.js';

const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
renderer.setPixelRatio(devicePixelRatio);
document.body.append(renderer.domElement);
const scene = new THREE.Scene();
scene.background = new THREE.Color('#ffffff');
const cam = new THREE.PerspectiveCamera(24, 1, 0.05, 30);
const ortho = new THREE.OrthographicCamera(-1, 1, 1, -1, -5, 10);
let active = cam;
const t0 = performance.now();
const parts = buildParts();
const art = paintAtlas(Object.fromEntries(Object.values(parts).flat().map((p) => [p.name, p])));
const atlas = art.color;
const tex = toTexture(atlas);
const nrm = toTexture(art.normal, false);
const toon = toonMaterial(tex, nrm);
const line = outlineMaterial();
const baker = buildCharacter(parts, toon, line);
scene.add(baker.root);
const controls = new OrbitControls(cam, renderer.domElement);
controls.target.set(0, 1.45, 0);
cam.position.set(0, 1.45, 1.4);

const key = new THREE.Vector3(-0.34, 0.62, 0.9).normalize();
function size() {
	const w = innerWidth;
	const h = innerHeight;
	renderer.setSize(w, h);
	cam.aspect = w / h;
	cam.updateProjectionMatrix();
	const b = renderer.getDrawingBufferSize(new THREE.Vector2());
	line.uniforms.uRes.value.copy(b);
}
addEventListener('resize', size);
size();
function draw() {
	toon.uniforms.uLight.value.copy(key);
	renderer.render(scene, active);
}
controls.addEventListener('change', draw);
draw();

window.__npc = {
	THREE, scene, cam, baker, parts, toon, line, atlas, normal: art.normal, renderer, draw, built: performance.now() - t0,
	/** 시트와 같은 정사영: yaw(도), 가운데 (y), 세로 높이(m) */
	ortho(yaw, cx, cy, h) {
		const a = (yaw * Math.PI) / 180;
		const asp = innerWidth / innerHeight;
		ortho.left = (-h * asp) / 2; ortho.right = (h * asp) / 2; ortho.top = h / 2; ortho.bottom = -h / 2;
		ortho.position.set(Math.sin(a) * 3 + Math.cos(a) * cx, cy, Math.cos(a) * 3 - Math.sin(a) * cx);
		ortho.lookAt(Math.cos(a) * cx, cy, -Math.sin(a) * cx);
		ortho.updateProjectionMatrix();
		active = ortho;
		draw();
	},
	view(yaw, pitch, dist, cy, fov = 24) {
		const a = (yaw * Math.PI) / 180;
		const b = (pitch * Math.PI) / 180;
		cam.fov = fov; cam.updateProjectionMatrix();
		cam.position.set(Math.sin(a) * Math.cos(b) * dist, cy + Math.sin(b) * dist, Math.cos(a) * Math.cos(b) * dist);
		cam.lookAt(0, cy, 0);
		active = cam;
		draw();
	},
	morph(name, v) {
		for (const k in baker.meshes) {
			const m = baker.meshes[k];
			if (m.morphTargetDictionary && name in m.morphTargetDictionary) m.morphTargetInfluences[m.morphTargetDictionary[name]] = v;
		}
		draw();
	},
};
window.__npcReady = true;
