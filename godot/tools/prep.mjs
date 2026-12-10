/* Copies the web game's assets into godot/assets so Godot can import them.
   Godot cannot read Draco-compressed meshes, so those GLBs are decoded here; everything else is copied as-is.
   The desktop build uses the HD pack wherever one exists. Run: node tools/prep.mjs (from godot/). */
import fs from 'node:fs';import path from 'node:path';import {fileURLToPath} from 'node:url';
import {NodeIO} from '@gltf-transform/core';import {ALL_EXTENSIONS,KHRDracoMeshCompression} from '@gltf-transform/extensions';
import draco3d from 'draco3dgltf';
const G=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..'),R=path.resolve(G,'..'),OUT=path.join(G,'assets');
const io=new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({'draco3d.decoder':await draco3d.createDecoderModule()});
const best=rel=>fs.existsSync(path.join(R,'hd',rel))?path.join(R,'hd',rel):path.join(R,rel);
const jobs=[];
const add=(rel,dst)=>jobs.push([best(rel),path.join(OUT,dst||rel.replace(/^assets\//,''))]);
const list=d=>fs.readdirSync(path.join(R,d)).filter(f=>!f.startsWith('.'));
for(const f of list('assets/models/modern-city'))if(f.endsWith('.glb'))add('assets/models/modern-city/'+f,'buildings/'+f);
for(const f of list('assets/vehicles/openx'))if(f.endsWith('.glb'))jobs.push([path.join(R,'assets/vehicles/openx',f),path.join(OUT,'vehicles',f)]);
for(const f of list('assets/people'))if(f.endsWith('.glb'))add('assets/people/'+f,'people/'+f);
/* pedestrians: the standard-resolution people (the HD 2048 px skins are kept for the hero) */
for(const f of list('assets/people'))if(f.endsWith('.glb'))jobs.push([path.join(R,'assets/people',f),path.join(OUT,'people_sd',f)]);
for(const f of list('assets/props'))if(f.endsWith('.glb'))jobs.push([path.join(R,'assets/props',f),path.join(OUT,'props',f)]);
for(const f of ['linden.glb','poplar.glb','linden_bark.jpg','poplar_bark.jpg','linden_leaf.webp','poplar_leaf.webp','grass_tuft.webp'])if(fs.existsSync(path.join(R,'assets/trees',f)))add('assets/trees/'+f,'trees/'+f);
for(const f of ['asphalt_c.jpg','asphalt_n.jpg','pave_c.jpg','pave_n.jpg','grass_c.jpg'])add('assets/tex/'+f,'tex/'+f);
for(const f of list('assets/sfx/fx'))add('assets/sfx/fx/'+f,'sfx/'+f);
let n=0,dec=0;
for(const [src,dst] of jobs){
  fs.mkdirSync(path.dirname(dst),{recursive:true});
  if(fs.existsSync(dst)&&fs.statSync(dst).mtimeMs>=fs.statSync(src).mtimeMs){n++;continue;}
  const buf=fs.readFileSync(src);
  if(src.endsWith('.glb')&&buf.includes('KHR_draco_mesh_compression')){
    const doc=await io.readBinary(buf);
    for(const e of doc.getRoot().listExtensionsUsed())if(e instanceof KHRDracoMeshCompression)e.dispose();
    fs.writeFileSync(dst,await io.writeBinary(doc));dec++;
  }else fs.copyFileSync(src,dst);
  n++;
}
/* motion-capture database: unpacked to plain float32 so GDScript can slice it without a per-value loop.
   Layout: Q (n*bones*4 quaternions), HP (n*3 hip offsets), F (n*27 search features), SPD (n). */
{const m=JSON.parse(fs.readFileSync(path.join(R,'assets/anim/mm_walk.json'))),b=fs.readFileSync(path.join(R,'assets/anim/mm_walk.bin'));
  const n=m.n,nb=m.bones.length,ab=b.buffer.slice(b.byteOffset,b.byteOffset+b.byteLength);let o=0;
  const q16=new Int16Array(ab,o,n*nb*4);o+=n*nb*8;const HP=new Float32Array(ab.slice(o,o+n*12));o+=n*12;
  const f16=new Int16Array(ab.slice(o,o+n*54));o+=n*54;const SPD=new Float32Array(ab.slice(o,o+n*4));
  const Q=Float32Array.from(q16,v=>v/32767),F=Float32Array.from(f16,v=>v/m.fq);
  fs.mkdirSync(path.join(OUT,'anim'),{recursive:true});
  fs.writeFileSync(path.join(OUT,'anim/mm_walk.f32.dat'),Buffer.concat([Q,HP,F,SPD].map(a=>Buffer.from(a.buffer))));
  fs.writeFileSync(path.join(OUT,'anim/mm_walk.meta.dat'),JSON.stringify({n,bones:m.bones,segs:m.segs,tags:m.tags,mu:m.mu,sc:m.sc}));}
console.log(`godot assets: ${n} files (${dec} Draco-decoded) -> ${OUT}`);
