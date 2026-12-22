import {refinePanel} from './z-finish.mjs';
// Near 350Z shell. Coordinates in metres, nose along +X, driver on -Z.
export function shellZ(doc){
 const root=doc.getRoot(),buf=root.listBuffers()[0],body=root.listNodes().find(n=>n.getName()==='Body').getMesh();
 const {sin,cos,abs,pow,sign,exp,hypot,PI}=Math, tau=2*PI;
 const smooth=(a,b,x)=>{const t=Math.min(1,Math.max(0,(x-a)/(b-a)));return t*t*(3-2*t)};
 const bell=x=>exp(-x*x), sp=(x,n)=>sign(x)*pow(abs(x),n);
 const sub=(a,b)=>a.map((x,i)=>x-b[i]),cross=([x,y,z],[u,v,w])=>[y*w-z*v,z*u-x*w,x*v-y*u],unit=a=>a.map(x=>x/(hypot(...a)||1));
 const acc=(v,t)=>doc.createAccessor().setType(t).setArray(v).setBuffer(buf);
 const mat=(name,c,met=.04,r=.54)=>doc.createMaterial(name).setBaseColorFactor([...c,1]).setMetallicFactor(met).setRoughnessFactor(r).setDoubleSided(true);
 const carbon=mat('Diffuser',[.026,.029,.033],.34,.33),satin=mat('SatinAluminium',[.39,.40,.42],.72,.25);
 const leather=mat('Nappa',[.044,.041,.04],.04,.49),dark=mat('SoftTouch',[.014,.016,.019],.06,.62),tan=mat('Saddle',[.31,.081,.028],.025,.52);
 const lit=mat('AmberGauge',[.92,.46,.12],.12,.25).setEmissiveFactor([1,.27,.032]);
 const shell=root.listMaterials().find(m=>m.getName()==='Body');
 // Transfer a continuous displacement to all adjoining panels and their trim.
 // Transform normals by the inverse transpose of its local Jacobian.
 function sculpt(x,y,z){
  const w=abs(z),front=x>0, axle=front?1.349:-1.315;
  const d=hypot(x-axle,y-.372);
  const arch=(front?.026:.032)*bell((d-.395)/.099)*smooth(.77,.9,w)*smooth(.175,.31,y);
  const shoulder=.017*bell((y-.72)/.13)*bell((x+1.18)/.49)*smooth(.74,.91,w);
  const hood=smooth(.78,1.12,x)*(1-smooth(1.61,1.95,x))*smooth(.68,.8,y)*(1-smooth(.98,1.03,y));
  const ridge=.026*(1-smooth(.26,.415,w+.093*(x-1.2)))+.009*bell((w-.445+.094*(x-1.2))/.046);
  return [x,y+hood*ridge,z+sign(z)*(arch+shoulder)];
 }
 for(const node of root.listNodes()){
  if(!['Body','D_L','D_R'].includes(node.getName()))continue;
  const offset=node.getTranslation();
  for(const prim of node.getMesh().listPrimitives()){
   if(["Body","Body_Glass","Lens_Clear"].includes(prim.getMaterial().getName()))refinePanel(prim);
   const pos=prim.getAttribute('POSITION').getArray(),nor=prim.getAttribute('NORMAL').getArray();
   if(node.getName()==='Body' && prim.getMaterial().getName()==='Black_Matte'){
    // Remove the high flat cabin plug. Retain wheel tubs and undertray.
    const old=prim.getIndices().getArray(),keep=[];
    for(let i=0;i<old.length;i+=3){
     const ids=old.slice(i,i+3),c=[0,1,2].map(k=>ids.reduce((s,j)=>s+pos[3*j+k],0)/3);
     if(c[0]>-1.14 && c[0]<.936 && c[1]>.79 && abs(c[2])<.85)continue;
     keep.push(...ids);
    }
    prim.getIndices().setArray(new Uint16Array(keep));
   }
   for(let i=0;i<pos.length;i+=3){
    const p=offset.map((v,k)=>pos[i+k]+v),q=sculpt(...p);
    if(hypot(...sub(q,p))<1e-7)continue;
    const [a,b,c]=[0,1,2].map(j=>sub(sculpt(...p.map((v,k)=>v+(k===j?.0003:0))),q));
    const co=[cross(b,c),cross(c,a),cross(a,b)];
    nor.set(unit([0,1,2].map(k=>co.reduce((s,t,j)=>s+t[k]*nor[i+j],0))),i);
    pos.set(sub(q,offset),i);
   }
  }
 }
 let groups=new Map();
 function grid(m,U,V,f,reverse=false){
  if(!groups.has(m))groups.set(m,{p:[],n:[],idx:[]});
  const {p,n,idx}=groups.get(m),base=p.length/3;
  for(let i=0;i<=U;i++)for(let j=0;j<=V;j++){
   const u=i/U,v=j/V,h=.0003;
   const a=sub(f(Math.min(1,u+h),v),f(Math.max(0,u-h),v)),b=sub(f(u,Math.min(1,v+h)),f(u,Math.max(0,v-h)));
   p.push(...f(u,v));n.push(...unit(reverse?cross(b,a):cross(a,b)));
   if(i<U&&j<V){
    const A=base+i*(V+1)+j,B=A+V+1;
    idx.push(...(reverse?[A,A+1,B,B,A+1,B+1]:[A,B,A+1,B,B+1,A+1]));
   }
  }
 }
 function flush(mesh){
  for(const [m,{p,n,idx}] of groups){
   const prim=doc.createPrimitive().setMaterial(m).setAttribute('POSITION',acc(new Float32Array(p),'VEC3')).setAttribute('NORMAL',acc(new Float32Array(n),'VEC3')).setIndices(acc(new (p.length/3>65535?Uint32Array:Uint16Array)(idx),'SCALAR'));
   if(m===shell)prim.setAttribute('COLOR_0',acc(new Float32Array(p.length).fill(.92),'VEC3'));
   mesh.addPrimitive(prim);
  }
  groups.clear();
 }
 const interp=(path,t)=>{const k=t*(path.length-1),i=Math.min(Math.floor(k),path.length-2);return path[i].map((v,j)=>v+(k-i)*(path[i+1][j]-v))};
 for(const side of [-1,1]){
  // The lower sill narrows beneath the door before kicking up towards the rear arch.
  const sill=(u,v)=>{const x=-.898+1.833*u,tip=.058*bell(u/.115)+.026*bell((u-1)/.1);
   const [w,y]=interp([[.858,.245],[.897,.229],[.912,.203],[.927,.171],[.918,.158],[.852,.164]],v);
   return [x,y+tip,side*(w+.005*cos(tau*u)-.034*pow(abs(2*u-1),12))]};
  grid(shell,48,20,sill,side>0);
  for(const end of [0,1])grid(carbon,10,1,(u,v)=>{
   const [x,y,z]=sill(end,u);return [x,y,z-side*v*.063];
  },(end===0)!==(side>0));
  grid(carbon,36,6,(u,v)=>{const [x,y,z]=sill(u,.8);const [a,b]=interp([[-.04,.019],[.012,.01],[.014,-.004],[.007,-.012],[-.093,-.01]],v);return [x,y+b,z+side*a]},side>0);
  // Twin-section front splitter and raised outer winglets.
  const nose=[[2.17,0],[2.162,.19],[2.131,.349],[2.093,.48],[2.035,.598],[1.956,.696],[1.896,.758],[1.821,.841],[1.745,.872]];
  grid(carbon,48,8,(u,v)=>{const [x,w]=interp(nose,u),[r,h]=interp([[-.071,.198],[.024,.187],[.033,.18],[.03,.165],[-.12,.161]],v);return [x+r*cos(u*1.32),h+.069*smooth(.83,1,u),side*(w+r*sin(u*1.32))]},side<0);
  grid(satin,48,2,(u,v)=>{const [x,w]=interp(nose,u);return [x+.033*cos(u*1.32),.175+.003*v+.069*smooth(.83,1,u),side*(w+.033*sin(u*1.32))]},side<0);
  // Curved diffuser tray between the two exhaust outlets.
  grid(carbon,24,10,(u,v)=>{
   const w=u*.463;
   const [x,h]=interp([[-2.084,.342],[-2.148,.322],[-2.114,.264],[-2.11,.246],[-2.092,.24],[-1.70,.216]],v);
   return [x+.118*w*w,h-.012*u*u,side*w];
  },side<0);
  grid(carbon,18,6,(u,v)=>{
   const [x,w]=interp([[-2.073,.453],[-2.053,.56],[-2.016,.66],[-1.923,.766],[-1.811,.842],[-1.717,.866]],u);
   const [r,y]=interp([[-.04,.31],[.003,.293],[.014,.256],[.011,.246],[-.05,.238]],v);
   return [x-r*(1-u),y-.042*u,side*(w+r*u)];
  },side<0);
  // Satin rear diffuser strakes.
  for(const w of [.078,.195,.31])grid(carbon,10,6,(u,v)=>{const [z,y]=interp([[-.006,.29],[-.004,.205],[.004,.205],[.006,.29]],v);return [-2.109+.28*u+.118*w*w,y+.030*u,side*(w+z)]},side<0);
 }
 flush(body);
 // Separate the two bumper inserts from the front lights and upper stop array.
 // Keep the lens coordinates so the lab deforms each insert with the bumper.
 const marker=mat('BumperPrism',[.24,.025,.014],.17,.24);
 const steel=mat('ExhaustSteel',[.55,.56,.57],.9,.18);
 const soot=mat('ExhaustInner',[.003,.003,.004],.08,.88);
 const surround=mat('Valance',[.012,.015,.018],.23,.39);
 for(const part of body.listPrimitives()){
  const name=part.getMaterial().getName();
  if(!['Lamp_White','Lamp_Red','Chrome_Satin','Lens_Clear'].includes(name))continue;
  const xyz=part.getAttribute('POSITION').getArray(),ids=part.getIndices().getArray(),keep=[],inset=[];
  for(let i=0;i<ids.length;i+=3){
   const a=3*ids[i];
   if(name==='Chrome_Satin'&&xyz[a]<-1.94&&xyz[a+1]<.38)continue;
   const tailCover=name==='Lens_Clear' && xyz[a]<0;
   const dest=tailCover||(xyz[a]<-1.94&&xyz[a+1]>.55&&xyz[a+1]<.64)?inset:keep;
   dest.push(ids[i],ids[i+1],ids[i+2]);
  }
  if(inset.length){
   const piece=doc.createPrimitive().setMaterial(marker).setIndices(acc(new Uint16Array(inset),'SCALAR'));
   for(const sem of part.listSemantics())piece.setAttribute(sem,part.getAttribute(sem));
   body.addPrimitive(piece);
  }
  part.getIndices().setArray(new Uint16Array(keep));
 }
 for(const side of [-1,1]){
  // Rolled stainless tips, a tapered inner sleeve and a recessed dark bore.
  const tube=(material,path)=>{
   grid(material,64,path.length-1,(u,v)=>{
    const a=tau*u,[x,r]=interp(path,v);
    return [x-.082*r*cos(a),.283+r*cos(a),side*(.425+r*sin(a))];
   },side<0);
  };
  grid(surround,40,8,(u,v)=>{
   const a=(u-.5)*PI*1.29;
   const [x,r]=interp([[-2.106,.093],[-2.154,.083],[-2.155,.072],[-2.141,.068]],v);
   return [x+.008*sin(a),.283+r*cos(a),side*(.425+r*sin(a))];
  },side<0);
  tube(surround,[[-2.085,.076],[-2.147,.074],[-2.152,.071],[-2.152,.063],[-2.142,.06]]);
  tube(steel,[[-2.064,.056],[-2.148,.058],[-2.175,.058],[-2.179,.057],[-2.181,.054],[-2.18,.051],[-2.175,.049],[-2.161,.049]]);
  tube(soot,[[-2.162,.0495],[-2.154,.049],[-2.153,.045],[-2.153,.0001]]);
  // Recessed horizontal rib and lip across the bumper below the plate.
  grid(surround,36,6,(u,v)=>{
   const w=.369*u, [x,y]=interp([[-2.152,.339],[-2.16,.33],[-2.156,.319],[-2.143,.29]],v);
   return [x+.116*w*w,y+.008*smooth(.82,1,u),side*w];
  },side<0);
  grid(carbon,32,4,(u,v)=>{
   const w=.358*u,[x,y]=interp([[-2.094,.253],[-2.142,.242],[-2.14,.231],[-2.084,.23]],v);
   return [x+.115*w*w,y+.016*u*u,side*w];
  },side<0);
 }
 // Follow the glass edge rather than the straight chord between the A pillars.
 function seal(points,radius){
  const path=points.map(p=>sculpt(...p));
  grid(dark,(points.length-1)*3,8,(u,v)=>{
   const center=interp(path,u);
   const tangent=unit(sub(interp(path,Math.min(1,u+.001)),interp(path,Math.max(0,u-.001))));
   const a=unit(cross(tangent,[0,1,0])),b=cross(tangent,a);
   return center.map((c,k)=>c+radius*(a[k]*cos(tau*v)+b[k]*sin(tau*v)));
  },true);
 }
 for(const s of [-1,1]){
  seal([[.135,1.323,0],[.133,1.323,.143],[.123,1.32,.276],[.104,1.311,.41],[.082,1.301,.51],[.06,1.291,.611],[.062,1.285,.631],[.155,1.234,.658],[.251,1.176,.694],[.353,1.111,.728],[.453,1.036,.758],[.57,.946,.789]].map(([x,y,z])=>[x,y,z*s]),.008);
  seal([[-.804,1.293,0],[-.804,1.293,.134],[-.804,1.29,.267],[-.804,1.28,.4],[-.804,1.269,.498],[-.916,1.241,.496],[-1.044,1.204,.494],[-1.168,1.166,.489],[-1.257,1.137,.484],[-1.391,1.093,.477],[-1.499,1.066,.444],[-1.529,1.065,.366],[-1.545,1.063,.299],[-1.564,1.064,0]].map(([x,y,z])=>[x,y,z*s]),.006);
  // Deep recess around the amber bumper reflector.
  const outer=[[1.898,.509,.722],[1.906,.487,.723],[1.912,.454,.719],[1.919,.412,.714],[1.922,.377,.709],[1.926,.339,.703],[1.926,.309,.696]];
  const inner=[[1.94,.52,.708],[1.944,.487,.707],[1.948,.454,.704],[1.951,.412,.698],[1.954,.378,.693],[1.957,.339,.687],[1.961,.301,.68]];
  seal([...outer,...inner.reverse(),outer[0]].map(([x,y,z])=>[x+.0015,y,z*s]),.0036);
 }
 // Rounded leather pads, mouldings and switchgear. Local axes before rotation.
 function pad(m,[x,y,z],[a,b,c],power=.35,rz=0,rx=0,N=16){
  grid(m,N,N/2,(u,v)=>{
   const t=tau*u,r=(v-.5)*(PI-.001),k=sp(cos(r),power);
   const X=a*k*sp(cos(t),power),Y=b*sp(sin(r),power),Z=-c*k*sp(sin(t),power);
   const B=Y*cos(rx)-Z*sin(rx);
   return [x+X*cos(rz)-B*sin(rz),y+B*cos(rz)+X*sin(rz),z+Z*cos(rx)+Y*sin(rx)];
  });
 }
 function ring(m,[x,y,z],r,t,tilt=0,N=36){
  grid(m,N,8,(u,v)=>{
   const A=tau*u,B=tau*v,R=r+t*cos(B),X=t*sin(B),Y=R*cos(A);
   return [x+X*cos(tilt)-Y*sin(tilt),y+Y*cos(tilt)+X*sin(tilt),z+R*sin(A)];
  });
 }
 pad(dark,[-.04,.267,0],[.94,.055,.82]);
 pad(dark,[-.88,.678,0],[.095,.393,.784],.32,.07);
 pad(dark,[-1.198,.913,0],[.384,.049,.693],.3,.08);
 pad(dark,[.762,.58,0],[.119,.34,.733]);
 for(const s of [-1,1]){
  const z=s*.387;
  pad(dark,[-.293,.385,z],[.297,.068,.276]);
  pad(tan,[-.288,.478,z],[.262,.074,.231],.54,.085);
  pad(tan,[-.555,.767,z],[.077,.33,.246],.51,.245);
  pad(leather,[-.482,.782,z],[.036,.269,.164],.51,.245);
  for(let j=0;j<5;j++)pad(leather,[-.403-.024*j,.597+.093*j,z],[.013,.004,.153],.62,.23,0,8);
  for(const d of [-1,1]){
   pad(tan,[-.472,.774,z+d*.204],[.089,.288,.056],.75,.231,d*.064);
   pad(tan,[-.271,.524,z+d*.212],[.252,.084,.058],.71,.08);
   pad(satin,[-.635,1.082,z+d*.072],[.009,.068,.009],.42,.2,0,8);
   pad(dark,[-.38,.51,z+d*.263],[.042,.083,.019],.27,.27,0,8);
  }
  pad(tan,[-.654,1.151,z],[.082,.103,.153],.47,.15);
  pad(leather,[-.588,1.153,z],[.021,.088,.122],.6,.15);
  pad(dark,[-.811,.675,s*.725],[.125,.26,.081]);
  pad(dark,[-.82,1.109,s*.585],[.081,.164,.032],.38,.18);
 }
 // Cockpit and centre tunnel.
 pad(dark,[.542,.807,0],[.235,.14,.75],.37,.05);
 pad(leather,[.515,.93,0],[.272,.05,.723],.45,.01,0,36);
 pad(dark,[.368,.917,-.377],[.165,.132,.217],.8);
 pad(dark,[.277,.69,0],[.136,.24,.164],.34,-.32);
 pad(satin,[.16,.692,0],[.015,.182,.131],.24,-.32);
 pad(dark,[.14,.694,0],[.02,.17,.117],.2,-.32);
 pad(leather,[-.173,.434,0],[.459,.102,.129],.25);
 pad(leather,[-.398,.547,0],[.191,.05,.127],.32);
 pad(satin,[-.031,.536,0],[.141,.014,.12],.28);
 pad(dark,[-.037,.554,0],[.097,.026,.091],.62);
 pad(satin,[-.042,.614,0],[.014,.055,.014],.46,.1);
 pad(leather,[-.051,.679,0],[.036,.041,.036],.75);
 pad(satin,[-.052,.709,0],[.026,.012,.026],.74);
 pad(dark,[-.214,.594,-.109],[.115,.017,.018],.36,.26);
 pad(dark,[.19,.781,0],[.031,.065,.111],.14,-.32);
 for(const z of [-.073,0,.073]){
  pad(satin,[.074,.596,z],[.022,.029,.029],.65);
  pad(leather,[.055,.596,z],[.011,.024,.024],.66);
  pad(lit,[.044,.611,z],[.002,.005,.002],.55,0,0,8);
 }
 function gauge(x,y,z,r){
  pad(dark,[x+.038,y,z],[.064,r*1.17,r*1.17],.73);
  ring(satin,[x-.025,y,z],r,.0037,0,28);
  pad(dark,[x-.024,y,z],[.006,r*.98,r*.98],.77);
  for(let i=0;i<=12;i++){
   const a=-2.35+i*4.7/12;
   pad(lit,[x-.031,y+r*.806*cos(a),z+r*.806*sin(a)],[.001,r*.088,r*.019],.4,0,a,8);
  }
  pad(lit,[x-.033,y+r*.19,z-r*.259],[.0014,r*.37,.0016],.42,0,-.94,8);
 }
 for(const z of [-.096,0,.096])gauge(.391,.978,z,.04);
 for(const z of [-.503,-.377,-.251])gauge(.221,.937,z,z===-.377?.074:.051);
 for(const z of [-.637,.637]){
  ring(satin,[.289,.865,z],.056,.005);
  pad(dark,[.291,.865,z],[.017,.055,.055],.6);
  for(let i=-2;i<=2;i++)pad(leather,[.271,.865+i*.014,z],[.008,.002,.045],.42,0,0,8);
 }
 // Three-spoke leather steering wheel, brushed spokes, indicator stalks.
 const hub=[.078,.843,-.377];
 pad(dark,[.19,.823,-.377],[.145,.057,.057],.55,-.24);
 ring(leather,hub,.166,.018,-.251,56);
 for(const a of [PI,-1.37,1.37]){
  const c=cos(a),s=sin(a);
  pad(leather,[.078+.026*c,.843+.102*c,-.377+.105*s],[.019,.062,.027],.5,-.251,a);
  pad(satin,[.054+.026*c,.843+.101*c,-.377+.104*s],[.005,.051,.017],.52,-.251,a);
 }
 pad(leather,[.056,.843,-.377],[.034,.075,.083],.68,-.25);
 ring(satin,[.022,.852,-.377],.022,.002,-.25);
 for(const d of [-1,1]){
  pad(satin,[.021,.852+d*.011,-.377],[.002,.002,.012],.3,0,0,8);
  pad(dark,[.169,.834,-.377+d*.128],[.012,.011,.085],.43,0,d*.24);
 }
 pad(satin,[.021,.852,-.377],[.002,.002,.016],.3,0,-.76,8);
 pad(dark,[.251,1.215,0],[.024,.037,.116],.44);
 pad(satin,[.227,1.215,0],[.002,.029,.104],.32);
 pad(dark,[.295,1.246,0],[.058,.011,.012],.32,.55);
 // Inner sills, footwells and a closed firewall behind the dashboard.
 pad(dark,[.722,.585,0],[.109,.334,.763],.16);
 for(const s of [-1,1]){
  pad(dark,[.589,.579,s*.692],[.151,.313,.09],.21);
  pad(dark,[-.031,.307,s*.749],[.734,.065,.078],.24);
  pad(dark,[-.064,.33,s*.393],[.572,.014,.242],.21);
  pad(satin,[-.117,.361,s*.78],[.36,.006,.016],.17);
  for(let k=-2;k<=2;k++)pad(leather,[-.31+.054*k,.552,s*.387],[.004,.003,.135],.6,0,0,8);
 }
 for(const z of [-.46,-.347,-.244]){
  pad(satin,[.512,.422,z],[.012,.051,.029],.36,.45,0,8);
  for(let j=-2;j<=2;j++)pad(dark,[.495-.006*j,.422+.013*j,z],[.004,.003,.023],.43,.45,0,8);
 }
 // Audio faceplate with two banks of physical buttons and amber equaliser bars.
 pad(carbon,[.095,.736,0],[.013,.084,.106],.2,-.32);
 for(let i=-4;i<=4;i++){
  const l=.007+.012*abs(cos(i*1.85));
  pad(lit,[.075+l*.32,.734+l,i*.015],[.002,l,.003],.43,-.32,0,8);
 }
 for(let i=-2;i<=2;i++){
  pad(satin,[.061,.672,i*.036],[.008,.009,.014],.3,-.32,0,8);
  pad(lit,[.053,.676,i*.036],[.001,.001,.005],.33,-.32,0,8);
 }
 for(const s of [-1,1]){
  pad(satin,[.15,.879,s*.067],[.008,.039,.055],.26,-.27,0,12);
  for(let j=-2;j<=2;j++)pad(dark,[.14+j*.004,.879+.013*j,s*.067],[.008,.005,.052],.36,-.27,0,8);
 }
 flush(body);
 for(const s of [-1,1]){
  const door=root.listNodes().find(n=>n.getName()===(s<0?'D_L':'D_R')).getMesh();
  pad(dark,[-.67,-.173,s*.002],[.666,.31,.056],.3);
  pad(tan,[-.703,-.105,-s*.047],[.463,.124,.033],.52,.074);
  pad(leather,[-.69,-.16,-s*.08],[.365,.043,.061],.36,.06);
  pad(satin,[-.429,-.082,-s*.112],[.094,.016,.017],.4,.86);
  pad(satin,[-.409,.006,-s*.081],[.084,.014,.014],.45);
  flush(door);
 }
 // Low-relief lettering, curved with each sidewall. One shared surface per axle side.
 const rubber=mat('EmbossedRubber',[.035,.038,.043],.01,.79);
 const bits={S:[15,16,16,14,1,1,30],P:[30,17,17,30,16,16,16],O:[14,17,17,17,17,17,14],R:[30,17,17,30,20,18,17],T:[31,4,4,4,4,4,4],2:[14,17,1,2,4,8,31],8:[14,17,17,14,17,17,14],5:[31,16,16,30,1,1,30],1:[4,12,4,4,4,4,14],9:[14,17,17,15,1,1,14],4:[2,6,10,18,31,2,2],'/':[1,1,2,4,8,16,16]};
 const done=new Set();
 for(const node of root.listNodes()){
  if(!node.getName().startsWith('W_')||done.has(node.getMesh()))continue;
  done.add(node.getMesh());
  const s=sign(node.getTranslation()[2]);
  for(const [label,angle,step] of [['SPORT',PI/2,.0039],['285/45 R19',-PI/2,.0025]]){
   for(let i=0;i<label.length;i++)for(let row=0;row<7;row++){
    const mask=bits[label[i]]?.[row]||0;
    for(let k=0;k<5;k++){
     if(!(mask&(16>>k)))continue;
     let end=k+1;
     while(end<5&&(mask&(16>>end)))end++;
     const start=k;
     grid(rubber,1,1,(u,v)=>{
      const a=angle-s*((i-label.length/2)*6+start+u*(end-start))*step/.314;
      const r=.314+(3.5-row-v)*step;
      return [r*cos(a),r*sin(a),s*(.144-.10*(r-.299)+.00085)];
     },true);
     k=end-1;
    }
   }
  }
  flush(node.getMesh());
 }
}
