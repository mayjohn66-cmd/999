// 미리보기 앱을 한 파일짜리 HTML로 묶는다(서버 없이 더블클릭으로 열린다).
//   node bundle.mjs              → 이 폴더의 npc_baker_preview.html
//   node bundle.mjs ../npc_base  → 그 폴더의 npc_base_preview.html
// src/를 고친 뒤에 다시 돌린다. esbuild는 npx가 받아 온다.
import { execSync } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { basename, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const home = fileURLToPath(new URL('.', import.meta.url));
const root = resolve(process.argv[2] || home);
const page = `${basename(root)}_preview.html`;
const tmp = mkdtempSync(join(tmpdir(), 'npc-'));
const out = join(tmp, 'app.js');
const bin = process.env.ESBUILD || 'npx -y esbuild@0.25';
try {
	execSync(`${bin} src/main.js --bundle --minify --format=iife --target=es2022 --charset=utf8 --alias:three="${home}vendor/three.module.js" --alias:three/addons="${home}vendor/addons" --outfile="${out}" --log-level=warning`, { cwd: root, stdio: 'inherit' });
	const js = readFileSync(out, 'utf8').replaceAll('</script', '<\\/script');
	const html = readFileSync(join(root, 'index.html'), 'utf8')
		.replace(/<link rel="stylesheet" href="([^"]*)">/, (_, css) => `<style>\n${readFileSync(join(root, css), 'utf8')}</style>`)
		.replace(/<script type="importmap">[\s\S]*?<\/script>\n/, '')
		.replace(/<script type="module"[^>]*><\/script>/, () => `<script>\n${js}</script>`);
	writeFileSync(join(root, page), html);
	console.log(`${page} ${(html.length / 1024).toFixed(0)} KB`);
} finally {
	rmSync(tmp, { recursive: true, force: true });
}
