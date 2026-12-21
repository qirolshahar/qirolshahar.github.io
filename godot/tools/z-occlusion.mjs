// Bake diffuse visibility into the 350Z mesh. One orthographic depth map
// per Fibonacci direction, then cosine-weight the visible hemisphere.
// This runs at asset preparation only, never in the game loop.
export function bakeZ(doc) {
 const root=doc.getRoot(), dim=640, samples=96, scale=dim/5.35;
 const batches=[],targets=new Map();
 for(const node of root.listNodes()){
  if(!node.getMesh())continue;
  const [dx,dy,dz]=node.getTranslation();
  for(const prim of node.getMesh().listPrimitives()){
   const mat=prim.getMaterial();
   if(mat.getAlphaMode()!=='OPAQUE'||/Glass|Lens_Clear/.test(mat.getName()))continue;
   const p=prim.getAttribute('POSITION').getArray(),n=prim.getAttribute('NORMAL').getArray();
   if(!targets.has(prim))targets.set(prim,{sum:new Float32Array(p.length/3),hits:new Float32Array(p.length/3)});
   const xyz=Float32Array.from(p,(v,i)=>v+(i%3===0?dx:i%3===1?dy-.7:dz));
   batches.push({xyz,n,idx:prim.getIndices().getArray(),screen:new Float32Array(p.length),...targets.get(prim)});
  }
 }
 const depth=new Float32Array(dim*dim);
 for(let sample=0;sample<samples;sample++){
  const y=1-2*(sample+.5)/samples, r=Math.sqrt(1-y*y), t=sample*2.39996322973;
  const u=Math.cos(t),v=Math.sin(t),x=u*r,z=v*r;
  depth.fill(-10);
  for(const {xyz:p,screen:s,idx} of batches){
   for(let i=0;i<p.length;i+=3){
    const h=u*p[i]+v*p[i+2];
    s[i]=dim*.5+scale*(v*p[i]-u*p[i+2]);
    s[i+1]=dim*.5+scale*(r*p[i+1]-y*h);
    s[i+2]=h*r+y*p[i+1];
   }
   for(let j=0;j<idx.length;j+=3){
    const a=idx[j]*3,b=idx[j+1]*3,c=idx[j+2]*3;
    const ax=s[a],ay=s[a+1],az=s[a+2],bx=s[b]-ax,by=s[b+1]-ay,cx=s[c]-ax,cy=s[c+1]-ay;
    const det=bx*cy-by*cx;
    if(Math.abs(det)<.00001)continue;
    const left=Math.ceil(Math.min(ax,s[b],s[c])),right=Math.max(ax,s[b],s[c]);
    const top=Math.ceil(Math.min(ay,s[b+1],s[c+1])),bottom=Math.max(ay,s[b+1],s[c+1]);
    for(let row=top;row<=bottom;row++)for(let col=left;col<=right;col++){
     const i=((col-ax)*cy-(row-ay)*cx)/det,k=((row-ay)*bx-(col-ax)*by)/det;
     if(i<0||k<0||i+k>1)continue;
     const d=az+i*(s[b+2]-az)+k*(s[c+2]-az),pixel=row*dim+col;
     if(d>depth[pixel])depth[pixel]=d;
    }
   }
  }
  for(const {screen:s,n,sum,hits} of batches){
   for(let i=0,j=0;i<s.length;i+=3,j++){
    const w=x*n[i]+y*n[i+1]+z*n[i+2];
    if(w<=0)continue;
    const blocker=depth[Math.round(s[i+1])*dim+Math.round(s[i])]-s[i+2];
    sum[j]+=w;
    if(blocker>.008+.005/w)hits[j]+=w;
   }
  }
 }
 for(const [prim,{sum,hits}] of targets){
  const color=new Float32Array(sum.length*3);
  for(let j=0;j<sum.length;j++){
   const f=1-.84*hits[j]/Math.max(.001,sum[j]);
   color.fill(f,j*3,j*3+3);
  }
  prim.setAttribute('COLOR_0',doc.createAccessor().setType('VEC3').setArray(color).setBuffer(root.listBuffers()[0]));
 }
}
