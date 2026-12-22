// Bakes a frontal crush into the 350Z as a glTF morph target ("crush_front"), for the crash range.
// The front of the Body mesh is first subdivided so sheet metal has vertices to fold with (the published
// model has long thin triangles there), then a reference crush of REF metres is shaped offline:
//  - progressive shortening (the nose goes first, the firewall last), monotonic so nothing turns inside out
//  - accordion folds out of the sheet: a panel shortened to ratio r keeps its length, so it buckles with
//    amplitude ~ (lambda/pi)*sqrt(1-r^2); wavelength and phase vary over the car so the folds are irregular
//  - the bonnet tents upward across the car, the wings bulge outward, the bumper skin wraps back
// Normals of the folded sheet are recomputed so the folds catch the light.
// node crush_morph_350z.mjs in.glb out.glb
import {NodeIO} from '@gltf-transform/core';
import {ALL_EXTENSIONS} from '@gltf-transform/extensions';
const [src, out] = process.argv.slice(2);
const REF = 0.75;          // metres of crush at weight 1
const ZONE = 1.25;         // length of the front that shortens (nose back to just ahead of the windscreen)
const EDGE = 0.028;        // subdivide front triangles until no edge is longer than this
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS);
const doc = await io.read(src);
const R = doc.getRoot();
const bodyNode = R.listNodes().find(n => n.getName() === 'Body');
const mesh = bodyNode.getMesh();
const T = bodyNode.getTranslation();
let nose = -1e9;
for (const p of mesh.listPrimitives()) { const a = p.getAttribute('POSITION'); const v = [0,0,0];
  for (let i = 0; i < a.getCount(); i++) { a.getElement(i, v); nose = Math.max(nose, v[0] + T[0]); } }
const X0 = nose - ZONE;
console.log('nose', nose.toFixed(3), 'zone starts', X0.toFixed(3));

// ---------- subdivision of the crush zone (shared edge midpoints, all attributes interpolated) ----------
function subdivide(prim) {
  const sem = prim.listSemantics();
  const arr = {}, size = {};
  for (const s of sem) { const a = prim.getAttribute(s); arr[s] = Array.from(a.getArray()); size[s] = a.getElementSize(); }
  const P = arr.POSITION;
  let idx = Array.from(prim.getIndices().getArray());
  const before = idx.length / 3;
  const mid = new Map();
  const key = (a, b) => a < b ? a + ',' + b : b + ',' + a;
  for (let pass = 0; pass < 8; pass++) {
    const next = []; let split = 0;
    const vx = i => P[i*3] + T[0];
    const len = (a, b) => Math.hypot(P[a*3]-P[b*3], P[a*3+1]-P[b*3+1], P[a*3+2]-P[b*3+2]);
    const midpoint = (a, b) => {
      const k = key(a, b);
      if (mid.has(k)) return mid.get(k);
      const n = P.length / 3;
      for (const s of sem) { const z = size[s]; for (let c = 0; c < z; c++) arr[s].push((arr[s][a*z+c] + arr[s][b*z+c]) / 2); }
      mid.set(k, n); return n;
    };
    for (let t = 0; t < idx.length; t += 3) {
      const [a, b, c] = [idx[t], idx[t+1], idx[t+2]];
      const inZone = Math.max(vx(a), vx(b), vx(c)) > X0 - 0.05;
      const lab = len(a, b), lbc = len(b, c), lca = len(c, a);
      const m = Math.max(lab, lbc, lca);
      if (!inZone || m <= EDGE) { next.push(a, b, c); continue; }
      split++;
      // split only the longest edge: keeps slivers from multiplying
      if (m === lab) { const d = midpoint(a, b); next.push(a, d, c, d, b, c); }
      else if (m === lbc) { const d = midpoint(b, c); next.push(a, b, d, a, d, c); }
      else { const d = midpoint(c, a); next.push(a, b, d, d, b, c); }
    }
    idx = next;
    if (!split) break;
  }
  // conforming passes: a neighbour that was split on a shared edge left a midpoint there; split this one too
  for (let pass = 0; pass < 30; pass++) {
    const next = []; let split = 0;
    for (let t = 0; t < idx.length; t += 3) {
      const [a, b, c] = [idx[t], idx[t+1], idx[t+2]];
      if (mid.has(key(a, b))) { const d = mid.get(key(a, b)); next.push(a, d, c, d, b, c); split++; }
      else if (mid.has(key(b, c))) { const d = mid.get(key(b, c)); next.push(a, b, d, a, d, c); split++; }
      else if (mid.has(key(c, a))) { const d = mid.get(key(c, a)); next.push(a, b, d, d, b, c); split++; }
      else next.push(a, b, c);
    }
    idx = next;
    if (!split) break;
  }
  for (const s of sem) { const a = prim.getAttribute(s); const A = a.getArray().constructor; a.setArray(new A(arr[s])); }
  const I = idx.length > 65535 * 3 || P.length / 3 > 65535 ? Uint32Array : Uint16Array;
  prim.getIndices().setArray(new I(idx));
  return [before, idx.length / 3];
}

// ---------- the crush field ----------
const hash = (x, y, z) => { const s = Math.sin(x * 12.9898 + y * 78.233 + z * 37.719) * 43758.5453; return s - Math.floor(s); };
const smooth = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); };
function crush(px, py, pz, nx, ny, nz) {
  const x = px + T[0], y = py + T[1], z = pz + T[2];
  if (x <= X0) return [0, 0, 0];
  const u = (x - X0) / ZONE;                       // 0 at the firewall end of the zone, 1 at the nose
  // shortening: h(u)=u^1.3, so dx'/dx = 1 - REF*1.6*u^0.6/ZONE stays positive (ratio r)
  const pw = 1.3, h = Math.pow(u, pw), r = Math.max(0.08, 1 - REF * pw * Math.pow(u, pw - 1) / ZONE);
  const squeeze = 1 - r;
  let dx = -REF * h;
  // rails push the middle back a little further than the corners, lower structure more than the bonnet line
  dx *= 1 + 0.10 * (1 - smooth(0.2, 0.8, Math.abs(z))) - 0.08 * smooth(0.6, 1.0, y);
  // accordion folds out of the sheet
  const lam = 0.17 + 0.05 * Math.sin(3.1 * z + 1.7 * y) + 0.04 * Math.sin(7.3 * y + 2.0 * z);
  const phase = 2.2 * Math.sin(2.7 * z + 1.9 * y) + 1.3 * Math.sin(5.3 * y - 3.7 * z) + 6.28 * hash(Math.round(z * 4), Math.round(y * 4), 1);
  const amp = Math.min(0.085, (lam / Math.PI) * Math.sqrt(Math.max(0, 1 - r * r)) * 0.75) * (0.6 + 0.8 * hash(Math.round(x * 6), Math.round(z * 3), Math.round(y * 3)));
  // a buckle is a sharp crease with a broad return, not a sine: fold the wave toward a sawtooth
  const w = Math.sin(6.2832 * (x - X0) / lam + phase);
  const f = Math.sign(w) * Math.pow(Math.abs(w), 0.45) - 0.25 * Math.sin(2 * (6.2832 * (x - X0) / lam + phase));
  let ox = nx * amp * f, oy = ny * amp * f, oz = nz * amp * f;
  // the bonnet tents into a ridge across the car about 40% back from the nose, and its leading edge kinks down
  const top = smooth(0.62, 0.80, y) * (1 - smooth(0.55, 0.75, Math.abs(z)));
  const ridge = Math.exp(-Math.pow((u - 0.58 - 0.08 * z * z) / 0.14, 2));
  const lip = smooth(0.85, 1.0, u);
  const tent = top * REF * (0.30 * ridge - 0.10 * lip) * (1 + 0.15 * Math.sin(4.0 * z));
  // wings and bumper corners bulge outward as they shorten
  const side = smooth(0.45, 0.85, Math.abs(z)) * Math.sign(z);
  const bulge = side * REF * 0.09 * Math.sin(Math.PI * Math.min(1, u * 1.3)) * (1 - top);
  // a slight sag of the nose and twist so left and right do not mirror each other
  const sag = -REF * 0.05 * h * (1 - top);
  const twist = REF * 0.04 * h * z;
  return [dx + ox, oy + tent + sag + twist, oz + bulge];
}

let t0 = 0, t1 = 0;
for (const prim of mesh.listPrimitives()) {
  const [b, a] = subdivide(prim); t0 += b; t1 += a;
  const pos = prim.getAttribute('POSITION'), nor = prim.getAttribute('NORMAL');
  const n = pos.getCount(); const P = pos.getArray(); const N = nor ? nor.getArray() : null;
  const D = new Float32Array(n * 3);
  for (let i = 0; i < n; i++) {
    const d = crush(P[i*3], P[i*3+1], P[i*3+2], N ? N[i*3] : 0, N ? N[i*3+1] : 1, N ? N[i*3+2] : 0);
    D[i*3] = d[0]; D[i*3+1] = d[1]; D[i*3+2] = d[2];
  }
  // normal deltas: area-weighted normals of the folded sheet minus those of the rest sheet, per vertex
  const idx = prim.getIndices().getArray();
  const nr = new Float32Array(n * 3), nd = new Float32Array(n * 3);
  const acc = (Q, out) => { for (let t = 0; t < idx.length; t += 3) { const [a, b, c] = [idx[t], idx[t+1], idx[t+2]];
    const e1 = [0,1,2].map(k => Q(b, k) - Q(a, k)), e2 = [0,1,2].map(k => Q(c, k) - Q(a, k));
    const cr = [e1[1]*e2[2]-e1[2]*e2[1], e1[2]*e2[0]-e1[0]*e2[2], e1[0]*e2[1]-e1[1]*e2[0]];
    for (const v of [a, b, c]) for (let k = 0; k < 3; k++) out[v*3+k] += cr[k]; } };
  acc((v, k) => P[v*3+k], nr);
  acc((v, k) => P[v*3+k] + D[v*3+k], nd);
  const DN = new Float32Array(n * 3);
  for (let i = 0; i < n; i++) {
    if (D[i*3] === 0 && D[i*3+1] === 0 && D[i*3+2] === 0) continue;
    const l0 = Math.hypot(nr[i*3], nr[i*3+1], nr[i*3+2]) || 1, l1 = Math.hypot(nd[i*3], nd[i*3+1], nd[i*3+2]) || 1;
    for (let k = 0; k < 3; k++) DN[i*3+k] = nd[i*3+k] / l1 - nr[i*3+k] / l0;
  }
  const buf = R.listBuffers()[0];
  const target = doc.createPrimitiveTarget('crush_front')
    .setAttribute('POSITION', doc.createAccessor().setType('VEC3').setArray(D).setBuffer(buf))
    .setAttribute('NORMAL', doc.createAccessor().setType('VEC3').setArray(DN).setBuffer(buf));
  prim.addTarget(target);
}
mesh.setWeights([0]);
mesh.setExtras({...mesh.getExtras(), targetNames: ['crush_front']});
console.log('body tris', t0, '->', t1);
await io.write(out, doc);
