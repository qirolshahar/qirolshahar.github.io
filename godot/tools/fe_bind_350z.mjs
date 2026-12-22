// Ties the visible 350Z to the finite-element control surface (tools/crash_fe/ctrl.py): every vertex gets the
// control triangle it lies on (three node numbers and two weights, stored as TEXCOORD_2/3 = CUSTOM0 in Godot).
// The outer panels are subdivided so the sheet metal has vertices to fold with. Nothing else is changed.
// The primitives' names carry their panel group: "fe<group>".
// node fe_bind_350z.mjs in.glb ctrl.bin out.glb
import {NodeIO} from '@gltf-transform/core';
import {ALL_EXTENSIONS} from '@gltf-transform/extensions';
import fs from 'fs';
const [src, ctrlPath, out] = process.argv.slice(2);
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS);
const doc = await io.read(src), R = doc.getRoot(), buf = R.listBuffers()[0];
const raw = fs.readFileSync(ctrlPath), h = new Int32Array(raw.buffer, raw.byteOffset, 2), N = h[0], M = h[1];
const V = new Float32Array(raw.buffer, raw.byteOffset + 8, N * 3), F = new Int32Array(raw.buffer, raw.byteOffset + 8 + N * 12, M * 3), G = new Int32Array(raw.buffer, raw.byteOffset + 8 + N * 12 + M * 12, M);
// groups as in tools/crash_fe/groups.py
const front = new Set([7,8,9,10,13,14,15,16,17,18,19,20]), rear = new Set([60,61,62,63,64,73,136,137,138,139,184,185,204,205,206,207,208,209,210,211,212]);
const WHEEL = {W_0_1: 0, W_0_0: 1, W_1_1: 2, W_1_0: 3};
function groupOf(node, k, mat) {
  if (node === 'D_L') return k === 19 ? 9 : 5; if (node === 'D_R') return k === 19 ? 10 : 6;
  if (node in WHEEL) return 20 + WHEEL[node] * 3 + (mat.startsWith('Scene') ? 0 : /brake|caliper|misc/.test(mat) ? 2 : 1);
  if (front.has(k)) return 1; if (rear.has(k)) return 7; if (k >= 28 && k <= 31) return 2; if (k >= 24 && k <= 27) return 3;
  if (k === 186) return 4; if (k === 145) return 8; if (k >= 21 && k <= 23) return 12; return 0;
}
const allowed = g => g === 0 ? [0, 8] : g === 5 ? [5, 9] : g === 6 ? [6, 10] : g === 9 ? [9, 5] : g === 10 ? [10, 6] : g === 8 ? [8, 0] : g >= 20 && (g - 20) % 3 === 1 ? [g, g + 1] : [g];
// k-d tree of the control nodes per set of groups; candidates are the triangles around the nearest nodes
const nodeTris = Array.from({length: N}, () => []); for (let t = 0; t < M; t++) for (let c = 0; c < 3; c++) nodeTris[F[t*3+c]].push(t);
const trees = new Map();
function tree(gs) {
  const id = gs.join(); if (trees.has(id)) return trees.get(id);
  const own = new Set(); for (let t = 0; t < M; t++) if (gs.includes(G[t])) for (let c = 0; c < 3; c++) own.add(F[t*3+c]);
  const L = Int32Array.from(own), build = (lo, hi, ax) => { if (lo >= hi) return; const m = (lo + hi) >> 1; const part = L.subarray(lo, hi); part.set(Array.from(part).sort((p, q) => V[p*3+ax] - V[q*3+ax])); build(lo, m, (ax + 1) % 3); build(m + 1, hi, (ax + 1) % 3); };
  build(0, L.length, 0); trees.set(id, L); return L;
}
const KN = 5;
function nearNodes(p, L) {
  const best = [];
  const go = (lo, hi, ax) => { if (lo >= hi) return; const m = (lo + hi) >> 1, n = L[m], d = (p[0]-V[n*3])**2 + (p[1]-V[n*3+1])**2 + (p[2]-V[n*3+2])**2;
    if (best.length < KN || d < best[best.length-1][0]) { let i = best.length; while (i > 0 && best[i-1][0] > d) i--; best.splice(i, 0, [d, n]); if (best.length > KN) best.pop(); }
    const q = p[ax] - V[n*3+ax], nx = (ax + 1) % 3; if (q < 0) { go(lo, m, nx); if (best.length < KN || q*q < best[best.length-1][0]) go(m + 1, hi, nx); } else { go(m + 1, hi, nx); if (best.length < KN || q*q < best[best.length-1][0]) go(lo, m, nx); } };
  go(0, L.length, 0); return best;
}
const sub = (a, b) => [a[0]-b[0], a[1]-b[1], a[2]-b[2]], dot = (a, b) => a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
const P3 = i => [V[i*3], V[i*3+1], V[i*3+2]];
function closest(p, t) {   // barycentric weights of the nearest point of triangle t (Ericson)
  const a = P3(F[t*3]), b = P3(F[t*3+1]), c = P3(F[t*3+2]), ab = sub(b, a), ac = sub(c, a), ap = sub(p, a);
  const d1 = dot(ab, ap), d2 = dot(ac, ap); if (d1 <= 0 && d2 <= 0) return [1, 0, 0];
  const bp = sub(p, b), d3 = dot(ab, bp), d4 = dot(ac, bp); if (d3 >= 0 && d4 <= d3) return [0, 1, 0];
  const vc = d1*d4 - d3*d2; if (vc <= 0 && d1 >= 0 && d3 <= 0) { const v = d1/(d1-d3); return [1-v, v, 0]; }
  const cp = sub(p, c), d5 = dot(ab, cp), d6 = dot(ac, cp); if (d6 >= 0 && d5 <= d6) return [0, 0, 1];
  const vb = d5*d2 - d1*d6; if (vb <= 0 && d2 >= 0 && d6 <= 0) { const w = d2/(d2-d6); return [1-w, 0, w]; }
  const va = d3*d6 - d5*d4; if (va <= 0 && d4-d3 >= 0 && d5-d6 >= 0) { const w = (d4-d3)/((d4-d3)+(d5-d6)); return [0, 1-w, w]; }
  const q = 1/(va+vb+vc), v = vb*q, w = vc*q; return [1-v-w, v, w];
}
function bind(p, gs) {
  let best = 1e9, bt = -1, bw = null; const seen = new Set();
  for (const [, n] of nearNodes(p, tree(gs))) for (const t of nodeTris[n]) {
    if (seen.has(t) || !gs.includes(G[t])) continue; seen.add(t);
    const w = closest(p, t), a = P3(F[t*3]), b = P3(F[t*3+1]), c = P3(F[t*3+2]), d = Math.hypot(w[0]*a[0]+w[1]*b[0]+w[2]*c[0]-p[0], w[0]*a[1]+w[1]*b[1]+w[2]*c[1]-p[1], w[0]*a[2]+w[1]*b[2]+w[2]*c[2]-p[2]);
    if (d < best - 1e-7) { best = d; bt = t; bw = w; }
  }
  return [bt, bw, best];
}
function subdivide(prim, T, edge) {
  const sem = prim.listSemantics(), arr = {}, size = {};
  for (const s of sem) { const a = prim.getAttribute(s); arr[s] = Array.from(a.getArray()); size[s] = a.getElementSize(); }
  const P = arr.POSITION; let idx = Array.from(prim.getIndices().getArray()); const mid = new Map(), key = (a, b) => a < b ? a * 16777216 + b : b * 16777216 + a;
  const len = (a, b) => Math.hypot(P[a*3]-P[b*3], P[a*3+1]-P[b*3+1], P[a*3+2]-P[b*3+2]);
  const point = (a, b) => { const k = key(a, b); if (mid.has(k)) return mid.get(k); const n = P.length / 3; for (const s of sem) for (let c = 0; c < size[s]; c++) arr[s].push((arr[s][a*size[s]+c] + arr[s][b*size[s]+c]) / 2); mid.set(k, n); return n; };
  for (let pass = 0; pass < 40; pass++) {
    const next = []; let split = 0;
    for (let t = 0; t < idx.length; t += 3) {
      const [a, b, c] = [idx[t], idx[t+1], idx[t+2]], l = [len(a, b), len(b, c), len(c, a)], m = Math.max(...l);
      const lim = P[a*3] + T[0] > 0.6 ? edge : edge * 1.6;
      let e = -1; if (m > lim) e = l.indexOf(m); else if (mid.has(key(a, b))) e = 0; else if (mid.has(key(b, c))) e = 1; else if (mid.has(key(c, a))) e = 2;
      if (e < 0) { next.push(a, b, c); continue; }
      split++; if (e === 0) { const d = point(a, b); next.push(a, d, c, d, b, c); } else if (e === 1) { const d = point(b, c); next.push(a, b, d, a, d, c); } else { const d = point(c, a); next.push(a, b, d, d, b, c); }
    }
    idx = next; if (!split) break;
  }
  for (const s of sem) { const a = prim.getAttribute(s); a.setArray(new (a.getArray().constructor)(arr[s])); }
  prim.getIndices().setArray(new (P.length / 3 > 65535 ? Uint32Array : Uint16Array)(idx));
}
let verts = 0, tris = 0, far = 0, base = 0; const groups = {};
for (const node of R.listNodes()) {
  const mesh = node.getMesh(); if (!mesh) continue; const T = node.getTranslation();
  mesh.listPrimitives().forEach((prim, i) => {
    const mat = prim.getMaterial()?.getName() || '', g = groupOf(node.getName(), i + 1, mat);
    if (!prim.getIndices()) { const n = prim.getAttribute('POSITION').getCount(); prim.setIndices(doc.createAccessor().setType('SCALAR').setArray(Uint32Array.from({length: n}, (_, k) => k)).setBuffer(buf)); }
    base += prim.getIndices().getCount() / 3;
    const outer = /^Body$|carbonfibre|glass|placticc$|placticc\.001/.test(mat) && g < 20;
    // shared accessors must not be edited twice
    for (const s of prim.listSemantics()) prim.setAttribute(s, prim.getAttribute(s).clone()); prim.setIndices(prim.getIndices().clone());
    if (outer) subdivide(prim, T, 0.026);
    const P = prim.getAttribute('POSITION').getArray(), n = P.length / 3, A = new Float32Array(n * 2), B = new Float32Array(n * 2), gs = allowed(g);
    for (let v = 0; v < n; v++) {
      const [t, w, d] = bind([P[v*3] + T[0], P[v*3+1] + T[1], P[v*3+2] + T[2]], gs); if (d > 0.05) far++;
      A[v*2] = F[t*3]; A[v*2+1] = F[t*3+1]; B[v*2] = F[t*3+2]; B[v*2+1] = Math.round(w[1] * 2047) + Math.round(w[2] * 2047) / 2048;
    }
    let u = 0; for (const s of ['TEXCOORD_0', 'TEXCOORD_1']) if (!prim.getAttribute(s)) prim.setAttribute(s, doc.createAccessor().setType('VEC2').setArray(new Float32Array(n * 2)).setBuffer(buf));
    prim.setAttribute('TEXCOORD_2', doc.createAccessor().setType('VEC2').setArray(A).setBuffer(buf)); prim.setAttribute('TEXCOORD_3', doc.createAccessor().setType('VEC2').setArray(B).setBuffer(buf));
    if (prim.getMaterial()) { const m0 = prim.getMaterial(), nm = m0.getName() + '#fe' + g; let m = R.listMaterials().find(x => x.getName() === nm); if (!m) { m = m0.clone().setName(nm); } prim.setMaterial(m); }
    verts += n; tris += prim.getIndices().getCount() / 3; groups[g] = (groups[g] || 0) + n;
  });
}
// one surface per material and panel group instead of one per part of the original: fewer draw calls
let before = 0, after = 0;
for (const mesh of R.listMeshes()) {
  const sets = new Map();
  for (const p of mesh.listPrimitives()) { const id = p.getMaterial()?.getName() + '|' + p.listSemantics().sort().join(); if (!sets.has(id)) sets.set(id, []); sets.get(id).push(p); before++; }
  for (const [, list] of sets) {
    after++; if (list.length < 2) continue;
    const counts = list.map(p => p.getAttribute('POSITION').getCount()), total = counts.reduce((a, b) => a + b);
    for (const s of list[0].listSemantics()) {
      const first = list[0].getAttribute(s), n = first.getElementSize(), all = new (first.getArray().constructor)(total * n); let at = 0;
      for (const p of list) { const a = p.getAttribute(s); if (a.getElementSize() !== n || a.getArray().constructor !== all.constructor) throw new Error(s + ' differs'); all.set(a.getArray(), at); at += a.getArray().length; }
      first.setArray(all);
    }
    const idx = new Uint32Array(list.reduce((a, p) => a + p.getIndices().getCount(), 0)); let at = 0, shift = 0;
    list.forEach((p, i) => { for (const k of p.getIndices().getArray()) idx[at++] = k + shift; shift += counts[i]; });
    list[0].getIndices().setArray(total > 65535 ? idx : Uint16Array.from(idx)); list.slice(1).forEach(p => { mesh.removePrimitive(p); p.dispose(); });
  }
}
console.log('surfaces', before, '->', after);
for (const m of R.listMaterials()) if (!m.listParents().some(p => p.propertyType === 'Primitive')) m.dispose();
for (const a of R.listAccessors()) if (!a.listParents().some(p => p.propertyType !== 'Root')) a.dispose();
console.log('triangles', base, '->', tris, 'vertices', verts, 'further than 5 cm from the surface', far, groups);
await io.write(out, doc);
