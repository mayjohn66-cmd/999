// 미리보기 앱을 한 파일짜리 HTML로 묶는다(서버 없이 더블클릭으로 열린다).
//   node bundle.mjs            → npc_baker_preview.html
// src/를 고친 뒤에 다시 돌린다. esbuild는 npx가 받아 온다.
import { execSync } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('.', import.meta.url));
const tmp = mkdtempSync(join(tmpdir(), 'npc_baker-'));
const out = join(tmp, 'app.js');
const bin = process.env.ESBUILD || 'npx -y esbuild@0.25';
try {
	execSync(`${bin} src/main.js --bundle --minify --format=iife --target=es2022 --charset=utf8 --alias:three=./vendor/three.module.js --alias:three/addons=./vendor/addons --outfile="${out}" --log-level=warning`, { cwd: root, stdio: 'inherit' });
	const js = readFileSync(out, 'utf8').replaceAll('</script', '<\\/script');
	const css = readFileSync(join(root, 'src/style.css'), 'utf8');
	const html = readFileSync(join(root, 'index.html'), 'utf8')
		.replace(/<link rel="stylesheet"[^>]*>/, () => `<style>\n${css}</style>`)
		.replace(/<script type="importmap">[\s\S]*?<\/script>\n/, '')
		.replace(/<script type="module"[^>]*><\/script>/, () => `<script>\n${js}</script>`);
	writeFileSync(join(root, 'npc_baker_preview.html'), html);
	console.log(`npc_baker_preview.html ${(html.length / 1024).toFixed(0)} KB`);
} finally {
	rmSync(tmp, { recursive: true, force: true });
}
