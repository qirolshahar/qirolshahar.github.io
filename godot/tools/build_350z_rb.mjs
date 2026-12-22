// Rebuild: download the glTF from the Sketchfab page above, then ASIS=1 node build_350z_rb.mjs scene.gltf out.glb 1 (needs @gltf-transform/{core,extensions,functions}, meshoptimizer, sharp).
// Rocket Bunny 350Z (Black Snow, CC-BY-4.0) -> game contract GLB: Body, W_<axle>_<side>, D_L, D_R; forward +X, left -Z.
import {NodeIO} from '@gltf-transform/core';
import {ALL_EXTENSIONS} from '@gltf-transform/extensions';
import {prune, dedup, weld, simplify, join, textureCompress, transformMesh, flatten} from '@gltf-transform/functions';
import {MeshoptSimplifier} from 'meshoptimizer';
import sharp from 'sharp';
const [src,out,ratioArg]=process.argv.slice(2);
const RATIO=+(ratioArg||0.45);
const FAR=process.env.FAR==='1';
const ASIS=process.env.ASIS==='1';
const INSIDE=/interior|dash|seat|needle|gauges|dashscreen|shifter|pedal|steer|stalk|parkingbrake|seatbelt|doorpanel|intmirror|engine|subframe|diff|steeringbox|icpipe|intercooler|exhaust_L|exhaust_R|transmission|driveshaft|transfercase|radiator|heatshield|fueltank|radsupport|underbody|bumperbar|towingeye|cannard|underdoor|decals/;
const io=new NodeIO().registerExtensions(ALL_EXTENSIONS);
const doc=await io.read(src);
const R=doc.getRoot();
if(!ASIS) for(const e of R.listExtensionsUsed()) e.dispose();
const top=R.listNodes().find(n=>n.getName()==='GLTF_SceneRootNode');
const DROP=ASIS?/^$^/:/windownet|rollcage|exhauststock_truba|exhaus_L_dual_street|exhausttruba_race/;
const mul=(a,b)=>{const o=new Array(16).fill(0);for(let c=0;c<4;c++)for(let r=0;r<4;r++)for(let k=0;k<4;k++)o[c*4+r]+=a[k*4+r]*b[c*4+k];return o;};
// game.x = src.z, game.z = -src.x  (rotation +90 deg about Y)
const ROT=[0,0,-1,0, 0,1,0,0, 1,0,0,0, 0,0,0,1];
// material renames / merges
const mats=Object.fromEntries(R.listMaterials().map(m=>[m.getName(),m]));
const ren={Nis350Z_body:'Body',Nis350Z_glass_int_black:'Body_Glass',Nis350Z_headglass_black:'Tint_Black',
  Nis350Z_lowbeam:'Lamp_White',Nis350Z_taillight_R:'Lamp_Red','Scene_-_Root.002':'Tire',
  'amdb11_brake.002':'Brake_Disc',Nis350Z_headglass:'Lens_Clear',Nis350Z_tailglass:'Lens_Red',mirror:'Mirror_Glass'};
// as published: only the names the game reads (paint, headlights, brake lights)
if(ASIS){for(const k in ren)if(!['Nis350Z_body','Nis350Z_lowbeam','Nis350Z_taillight_R'].includes(k))delete ren[k];ren.Nis350Z_highbeam='Lamp_White';}
for(const [a,b] of Object.entries(ren)) mats[a]?.setName(b);
const merge=ASIS?{Nis350Z_chmsl:'Nis350Z_taillight_R'}:{Nis350Z_highbeam:'Nis350Z_lowbeam',Nis350Z_chmsl:'Nis350Z_taillight_R'};
if(ASIS){mats.Nis350Z_body.setBaseColorFactor([0.012,0.25,0.02,1]);}else{
mats.mirror.setBaseColorFactor([0.9,0.92,0.95,1]).setMetallicFactor(1).setRoughnessFactor(0.04);
mats['Scene_-_Root.002'].setBaseColorFactor([0.035,0.035,0.035,1]).setRoughnessFactor(0.85);
mats.Nis350Z_lowbeam.setBaseColorFactor([0.95,0.95,0.93,1]);
mats.Nis350Z_taillight_R.setBaseColorFactor([0.45,0.02,0.02,1]);}
const scene=R.getDefaultScene();
const groups={Body:[],D_L:[],D_R:[]}; const wheels=[]; const rims=[];
for(const n of [...top.listChildren()]){
  const nm=n.getName();
  if(DROP.test(nm)){continue;}
  if(FAR&&INSIDE.test(nm)){continue;}
  let g='Body';
  if(/door_L|doorpanel_L|doorglass_L|mirror_L/.test(nm))g='D_L';
  if(/door_R|doorpanel_R|doorglass_R|mirror_R/.test(nm))g='D_R';
  const parts=[];
  n.traverse(c=>{if(c.getMesh())parts.push([c.getMesh(),mul(ROT,c.getWorldMatrix())]);});
  if(/^3_Wheel/.test(nm)) wheels.push(parts); else if(/wheel_nismo|wheel_under2/.test(nm)) rims.push(parts); else groups[g].push(...parts);
}
function bake(parts,offset){
  const mesh=doc.createMesh();
  for(const [m,M] of parts){
    const c=m.clone(); transformMesh(c,M);
    for(const p of c.listPrimitives()){
      const mt=p.getMaterial(); const t=merge[Object.keys(ren).find(k=>ren[k]===mt?.getName())||mt?.getName()];
      if(t) p.setMaterial(mats[t]);
      if(offset){const a=p.getAttribute('POSITION').clone();const v=[0,0,0];for(let i=0;i<a.getCount();i++){a.getElement(i,v);a.setElement(i,[v[0]-offset[0],v[1]-offset[1],v[2]-offset[2]]);}p.setAttribute('POSITION',a);}
      mesh.addPrimitive(p);
    }
  }
  return mesh;
}
function box(parts){let mn=[1e9,1e9,1e9],mx=[-1e9,-1e9,-1e9];for(const [m,M] of parts)for(const p of m.listPrimitives()){const a=p.getAttribute('POSITION');const v=[0,0,0];for(let i=0;i<a.getCount();i+=3){a.getElement(i,v);const w=[0,1,2].map(r=>M[r]*v[0]+M[4+r]*v[1]+M[8+r]*v[2]+M[12+r]);for(let k=0;k<3;k++){mn[k]=Math.min(mn[k],w[k]);mx[k]=Math.max(mx[k],w[k]);}}}return {mn,mx};}
const newRoot=doc.createNode('Car');
const body=doc.createNode('Body').setMesh(bake(groups.Body));newRoot.addChild(body);
for(const d of ['D_L','D_R']){const b=box(groups[d]);const left=d==='D_L';
  const hinge=[b.mx[0]-0.02,(b.mn[1]+b.mx[1])/2,left?b.mn[2]+0.08:b.mx[2]-0.08];
  newRoot.addChild(doc.createNode(d).setTranslation(hinge).setMesh(bake(groups[d],hinge)));
  console.log(d,'hinge',hinge.map(x=>x.toFixed(3)).join(','));}
for(const r of rims){const rb=box(r);const rc=[0,1,2].map(k=>(rb.mn[k]+rb.mx[k])/2);let best=null,bd=1e9;for(const w of wheels){const b=box(w);const d=Math.hypot((b.mn[0]+b.mx[0])/2-rc[0],(b.mn[2]+b.mx[2])/2-rc[2]);if(d<bd){bd=d;best=w;}}console.log('rim ->',bd.toFixed(3));best.push(...r);}
for(const w of wheels){const b=box(w);const c=[0,1,2].map(k=>(b.mn[k]+b.mx[k])/2);
  const name=`W_${c[0]>0?0:1}_${c[2]>0?0:1}`;
  newRoot.addChild(doc.createNode(name).setTranslation(c).setMesh(bake(w,c)));console.log(name,c.map(x=>x.toFixed(3)).join(','),'d',(b.mx[1]-b.mn[1]).toFixed(3));}
for(const c of [...scene.listChildren()]) scene.removeChild(c);
for(const c of [...newRoot.listChildren()]){newRoot.removeChild(c);scene.addChild(c);}
newRoot.dispose();
// ground the car: lowest wheel point at y=0
if(FAR){for(const m of R.listMeshes())for(const p of m.listPrimitives())for(const sem of p.listSemantics())if(sem!=='POSITION')p.setAttribute(sem,null);
  for(const t of R.listTextures())t.dispose();}
await doc.transform(...(ASIS&&!FAR?[prune()]:[prune(),dedup(),weld(FAR?{tolerance:0.002}:{}),join({keepNamed:true})]));
await MeshoptSimplifier.ready;
const before=tri();
if(RATIO<1) await doc.transform(simplify({simplifier:MeshoptSimplifier,ratio:RATIO,error:FAR?0.05:0.003,lockBorder:false}));
if(!ASIS) await doc.transform(textureCompress({encoder:sharp,resize:[1024,1024],slots:/^(?!normal)/,targetFormat:'jpeg',quality:88}),textureCompress({encoder:sharp,resize:[1024,1024],slots:/normal/}),prune());
function tri(){let t=0;for(const m of R.listMeshes())for(const p of m.listPrimitives()){const i=p.getIndices();t+=(i?i.getCount():p.getAttribute('POSITION').getCount())/3;}return t;}
console.log('tris',before,'->',tri(),'meshes',R.listMeshes().length,'prims',R.listMeshes().reduce((s,m)=>s+m.listPrimitives().length,0),'mats',R.listMaterials().length,'tex',R.listTextures().length);
R.getAsset().generator='qirolshahar build_350z_rb (source: Nissan 350z Rocket Bunny by Black Snow, CC-BY-4.0)';
await io.write(out,doc);
