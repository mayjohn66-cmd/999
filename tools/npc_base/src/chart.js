// 실측 표(base_body_table.js)를 모델 위에 겹쳐 그린다.
// 줄마다 너비는 정면을 보는 막대로, 깊이는 옆을 보는 막대로 그린다. 정면에서는 너비만, 옆에서는 깊이만 보이고 막대의 양 끝이 윤곽에 닿는다.
import * as THREE from 'three';
import { BASE_BODY_TABLE } from './base_body_table.js';

const [THICK, END] = [0.0016, 0.011]; // 막대의 두께, 양 끝에 세운 눈금의 높이(m)

export function chart() {
	const at = [];
	/** 한 평면 위의 네모. put(가로, 세로) → 자리 */
	const box = (put, u0, u1, v0, v1) => at.push(...[[u0, v0], [u1, v0], [u1, v1], [u0, v0], [u1, v1], [u0, v1]].flatMap(([u, v]) => put(u, v)));
	for (const [y, w, front, back] of BASE_BODY_TABLE)
		for (const [put, a, b] of [[(u, v) => [u, v, 0], -w, w], [(u, v) => [0, v, u], back, front]]) {
			box(put, a, b, y - THICK / 2, y + THICK / 2);
			for (const e of [a, b]) box(put, e - THICK / 2, e + THICK / 2, y - END / 2, y + END / 2);
		}
	const g = new THREE.BufferGeometry();
	g.setAttribute('position', new THREE.BufferAttribute(new Float32Array(at), 3));
	const m = new THREE.Mesh(g, new THREE.MeshBasicMaterial({ color: '#0f6f94', transparent: true, opacity: 0.72, side: THREE.DoubleSide, depthTest: false }));
	m.renderOrder = 9;
	m.visible = false;
	return m;
}
