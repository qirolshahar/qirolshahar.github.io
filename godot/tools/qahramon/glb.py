# glb.py: all parts on one skeleton -> qahramon.glb (centimetre bones under a .01 root, as the motion library expects); cloth bones for the vest's hem and the trouser legs
import numpy as np,json,struct,sys
S='/tmp/claude-0/s/512271166213/scratchpad/hum/'; OUT=sys.argv[1] if len(sys.argv)>1 else S+'out/qahramon.glb'; r=np.load(S+'out/rig.npz'); names=[str(x) for x in r['names']]; par=r['par'].tolist(); G=[g.copy() for g in r['G']]; ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1)); un=lambda a:a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-12)
def bone(n,p,a,b,out):   # X along the bone
    x=un(b-a); z=un(out-x*(out@x)); y=np.cross(z,x); M=np.eye(4); M[:3,0]=x; M[:3,1]=y; M[:3,2]=z; M[:3,3]=a; names.append(n); par.append(names.index(p)); G.append(M)
parts={k:dict(np.load(S+f'out/part_{k}.npz')) for k in('head','skin','vest','cloth','hair','metal')}
# v161: clothes that sit on him: the jeans drawn in at the hips and thighs, the vest's hem lying on them instead of standing off like a skirt
from scipy.spatial import cKDTree
BN=np.zeros_like(r['V']); bf=np.load(S+'out/body.npz'); bf=bf['F'][bf['G_body']]; fn=np.cross(r['V'][bf[:,2]]-r['V'][bf[:,0]],r['V'][bf[:,3]]-r['V'][bf[:,1]]); [np.add.at(BN,bf[:,c],fn) for c in range(4)]; BN/=np.maximum(np.linalg.norm(BN,axis=1),1e-12)[:,None]; bu=np.unique(bf); bt=cKDTree(r['V'][bu])
def gap(P):
    dd,ii=bt.query(P,k=10); wi=1/(dd+.004)**2; wi/=wi.sum(1)[:,None]; ii=bu[ii]; n=(BN[ii]*wi[...,None]).sum(1); n/=np.linalg.norm(n,axis=1)[:,None]; return (((P[:,None]-r['V'][ii])*BN[ii]).sum(2)*wi).sum(1),n
for k_ in('cloth','vest'):
    P=parts[k_]['P']; y=P[:,1]; g_,n_=gap(P); h_=n_*[1,0,1]; hl=np.linalg.norm(h_,axis=1); h_/=np.maximum(hl,.35)[:,None]
    if k_=='cloth': on=parts[k_]['UV'][:,1]<1398/2048; f_=np.interp(y,[.12,.30,.45,.60,.78,.88,1.0],[1,.84,.70,.56,.46,.40,.45]); new=.006+(g_-.006)*f_; w_=on*(1-(1-ss(.0,.045,abs(P[:,0])))*ss(.68,.76,y)*ss(.90,.84,y))
    else: new=.0118+(g_-.017)*.45; w_=ss(1.13,1.02,y)
    mv=np.clip(g_-new,0,.02)*w_; c_=np.exp(-(P[:,0]/.055)**2)*(P[:,2]<-.02)*ss(.78,.84,y)   # over the seat the cloth spans, it does not follow the body in
    for yy in np.arange(.78,1.14,.02): q_=abs(y-yy)<=.0101; sd=q_&(P[:,2]<-.02)&(abs(P[:,0])>.055)&(abs(P[:,0])<.11); mv[q_]=(mv*(1-c_)+c_*(mv[sd].mean() if sd.any() else 0))[q_]
    parts[k_]['P']=P-h_*mv[:,None]; print(k_,'drawn in by',mv.mean().round(4),mv.max().round(4))
# the scan's vest is crumpled at the middle of its hem behind (points a millimetre apart, turned every way): laid smooth on a fitted sheet
P=parts['vest']['P']; N=un(parts['vest']['N']); q=(abs(P[:,0])<.075)&(P[:,2]<-.05)&(P[:,1]<1.0); s=q&(N[:,2]<-.5)&(abs(P[:,0])>.022)
f=lambda a:np.c_[np.ones(len(a)),a[:,0],a[:,0]**2,a[:,1]-.95,(a[:,1]-.95)**2,a[:,0]**2*(a[:,1]-.95)]
co=np.linalg.lstsq(f(P[s]),P[s][:,2],rcond=None)[0]; z_=f(P)@co; w_=np.where(q,ss(.045,.022,abs(P[:,0]))*ss(.995,.965,P[:,1]),0); d=P[:,2]-z_; lay=np.where(d>.0035,np.minimum(d,.004),0)
nz=un(np.c_[co[1]+2*co[2]*P[:,0]+2*co[5]*P[:,0]*(P[:,1]-.95),co[3]+2*co[4]*(P[:,1]-.95)+co[5]*P[:,0]**2,-np.ones(len(P))]); print('hem smoothed',(w_>.5).sum(),'points, off by',abs(d[w_>.5]).max().round(4))
P[:,2]+=(z_+lay-P[:,2])*w_; parts['vest']['N']=un(N*(1-w_)[:,None]+np.where((lay>0)[:,None],N,nz)*w_[:,None])
P=parts['vest']['P']; cz=P[:,2].mean()
for i in np.where((P[:,1]<1.02)&(abs(P[:,0])<.075)&(P[:,2]<cz))[0]:   # the cloth spans the seat, it does not sink between
    k=(abs(P[:,1]-P[i,1])<.014)&(abs(P[:,0])<.09)&(P[:,2]<cz); P[i,2]+=np.exp(-(P[i,0]/.04)**2)*min(P[k,2].min()+.0015-P[i,2],0)
W=np.zeros((len(P),200)); np.add.at(W,(np.arange(len(P))[:,None],parts['vest']['J']),parts['vest']['W']); y=P[:,1]; ax=np.array([0,0,P[(y<1.05)][:,2].mean()]); th=np.arctan2(P[:,0],P[:,2]-ax[2]); NB=8
for k in range(NB):
    a=2*np.pi*k/NB; d=np.array([np.sin(a),0,np.cos(a)]); q=lambda y0:(lambda s:ax*[0,0,1]+d*np.linalg.norm((P[s]-ax)[:,[0,2]],axis=1).mean()+[0,y0,0])((np.abs(y-y0)<.02)&(np.abs((th-a+np.pi)%(2*np.pi)-np.pi)<.3)); a_,b_=q(1.075),q(.955); bone(f'Etak_{k}','Hips',a_,b_,d); bone(f'Etak_{k}_uch',f'Etak_{k}',b_,b_+un(b_-a_)*.02,d)
w=.72*ss(1.085,.962,y); W*=(1-w)[:,None]; u=(th%(2*np.pi))/(2*np.pi/NB); i0=np.floor(u).astype(int)%NB; t=u-np.floor(u); t=t*t*(3-2*t)
for k in range(NB): j=names.index(f'Etak_{k}'); W[:,j]+=w*np.where(i0==k,1-t,0)+w*np.where((i0+1)%NB==k,t,0)
parts['vest']['Wf']=W; parts['vest']['C']=np.c_[ss(1.32,1.0,y),np.zeros((len(P),2)),np.ones(len(P))]
P=parts['cloth']['P']; W=np.zeros((len(P),200)); np.add.at(W,(np.arange(len(P))[:,None],parts['cloth']['J']),parts['cloth']['W']); y=P[:,1]; shoe=parts['cloth']['UV'][:,1]>1398/2048
for s,sg in(('Left',1),('Right',-1)):
    kn=G[names.index(s+'Leg')][:3,3]; an=G[names.index(s+'Foot')][:3,3]; hp=G[names.index(s+'UpLeg')][:3,3]; on=(P[:,0]*sg>0)&~shoe
    for tag,pb,a0,b0,ya,yb,top,n,mx in(('Pocha','Leg',kn,an,.27,.085,(.27,.10),4,.55),('Son','UpLeg',hp,kn,.78,.54,None,2,.35)):
        for k in range(n):
            a=2*np.pi*k/n; d=np.array([np.sin(a),0,np.cos(a)]); f=lambda yy:a0+(b0-a0)*(yy-a0[1])/(b0[1]-a0[1]); c1,c2=f(ya),f(yb); rad=.075 if tag=='Pocha' else .10; bone(f'{tag}_{s[0]}{k}',s+pb,c1+d*rad,c2+d*rad,d); bone(f'{tag}_{s[0]}{k}_uch',f'{tag}_{s[0]}{k}',c2+d*rad,c2+d*rad-[0,.03,0],d)
        w=np.where(on,mx*(ss(top[0],top[1],y) if top else ss(.80,.68,y)*ss(.46,.58,y)),0); c=a0+(b0-a0)*((y-a0[1])/(b0[1]-a0[1]))[:,None]; th=np.arctan2(P[:,0]-c[:,0],P[:,2]-c[:,2]); W*=(1-w)[:,None]; u=(th%(2*np.pi))/(2*np.pi/n); i0=np.floor(u).astype(int)%n; t=u-np.floor(u); t=t*t*(3-2*t)
        for k in range(n): W[:,names.index(f'{tag}_{s[0]}{k}')]+=w*(np.where(i0==k,1-t,0)+np.where((i0+1)%n==k,t,0))
from scipy.spatial import cKDTree
V_=parts['vest']['P']; dd,ii=cKDTree(V_).query(P,k=4); wi=1/(dd+.002)**2; wi/=wi.sum(1)[:,None]; VW=(parts['vest']['Wf'][ii]*wi[...,None]).sum(1); k_=np.where(shoe,0,ss(.905,.950,y)); W=W*(1-k_)[:,None]+VW*k_[:,None]   # the waistband goes with the vest that hangs over it
q=np.where(shoe,0,ss(.918,.946,y))*.0055; P-=un(parts['cloth']['N']*[1,0,1])*q[:,None]
vn=un(parts['vest']['N'])   # under the vest's hem nothing of the jeans comes through
for _ in range(3): dd,ii=cKDTree(V_).query(P,k=5); o_=((P[:,None]-V_[ii])*vn[ii]).sum(2).max(1); P-=vn[ii[:,0]]*[1,0,1]*(np.clip(o_+.0035,0,.012)*(~shoe)*ss(.935,.952,y)*(dd[:,0]<.03))[:,None]
parts['cloth']['Wf']=W; parts['cloth']['C']=np.c_[np.where(shoe,0,np.maximum(ss(.55,.12,y),.35*ss(.86,.70,y))),np.zeros((len(P),2)),np.ones(len(P))]
# socks: between the shoe and the trouser leg, where the foot bends away from the cloth
from PIL import Image
im=np.asarray(Image.open(S+'out/cloth.png').convert('RGB')).astype(float); h_,w_=im.shape[:2]; y0=int(h_*.70); q=im[y0:,:].mean(2); n_=16; b=q[:q.shape[0]//n_*n_,:w_//n_*n_].reshape(q.shape[0]//n_,n_,w_//n_,n_); m_,s_=b.mean((1,3)),b.std((1,3)); k_=np.argmin(s_*3+abs(m_-34)); by,bx=np.unravel_index(k_,m_.shape); su=np.array([(bx*n_+n_/2)/w_,(y0+by*n_+n_/2)/h_]); print('sock colour',im[int(su[1]*h_),int(su[0]*w_)],su)
V0,W0=r['V'],r['W']; c=parts['cloth']; o=len(c['P']); add={k:[] for k in('P','N','T4','UV','Wf','C')}; tr=[]; NA=14; ys=np.array([.062,.082,.105,.13,.16,.20,.25,.30])
for s,sg in(('Left',1),('Right',-1)):
    B=(V0[:,0]*sg>0)&(V0[:,1]<.36)&(V0[:,1]>.03)&(W0[:,names.index(s+'Leg')]+W0[:,names.index(s+'Foot')]>.6); v=V0[B]; wt=W0[B]; t_=cKDTree(v); a0=G[names.index(s+'Leg')][:3,3]; b0=G[names.index(s+'Foot')][:3,3]
    for yy in ys:
        c0=a0+(b0-a0)*(yy-a0[1])/(b0[1]-a0[1]); k=abs(v[:,1]-yy)<.016; d=v[k]-c0; an_=np.arctan2(d[:,0],d[:,2]); ra=np.linalg.norm(d[:,[0,2]],axis=1); k2=ra<.075; an_,ra=an_[k2],ra[k2]
        for j in range(NA+1):
            a=2*np.pi*j/NA; df=abs((an_-a+np.pi)%(2*np.pi)-np.pi); w=np.exp(-(df/.28)**2); R_=(w*ra).sum()/w.sum()+.0025; e=np.array([np.sin(a),0,np.cos(a)]); pt=c0*[1,0,1]+[0,yy,0]+e*R_; add['P'].append(pt); add['N'].append(e); add['T4'].append([0,1,0,1]); add['UV'].append(su); add['C'].append([0,0,0,1]); q=np.zeros(200); q[:len(W0[0])]=wt[t_.query(pt)[1]]; add['Wf'].append(q)
    n0=o+(0 if sg>0 else len(ys)*(NA+1))
    for i in range(len(ys)-1):
        for j in range(NA): a=n0+i*(NA+1)+j; tr+=[[a,a+1,a+NA+2],[a,a+NA+2,a+NA+1]]
for k,x in add.items(): c[k]=np.concatenate([c[k],np.array(x)])
c['T']=np.concatenate([c['T'],np.array(tr)])
P=parts['metal']['P']; W=np.zeros((len(P),200)); np.add.at(W,(np.arange(len(P))[:,None],parts['metal']['J']),parts['metal']['W']); low=P[(P[:,1]>1.4)][:,1].min(); w=np.where(P[:,1]>1.4,.75*ss(low+.075,low+.01,P[:,1])*ss(.03,.07,P[:,2]),0); W*=(1-w)[:,None]; W[:,names.index('Zanjir_1')]+=w; parts['metal']['Wf']=W
for k,p in parts.items():
    if 'Wf' in p: A=p['Wf']; i=np.argsort(-A,1)[:,:4]; w=np.take_along_axis(A,i,1); w=np.where(w<.004,0,w); w/=w.sum(1)[:,None]; p['J']=i.astype(np.uint8); p['W']=w.astype(np.float32)
nb=len(names); buf=bytearray(); bv=[]; acc=[]
def put(a,ct,ty,target=None,mm=False,norm=False):
    a=np.ascontiguousarray(a); 
    while len(buf)%4: buf.append(0)
    o=len(buf); buf.extend(a.tobytes()); v={'buffer':0,'byteOffset':o,'byteLength':a.nbytes}; 
    if target: v['target']=target
    bv.append(v); d={'bufferView':len(bv)-1,'componentType':ct,'count':len(a),'type':ty}
    if mm: d['min']=np.asarray(a,float).min(0).reshape(-1).tolist(); d['max']=np.asarray(a,float).max(0).reshape(-1).tolist()
    if norm: d['normalized']=True
    acc.append(d); return len(acc)-1
MAT=[('head','qahramon_yuz_head'),('skin','qahramon_teri_body'),('vest','qahramon_mayka_body'),('cloth','qahramon_jinsi_body'),('hair','qahramon_soch_body'),('metal','qahramon_kumush_body')]; prim=[]; tot=0
for i,(k,mn) in enumerate(MAT):
    p=parts[k]; used=np.unique(p['T']); mp=np.full(len(p['P']),-1); mp[used]=np.arange(len(used)); g=lambda a:np.asarray(a)[used]; C=p.get('C'); C=np.c_[np.ones((len(p['P']),3)),np.ones(len(p['P']))] if C is None else np.asarray(C); C=np.c_[C,np.ones(len(C))] if C.shape[1]==3 else C
    a={'POSITION':put(g(p['P']).astype(np.float32),5126,'VEC3',34962,True),'NORMAL':put(un(g(p['N'])).astype(np.float32),5126,'VEC3',34962),'TANGENT':put(g(p['T4']).astype(np.float32),5126,'VEC4',34962),'TEXCOORD_0':put(g(p['UV']).astype(np.float32),5126,'VEC2',34962),'COLOR_0':put(np.round(g(C).clip(0,1)*255).astype(np.uint8),5121,'VEC4',34962,norm=True),'JOINTS_0':put(g(p['J']).astype(np.uint8),5121,'VEC4',34962),'WEIGHTS_0':put(g(p['W']).astype(np.float32),5126,'VEC4',34962)}
    t=mp[p['T']]; prim.append({'attributes':a,'indices':put(t.reshape(-1).astype(np.uint32),5125,'SCALAR',34963),'material':i}); tot+=len(t); print(k,len(used),len(t))
print('triangles',tot,'bones',nb)
from math import sqrt
def quat(M):
    t=np.trace(M)
    if t>0: s=sqrt(t+1)*2; q=[(M[2,1]-M[1,2])/s,(M[0,2]-M[2,0])/s,(M[1,0]-M[0,1])/s,s/4]
    else:
        i=int(np.argmax(np.diag(M))); j,k=(i+1)%3,(i+2)%3; s=sqrt(max(M[i,i]-M[j,j]-M[k,k]+1,1e-12))*2; q=[0,0,0,0]; q[i]=s/4; q[j]=(M[j,i]+M[i,j])/s; q[k]=(M[k,i]+M[i,k])/s; q[3]=(M[k,j]-M[j,k])/s
    q=np.array(q); return (q/np.linalg.norm(q)).tolist()
from scipy.spatial.transform import Rotation as Ro
R0=Ro.from_quat([-.5,-.5,-.5,.5]).as_matrix(); T0=G[0][:3,3]-R0@np.array([0,-.0255,-.6245])*.01; RT=np.eye(4); RT[:3,:3]=R0; RT[:3,3]=T0   # the library's root: turned, at the hip
nodes=[]; ibm=[]
for i in range(nb):
    L=np.linalg.inv(G[par[i]])@G[i] if par[i]>=0 else np.linalg.inv(RT)@G[i]; n={'name':names[i],'translation':(L[:3,3]*100).tolist(),'rotation':quat(L[:3,:3])}; ch=[k for k in range(nb) if par[k]==i]; 
    if ch: n['children']=ch
    nodes.append(n); B=np.linalg.inv(np.block([[G[i][:3,:3]*.01,G[i][:3,3:]],[np.zeros((1,3)),np.ones((1,1))]])); ibm.append(B.T.reshape(-1))
nodes.append({'name':'Qahramon','mesh':0,'skin':0}); nodes.append({'name':'Qahramon_Rig','rotation':[-.5,-.5,-.5,.5],'translation':T0.tolist(),'scale':[.01]*3,'children':[i for i in range(nb) if par[i]<0]+[nb]})
js={'asset':{'version':'2.0','generator':'hum/glb.py'},'scene':0,'scenes':[{'name':'Scene','nodes':[nb+1]}],'nodes':nodes,'meshes':[{'name':'Qahramon','primitives':prim}],'skins':[{'joints':list(range(nb)),'inverseBindMatrices':put(np.array(ibm,np.float32),5126,'MAT4'),'skeleton':0}],'materials':[{'name':m,'doubleSided':k in('hair','vest'),'pbrMetallicRoughness':{'metallicFactor':0,'roughnessFactor':.7}} for k,m in MAT],'accessors':acc,'bufferViews':bv,'buffers':[{'byteLength':len(buf)}]}
j=json.dumps(js,separators=(',',':')).encode(); j+=b' '*(-len(j)%4); buf+=b'\0'*(-len(buf)%4); open(OUT,'wb').write(struct.pack('<III',0x46546C67,2,12+8+len(j)+8+len(buf))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(buf),0x004E4942)+bytes(buf)); print(OUT,round((len(j)+len(buf))/1e6,2),'MB')
