import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';

const html = await readFile('index.html', 'utf8');
assert.match(html, /function dressSpecialFacade\(g,s\)/, 'Named buildings need dedicated facade detailing.');
assert.match(html, /window\.__specialFacadeStats\.built\+\+/, 'Special facade runtime diagnostics must count completed builds.');
assert.match(html, /function buildCityBusShelters\(\)/, 'The city needs a dedicated 3D bus shelter builder.');
assert.match(html, /style:'glass-and-steel-covered-shelter'/, 'Bus shelters must use the designed glass-and-steel 3D style.');
assert.match(html, /buildCityBusShelters\(\);/, 'Bus shelters must be added to the streamed world.');
assert.match(html, /const moveBlend=/, 'Character locomotion must respond to acceleration and turning with damped balance.');
assert.match(html, /action\.fadeIn\(\.24\)/, 'Character actions need a smooth crossfade.');
assert.match(html, /h\._animRate=damp\(/, 'Animation playback speed must change smoothly instead of snapping.');
for (const detail of ['CylinderGeometry','BoxGeometry','MeshPhysicalMaterial','CanvasTexture','addWorldObjectToChunk']) {
  assert.ok(html.includes(detail), 'Missing 3D city detail component: ' + detail);
}
console.log('PASS: special service facades and streamed glass-and-steel bus shelters are implemented.');
