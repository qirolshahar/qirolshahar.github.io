import {trackMap} from "./track-map.mjs";
/* Copies the web game's assets into godot/assets so Godot can import them.
   Godot cannot read Draco-compressed meshes, so those GLBs are decoded here; everything else is copied as-is.
   The desktop build uses the HD pack wherever one exists. Run: node tools/prep.mjs (from godot/). */
import fs from 'node:fs';import {gunzipSync} from 'node:zlib';import path from 'node:path';import {fileURLToPath} from 'node:url';
import {NodeIO,Format} from '@gltf-transform/core';import {ALL_EXTENSIONS,KHRDracoMeshCompression} from '@gltf-transform/extensions';
import draco3d from 'draco3dgltf';
const G=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..'),R=path.resolve(G,'..'),OUT=path.join(G,'assets');
const io=new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({'draco3d.decoder':await draco3d.createDecoderModule()});
const best=rel=>fs.existsSync(path.join(R,'hd',rel))?path.join(R,'hd',rel):path.join(R,rel);
const jobs=[],f_=p=>path.basename(p);
const add=(rel,dst)=>jobs.push([best(rel),path.join(OUT,dst||rel.replace(/^assets\//,''))]);
const list=d=>fs.readdirSync(path.join(R,d)).filter(f=>!f.startsWith('.'));
for(const f of list('assets/models/modern-city'))if(f.endsWith('.glb'))add('assets/models/modern-city/'+f,'buildings/'+f);
for(const f of list('assets/vehicles/openx'))if(f.endsWith('.glb')){
  const native=path.join(G,'models','vehicles',f);
  jobs.push([fs.existsSync(native)?native:path.join(R,'assets/vehicles/openx',f),path.join(OUT,'vehicles',f)]);
}
// Desktop-only Tracker, not part of the browser game's asset fleet. Preserve its original normals and geometry.
fs.mkdirSync(path.join(OUT,'vehicles'),{recursive:true});
// Losslessly packed for transport; concatenate and decompress the tested GLB.
const trackerParts=path.join(G,'models','vehicles','tracker_redline_parts');
const trackerGzip=Buffer.concat(fs.readdirSync(trackerParts).filter(f=>/^part-\d{2}$/.test(f)).sort().map(f=>fs.readFileSync(path.join(trackerParts,f))));
fs.writeFileSync(path.join(OUT,'vehicles','chevrolet_tracker_redline.glb'),gunzipSync(trackerGzip));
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

/* A tyre modelled as two side walls only (the Malibu's) gets the running surface between them: a wheel that has come
   off in a crash is seen from every side. */
function treads(doc){
  const buffer=doc.getRoot().listBuffers()[0];let added=0;
  const attr=(data,type)=>doc.createAccessor().setArray(data).setType(type).setBuffer(buffer);
  for(const node of doc.getRoot().listNodes()){
    if(!node.getName().startsWith('W_')||!node.getMesh())continue;
    for(const prim of node.getMesh().listPrimitives()){
      const pos=prim.getAttribute('POSITION'),ix=prim.getIndices();
      if(prim.getMaterial()?.getName()!=='Tire'||!pos||!ix)continue;
      const at=[];let R=0;
      for(let i=0;i<pos.getCount();i++){const v=pos.getElement(i,[]);at.push(v);R=Math.max(R,Math.hypot(v[0],v[1]));}
      let left=-9,right=9,area=0;
      for(const v of at)if(Math.hypot(v[0],v[1])>.985*R){if(v[2]<0)left=Math.max(left,v[2]);else right=Math.min(right,v[2]);}
      for(let t=0;t<ix.getCount();t+=3){
        const [a,b,c]=[0,1,2].map(k=>at[ix.getScalar(t+k)]),u=b.map((x,k)=>x-a[k]),w=c.map((x,k)=>x-a[k]);
        const m=[0,1].map(k=>(a[k]+b[k]+c[k])/3),r=Math.hypot(...m),s=[u[1]*w[2]-u[2]*w[1],u[2]*w[0]-u[0]*w[2],u[0]*w[1]-u[1]*w[0]];
        const out=Math.abs(s[0]*m[0]+s[1]*m[1])/r/2;
        if(r>.93*R&&out>.3*Math.hypot(...s))area+=out;
      }
      if(right-left<.06||right-left>.6||area>.3*2*Math.PI*R*(right-left))continue;
      const half=(right-left)/2,mid=(right+left)/2,S=56,rows=[[-1,0],[-.86,.0022]],P=[],N=[],I=[];
      for(const z of [-.52,-.17,.17,.52])rows.push([z-.055,.0032],[z-.035,-.0033],[z+.035,-.0033],[z+.055,.0032]);
      rows.push([.86,.0022],[1,0]);
      for(let k=0;k+1<rows.length;k++){
        const [z0,h0]=rows[k],[z1,h1]=rows[k+1],dz=(z1-z0)*half,dh=h1-h0,l=Math.hypot(dz,dh),s=P.length/3;
        for(let q=0;q<=S;q++){const c=Math.cos(2*Math.PI*q/S),e=Math.sin(2*Math.PI*q/S);
          for(const [z,h] of [[z0,h0],[z1,h1]]){P.push(c*(R+h),e*(R+h),mid+z*half);N.push(c*dz/l,e*dz/l,-dh/l);}}
        for(let q=0;q<S;q++){const i=s+2*q;I.push(i,i+2,i+1,i+1,i+2,i+3);}
      }
      const band=doc.createPrimitive().setMaterial(prim.getMaterial()).setIndices(attr(new Uint16Array(I),'SCALAR'))
        .setAttribute('POSITION',attr(new Float32Array(P),'VEC3')).setAttribute('NORMAL',attr(new Float32Array(N),'VEC3'));
      node.getMesh().addPrimitive(band);added++;
      break;
    }
  }
  return added;
}

/* The pictures of a car go into files of their own beside it. Inside the GLB they would sit in video memory as they are,
   four bytes a point; as files Godot packs them for the graphics chip (a quarter to an eighth of that) with mipmaps.
   Small swatches of even colours (tools/fleet/pack.mjs) stay exact. */
async function outside(doc,dst){
  const root=doc.getRoot(),base=path.basename(dst,'.glb'),dir=path.dirname(dst),bumps=new Set(root.listMaterials().map(m=>m.getNormalTexture()).filter(Boolean));
  for(const f of fs.readdirSync(dir))if(f.startsWith(base+'_')&&/^_[^.]*\.(jpg|png|webp)(\.import)?$/.test(f.slice(base.length)))fs.rmSync(path.join(dir,f));      // of an earlier run
  root.listTextures().forEach((t,i)=>{
    const ext={'image/png':'png','image/jpeg':'jpg','image/webp':'webp'}[t.getMimeType()],file=`${base}_${String(i).padStart(2,'0')}.${ext}`,even=/_swatch_[cm]$/.test(t.getName());t.setURI(file);
    fs.writeFileSync(path.join(dir,file),t.getImage());
    fs.writeFileSync(path.join(dir,file+'.import'),'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\n'+(even?'compress/mode=0\nmipmaps/generate=false\ndetect_3d/compress_to=0\n':'compress/mode=2\nmipmaps/generate=true\ncompress/normal_map='+(bumps.has(t)?1:2)+'\n'));
  });
  const {json,resources}=await io.writeJSON(doc,{format:Format.GLTF}),bin=json.buffers?.length?Buffer.from(resources[json.buffers[0].uri]):Buffer.alloc(0);
  for(const b of json.buffers||[])delete b.uri;
  for(const t of json.textures||[]){const w=t.extensions?.EXT_texture_webp;if(w){t.source=w.source;delete t.extensions;}}
  for(const k of ['extensionsUsed','extensionsRequired'])if(json[k]){json[k]=json[k].filter(e=>e!=='EXT_texture_webp');if(!json[k].length)delete json[k];}
  const pad=(b,c)=>Buffer.concat([b,Buffer.alloc((4-b.length%4)%4,c)]),j=pad(Buffer.from(JSON.stringify(json)),32),d=pad(bin,0),h=Buffer.alloc(20);
  h.write('glTF',0);h.writeUInt32LE(2,4);h.writeUInt32LE(28+j.length+d.length,8);h.writeUInt32LE(j.length,12);h.write('JSON',16);const k=Buffer.alloc(8);k.writeUInt32LE(d.length,0);k.write('BIN\0',4);
  return Buffer.concat([h,j,k,d]);
}

let n=0,dec=0;
for(const [src,dst] of jobs){
  fs.mkdirSync(path.dirname(dst),{recursive:true});
  if(fs.existsSync(dst)&&fs.statSync(dst).mtimeMs>=fs.statSync(src).mtimeMs){n++;continue;}
  const buf=fs.readFileSync(src);
  if(src.endsWith('.glb')&&(buf.includes('KHR_draco_mesh_compression')||src.includes(path.join('models','vehicles')))){
    const doc=await io.readBinary(buf);
    for(const e of doc.getRoot().listExtensionsUsed())if(e instanceof KHRDracoMeshCompression)e.dispose();
    const car=path.basename(path.dirname(dst))==='vehicles';
    if(car){const t=treads(doc);if(t)console.log(`${f_(dst)}: ${t} tyres given a tread`);}
    fs.writeFileSync(dst,car&&doc.getRoot().listTextures().length?await outside(doc,dst):await io.writeBinary(doc));dec++;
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
