/* Converted car (tools/fleet/convert.py) -> godot/models/vehicles/NAME.glb : what the game keeps in the repository.
   Doubled vertices are joined and the triangles packed with Draco. Only a model far heavier than the game can draw is
   thinned, and only where nobody can see it: a triangle goes when the surface, its shading and its picture stay within
   a fraction of a millimetre (the error allowed is printed for every car).
   Parts that are one even colour (no picture on them) are drawn together: their colours, roughness and metal move
   into two small swatch pictures. The look stays, and a car of ninety materials costs a dozen draws.
   MESHOPT=path/to/meshoptimizer/index.module.js node tools/fleet/pack.mjs IN_DIR OUT_DIR NAME.. */
import fs from 'node:fs';import path from 'node:path';import zlib from 'node:zlib';import crypto from 'node:crypto';
import {NodeIO} from '@gltf-transform/core';import {ALL_EXTENSIONS,KHRDracoMeshCompression} from '@gltf-transform/extensions';import draco3d from 'draco3dgltf';
const {MeshoptSimplifier:S}=await import(process.env.MESHOPT||'meshoptimizer');await S.ready;S.useExperimentalFeatures=true;
const BUDGET=+(process.env.BUDGET||380000),STEPS=[.0002,.0003,.0005,.0008,.0012,.0018,.0026,.004];
const io=new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({'draco3d.decoder':await draco3d.createDecoderModule(),'draco3d.encoder':await draco3d.createEncoderModule()});
const [,,src,out,...names]=process.argv;
/* a small picture as a PNG file (RGB, 8 bit) */
function png(w,h,rgb){
  const crc=b=>{let c=~0;for(const x of b){c^=x;for(let k=0;k<8;k++)c=c&1?(c>>>1)^0xEDB88320:c>>>1;}return ~c>>>0;};
  const part=(t,d)=>{const b=Buffer.concat([Buffer.from(t),d]),o=Buffer.alloc(b.length+8);o.writeUInt32BE(d.length,0);b.copy(o,4);o.writeUInt32BE(crc(b),b.length+4);return o;};
  const head=Buffer.alloc(13);head.writeUInt32BE(w,0);head.writeUInt32BE(h,4);head[8]=8;head[9]=2;
  const raw=Buffer.alloc((w*3+1)*h);for(let y=0;y<h;y++)Buffer.from(rgb.buffer,rgb.byteOffset+y*w*3,w*3).copy(raw,y*(w*3+1)+1);
  return Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),part('IHDR',head),part('IDAT',zlib.deflateSync(raw,{level:9})),part('IEND',Buffer.alloc(0))]);
}
const srgb=v=>Math.round(255*Math.min(1,Math.max(0,v<=.0031308?v*12.92:1.055*v**(1/2.4)-.055)));
const pictured=m=>!!(m.getBaseColorTexture()||m.getMetallicRoughnessTexture()||m.getNormalTexture()||m.getEmissiveTexture()||m.getOcclusionTexture());
const even=m=>!pictured(m)&&m.getAlphaMode()==='OPAQUE'&&!m.getEmissiveFactor().some(x=>x>0)&&!/^(Body|Body_Alt|Lamp_.*|Skin_.*)$/.test(m.getName())&&!/glass/i.test(m.getName());
/* the same corner written once: position, normal, picture place and colour all alike */
function weld(p,plain){
  const sem=p.listSemantics().filter(s=>!(plain&&s.startsWith('TEX'))),A=sem.map(s=>p.getAttribute(s)),n=A[0].getCount(),I=p.getIndices().getArray(),W=A.map(a=>a.getElementSize()),F=A.map(a=>a.getArray());
  const Q=sem.map(s=>s==='POSITION'?2e5:s==='NORMAL'?512:s.startsWith('TEX')?65536:255);
  return join({sem,W,G:F,I},Q);
}
function join({sem,W,G:F,I},Q){
  const n=F[0].length/W[0],map=new Map(),to=new Uint32Array(n),keep=[];
  for(let i=0;i<n;i++){let k='';for(let a=0;a<F.length;a++)for(let c=0;c<W[a];c++)k+=Math.round(F[a][i*W[a]+c]*Q[a])+',';let j=map.get(k);if(j===undefined){j=keep.length;map.set(k,j);keep.push(i);}to[i]=j;}
  const J=[];for(let t=0;t<I.length;t+=3){const a=to[I[t]],b=to[I[t+1]],c=to[I[t+2]];if(a!==b&&b!==c&&a!==c)J.push(a,b,c);}
  const G=F.map((f,a)=>{const o=new Float32Array(keep.length*W[a]);keep.forEach((i,k)=>{for(let c=0;c<W[a];c++)o[k*W[a]+c]=f[i*W[a]+c];});return o;});
  return {sem,W,G,I:new Uint32Array(J)};
}
/* corners of one point whose shading differs by a few degrees only (a surface exported in facets) get the same normal: without
   this nothing of such a model can be thinned. Real edges are sharper than that and stay. */
function soften(m,deg){
  const P=m.G[m.sem.indexOf('POSITION')],N=m.G[m.sem.indexOf('NORMAL')],n=P.length/3,at=new Map(),lim=Math.cos(deg*Math.PI/180),A=new Float32Array(n);
  for(let t=0;t<m.I.length;t+=3){const [a,b,c]=[m.I[t]*3,m.I[t+1]*3,m.I[t+2]*3],u=[0,1,2].map(k=>P[b+k]-P[a+k]),v=[0,1,2].map(k=>P[c+k]-P[a+k]),s=Math.hypot(u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0]);for(const i of [a,b,c])A[i/3]+=s;}
  for(let i=0;i<n;i++){const k=Math.round(P[i*3]*2e5)+','+Math.round(P[i*3+1]*2e5)+','+Math.round(P[i*3+2]*2e5);const l=at.get(k);if(l)l.push(i);else at.set(k,[i]);}
  for(const l of at.values()){
    if(l.length<2)continue;l.sort((a,b)=>A[b]-A[a]);const free=new Set(l);
    for(const i of l){if(!free.has(i))continue;const g=[];for(const j of free)if(N[i*3]*N[j*3]+N[i*3+1]*N[j*3+1]+N[i*3+2]*N[j*3+2]>=lim)g.push(j);
      const s=[0,0,0];for(const j of g){free.delete(j);for(let k=0;k<3;k++)s[k]+=N[j*3+k]*(A[j]+1e-9);}
      const q=Math.hypot(...s)||1;for(const j of g)for(let k=0;k<3;k++)N[j*3+k]=s[k]/q;}
  }
  return join(m,m.sem.map(s=>s==='POSITION'?2e5:s==='NORMAL'?512:s.startsWith('TEX')?65536:255));
}
/* some models draw every face twice, once for each side: one copy is enough where the material shows both sides (the look is the same,
   and with the two copies lying on each other nothing could be thinned). Only when nearly everything is doubled that way. */
function unfold(m){
  const P=m.G[m.sem.indexOf('POSITION')],id=new Map(),of=new Uint32Array(P.length/3),seen=new Map(),n=m.I.length/3,drop=new Uint8Array(n);let pairs=0;
  for(let i=0;i<of.length;i++){const k=Math.round(P[i*3]*2e4)+','+Math.round(P[i*3+1]*2e4)+','+Math.round(P[i*3+2]*2e4);let j=id.get(k);if(j===undefined)id.set(k,j=id.size);of[i]=j;}
  for(let t=0;t<n;t++){let [a,b,c]=[of[m.I[t*3]],of[m.I[t*3+1]],of[m.I[t*3+2]]];while(a>b||a>c)[a,b,c]=[b,c,a];const r=seen.get(a+','+c+','+b);if(r!==undefined&&!drop[r]){drop[t]=1;pairs++;}else seen.set(a+','+b+','+c,t);}
  if(pairs*2<.8*n)return false;
  m.I=m.I.filter((v,i)=>!drop[i/3|0]);compact(m);return true;
}
function compact(m){                                            // corners nothing uses any more go
  const n=m.G[0].length/m.W[0],to=new Int32Array(n).fill(-1),keep=[];for(const i of m.I)if(to[i]<0){to[i]=keep.length;keep.push(i);}
  m.I=m.I.map(i=>to[i]);m.G=m.G.map((f,a)=>{const k=m.W[a],o=new Float32Array(keep.length*k);keep.forEach((i,q)=>{for(let c=0;c<k;c++)o[q*k+c]=f[i*k+c];});return o;});
}
/* a repeating picture may be laid hundreds of repeats away from its origin: every connected patch comes back by whole repeats */
function near(m,s){
  const a=m.sem.indexOf(s);if(a<0)return;const U=m.G[a],n=U.length/2;let lo=1e9,hi=-1e9;for(const v of U){if(v<lo)lo=v;if(v>hi)hi=v;}if(hi-lo<8)return;
  const wild=[];for(let t=0;t<m.I.length;t+=3){const q=[m.I[t],m.I[t+1],m.I[t+2]];if([0,1].some(c=>Math.max(...q.map(i=>U[i*2+c]))-Math.min(...q.map(i=>U[i*2+c]))>6))wild.push(t);}
  if(wild.length){                                              // a triangle with dozens of repeats across it shows no picture, only its mean: it gets corners of its own
    const G=m.G.map((f,g)=>{const k=m.W[g],o=new Float32Array(f.length+wild.length*3*k);o.set(f);wild.forEach((t,j)=>{for(let e=0;e<3;e++)for(let c=0;c<k;c++)o[f.length+(j*3+e)*k+c]=g===a?((f[m.I[t+e]*k+c]%5)+5)%5:f[m.I[t+e]*k+c];});return o;});
    wild.forEach((t,j)=>{for(let e=0;e<3;e++)m.I[t+e]=n+j*3+e;});m.G=G;compact(m);return near(m,s);
  }
  const up=new Int32Array(n).map((v,i)=>i),find=i=>{while(up[i]!==i)i=up[i]=up[up[i]];return i;};for(let t=0;t<m.I.length;t+=3){const r=find(m.I[t]);up[find(m.I[t+1])]=r;up[find(m.I[t+2])]=find(r);}
  const at=new Map();for(let i=0;i<n;i++){const r=find(i),q=at.get(r)||[1e9,1e9];q[0]=Math.min(q[0],U[i*2]);q[1]=Math.min(q[1],U[i*2+1]);at.set(r,q);}
  for(let i=0;i<n;i++){const q=at.get(find(i));U[i*2]-=Math.floor(q[0]);U[i*2+1]-=Math.floor(q[1]);}
}
/* fewer triangles, none of them further off than err metres; a normal may turn by about 4 degrees at most, the picture slip by 2 err */
function thin(m,err){
  const P=m.G[m.sem.indexOf('POSITION')],n=P.length/3,ex=m.sem.map((s,i)=>i).filter(i=>m.sem[i]!=='POSITION'),st=ex.reduce((s,i)=>s+m.W[i],0),X=new Float32Array(n*st),w=[];
  let size=1e-6;for(let c=0;c<3;c++){let lo=1e9,hi=-1e9;for(let v=c;v<P.length;v+=3){if(P[v]<lo)lo=P[v];if(P[v]>hi)hi=P[v];}size=Math.max(size,hi-lo);}   // the simplifier weighs these against a part of size 1
  let o=0;for(const i of ex){const k=m.W[i];for(let v=0;v<n;v++)for(let c=0;c<k;c++)X[v*st+o+c]=m.G[i][v*k+c];o+=k;for(let c=0;c<k;c++)w.push((m.sem[i]==='NORMAL'?err*15:m.sem[i].startsWith('TEX')?m.uv||0:err*10)/size);}
  return S.simplifyWithAttributes(m.I,P,3,X,st,w,null,0,err,['ErrorAbsolute'])[0];
}
for(const name of names){
  const t0=Date.now(),doc=await io.read(path.join(src,name+'.glb')),root=doc.getRoot(),buf=root.listBuffers()[0],L=[];let before=0,after=0,used=0,soft=0,prims=0,twice=0;
  /* the swatches: one square of 4 x 4 points for every even material */
  const kind=n=>/^(Body|Body_Alt|Lamp_.*)$/.test(n)?n:/^Skin_/.test(n)?'Skin':/glass/i.test(n)?'glass':'',same=new Map(),pics=new Map();
  for(const t of root.listTextures()){const b=t.getImage(),k=t.getMimeType()+b.length+crypto.createHash('sha1').update(b).digest('hex');if(pics.has(k)){for(const p of t.listParents())if(p.propertyType!=='Root')p.swap(t,pics.get(k));t.dispose();}else pics.set(k,t);}
  const id=t=>t?root.listTextures().indexOf(t):-1,slot=i=>i?[i.getTexCoord(),i.getWrapS(),i.getWrapT(),(i.getExtension('KHR_texture_transform')||{getOffset:()=>0}).getOffset()]:0;
  const look=m=>JSON.stringify([kind(m.getName()),m.getBaseColorFactor(),m.getMetallicFactor(),m.getRoughnessFactor(),m.getEmissiveFactor(),m.getAlphaMode(),m.getAlphaCutoff(),m.getDoubleSided(),m.getNormalScale(),m.getOcclusionStrength(),id(m.getBaseColorTexture()),id(m.getMetallicRoughnessTexture()),id(m.getNormalTexture()),id(m.getEmissiveTexture()),id(m.getOcclusionTexture()),slot(m.getBaseColorTextureInfo()),slot(m.getNormalTextureInfo())]);
  for(const m of root.listMaterials()){const k=look(m);if(same.has(k)){for(const p of m.listParents())if(p.propertyType==='Primitive')p.setMaterial(same.get(k));}else same.set(k,m);}      // the same look under two names is one material
  const plain=[...new Set(root.listMeshes().flatMap(m=>m.listPrimitives().map(p=>p.getMaterial())))].filter(even),side=64,cells=side/4,col=new Uint8Array(side*side*3),orm=new Uint8Array(side*side*3),spot=new Map();
  if(plain.length>cells*cells)throw new Error(name+': too many materials');
  plain.forEach((m,i)=>{const x=i%cells,y=i/cells|0,c=m.getBaseColorFactor(),o=[255,Math.round(m.getRoughnessFactor()*255),Math.round(m.getMetallicFactor()*255)];spot.set(m,[(x+.5)/cells,(y+.5)/cells]);
    for(let v=0;v<4;v++)for(let u=0;u<4;u++)for(let k=0;k<3;k++){const at=((y*4+v)*side+x*4+u)*3+k;col[at]=srgb(c[k]);orm[at]=o[k];}});
  let one=null,two=null;
  if(plain.length){const c=doc.createTexture(name+'_swatch_c').setMimeType('image/png').setImage(png(side,side,col)),o=doc.createTexture(name+'_swatch_m').setMimeType('image/png').setImage(png(side,side,orm));
    const make=(n,d)=>doc.createMaterial(n).setBaseColorTexture(c).setMetallicRoughnessTexture(o).setMetallicFactor(1).setRoughnessFactor(1).setDoubleSided(d);one=make('Plain',false);two=make('Plain_2s',true);}
  for(const mesh of root.listMeshes())for(const p of mesh.listPrimitives()){
    before+=p.getIndices().getCount()/3;const e=spot.has(p.getMaterial()),m=weld(p,!pictured(p.getMaterial()));m.p=p;m.mesh=mesh;const both=unfold(m);if(both){twice++;if(!e)p.getMaterial().setDoubleSided(true);}m.mat=e?(both||p.getMaterial().getDoubleSided()?two:one):p.getMaterial();m.spot=e?spot.get(p.getMaterial()):null;
    near(m,'TEXCOORD_0');near(m,'TEXCOORD_1');
    const iu=m.sem.indexOf('TEXCOORD_0');if(iu>=0){const P=m.G[0],U=m.G[iu];let a=0,b=0;for(let t=0;t<m.I.length;t+=3){const [i,j]=[m.I[t],m.I[t+1]];a+=Math.hypot(P[i*3]-P[j*3],P[i*3+1]-P[j*3+1],P[i*3+2]-P[j*3+2]);b+=Math.hypot(U[i*2]-U[j*2],U[i*2+1]-U[j*2+1]);}m.uv=b>0?.5*a/b:0;}   // half a metre-for-metre slip of the picture
    L.push(m);prims++;
  }
  const total=L.reduce((s,m)=>s+m.I.length/3,0);after=total;
  const run=()=>{for(const e of STEPS){used=e;after=0;for(const m of L){m.J=m.I.length>900?thin(m,e):m.I;after+=m.J.length/3;}if(after<=BUDGET)return true;if(e>=.0008&&!soft)return false;}return after<=BUDGET;};
  if(total>BUDGET&&!run()){                                     // the shading cut every facet loose: join those that differ by a few degrees, then try again
    soft=8;for(let i=0;i<L.length;i++)if(L[i].sem.includes('NORMAL'))L[i]=Object.assign(L[i],soften(L[i],soft));run();}
  for(const mesh of root.listMeshes())for(const p of mesh.listPrimitives())p.dispose();
  /* write: parts of one mesh and one material together */
  const groups=new Map();
  for(const m of L){
    const I=m.J||m.I;if(!I.length)continue;const n=m.G[0].length/m.W[0],to=new Int32Array(n).fill(-1),keep=[];
    for(const i of I)if(to[i]<0){to[i]=keep.length;keep.push(i);}
    const A={};m.sem.forEach((s,a)=>{const k=m.W[a],o=new Float32Array(keep.length*k);keep.forEach((i,q)=>{for(let c=0;c<k;c++)o[q*k+c]=m.G[a][i*k+c];});A[s]=[k,o];});
    if(m.spot){const o=new Float32Array(keep.length*2);for(let i=0;i<keep.length;i++){o[i*2]=m.spot[0];o[i*2+1]=m.spot[1];}A.TEXCOORD_0=[2,o];}
    const key=m.mesh.getName()+'|'+root.listMaterials().indexOf(m.mat)+'|'+Object.keys(A).sort().map(s=>s+A[s][0]).join();
    if(!groups.has(key))groups.set(key,{mesh:m.mesh,mat:m.mat,n:0,A:{},I:[]});const g=groups.get(key);
    for(const s in A)(g.A[s]||(g.A[s]=[A[s][0],[]]))[1].push(A[s][1]);for(const i of I)g.I.push(to[i]+g.n);g.n+=keep.length;
  }
  const TY={1:'SCALAR',2:'VEC2',3:'VEC3',4:'VEC4'};let span=1;
  for(const g of groups.values()){
    const p=doc.createPrimitive().setMaterial(g.mat).setIndices(doc.createAccessor().setType('SCALAR').setBuffer(buf).setArray(g.n<65535?new Uint16Array(g.I):new Uint32Array(g.I)));
    for(const s in g.A){const [k,parts]=g.A[s],o=new Float32Array(g.n*k);let at=0;for(const q of parts){o.set(q,at);at+=q.length;}
      if(s.startsWith('TEX')){let lo=1e9,hi=-1e9;for(const v of o){if(v<lo)lo=v;if(v>hi)hi=v;}span=Math.max(span,hi-lo);const f=[0,1].map(c=>{let a=1e9,b=-1e9;for(let i=c;i<o.length;i+=2){if(o[i]<a)a=o[i];if(o[i]>b)b=o[i];}return b-a;});if(Math.max(...f)<1e-3)o[0]+=1e-3;}   // (the encoder fails on a picture place without any extent)
      p.setAttribute(s,doc.createAccessor().setType(TY[k]).setBuffer(buf).setArray(o));}
    g.mesh.addPrimitive(p);
  }
  for(const mesh of root.listMeshes())if(!mesh.listPrimitives().length){for(const nd of root.listNodes())if(nd.getMesh()===mesh)nd.dispose();mesh.dispose();}
  for(const m of root.listMaterials())if(!m.listParents().some(p=>p.propertyType==='Primitive'))m.dispose();
  for(const t of root.listTextures())if(!t.listParents().some(p=>p.propertyType==='Material'))t.dispose();
  for(const a of root.listAccessors())if(!a.listParents().some(p=>p.propertyType==='Primitive'))a.dispose();
  const uv=Math.min(16,Math.max(12,Math.ceil(Math.log2(span*4096))));
  doc.createExtension(KHRDracoMeshCompression).setRequired(true).setEncoderOptions({method:KHRDracoMeshCompression.EncoderMethod.EDGEBREAKER,encodeSpeed:4,decodeSpeed:5,quantizationVolume:'mesh',quantizationBits:{POSITION:16,NORMAL:10,TEXCOORD:uv,COLOR:8,GENERIC:12}});
  fs.mkdirSync(out,{recursive:true});const b=await io.writeBinary(doc);fs.writeFileSync(path.join(out,name+'.glb'),b);
  console.log(`${name}: ${Math.round(before)} -> ${Math.round(after)} triangles${used?` (within ${used*1000} mm${soft?', facets joined':''})`:' (as published)'}, ${twice?twice+' parts had both sides, ':''}${prims} -> ${groups.size} draws, uv span ${span.toFixed(0)}, ${(b.length/1e6).toFixed(1)} MB, ${((Date.now()-t0)/1000).toFixed(0)} s`);
}
