// High-detail near mesh. Retain the four original axle nodes and tyre radius.
// Vehicle local coordinates are +X forward, Y up. All dimensions are metres.
export function detailZ(doc){
 const root=doc.getRoot(),buf=root.listBuffers()[0],tau=2*Math.PI;
 const {cos,sin,hypot}=Math;
 function mat(name,rgb,metal,rough){
  const m=doc.createMaterial(name).setBaseColorFactor([...rgb,1]).setMetallicFactor(metal).setRoughnessFactor(rough).setDoubleSided(true);
  return m;
 }
 const rubber=mat('Tire',[.018,.018,.019],0,.76);
 const alloy=mat('Forged',[.195,.209,.224],.76,.235);
 const edge=mat('Machined',[.68,.72,.75],.77,.16);
 const dark=mat('Graphite',[.021,.026,.031],.54,.34);
 const red=mat('CaliperRed',[.60,.016,.005],.26,.25);
 const rotor=mat('Brake_Disc',[.235,.215,.19],.76,.4);
 const optic=mat('Projector',[.026,.068,.115],.44,.092);
 const bulb=root.listMaterials().find(m=>m.getName()==='Lamp_White');
 const acc=(v,t)=>doc.createAccessor().setType(t).setArray(v).setBuffer(buf);
 let parts;
 function part(m){
  if(!parts.has(m))parts.set(m,{p:[],n:[],idx:[]});
  return parts.get(m);
 }
 function finish(mesh){
  for(const [material,{p,n,idx}] of parts){
   mesh.addPrimitive(doc.createPrimitive().setMaterial(material)
    .setAttribute('POSITION',acc(new Float32Array(p),'VEC3'))
    .setAttribute('NORMAL',acc(new Float32Array(n),'VEC3'))
    .setIndices(acc(new Uint16Array(idx),'SCALAR')));
  }
 }
 // Revolve a cross-section. The second coordinate is positive towards the viewer.
 function turn(m,path,steps=64,x=0,y=0,z=0,side=1,axis='z'){
  const {p,n,idx}=part(m);
  for(let j=1;j<path.length;j++){
   const [a,b]=path[j-1],[c,d]=path[j],len=hypot(c-a,d-b);
   const base=p.length/3;
   for(let i=0;i<steps;i++){
    const u=cos(tau*i/steps),v=sin(tau*i/steps);
    for(const [r,h] of [[a,b],[c,d]]){
     const f=(d-b)/len,g=(a-c)/len;
     if(axis==='z'){p.push(x+r*u,y+r*v,side*(z+h));n.push(f*u,f*v,side*g)}
     else{p.push(x+h,y+r*u,side*(z+r*v));n.push(g,f*u,side*f*v)}
    }
    const t=base+2*i,k=base+2*((i+1)%steps);
    if(side===1)idx.push(t,k,t+1,t+1,k,k+1);
    else idx.push(t,t+1,k,t+1,k+1,k);
   }
  }
 }
 function quad(m,a,b,c,d,side){
  const {p,n,idx}=part(m),k=p.length/3;
  const [x,y,z]=b.map((v,i)=>v-a[i]),[u,v,w]=c.map((v,i)=>v-a[i]);
  const h=[y*w-z*v,z*u-x*w,x*v-y*u],l=hypot(...h)||1;
  for(const q of [a,b,c,d]){p.push(q[0],q[1],q[2]*side);n.push(h[0]/l,h[1]/l,h[2]/l*side)}
  if(side===1)idx.push(k,k+1,k+2,k,k+2,k+3);
  else idx.push(k,k+2,k+1,k,k+3,k+2);
 }
 for(const side of [1,-1]){
  parts=new Map();
  const wheel=doc.createMesh('Z19_'+(side>0?'R':'L'));
  const lathe=(m,path,N=64)=>turn(m,path,N,0,0,0,side);
  const tread=[[.257,-.121],[.32,-.138],[.357,-.129],[.37,-.109],[.37234,-.096]];
  for(const t of [-.071,-.024,.024,.071])tread.push([.37234,t-.005],[.365,t-.003],[.365,t+.003],[.37234,t+.005]);
  tread.push([.37234,.094],[.369,.114],[.361,.128],[.347,.137],[.338,.14],[.335,.138],[.329,.141],[.299,.144],[.296,.142],[.292,.144],[.271,.139],[.258,.13],[.257,-.121]);
  lathe(rubber,tread);
  lathe(dark,[[.261,-.127],[.262,.13],[.237,.13],[.237,-.13],[.261,-.127]]);
  lathe(alloy,[[.267,.116],[.269,.14],[.262,.149],[.242,.149],[.233,.14],[.232,.123]]);
  lathe(edge,[[.264,.148],[.262,.151],[.253,.151],[.251,.148]]);
  lathe(rotor,[[.206,.028],[.206,.057],[.082,.057]],56);
  lathe(dark,[[.103,.056],[.094,.08],[.001,.08]],40);
  for(let j=0;j<24;j++){
   for(let k=0;k<3;k++){
    const a=tau*(j+.24*k)/24,r=.136+k*.026;
    turn(dark,[[.005,0],[0,0]],6,r*cos(a),r*sin(a),.0576,side);
   }
  }
  // Split spokes with a recessed centre and a diamond-cut bevel.
  for(let j=0;j<5;j++){
   const a=tau*j/5+.16;
   for(const s of [-1,1]){
    const layers=[[.044,s*.012,.017,.118],[.097,s*.021,.018,.14],[.19,s*.048,.012,.149],[.246,s*.071,.014,.144]];
    const ring=layers.map(([r,t,w,h])=>[[-w,h-.031],[w,h-.031],[w,h-.005],[w-.004,h],[-w+.004,h],[-w,h-.005]].map(([b,z])=>[cos(a)*r-sin(a)*(t+b),sin(a)*r+cos(a)*(t+b),z]));
    for(let k=0;k<3;k++)for(let i=0;i<6;i++){
     const l=(i+1)%6;quad(i===2||i===4?edge:alloy,ring[k][i],ring[k][l],ring[k+1][l],ring[k+1][i],side);
    }
   }
   const x=.054*cos(a),y=.054*sin(a);
   turn(dark,[[.016,0],[0,0]],12,x,y,.126,side);
   turn(edge,[[.010,0],[.010,.007],[.008,.010],[0,.01]],6,x,y,.127,side);
  }
  lathe(alloy,[[.085,.069],[.08,.107],[.065,.124],[.03,.125]],40);
  lathe(edge,[[.034,.12],[.033,.132],[.029,.132]],32);
  lathe(dark,[[.03,.132],[0,.132]],32);
  // Machined centre-cap insignia.
  for(const h of [-.011,.011])quad(edge,[-.016,h-.002,.133],[.016,h-.002,.133],[.016,h+.002,.133],[-.016,h+.002,.133],side);
  quad(edge,[-.016,-.01,.133],[-.01,-.01,.133],[.016,.01,.133],[.01,.01,.133],side);
  finish(wheel);
  // The non-rotating caliper is mounted on the upright, separate from the rotor.
  const clamp=doc.createMesh('Upright_'+side);
  parts=new Map();
  const section=(a,r,z)=>[-cos(a)*r,sin(a)*r,z];
  for(let i=0;i<12;i++){
   const a=(i-6)*.082,b=a+.082;
   const ring=t=>{
    const end=Math.max(0,Math.abs(t)-.32);
    const h=.107-end*.064;
    return [[.135+end*.11,.065],[.219-end*.08,.065],[.219-end*.08,h-.012],[.211-end*.08,h],[.146+end*.1,h],[.135+end*.11,h-.012]].map(([r,z])=>section(t,r,z));
   };
   const l=ring(a),r=ring(b);
   for(let j=0;j<6;j++){
    const k=(j+1)%6;
    quad(red,l[j],r[j],r[k],l[k],side);
   }
   if(!i||i===11){
    const q=i? r:l;
    quad(red,q[0],q[1],q[2],q[5],side);
    quad(red,q[5],q[2],q[3],q[4],side);
   }
  }
  for(const h of [-.055,.055])turn(dark,[[.008,0],[0,0]],10,-.176,h,.108,side);
  finish(clamp);

  for(const node of root.listNodes().filter(n=>n.getName().startsWith('W_')&&n.getTranslation()[2]*side>0)){
   const old=node.getMesh();node.setMesh(wheel);old.dispose();
   root.listScenes()[0].addChild(doc.createNode('ZC_'+node.getName()).setTranslation(node.getTranslation()).setMesh(clamp));
  }
 }
 parts=new Map();
 const body=root.listNodes().find(n=>n.getName()==='Body').getMesh();
 for(const side of [1,-1]){
  const lamp=(m,path,x,y,z,N=32)=>turn(m,path,N,x,y,z,side,'x');
  for(const [x,y,z,r] of [[1.755,.721,.654,.050],[1.605,.796,.661,.031]]){
   const profile=pts=>pts.map(([a,b])=>[a*r,b*r]);
   lamp(dark,profile([[1.08,-1.3],[1.08,-.12],[.95,.04],[.66,0],[0,-.04]]),x,y,z);
   lamp(edge,profile([[1.04,-.2],[1.025,.001],[.95,.086],[.84,.086],[.81,.018],[.68,-.09]]),x,y,z);
   lamp(bulb,profile([[.8,.04],[.752,.045]]),x,y,z);
   lamp(optic,profile([[.71,.015],[.55,.19],[.36,.267],[0,.318]]),x,y,z);
   lamp(edge,profile([[.16,0],[0,0]]),x+r*.29,y+r*.22,z-r*.16,12);
  }
  // Thin stepped reflector inside the lamp housing.
  lamp(edge,[[.064,-.034],[.061,-.008],[.057,-.003],[.054,-.011]],1.749,.721,.654,44);
  for(let i=0;i<5;i++)lamp(edge,[[.004,0],[0,.003]],1.779,.662,.602+i*.021,10);
 }
 finish(body);
 // Trace actual open edges in the lens and door meshes. Weld positions
 // for edge counting so that hard normals do not produce false seams.
 function gasket(mesh,name,radius){
  const prim=mesh.listPrimitives().find(p=>p.getMaterial().getName()===name);
  const p=prim.getAttribute('POSITION').getArray(),ix=prim.getIndices().getArray();
  const points=[],keys=[],links=new Map();
  for(let i=0;i<p.length;i+=3){
   const pt=Array.from(p.slice(i,i+3));points.push(pt);
   keys.push(pt.map(c=>Math.round(10000*c)).join(','));
  }
  for(let i=0;i<ix.length;i+=3)for(let j=0;j<3;j++){
   const a=ix[i+j],b=ix[i+(j+1)%3],key=[keys[a],keys[b]].sort().join('|');
   if(links.has(key))links.set(key,null);else links.set(key,[points[a],points[b]]);
  }
  parts=new Map();
  for(const pair of links.values()){
   if(!pair)continue;
   const [a,b]=pair,d=b.map((e,i)=>e-a[i]),len=hypot(...d);
   if(len<.004)continue;
   const [x,y,z]=d.map(t=>t/len);
   const h=hypot(x,y);
   const u=h>.001?[-y/h,x/h,0]:[1,0,0];
   const v=[-z*u[1],z*u[0],x*u[1]-y*u[0]];
   const pt=(q,t)=>q.map((e,i)=>e+radius*(cos(t)*u[i]+sin(t)*v[i]));
   for(let j=0;j<5;j++){
    const t=j*tau/5,k=(j+1)*tau/5;
    quad(dark,pt(a,t),pt(a,k),pt(b,k),pt(b,t),1);
   }
  }
  finish(mesh);
 }
 gasket(body,'Lens_Clear',.0031);
 for(const n of root.listNodes())if(['D_L','D_R'].includes(n.getName()))gasket(n.getMesh(),'Body',.0025);

 for(const m of root.listMaterials()){
  switch(m.getName()){
   case 'Lens_Clear':m.setBaseColorFactor([.022,.036,.047,.12]).setRoughnessFactor(.076);break;
   case 'Reflector':m.setBaseColorFactor([.045,.054,.068,1]).setMetallicFactor(.62).setRoughnessFactor(.31);break;
   case 'Lens_Red':m.setBaseColorFactor([.29,.003,.006,.56]).setRoughnessFactor(.15);break;
   case 'Chrome':m.setMetallicFactor(.82).setRoughnessFactor(.23);break;
  }
 }
}
