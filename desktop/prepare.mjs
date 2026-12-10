// Copies the game into desktop/game and downloads every CDN file the game loads into desktop/vendor/<host>/<path>.
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '..');
const game = path.join(here, 'game'), vendor = path.join(here, 'vendor');
fs.rmSync(game, { recursive: true, force: true });
fs.mkdirSync(game, { recursive: true });
for (const f of ['index.html', 'manifest.json']) fs.copyFileSync(path.join(root, f), path.join(game, f));
for (const d of ['assets', 'vox', 'hd']) if (fs.existsSync(path.join(root, d))) fs.cpSync(path.join(root, d), path.join(game, d), { recursive: true });

const html = fs.readFileSync(path.join(root, 'index.html'), 'utf8');
const J = 'https://cdn.jsdelivr.net/npm/three@0.128.0/examples/js/';
const urls = new Set((html.match(/https:\/\/(cdn\.jsdelivr\.net|cdnjs\.cloudflare\.com|unpkg\.com)\/[^'"`\s)]+\.js/g) || []));
for (const f of ['shaders/CopyShader.js', 'shaders/LuminosityHighPassShader.js', 'postprocessing/EffectComposer.js', 'postprocessing/RenderPass.js', 'postprocessing/ShaderPass.js', 'postprocessing/UnrealBloomPass.js',
  'libs/draco/gltf/draco_decoder.js', 'libs/draco/gltf/draco_decoder.wasm', 'libs/draco/gltf/draco_wasm_wrapper.js']) urls.add(J + f);
const CHROME = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36';
async function get(u) { const r = await fetch(u, { headers: { 'user-agent': CHROME } }); if (!r.ok) throw new Error(u + ' ' + r.status); return Buffer.from(await r.arrayBuffer()); }
function dest(u, css) { const x = new URL(u); return path.join(vendor, x.hostname, decodeURIComponent(x.pathname), css ? 'index.css' : ''); }
fs.rmSync(vendor, { recursive: true, force: true });
for (const u of urls) { const b = await get(u); const d = dest(u); fs.mkdirSync(path.dirname(d), { recursive: true }); fs.writeFileSync(d, b); console.log('vendor', u, b.length); }
// fonts: the CSS (Chrome flavour, woff2) and every font file it names
const fm = html.match(/https:\/\/fonts\.googleapis\.com\/css2\?[^"']+/);
if (fm) {
  const cssUrl = fm[0].replace(/&amp;/g, '&');
  const css = (await get(cssUrl)).toString();
  // the request keeps its query string in the page, so the CSS is stored under the path and matched by path only
  const d = dest(cssUrl, true); fs.mkdirSync(path.dirname(d), { recursive: true }); fs.writeFileSync(d, css);
  for (const f of new Set(css.match(/https:\/\/fonts\.gstatic\.com\/[^)'"]+/g) || [])) { const b = await get(f); const fd = dest(f); fs.mkdirSync(path.dirname(fd), { recursive: true }); fs.writeFileSync(fd, b); }
  console.log('fonts ok');
}
console.log('game copied to', game);
