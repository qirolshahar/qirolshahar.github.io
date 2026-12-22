// Puts the result of a finite-element crash run (OpenCourant/OpenRadioss, tools/crash_fe/) onto the
// visible 350Z as glTF morph targets, for the crash range. The front of the Body mesh is subdivided so the
// sheet metal has vertices to fold with, split off into its own mesh "BodyCrush" (a child of Body, so the
// rest of the car carries no morph data), and every vertex follows the nearest finite-element nodes
// (inverse-distance weights, strongly local). One morph target per crush depth; the target's name is
// "fe_<depth in mm>" so the range can blend the two keys around the measured crush.
// [EDGE=0.026] node fe_morph_350z.mjs in.glb field.bin out.glb
import {NodeIO} from '@gltf-transform/core';
import {ALL_EXTENSIONS} from '@gltf-transform/extensions';
import fs from 'fs';
const [src, fieldPath, out] = process.argv.slice(2);
const EDGE = +(process.env.EDGE || 0.02);   // subdivide front triangles until no edge is longer than this
const X0 = 0.72;                            // subdivision zone starts here (body x, metres)
const XS = 0.74;                            // triangles reaching ahead of this go to BodyCrush
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS);
const doc = await io.read(src);
const R = doc.getRoot();
const bodyNode = R.listNodes().find(n => n.getName() === 'Body');
const mesh = bodyNode.getMesh();
const T = bodyNode.getTranslation();

// ---------- the finite-element field ----------
const raw = fs.readFileSync(fieldPath);
const hdr = new Int32Array(raw.buffer, raw.byteOffset, 2);
const K = hdr[0], M = hdr[1];
const flt = new Float32Array(raw.buffer, raw.byteOffset + 8, K + M * 3 + K * M * 3);
const depth = Array.from(flt.subarray(0, K));
const FX = flt.subarray(K, K + M * 3);
const FU = flt.subarray(K + M * 3);
const CELL = 0.03;
const grid = new Map();
const ck = (i, j, k) => (i * 73856093) ^ (j * 19349663) ^ (k * 83492791);
for (let n = 0; n < M; n++) {
  const c = ck(Math.floor(FX[n*3] / CELL), Math.floor(FX[n*3+1] / CELL), Math.floor(FX[n*3+2] / CELL));
  if (!grid.has(c)) grid.set(c, []); grid.get(c).push(n);
}
const KN = 5;
function nearest(x, y, z) {
  const i0 = Math.floor(x / CELL), j0 = Math.floor(y / CELL), k0 = Math.floor(z / CELL);
  for (let r = 1; r < 12; r++) {
    const best = [];
    for (let i = i0 - r; i <= i0 + r; i++) for (let j = j0 - r; j <= j0 + r; j++) for (let k = k0 - r; k <= k0 + r; k++) {
      const L = grid.get(ck(i, j, k)); if (!L) continue;
      for (const n of L) best.push([Math.hypot(FX[n*3] - x, FX[n*3+1] - y, FX[n*3+2] - z), n]);
    }
    // only trust the k nearest if none outside the searched cube could be closer
    if (best.length >= KN) { best.sort((a, b) => a[0] - b[0]); if (best[KN - 1][0] <= r * CELL) return best.slice(0, KN); }
  }
  return null;
}
console.log('field keys', K, 'nodes', M, 'depths', depth.map(d => d.toFixed(3)).join(' '));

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
  for (let pass = 0; pass < 14; pass++) {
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


// ---------- split the front off into BodyCrush ----------
const crushMesh = doc.createMesh('BodyCrush');
let t0 = 0, t1 = 0;
for (const prim of mesh.listPrimitives()) {
  const [b, a] = subdivide(prim); t0 += b; t1 += a;
  const P = prim.getAttribute('POSITION').getArray();
  const idx = prim.getIndices().getArray();
  const front = [], rest = [];
  for (let t = 0; t < idx.length; t += 3) {
    const x = Math.max(P[idx[t]*3], P[idx[t+1]*3], P[idx[t+2]*3]) + T[0];
    (x > XS ? front : rest).push(idx[t], idx[t+1], idx[t+2]);
  }
  if (!front.length) continue;
  const remap = new Map(); const used = [];
  for (const v of front) if (!remap.has(v)) { remap.set(v, used.length); used.push(v); }
  const np = doc.createPrimitive().setMaterial(prim.getMaterial()).setMode(prim.getMode());
  for (const s of prim.listSemantics()) {
    const a = prim.getAttribute(s), z = a.getElementSize(), A = a.getArray();
    const B = new A.constructor(used.length * z);
    used.forEach((v, i) => { for (let c = 0; c < z; c++) B[i*z+c] = A[v*z+c]; });
    np.setAttribute(s, doc.createAccessor().setType(a.getType()).setArray(B).setNormalized(a.getNormalized()).setBuffer(R.listBuffers()[0]));
  }
  const I = used.length > 65535 ? Uint32Array : Uint16Array;
  np.setIndices(doc.createAccessor().setType('SCALAR').setArray(new I(front.map(v => remap.get(v)))).setBuffer(R.listBuffers()[0]));
  crushMesh.addPrimitive(np);
  if (rest.length) prim.getIndices().setArray(new (rest.length > 65535 * 3 || P.length / 3 > 65535 ? Uint32Array : Uint16Array)(rest));
  else { mesh.removePrimitive(prim); prim.dispose(); }
}

// ---------- morph targets from the field ----------
let moved = 0, verts = 0;
for (const prim of crushMesh.listPrimitives()) {
  const P = prim.getAttribute('POSITION').getArray();
  const n = P.length / 3; verts += n;
  const idx = prim.getIndices().getArray();
  const W = [];
  for (let i = 0; i < n; i++) {
    const nb = nearest(P[i*3] + T[0], P[i*3+1] + T[1], P[i*3+2] + T[2]);
    if (!nb) { W.push(null); continue; }
    let s = 0; const w = nb.map(([d, m]) => { const q = 1 / Math.pow(d + 0.004, 4); s += q; return [q, m]; });
    W.push(w.map(([q, m]) => [q / s, m]));
  }
  const acc = (Q, outv) => { for (let t = 0; t < idx.length; t += 3) { const a = idx[t], b = idx[t+1], c = idx[t+2];
    const e1 = [0,1,2].map(k => Q(b, k) - Q(a, k)), e2 = [0,1,2].map(k => Q(c, k) - Q(a, k));
    const cr = [e1[1]*e2[2]-e1[2]*e2[1], e1[2]*e2[0]-e1[0]*e2[2], e1[0]*e2[1]-e1[1]*e2[0]];
    for (const v of [a, b, c]) for (let k = 0; k < 3; k++) outv[v*3+k] += cr[k]; } };
  const nr = new Float32Array(n * 3); acc((v, k) => P[v*3+k], nr);
  for (let key = 0; key < K; key++) {
    const D = new Float32Array(n * 3);
    for (let i = 0; i < n; i++) {
      const w = W[i]; if (!w) continue;
      for (const [q, m] of w) for (let c = 0; c < 3; c++) D[i*3+c] += q * FU[(key * M + m) * 3 + c];
    }
    const nd = new Float32Array(n * 3); acc((v, k) => P[v*3+k] + D[v*3+k], nd);
    const DN = new Float32Array(n * 3);
    for (let i = 0; i < n; i++) {
      if (D[i*3] === 0 && D[i*3+1] === 0 && D[i*3+2] === 0) continue;
      if (key === K - 1) moved++;
      const l0 = Math.hypot(nr[i*3], nr[i*3+1], nr[i*3+2]) || 1, l1 = Math.hypot(nd[i*3], nd[i*3+1], nd[i*3+2]) || 1;
      for (let k = 0; k < 3; k++) DN[i*3+k] = nd[i*3+k] / l1 - nr[i*3+k] / l0;
    }
    const buf = R.listBuffers()[0];
    prim.addTarget(doc.createPrimitiveTarget('fe_' + Math.round(depth[key] * 1000))
      .setAttribute('POSITION', doc.createAccessor().setType('VEC3').setArray(D).setBuffer(buf))
      .setAttribute('NORMAL', doc.createAccessor().setType('VEC3').setArray(DN).setBuffer(buf)));
  }
}
crushMesh.setWeights(new Array(K).fill(0));
crushMesh.setExtras({targetNames: depth.map(d => 'fe_' + Math.round(d * 1000))});
const crushNode = doc.createNode('BodyCrush').setMesh(crushMesh);
bodyNode.addChild(crushNode);
console.log('body tris', t0, '->', t1, 'crush verts', verts, 'moved', moved);
await io.write(out, doc);
