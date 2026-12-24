// 캔버스에 "좌표계를 바꿔 가며" 그리는 펜.
// map(x, y) → 캔버스 픽셀. 점들은 매끈한 곡선으로 잇고, 선은 양 끝이 가늘어지는 붓선으로 그린다.
import { spline } from './util.js';

/** 선 f를 a에서 b까지 따라가는 점들. d = 위(+)아래(−)로 띄우는 거리. 수 또는 x의 함수 */
export const along = (f, a, b, d = 0, n = 18) =>
	Array.from({ length: n + 1 }, (_, i) => {
		const x = a + ((b - a) * i) / n;
		return [x, f(x) + (typeof d === 'function' ? d(x) : d)];
	});

export class Pen {
	constructor(ctx, map) {
		this.ctx = ctx;
		this.map = map;
	}

	/** 점들을 곡선으로 촘촘히 나눈다. corner=true면 직선으로 잇는다. */
	points(pts, { corner = false, n = 0 } = {}) {
		if (corner || pts.length < 3) {
			const out = [];
			for (let i = 0; i < pts.length - 1; i++)
				for (let k = 0; k < 6; k++) out.push([pts[i][0] + ((pts[i + 1][0] - pts[i][0]) * k) / 6, pts[i][1] + ((pts[i + 1][1] - pts[i][1]) * k) / 6]);
			out.push(pts[pts.length - 1]);
			return out;
		}
		const s = spline(pts, 2);
		const N = n || pts.length * 10;
		return Array.from({ length: N + 1 }, (_, i) => s.at(i / N));
	}

	/** 여러 곡선을 이어 닫힌 도형을 만든다. */
	area(...curves) {
		const { ctx } = this;
		ctx.beginPath();
		let first = true;
		for (const c of curves) {
			const pts = c.corner ? this.points(c.pts, { corner: true }) : this.points(c);
			for (const p of pts) {
				const [x, y] = this.map(p[0], p[1]);
				if (first) ctx.moveTo(x, y);
				else ctx.lineTo(x, y);
				first = false;
			}
		}
		ctx.closePath();
		return this;
	}

	fill(color, alpha = 1) {
		const { ctx } = this;
		ctx.save();
		ctx.globalAlpha = alpha;
		ctx.fillStyle = color;
		ctx.fill();
		ctx.restore();
		return this;
	}

	/**
	 * 붓선. w = 가운데 굵기(픽셀), ends = 양 끝 굵기 비율.
	 */
	line(pts, w, color, { alpha = 1, ends = [0.15, 0.15], corner = false, peak = 0.5 } = {}) {
		const { ctx } = this;
		const P = this.points(pts, { corner }).map((p) => this.map(p[0], p[1]));
		const n = P.length;
		const L = [];
		const R = [];
		for (let i = 0; i < n; i++) {
			const a = P[Math.max(0, i - 1)];
			const b = P[Math.min(n - 1, i + 1)];
			const dx = b[0] - a[0];
			const dy = b[1] - a[1];
			const l = Math.hypot(dx, dy) || 1;
			const t = i / (n - 1);
			const k = t < peak ? t / peak : (1 - t) / (1 - peak);
			const e = t < peak ? ends[0] : ends[1];
			const h = (w / 2) * (e + (1 - e) * Math.sin((Math.min(1, k) * Math.PI) / 2));
			L.push([P[i][0] - (dy / l) * h, P[i][1] + (dx / l) * h]);
			R.push([P[i][0] + (dy / l) * h, P[i][1] - (dx / l) * h]);
		}
		ctx.save();
		ctx.globalAlpha = alpha;
		ctx.fillStyle = color;
		ctx.beginPath();
		L.forEach((p, i) => (i ? ctx.lineTo(...p) : ctx.moveTo(...p)));
		R.reverse().forEach((p) => ctx.lineTo(...p));
		ctx.closePath();
		ctx.fill();
		ctx.restore();
		return this;
	}

	/** 번지는 얼룩(타원). */
	blot(x, y, rx, ry, color, alpha = 1, hard = 0) {
		const { ctx } = this;
		const [cx, cy] = this.map(x, y);
		const [ex] = this.map(x + rx, y);
		const [ex2] = this.map(x - rx, y);
		const [, ey] = this.map(x, y + ry);
		const px = Math.min(Math.abs(ex - cx), Math.abs(ex2 - cx));
		const py = Math.abs(ey - cy);
		ctx.save();
		ctx.translate(cx, cy);
		ctx.scale(px, py);
		const g = ctx.createRadialGradient(0, 0, hard, 0, 0, 1);
		g.addColorStop(0, rgba(color, alpha));
		g.addColorStop(0.5, rgba(color, alpha * 0.5));
		g.addColorStop(1, rgba(color, 0));
		ctx.fillStyle = g;
		ctx.fillRect(-1, -1, 2, 2);
		ctx.restore();
		return this;
	}

	clip() {
		this.ctx.save();
		this.ctx.clip();
		return this;
	}

	unclip() {
		this.ctx.restore();
		return this;
	}
}

function hex(c) {
	const n = parseInt(c.slice(1), 16);
	return [(n >> 16) & 255, (n >> 8) & 255, n & 255];
}
export const rgba = (c, a) => {
	const [r, g, b] = hex(c);
	return `rgba(${r},${g},${b},${a})`;
};
export function mixHex(a, b, t) {
	const A = hex(a);
	const B = hex(b);
	return '#' + A.map((v, i) => Math.round(v + (B[i] - v) * t).toString(16).padStart(2, '0')).join('');
}
