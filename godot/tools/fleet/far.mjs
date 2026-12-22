// far.py's helper: thins a mesh (corners of 10 floats: place, normal, colour and kind) with meshoptimizer, minding the colours
import {readFileSync,writeFileSync} from 'node:fs'; import {createRequire} from 'node:module'; const {MeshoptSimplifier:S}=createRequire(process.env.NODE_PATH?process.env.NODE_PATH+'/':import.meta.url)('meshoptimizer');
const [,,src,dst,want]=process.argv; await S.ready; S.useExperimentalFeatures=true; const b=readFileSync(src),u=new Uint32Array(b.buffer.slice(b.byteOffset,b.byteOffset+8)),nv=u[0],nt=u[1];
const F=new Float32Array(b.buffer.slice(b.byteOffset+8,b.byteOffset+8+nv*40)); let I=new Uint32Array(b.buffer.slice(b.byteOffset+8+nv*40,b.byteOffset+8+nv*40+nt*12));
const P=new Float32Array(nv*3),A=new Float32Array(nv*7); for(let i=0;i<nv;i++){P.set(F.subarray(10*i,10*i+3),3*i);A.set(F.subarray(10*i+3,10*i+10),7*i);}
const cells=(t,fair,P,F)=>{for(let g=.012;;g*=1.25){const at=new Map(),seen=new Set(),out=[]; const of=v=>{const k=Math.round(P[3*v]/g)+','+Math.round(P[3*v+1]/g)+','+Math.round(P[3*v+2]/g)+','+F[10*v+9].toFixed(2);let r=at.get(k);if(r===undefined){r=v;at.set(k,v);}return r;};
 for(let i=0;i<t.length;i+=3){const a=of(t[i]),b=of(t[i+1]),c=of(t[i+2]);if(a===b||b===c||c===a)continue;const k=[a,b,c].sort((x,y)=>x-y).join();if(seen.has(k))continue;seen.add(k);out.push(a,b,c);} if(out.length/3<=fair*1.15||g>.12)return out;}};
const W=[0.3,0.3,0.3,0.9,0.9,0.9,1.5]; let n=+want*3,err=0,how='';
const thin=(most,k)=>{const [r,e]=S.simplifyWithAttributes(I,P,3,A,7,W.map(x=>x*k),null,n,most,['Prune']);I=r;err=Math.max(err,e);};
if(I.length>n)thin(.0025,1);
if(I.length>n){ // a honeycomb grille or the spokes of a rim: too fine for its size, so its points are gathered in cells
  const key=new Map(),id=new Int32Array(nv),up=[]; for(let i=0;i<nv;i++){const k=Math.round(P[3*i]/.0015)+','+Math.round(P[3*i+1]/.0015)+','+Math.round(P[3*i+2]/.0015);let v=key.get(k);if(v===undefined){v=up.length;up.push(v);key.set(k,v);}id[i]=v;}
  const top=a=>{while(up[a]!==a)a=up[a]=up[up[a]];return a;}; for(let t=0;t<I.length;t+=3)for(let k=1;k<3;k++){const a=top(id[I[t]]),b=top(id[I[t+k]]);if(a!==b)up[a]=b;}
  const C=new Map(); for(let t=0;t<I.length;t+=3){const c=top(id[I[t]]);if(!C.has(c))C.set(c,{t:[],a:0});const o=C.get(c);o.t.push(I[t],I[t+1],I[t+2]);const p=3*I[t],q=3*I[t+1],w=3*I[t+2],x=P[q]-P[p],y=P[q+1]-P[p+1],z=P[q+2]-P[p+2],X=P[w]-P[p],Y=P[w+1]-P[p+1],Z=P[w+2]-P[p+2];o.a+=.5*Math.hypot(y*Z-z*Y,z*X-x*Z,x*Y-y*X);}
  const all=[]; for(const o of C.values()){const fair=Math.max(30,o.a*1e4/9); if(o.t.length/3>fair*1.3){for(const v of cells(o.t,fair,P,F))all.push(v);how='*';}else for(const v of o.t)all.push(v);} I=Uint32Array.from(all); }
if(I.length>n)thin(.006,.6); if(I.length>n*1.3){thin(.012,.4);how+='+';}
const m=new Int32Array(nv).fill(-1),K=[]; const J=new Uint32Array(I.length); for(let i=0;i<I.length;i++){const v=I[i];if(m[v]<0){m[v]=K.length;K.push(v);}J[i]=m[v];}
const O=new Float32Array(K.length*10); K.forEach((v,i)=>O.set(F.subarray(10*v,10*v+10),10*i));
// and coarser still for a hundred metres and more: lists of the same corners, each with the detail it gives up, in metres (Godot changes over where that is a pixel: about 70 and 150 m)
const Q=new Float32Array(K.length*3),B=new Float32Array(K.length*7); K.forEach((v,i)=>{Q.set(P.subarray(3*v,3*v+3),3*i);B.set(A.subarray(7*v,7*v+7),7*i);}); const more=[]; let last=J;
for(const [part,most] of [[.3,.03],[.1,.08]]){const n=Math.floor(J.length*part/3)*3; let [r,e]=S.simplifyWithAttributes(last,Q,3,B,7,W.map(x=>x*.3),null,n,most,['Prune']); if(r.length>n*1.5){r=Uint32Array.from(cells(Array.from(last),n/3,Q,O));} if(r.length<last.length*.8&&r.length){const h=[.07,.16][more.length/3]; more.push(Buffer.from(new Uint32Array([r.length/3]).buffer),Buffer.from(new Float32Array([h]).buffer),Buffer.from(Uint32Array.from(r).buffer)); last=Uint32Array.from(r);how+=' /'+r.length/3+'@'+(h*1000).toFixed(0);}}
writeFileSync(dst,Buffer.concat([Buffer.from(new Uint32Array([K.length,I.length/3]).buffer),Buffer.from(O.buffer),Buffer.from(J.buffer),...more])); console.log(I.length/3,'triangles',K.length,'corners, error',(err*S.getScale(P,3)*1000).toFixed(1),'mm'+how);
