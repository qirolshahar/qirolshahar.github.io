import {trackMap} from "./track-map.mjs";
/* Copies the web game's assets into godot/assets so Godot can import them.
   Godot cannot read Draco-compressed meshes, so those GLBs are decoded here; everything else is copied as-is.
   The desktop build uses the HD pack wherever one exists. Run: node tools/prep.mjs (from godot/). */
import fs from 'node:fs';import {gunzipSync,deflateSync} from 'node:zlib';import path from 'node:path';import {fileURLToPath} from 'node:url';
import {NodeIO,Format} from '@gltf-transform/core';import {ALL_EXTENSIONS,KHRDracoMeshCompression} from '@gltf-transform/extensions';
import draco3d from 'draco3dgltf';
const G=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..'),R=path.resolve(G,'..'),OUT=path.join(G,'assets');
const io=new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({'draco3d.decoder':await draco3d.createDecoderModule()});
const best=rel=>fs.existsSync(path.join(R,'hd',rel))?path.join(R,'hd',rel):path.join(R,rel);
const jobs=[],f_=p=>path.basename(p);
const add=(rel,dst)=>jobs.push([best(rel),path.join(OUT,dst||rel.replace(/^assets\//,''))]);
const list=d=>fs.readdirSync(path.join(R,d)).filter(f=>!f.startsWith('.'));
// v125: the city is Samarkand, built in Blender (models/samarkand). What only the old city wore stays with the browser game.
const OLD=/^(CoffeeCart_01|hand_truck|metal_trash_can|outdoor_table_chair_set_01|planter_box_02|plastic_crate_0[12]|plastic_monobloc_chair_01|trashbag|water_manhole_cover|wooden_crate_02|wooden_picnic_table)[._]/;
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
// Desktop-only CC0 concrete of the crash range, reconstructed losslessly before import.
for (const [name,dest] of ['concrete_c','concrete_n','concrete_r'].map(n=>[n,'tex/landscape_'+n+'.jpg'])) {
  const dir=path.join(G,'models','landscape',name+'_parts');
  if(!fs.existsSync(dir))throw Error('Missing landscape pack: '+name);
  const packed=Buffer.concat(fs.readdirSync(dir).filter(f=>/^part-\d{2}$/.test(f)).sort().map(f=>fs.readFileSync(path.join(dir,f))));
  const out=path.join(OUT,dest);fs.mkdirSync(path.dirname(out),{recursive:true});const raw=gunzipSync(packed);
  if(!fs.existsSync(out)||!fs.readFileSync(out).equals(raw))fs.writeFileSync(out,raw);
}

// v154: GitHub takes no file of 2 GB or more, so nothing goes along that the game never opens: three people in uniform nobody
// calls (rb_s1, rb_s2, rb_g1), the old city's paving, fronts and posters, the first walk. They stay with the browser game.
const people=list('assets/people').filter(f=>f.endsWith('.glb')&&!/^rb_(s[12]|g1)\./.test(f));
for(const f of people)add('assets/people/'+f,'people/'+f);
/* pedestrians: standard-resolution crowd for Compatibility, HD for Forward+ */
for(const f of people)if(!f.startsWith('party-'))jobs.push([path.join(R,'assets/people',f),path.join(OUT,'people_sd',f)]);
for(const f of list('assets/weapons'))if(f.endsWith('.glb'))jobs.push([path.join(R,'assets/weapons',f),path.join(OUT,'weapons',f)]);
for(const f of list('assets/props'))if(f.endsWith('.glb')&&!OLD.test(f))jobs.push([path.join(R,'assets/props',f),path.join(OUT,'props',f)]);
// The prop GLBs reference external CC0 Poly Haven texture triplets by relative URI.
for(const f of list('assets/props/textures'))if(f.endsWith('.jpg')&&!OLD.test(f))add('assets/props/textures/'+f);
for(const f of ['linden.glb','poplar.glb','linden_bark.jpg','poplar_bark.jpg','linden_leaf.webp','poplar_leaf.webp','grass_tuft.webp'])if(fs.existsSync(path.join(R,'assets/trees',f)))add('assets/trees/'+f,'trees/'+f);
for(const f of ['ph_asphalt_c.jpg','ph_asphalt_n.jpg'])add('assets/tex/'+f,'tex/'+f);
for(const f of list('assets/decals'))if(/\.(webp|png|jpg)$/.test(f)&&!/^bb_/.test(f))add('assets/decals/'+f,'decals/'+f);
for(const f of list('assets/sfx/fx'))add('assets/sfx/fx/'+f,'sfx/'+f);
add('assets/sfx/step_stone01.mp3','sfx/step_stone01.mp3');
/* voices (ElevenLabs lines: police, people, shop staff, taxi passengers, street talk) and the owner's song for the radio */
for(const f of list('vox'))if(f.endsWith('.mp3'))jobs.push([path.join(R,'vox',f),path.join(OUT,'vox',f)]);
for(const f of list('assets/music'))if(/\.(mp3|ogg)$/.test(f))jobs.push([path.join(R,'assets/music',f),path.join(OUT,'music',f)]);
/* every decal the web game has: taxi, police, ambulance and riot-police liveries, the advert vans */

/* A tyre modelled as two side walls only (the Malibu's) gets the running surface between them: a wheel that has come
   off in a crash is seen from every side. */
/* Five of the published cars have their wheel on the right. Here one drives on the left seat: the whole car is turned
   over in a mirror (across its length, z), so that it is the same car as it is sold for our roads. */
const RIGHT_HAND=['generic_hatchback_2011','generic_sedan_1999','generic_wagon_1980','honda_prelude_1983','mini_countryman_2017'];
function mirror(doc){
  const done=new Set();
  const flip=(a,also)=>{if(!a||done.has(a))return;done.add(a);const el=[];
    for(let i=0;i<a.getCount();i++){a.getElement(i,el);el[2]=-el[2];if(also)el[3]=-el[3];a.setElement(i,el);}};
  for(const mesh of doc.getRoot().listMeshes())for(const p of mesh.listPrimitives()){
    flip(p.getAttribute('POSITION'));flip(p.getAttribute('NORMAL'));flip(p.getAttribute('TANGENT'),true);
    const ix=p.getIndices();if(!ix)throw Error('a part without indices');
    if(done.has(ix))continue;done.add(ix);const a=ix.getArray();
    for(let i=0;i+2<a.length;i+=3){const t=a[i+1];a[i+1]=a[i+2];a[i+2]=t;}ix.setArray(a);}
  const other=n=>n==='D_L'?'D_R':n==='D_R'?'D_L':/^[WH]_\d_[01]$/.test(n)?n.slice(0,-1)+(1-+n.slice(-1)):n;
  for(const n of doc.getRoot().listNodes()){
    const t=n.getTranslation(),q=n.getRotation();
    n.setTranslation([t[0],t[1],-t[2]]);n.setRotation([-q[0],-q[1],q[2],q[3]]);n.setName(other(n.getName()));}
}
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

/* v117: one part of a car draws each material once. What wears the same material in a part becomes one primitive, and the
   even materials (no picture, nothing to see through) share one that reads colour and gloss from two small swatches, as
   tools/fleet/pack.mjs makes the other cars. The 350Z came as 284 draws and is about fifty now, the same to look at.
   Paint, lamps, glass, mirrors, carbon and callipers stay on their own: the game finds them by name. */
function png(w,h,rgb){
  const crc=b=>{let c=~0;for(const x of b){c^=x;for(let k=0;k<8;k++)c=c&1?(c>>>1)^0xEDB88320:c>>>1;}return ~c>>>0;};
  const part=(t,d)=>{const b=Buffer.concat([Buffer.from(t),d]),o=Buffer.alloc(b.length+8);o.writeUInt32BE(d.length,0);b.copy(o,4);o.writeUInt32BE(crc(b),b.length+4);return o;};
  const head=Buffer.alloc(13);head.writeUInt32BE(w,0);head.writeUInt32BE(h,4);head[8]=8;head[9]=2;
  const raw=Buffer.alloc((w*3+1)*h);for(let y=0;y<h;y++)Buffer.from(rgb.buffer,rgb.byteOffset+y*w*3,w*3).copy(raw,y*(w*3+1)+1);
  return Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),part('IHDR',head),part('IDAT',deflateSync(raw,{level:9})),part('IEND',Buffer.alloc(0))]);
}
function join(doc,name){
  const root=doc.getRoot(),buffer=root.listBuffers()[0],meshes=root.listNodes().map(x=>x.getMesh()).filter(Boolean);
  const even=m=>m&&!(m.getBaseColorTexture()||m.getMetallicRoughnessTexture()||m.getNormalTexture()||m.getOcclusionTexture()||m.getEmissiveTexture())&&m.getAlphaMode()==='OPAQUE'
    &&!m.getEmissiveFactor().some(x=>x>0)&&!/^(Body|Body_Alt|Lamp_|Skin_|Plain|Deep)|glass|mirror|caliper|carbon/i.test(m.getName());
  const before=meshes.reduce((s,m)=>s+m.listPrimitives().length,0),group=p=>even(p.getMaterial())?'even':p.getMaterial();
  if(before-meshes.reduce((s,m)=>s+new Set(m.listPrimitives().map(group)).size,0)<10)return 0;
  const flats=root.listMaterials().filter(even),cells=16,side=64,col=new Uint8Array(side*side*3),orm=new Uint8Array(side*side*3),spot=new Map();
  if(flats.length>cells*cells)throw new Error(name+': too many materials');
  const srgb=v=>Math.round(255*Math.min(1,Math.max(0,v<=.0031308?v*12.92:1.055*v**(1/2.4)-.055)));
  flats.forEach((m,i)=>{const x=i%cells,y=i/cells|0,c=m.getBaseColorFactor(),o=[255,Math.round(m.getRoughnessFactor()*255),Math.round(m.getMetallicFactor()*255)];spot.set(m,[(x+.5)/cells,(y+.5)/cells]);
    for(let v=0;v<4;v++)for(let u=0;u<4;u++)for(let k=0;k<3;k++){const at=((y*4+v)*side+x*4+u)*3+k;col[at]=srgb(c[k]);orm[at]=o[k];}});
  const plain=doc.createMaterial('Plain_2s').setDoubleSided(true).setMetallicFactor(1).setRoughnessFactor(1)
    .setBaseColorTexture(doc.createTexture(name+'_swatch_c').setMimeType('image/png').setImage(png(side,side,col)))
    .setMetallicRoughnessTexture(doc.createTexture(name+'_swatch_m').setMimeType('image/png').setImage(png(side,side,orm)));
  const size={POSITION:3,NORMAL:3,TANGENT:4,TEXCOORD_0:2,TEXCOORD_1:2,TEXCOORD_2:2,COLOR_0:4};let after=0;
  for(const mesh of new Set(meshes)){
    const kinds=new Map();for(const p of mesh.listPrimitives()){const k=group(p);if(!kinds.has(k))kinds.set(k,[]);kinds.get(k).push(p);}
    for(const [k,ps] of kinds){
      after++;const flat=k==='even';if(ps.length<2&&!flat)continue;
      const has=a=>ps.some(p=>p.getAttribute(a)),keep=flat?['POSITION','NORMAL','TEXCOORD_0',...(has('COLOR_0')?['COLOR_0']:[])]
        :Object.keys(size).filter(a=>a==='TANGENT'?ps.every(p=>p.getAttribute(a)):has(a));       // without tangents of its own Godot makes them
      const count=ps.reduce((s,p)=>s+p.getAttribute('POSITION').getCount(),0),out=new Map(keep.map(a=>[a,new Float32Array(count*size[a]).fill(a==='COLOR_0'?1:0)])),I=[];let at=0;
      for(const p of ps){
        const m=p.getAttribute('POSITION').getCount(),ix=p.getIndices(),uv=flat?spot.get(p.getMaterial()):null,v=[];
        for(const a of keep){const from=p.getAttribute(a),to=out.get(a),w=size[a];
          if(a==='TEXCOORD_0'&&uv){for(let i=0;i<m;i++)to.set(uv,(at+i)*2);continue;}
          if(!from)continue;
          for(let i=0;i<m;i++){from.getElement(i,v);for(let c=0;c<Math.min(w,from.getElementSize());c++)to[(at+i)*w+c]=v[c];}}
        if(ix)for(let i=0;i<ix.getCount();i++)I.push(at+ix.getScalar(i));else for(let i=0;i<m;i++)I.push(at+i);
        at+=m;
      }
      const one=doc.createPrimitive().setMaterial(flat?plain:k).setIndices(doc.createAccessor().setArray(new Uint32Array(I)).setType('SCALAR').setBuffer(buffer));
      for(const a of keep)one.setAttribute(a,doc.createAccessor().setArray(out.get(a)).setType('VEC'+size[a]).setBuffer(buffer));
      for(const p of ps){mesh.removePrimitive(p);p.dispose();}
      mesh.addPrimitive(one);
    }
  }
  for(const m of flats)m.dispose();
  for(const a of root.listAccessors())if(a.listParents().every(q=>q===root))a.dispose();
  console.log(`${name}: ${before} draws joined into ${after}`);
  return before-after;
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
    if(car&&RIGHT_HAND.includes(f_(dst).replace('.glb','')))mirror(doc);
    if(car){const t=treads(doc);if(t)console.log(`${f_(dst)}: ${t} tyres given a tread`);}
    if(car)join(doc,f_(dst).replace('.glb',''));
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
