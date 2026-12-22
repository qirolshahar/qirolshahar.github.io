// Subdivide smooth panels in the source mesh before the fender and hood
// displacement. Keep boundary curves coincident with their neighbouring parts.
export function refinePanel(prim) {
 const attrs=['POSITION','NORMAL','COLOR_0'].filter(k=>prim.getAttribute(k));
 const [p,n,col]=attrs.map(k=>Array.from(prim.getAttribute(k).getArray()));
 const index=prim.getIndices(),ids=index.getArray(),adj=new Map(),out=[];
 const key=(a,b)=>Math.min(a,b)*65536+Math.max(a,b);
 const dot=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
 const norm=a=>{const d=Math.hypot(...a)||1;return a.map(x=>x/d)};
 const v=(data,i)=>data.slice(i*3,i*3+3);
 const neighbors=Array.from({length:p.length/3},()=>new Set());
 for(let t=0;t<ids.length;t+=3)for(let j=0;j<3;j++){
  const a=ids[t+j],b=ids[t+(j+1)%3],k=key(a,b);
  adj.set(k,(adj.get(k)||0)+1);
  neighbors[a].add(b);neighbors[b].add(a);
 }
 // Bilateral filtering damps small irregularities without blunting a crease.
 for(let pass=0;pass<2;pass++){
  const src=n.slice();
  neighbors.forEach((list,i)=>{
   const base=v(src,i),sum=base.map(x=>x*3);
   for(const j of list){
    const next=v(src,j),w=Math.max(0,1-(1-dot(base,next))*28);
    if(w>0&&adj.get(key(i,j))===2)for(let k=0;k<3;k++)sum[k]+=w*next[k];
   }
   const u=norm(sum);
   for(let k=0;k<3;k++)n[3*i+k]=u[k];
  });
 }
 const cache=new Map();
 function split(i,j){
  const k=key(i,j);
  if(cache.has(k))return cache.get(k);
  const id=p.length/3,A=v(p,i),B=v(p,j),a=v(n,i),b=v(n,j),d=B.map((x,l)=>x-A[l]);
  const da=dot(d,a),db=dot(d,b),smooth=adj.get(k)===2&&dot(a,b)>.9;
  // Midpoint of a cubic with endpoint tangents in the two tangent planes.
  const mid=A.map((x,l)=>(x+B[l])*.5+(smooth?Math.max(-.0015,Math.min(.0015,(db*b[l]-da*a[l])*.125)):0));
  p.push(...mid);
  const avg=a.map((x,l)=>x+b[l]),corr=smooth?dot(avg,d)/Math.max(dot(d,d),1e-10):0;
  n.push(...norm(avg.map((x,l)=>x-Math.max(-.025,Math.min(.025,corr*d[l])))));
  if(col)for(let l=0;l<3;l++)col.push((col[3*i+l]+col[3*j+l])*.5);
  cache.set(k,id);
  return id;
 }
 for(let t=0;t<ids.length;t+=3){
  const a=ids[t],b=ids[t+1],c=ids[t+2],ab=split(a,b),bc=split(b,c),ca=split(c,a);
  out.push(a,ab,ca,ab,b,bc,ca,bc,c,ab,bc,ca);
 }
 attrs.forEach((name,i)=>prim.getAttribute(name).setArray(new Float32Array([p,n,col][i])));
 index.setArray(new (p.length/3>65535?Uint32Array:Uint16Array)(out));
}
