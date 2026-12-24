// 절차적 메쉬 조립 도구.
// 파트 하나 = 정점 표 + 삼각형. 파트마다 뼈 가중치·그림자색·외곽선 굵기를 함께 들고 다닌다.
import { cross, dot, norm, sub, len, add } from './util.js';

/** 외곽선 굵기(m). 파트와 정점의 배율이 1일 때의 값 */
export const LINE = 0.0023;

const KEY = (p) => `${Math.round(p[0] * 2e5)},${Math.round(p[1] * 2e5)},${Math.round(p[2] * 2e5)}`;

export class Part {
	/**
	 * @param {string} name
	 * @param {{shade?:number[], line?:number, group?:string}} o
	 *   shade 툰 그림자에서 곱할 색, line 외곽선 굵기 배율(0이면 외곽선 없음)
	 */
	constructor(name, o = {}) {
		this.name = name;
		this.shade = o.shade || [0.8, 0.7, 0.7];
		this.line = o.line ?? 1;
		this.ink = o.ink || '#3a211b'; // 외곽선 색
		this.P = [];
		this.UV = [];
		this.L = []; // 외곽선 굵기
		this.K = []; // 먹선이면 그 자리의 전체 굵기(외곽선 배율, 양수). 외곽선이면 멀리서 덜 굵어지는 정도(0 ~ -1). -2는 멀리서 굵어지되 조금 뒤로 물리는 선
		this.S = []; // 그림자 문턱 보정(+면 그늘지기 쉬움)
		this.W = []; // [[뼈, 무게], ...]
		this.T = []; // 정점별 그림자색(없으면 파트 색)
		this.I = [];
		this.N = null;
		this.H = null; // 외곽선용으로 전부 이어 붙인 법선
		this.morph = {};
	}

	v(p, uv = [0, 0], o = {}) {
		this.P.push([p[0], p[1], p[2]]);
		this.UV.push(uv);
		this.L.push(o.line ?? this.line);
		this.K.push(o.ink ?? -(o.calm ?? 0));
		this.S.push(o.bias ?? 0);
		this.W.push(o.w || null);
		this.T.push(o.shade || null);
		return this.P.length - 1;
	}

	tri(a, b, c) {
		if (a === b || b === c || a === c) return;
		this.I.push(a, b, c);
	}

	/** 바깥에서 봤을 때 반시계 a-b-c-d. */
	quad(a, b, c, d) {
		// 짧은 대각선으로 갈라야 휜 면이 덜 꺾인다
		const P = this.P;
		if (len(sub(P[a], P[c])) <= len(sub(P[b], P[d]))) {
			this.tri(a, b, c);
			this.tri(a, c, d);
		} else {
			this.tri(a, b, d);
			this.tri(b, c, d);
		}
	}

	/**
	 * (nu+1)×(nv+1) 격자. f(u, v, i, j) → { p, uv, ...옵션 }
	 * u 오른쪽, v 위쪽일 때 앞면이 바깥을 본다. flip이면 뒤집는다.
	 * uv2를 주면 그 줄에서 텍스처 칸이 바뀐다(아래 띠는 uv, 위 띠는 uv2).
	 */
	grid(nu, nv, f, o = {}) {
		const id = [];
		const up = [];
		for (let j = 0; j <= nv; j++) {
			const row = [];
			const over = [];
			for (let i = 0; i <= nu; i++) {
				const r = f(i / nu, j / nv, i, j);
				row.push(this.v(r.p, r.uv, r));
				if (r.uv2) over.push(this.v(r.p, r.uv2, r));
			}
			id.push(row);
			up.push(over.length ? over : row);
		}
		for (let j = 0; j < nv; j++)
			for (let i = 0; i < nu; i++) {
				if (o.skip && o.skip(i, j)) continue;
				const [a, b, c, d] = [up[j][i], up[j][i + 1], id[j + 1][i + 1], id[j + 1][i]];
				if (o.flip) this.quad(a, d, c, b);
				else this.quad(a, b, c, d);
			}
		return id;
	}

	/** 같은 자리에 있는 정점끼리 법선을 이어 붙인다. hard 각도보다 크게 꺾인 면은 나눠 둔다. */
	normals(hardDeg = 180) {
		this.clean();
		const { P, I } = this;
		const faces = [];
		const at = new Map();
		for (let t = 0; t < I.length; t += 3) {
			const [a, b, c] = [I[t], I[t + 1], I[t + 2]];
			const n = cross(sub(P[b], P[a]), sub(P[c], P[a]));
			const area = len(n);
			const unit = area > 0 ? [n[0] / area, n[1] / area, n[2] / area] : [0, 0, 0];
			const tri = [a, b, c];
			for (let k = 0; k < 3; k++) {
				// 꼭짓점 각도로 가중 — 삼각형 분할 방향에 덜 흔들린다
				const e1 = norm(sub(P[tri[(k + 1) % 3]], P[tri[k]]));
				const e2 = norm(sub(P[tri[(k + 2) % 3]], P[tri[k]]));
				const ang = Math.acos(Math.max(-1, Math.min(1, dot(e1, e2))));
				const key = KEY(P[tri[k]]);
				if (!at.has(key)) at.set(key, []);
				at.get(key).push([unit, ang * (area > 0 ? 1 : 0), tri[k]]);
			}
			faces.push(unit);
		}
		const cosHard = Math.cos((hardDeg * Math.PI) / 180);
		const own = P.map(() => [0, 0, 0]);
		this.H = P.map((p) => {
			let n = [0, 0, 0];
			for (const [u, w] of at.get(KEY(p)) || []) n = [n[0] + u[0] * w, n[1] + u[1] * w, n[2] + u[2] * w];
			return len(n) > 1e-6 ? norm(n) : [0, 1, 0];
		});
		for (let t = 0; t < I.length; t += 3)
			for (let k = 0; k < 3; k++) own[I[t + k]] = add(own[I[t + k]], faces[t / 3]);
		this.N = P.map((p, i) => {
			const list = at.get(KEY(p));
			if (!list) return [0, 1, 0];
			const me = norm(own[i]);
			let n = [0, 0, 0];
			for (const [u, w] of list) if (hardDeg >= 180 || dot(u, me) >= cosHard) n = [n[0] + u[0] * w, n[1] + u[1] * w, n[2] + u[2] * w];
			return len(n) > 1e-9 ? norm(n) : len(me) > 0.5 ? me : [0, 1, 0];
		});
		return this;
	}

	/** 넓이가 0인 삼각형(한 점으로 모인 격자 끝)을 버린다. */
	clean() {
		const { P, I } = this;
		const out = [];
		for (let t = 0; t < I.length; t += 3) {
			const [a, b, c] = [P[I[t]], P[I[t + 1]], P[I[t + 2]]];
			if (len(cross(sub(b, a), sub(c, a))) > 2e-10) out.push(I[t], I[t + 1], I[t + 2]);
		}
		this.I = out;
	}

	/** 바탕에 그리는 삼각형. 먹선은 외곽선 메쉬에서만 벌어지므로 뺀다. */
	get skin() {
		return this.I.filter((_, i) => this.K[this.I[i - (i % 3)]] <= 0);
	}

	/** 모든 정점에 fn(p, i) → [[뼈, 무게], ...] */
	weigh(fn) {
		this.W = this.P.map((p, i) => this.W[i] || fn(p, i));
		return this;
	}

	/** 좌우 대칭 사본. 뼈 이름의 Left/Right도 바꾼다. */
	mirror(name) {
		const m = new Part(name || this.name.replace('Left', 'Right'), { shade: this.shade, line: this.line, ink: this.ink });
		const swap = (b) => (b.startsWith('Left') ? 'Right' + b.slice(4) : b.startsWith('Right') ? 'Left' + b.slice(5) : b.endsWith('_L') ? b.slice(0, -1) + 'R' : b);
		m.P = this.P.map((p) => [-p[0], p[1], p[2]]);
		m.UV = this.UV.map((u) => [...u]);
		m.L = [...this.L];
		m.K = [...this.K];
		m.S = [...this.S];
		m.T = [...this.T];
		m.W = this.W.map((w) => w && w.map(([b, k]) => [swap(b), k]));
		for (let t = 0; t < this.I.length; t += 3) m.I.push(this.I[t], this.I[t + 2], this.I[t + 1]);
		if (this.N) m.N = this.N.map((n) => [-n[0], n[1], n[2]]);
		if (this.H) m.H = this.H.map((n) => [-n[0], n[1], n[2]]);
		for (const k in this.morph) m.morph[k] = this.morph[k].map((d) => [-d[0], d[1], d[2]]);
		return m;
	}

	/** 다른 파트를 이어 붙인다(법선을 먼저 계산해 둘 것). */
	merge(o) {
		const base = this.P.length;
		if (!this.N && this.P.length) this.normals();
		if (!o.N) o.normals();
		this.N = (this.N || []).concat(o.N);
		this.H = (this.H || []).concat(o.H || o.N);
		for (const k of ['P', 'UV', 'L', 'K', 'S', 'W', 'T']) this[k] = this[k].concat(o[k]);
		this.SH = (this.SH || this.T.slice(0, base).map((t) => t || this.shade)).concat(o.SH || o.T.map((t) => t || o.shade));
		this.IK = (this.IK || new Array(base).fill(this.ink)).concat(o.IK || new Array(o.P.length).fill(o.ink));
		const names = new Set([...Object.keys(this.morph), ...Object.keys(o.morph)]);
		for (const k of names) {
			const a = this.morph[k] || new Array(base).fill([0, 0, 0]);
			const b = o.morph[k] || new Array(o.P.length).fill([0, 0, 0]);
			this.morph[k] = a.concat(b);
		}
		for (const i of o.I) this.I.push(i + base);
		return this;
	}

	get tris() {
		return this.skin.length / 3;
	}
}

export function join(name, parts) {
	const out = new Part(name);
	out.N = [];
	out.H = [];
	out.SH = [];
	out.IK = [];
	for (const p of parts) out.merge(p);
	return out;
}
