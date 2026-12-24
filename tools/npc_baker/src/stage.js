// 무대: 렌더러, 카메라, 빛, 바닥 그림자.
import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';

const RAD = Math.PI / 180;
/** 시점 = 가로 각(+는 캐릭터의 왼쪽에서), 세로 각, 거리, 바라보는 높이 */
const SHOTS = {
	front: [0, 3, 4.5, 0.83],
	three: [-35, 6, 4.5, 0.83],
	side: [90, 3, 4.5, 0.83],
	back: [180, 4, 4.5, 0.83],
	face: [-14, 2, 1.32, 1.45],
};

/** @param o test 자동 점검인가, shots 바꿀 시점들 */
export function createStage(canvas, { test = false, shots = {} } = {}) {
	const views = { ...SHOTS, ...shots };
	const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, preserveDrawingBuffer: test });
	const scene = new THREE.Scene();
	const paper = new THREE.Color('#f6efe4');
	scene.background = paper;
	const cam = new THREE.PerspectiveCamera(24, 1, 0.05, 40);
	const controls = new OrbitControls(cam, canvas);
	controls.enableDamping = true;
	controls.dampingFactor = 0.09;
	controls.minDistance = 0.55;
	controls.maxDistance = 8;
	controls.maxPolarAngle = Math.PI * 0.53; // 바닥 밑으로는 내려가지 않는다
	controls.zoomSpeed = 0.8;

	// PBR 보기용 빛. 툰 보기는 sun의 방향만 쓴다
	const sky = new THREE.HemisphereLight('#ffffff', '#e8d8c8', 1.9);
	const sun = new THREE.DirectionalLight('#fff6ea', 1.7);
	scene.add(sky, sun, sun.target);

	// 바닥 그림자(부드러운 얼룩 하나)
	const cv = document.createElement('canvas');
	cv.width = cv.height = 256;
	const c = cv.getContext('2d');
	const g = c.createRadialGradient(128, 128, 8, 128, 128, 126);
	g.addColorStop(0, 'rgba(92,62,44,.42)');
	g.addColorStop(0.45, 'rgba(92,62,44,.2)');
	g.addColorStop(1, 'rgba(92,62,44,0)');
	c.fillStyle = g;
	c.fillRect(0, 0, 256, 256);
	const blot = new THREE.CanvasTexture(cv);
	blot.colorSpace = THREE.SRGBColorSpace;
	const floor = new THREE.Mesh(new THREE.PlaneGeometry(0.86, 0.66), new THREE.MeshBasicMaterial({ map: blot, transparent: true, depthWrite: false }));
	floor.rotation.x = -Math.PI / 2;
	floor.position.set(0, 0.0005, 0.01);
	floor.renderOrder = -5;
	scene.add(floor);

	const place = ([yaw, pitch, dist, y]) => {
		const [a, b] = [yaw * RAD, pitch * RAD];
		return [new THREE.Vector3(Math.sin(a) * Math.cos(b) * dist, y + Math.sin(b) * dist, Math.cos(a) * Math.cos(b) * dist), new THREE.Vector3(0, y, 0)];
	};
	let fly = null;
	/** 시점을 옮긴다. 빙 돌아가도록 각도로 보간한다. */
	function look(name, now = false) {
		const goal = views[name];
		const [p, t] = place(goal);
		if (now) {
			cam.position.copy(p);
			controls.target.copy(t);
			controls.update();
			return;
		}
		const o = cam.position.clone().sub(controls.target);
		const s = new THREE.Spherical().setFromVector3(o);
		const e = new THREE.Spherical().setFromVector3(p.clone().sub(t));
		let d = e.theta - s.theta;
		d = ((((d + Math.PI) % (2 * Math.PI)) + 2 * Math.PI) % (2 * Math.PI)) - Math.PI;
		fly = { k: 0, s, e, d, a: controls.target.clone(), b: t };
	}
	controls.addEventListener('start', () => (fly = null));

	const inset = { right: 0, bottom: 0 };
	/** 패널이 가린 만큼 화면 중심을 옮긴다. */
	function size(right = inset.right, bottom = inset.bottom) {
		inset.right = right;
		inset.bottom = bottom;
		const w = canvas.clientWidth || innerWidth;
		const h = canvas.clientHeight || innerHeight;
		renderer.setPixelRatio(Math.min(2, devicePixelRatio || 1));
		renderer.setSize(w, h, false);
		cam.aspect = w / h;
		// 좁은 화면에서도 온몸이 들어오게 시야를 넓힌다
		const [fw, fh] = [w - right, h - bottom];
		const need = Math.max(h / fh, (0.92 * h) / (1.72 * fw));
		cam.fov = 2 * Math.atan(Math.tan(12 * RAD) * need) / RAD;
		if (right || bottom) cam.setViewOffset(w, h, right / 2, bottom / 2, w, h);
		else cam.clearViewOffset();
		cam.updateProjectionMatrix();
	}

	const light = new THREE.Vector3();
	/** 빛은 카메라가 도는 만큼 따라 돈다 — 어느 쪽에서 보나 원화처럼 앞에서 비춘다. */
	function aim(yaw) {
		const o = cam.position.clone().sub(controls.target);
		const a = Math.atan2(o.x, o.z) + yaw * RAD;
		light.set(Math.sin(a) * 0.82, 0.57, Math.cos(a) * 0.82);
		sun.position.copy(light).multiplyScalar(4);
		return light;
	}

	function step(dt) {
		if (fly) {
			fly.k = Math.min(1, fly.k + dt / 0.65);
			const e = fly.k < 0.5 ? 4 * fly.k ** 3 : 1 - (-2 * fly.k + 2) ** 3 / 2;
			const m = (a, b) => a + (b - a) * e;
			controls.target.lerpVectors(fly.a, fly.b, e);
			cam.position.setFromSpherical(new THREE.Spherical(m(fly.s.radius, fly.e.radius), m(fly.s.phi, fly.e.phi), fly.s.theta + fly.d * e)).add(controls.target);
			if (fly.k >= 1) fly = null;
		}
		controls.update();
	}
	return { renderer, scene, cam, controls, floor, sky, sun, look, size, aim, step };
}
