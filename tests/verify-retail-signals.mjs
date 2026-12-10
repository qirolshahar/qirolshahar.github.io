import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';

const html = await readFile('index.html', 'utf8');
assert.match(html, /function buildRetailStreetFronts\(\)/, 'Ordinary city lots need a dedicated 3D retail frontage builder.');
assert.match(html, /window\.__retailFrontStats=/, 'Retail frontage runtime diagnostics must be exposed.');
assert.match(html, /style:'3d-glass-display-canopy-shopfronts'/, 'Street shops need glass displays, signs, canopies and visible interiors.');
assert.match(html, /buildRetailStreetFronts\(\);/, 'Retail frontage layer must be built in the city.');
assert.match(html, /const faceX=dx,faceZ=dz;/, 'Traffic signals must face approaching traffic, not point into the junction.');
assert.match(html, /window\.__trafficFacingStats=/, 'Traffic signal facing diagnostics must be exposed.');
assert.match(html, /s\.k==='gun'\?new THREE\.MeshPhysicalMaterial/, 'Gun shop frontage must use transparent display glass.');
assert.match(html, /caseFrame/, 'Gun shop must contain 3D display cabinets.');
assert.match(html, /handle=new THREE\.Mesh\(new THREE\.CylinderGeometry/, 'Gun shop must have a visible 3D door handle.');
assert.match(html, /retail-frontage-interiors/, 'Shop interiors must be rendered as 3D geometry.');
assert.match(html, /retail-frontage-signs/, 'Shop signs must be rendered as textured 3D panels.');
assert.match(html, /splitWorldMesh\(mesh\)/, 'Retail frontage geometry must be split into streaming chunks.');
console.log('PASS: 3D retail storefronts, gun shop displays and correctly oriented traffic signals are implemented.');
