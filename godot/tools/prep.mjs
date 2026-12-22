import {shellZ} from './z-shell.mjs';
import {bakeZ} from './z-occlusion.mjs';
import {detailZ} from "./z-detail.mjs";
import {trackMap} from "./track-map.mjs";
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
for(const f of list('assets/vehicles/openx'))if(f.endsWith('.glb')){
  const rel='assets/vehicles/openx/'+f;
  const source=f==='nissan_350z_2003.glb'?path.join(R,'hd',rel):path.join(R,rel);
  jobs.push([source,path.join(OUT,'vehicles',f)]);
}
for(const f of list('assets/people'))if(f.endsWith('.glb'))add('assets/people/'+f,'people/'+f);
/* pedestrians: standard-resolution crowd for Compatibility, HD for Forward+ */
for(const f of list('assets/people'))if(f.endsWith('.glb'))jobs.push([path.join(R,'assets/people',f),path.join(OUT,'people_sd',f)]);
for(const f of list('assets/weapons'))if(f.endsWith('.glb'))jobs.push([path.join(R,'assets/weapons',f),path.join(OUT,'weapons',f)]);
for(const f of list('assets/props'))if(f.endsWith('.glb'))jobs.push([path.join(R,'assets/props',f),path.join(OUT,'props',f)]);
// The prop GLBs reference external CC0 Poly Haven texture triplets by relative URI.
for(const f of list('assets/props/textures'))if(f.endsWith('.jpg'))add('assets/props/textures/'+f);
for(const f of ['linden.glb','poplar.glb','linden_bark.jpg','poplar_bark.jpg','linden_leaf.webp','poplar_leaf.webp','grass_tuft.webp'])if(fs.existsSync(path.join(R,'assets/trees',f)))add('assets/trees/'+f,'trees/'+f);
for(const f of ['asphalt_c.jpg','asphalt_n.jpg','pave_c.jpg','pave_n.jpg','ph_asphalt_c.jpg','ph_asphalt_n.jpg','ph_pave_c.jpg','ph_pave_n.jpg','grass_c.jpg','shops_c.jpg','shops_e.jpg','sky_env.jpg'])add('assets/tex/'+f,'tex/'+f);
/* photographed building facades: colour, night-window emission and normal map per style */
for(const s of ['uz0','f1','f2','uz1','gl0','of5','of6','gl1','rs0','lf0','rs1','gd0','tc0','bk0','lf1'])
  for(const k of ['_c','_e','_n'])if(fs.existsSync(path.join(R,'assets/tex',s+k+'.jpg')))add('assets/tex/'+s+k+'.jpg','tex/'+s+k+'.jpg');
for(const f of list('assets/decals'))if(/\.(webp|png|jpg)$/.test(f))add('assets/decals/'+f,'decals/'+f);
for(const f of list('assets/sfx/fx'))add('assets/sfx/fx/'+f,'sfx/'+f);
add('assets/sfx/step_stone01.mp3','sfx/step_stone01.mp3');
/* voices (ElevenLabs lines: police, people, shop staff, taxi passengers, street talk) and the owner's song for the radio */
for(const f of list('vox'))if(f.endsWith('.mp3'))jobs.push([path.join(R,'vox',f),path.join(OUT,'vox',f)]);
for(const f of list('assets/music'))if(/\.(mp3|ogg)$/.test(f))jobs.push([path.join(R,'assets/music',f),path.join(OUT,'music',f)]);
/* every decal the web game has: taxi, police, ambulance and riot-police liveries, the advert vans */

let n=0,dec=0;
for(const [src,dst] of jobs){
  fs.mkdirSync(path.dirname(dst),{recursive:true});
  const isZ=dst===path.join(OUT,'vehicles','nissan_350z_2003.glb');
  if(!isZ&&fs.existsSync(dst)&&fs.statSync(dst).mtimeMs>=fs.statSync(src).mtimeMs){n++;continue;}
  const buf=fs.readFileSync(src);
  if(isZ||src.endsWith('.glb')&&buf.includes('KHR_draco_mesh_compression')){
    const doc=await io.readBinary(buf);
    for(const e of doc.getRoot().listExtensionsUsed())if(e instanceof KHRDracoMeshCompression)e.dispose();
    if(isZ){detailZ(doc);bakeZ(doc);shellZ(doc);}
    fs.writeFileSync(dst,await io.writeBinary(doc));dec++;
  }else fs.copyFileSync(src,dst);
  n++;
}
/* textures used on 3D surfaces: GPU-compressed with mipmaps (Godot cannot tell for textures loaded from code,
   and without this they import uncompressed and without mipmaps: more VRAM and shimmering in the distance) */
trackMap(path.join(OUT,'tex'));
for(const d of ['tex','decals','props/textures','trees']){const dir=path.join(OUT,d);if(!fs.existsSync(dir))continue;
  for(const f of fs.readdirSync(dir)){if(!/\.(jpg|png|webp)$/.test(f))continue;const imp=path.join(dir,f+'.import');
    const want='compress/mode=2\nmipmaps/generate=true\ncompress/normal_map='+(/(_n|_nor_gl_1k)\.jpg$/.test(f)?1:0)+'\n';
    if(fs.existsSync(imp)&&fs.readFileSync(imp,'utf8').includes('compress/mode=2'))continue;
    fs.writeFileSync(imp,'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\n'+want);}}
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
