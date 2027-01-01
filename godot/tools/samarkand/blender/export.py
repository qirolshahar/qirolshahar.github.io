# the city -> meshes for the game, cut into pieces; one file of bytes and a table of what is where
# usage: export.py W full.pkl LIGHT OUTDIR
import sys,json,math,pickle,os,numpy as np,collections
W,PKL,LT,OUT=sys.argv[1:5]; os.makedirs(OUT,exist_ok=True); D=pickle.load(open(PKL,'rb')); L=json.load(open(W+'/out/layout2.json')); X0,Z0,X1,Z1=L['area']; G=L['land']; H=np.array(G['h']); GX,GZ,ST=G['x0'],G['z0'],G['step']
BIN=open(OUT+'/city.bin','wb'); TAB=[]; BIG=240.; CELL=80.
def put(a):
    a=np.ascontiguousarray(a); o=BIN.tell(); BIN.write(a.tobytes()); return [o,a.nbytes]
def mesh(kind,cx,cz,p,n,uv,col,idx,uv2=None,**kw):
    """positions are kept near the middle of the piece"""
    if kind in('wall','street','streets'): col=col.copy(); col[:,:3]=np.round(np.clip(col[:,:3]/1.5,0,1)*63)/63                 # a paint may be lighter than the wall in the picture: the shaders know
    if kind=='roof': col=col.copy(); col[:,1:4]=np.sqrt(np.clip(col[:,1:4],0,4))/2
    o=np.array([X0+(cx+.5)*kw.get('cell',BIG),0,Z0+(cz+.5)*kw.get('cell',BIG)]); r=dict(kind=kind,o=[float(o[0]),0.0,float(o[2])],p=put((p-o).astype('<f4')),n=put(n.astype('<f4')),uv=put(uv.astype('<f4')),col=put((np.clip(col,0,1)*255).round().astype(np.uint8)),i=put(idx.astype('<i4')),nv=len(p),nt=len(idx)//3)
    if uv2 is not None: r['uv2']=put(uv2.astype('<f4'))
    r.update({k:v for k,v in kw.items() if k!='cell'}); TAB.append(r)
def land_n(x,z):
    u=(x-GX)/ST; v=(z-GZ)/ST; gy,gx=np.gradient(H,ST); i=np.clip(u.astype(int),0,H.shape[1]-2); j=np.clip(v.astype(int),0,H.shape[0]-2); a=u-i; b=v-j
    f=lambda q:q[j,i]*(1-a)*(1-b)+q[j,i+1]*a*(1-b)+q[j+1,i]*(1-a)*b+q[j+1,i+1]*a*b
    n=np.stack([-f(gx),np.ones_like(a),-f(gy)],1); return n/np.linalg.norm(n,axis=1)[:,None]
def group(v,f,cell):
    c=v[f].mean(1); cx=np.clip(((c[:,0]-X0)//cell).astype(int),0,int((X1-X0)//cell)); cz=np.clip(((c[:,2]-Z0)//cell).astype(int),0,int((Z1-Z0)//cell)); k=cx*1000+cz; od=np.argsort(k,kind='stable'); u,s=np.unique(k[od],return_index=True)
    for a,b,q in zip(s,list(s[1:])+[len(od)],u): yield int(q)//1000,int(q)%1000,od[a:b]
def compact(arrs,f):
    """only the corners these triangles use, each once"""
    ix,inv=np.unique(f.ravel(),return_inverse=True); return [a[ix] for a in arrs],inv
# ---- the ground
LAY=['asphalt','asphalt2','service','parking','walk','lane','ped','green','yard','stone','kerb','ariq','paint','granite','gdark','gred','soil','water','zinc','slate','red','flat','cope','rbrick','slab']; LI={k:i for i,k in enumerate(LAY)}
def flatset(names,src,smooth):
    V=[];N=[];U=[];C=[];F=[];m=0
    for k in names:
        if k not in src: continue
        v,uv,f=src[k][:3]; tc=np.asarray(src[k][3],float) if len(src[k])>3 else np.ones((len(v),3)); v=np.asarray(v).astype(np.float64); p=v[f]; fn=np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]); a=np.linalg.norm(fn,axis=1); ok=a>1e-7; f,fn=f[ok],fn[ok]/a[ok][:,None]
        n=np.zeros_like(v); np.add.at(n,f.ravel(),np.repeat(fn*a[ok][:,None],3,0)); n/=np.maximum(np.linalg.norm(n,axis=1),1e-12)[:,None]      # by area: a sliver between two layers must not turn a corner on its side
        if smooth: up=n[:,1]>.75; n[up]=land_n(v[up,0],v[up,2])
        q=np.where((fn[:,1]>.7)&(n[f][:,:,1]<.64).any(1))[0]      # a level piece that shares its corners with an upright one gets corners of its own
        if len(q): j=f[q].ravel(); f=f.copy(); f[q]=np.arange(len(j)).reshape(-1,3)+len(v); v=np.concatenate([v,v[j]]); uv=np.concatenate([uv,uv[j]]); n=np.concatenate([n,np.repeat(fn[q],3,0)]); tc=np.concatenate([tc,tc[j]])
        V.append(v); N.append(n); U.append(uv); c=np.ones((len(v),4)); c[:,0]=LI[k]/255.; c[:,1:4]=tc; C.append(c); F.append(f+m); m+=len(v)
    return [np.concatenate(q) for q in(V,N,U,C,F)]
G_=[k for k in LAY[:18] if k not in('paint',)]+['rbrick','slab']
for kind,names in(('ground',G_),('paint',['track','patch','patch2','paint','yellow','hole'])):
    if kind=='paint': LI.update(track=128,yellow=0,patch=64,patch2=190,hole=32); LI['paint']=255
    V,N,U,C,F=flatset(names,D['flat'],True); C[:,1]=(np.abs(N[:,1])>.5)      # 1: lies flat
    # (kerb stones and the like are a hand wide: a piece of its own, not drawn from afar)
    thin=np.zeros(len(F),bool)
    if kind=='ground':
        P_3=V[F]; e_=np.stack([np.linalg.norm(P_3[:,i]-P_3[:,(i+1)%3],axis=1) for i in range(3)],1).max(1); thin=np.isin((C[F[:,0],0]*255).round().astype(int),[LI[k] for k in('kerb','stone','ariq','granite','gdark','gred')])&(np.linalg.norm(np.cross(P_3[:,1]-P_3[:,0],P_3[:,2]-P_3[:,0]),axis=1)/np.maximum(e_,1e-6)<.46); print('kerbs and other edges',int(thin.sum()),'of',len(F))
    for kd,ff in((kind,F[~thin]),('edge',F[thin])):
        for cx,cz,q in (group(V,ff,BIG) if len(ff) else ()): (p,n,u,c),i=compact([V,N,U,C],ff[q]); mesh(kd,cx,cz,p,n,u,c,i)
# the same triangles are what cars drive on
LI['cap']=0; V,N,U,C,F=flatset([k for k in G_ if k not in('ariq','water')]+['cap'],D['flat'],True)
SOL=collections.defaultdict(list)
for cx,cz,q in group(V,F,BIG): SOL[(cx,cz)].append(V[F[q]].reshape(-1,3))
# ---- the roofs
V,N,U,C,F=flatset(['zinc','slate','red','flat','cope'],D['roof'],False)
ev,eu,ef,ec=D['wall']['eave']; p=ev[ef].astype(float); fn=np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]); fn/=np.maximum(np.linalg.norm(fn,axis=1),1e-9)[:,None]; en=np.zeros((len(ev),3)); en[ef.ravel()]=np.repeat(fn,3,0); cc=np.ones((len(ev),4)); cc[:,0]=LI['cope']/255.; F=np.concatenate([F,ef+len(V)]); V=np.concatenate([V,ev]); N=np.concatenate([N,en]); U=np.concatenate([U,eu]); C=np.concatenate([C,cc])
for x,y,z,r in D['dome']:      # turquoise domes on a drum
    a=np.linspace(0,2*math.pi,29); prof=[(r*.98,-.05*r),(r*.98,.85*r)]+[(r*math.cos(t),.8*r+r*1.18*math.sin(t)) for t in np.linspace(0,math.pi/2,9)]; base=len(V); P=np.array([(x+q[0]*math.cos(t),y+q[1],z+q[0]*math.sin(t)) for q in prof for t in a]); nn=np.array([(math.cos(t),0,math.sin(t)) if k<2 else (math.cos(t)*math.cos(e_),math.sin(e_),math.sin(t)*math.cos(e_)) for k,e_ in enumerate([0,0]+list(np.linspace(0,math.pi/2,9))) for t in a]); cc=np.ones((len(P),4)); cc[:,0]=LI['cope']/255.; cc[2*29:,1:4]=(.10,.52,.60); f=[]
    for k in range(len(prof)-1):
        for i in range(28): q=k*29+i; f+=[(q,q+29,q+30),(q,q+30,q+1)]
    f=np.array(f)+base; V=np.concatenate([V,P]); N=np.concatenate([N,nn]); U=np.concatenate([U,np.stack([P[:,0],P[:,2]],1)/2]); C=np.concatenate([C,cc]); F=np.concatenate([F,f])
for c_ in D.get('cap',[]):      # domes, drums and spires of the churches and other landmarks
    n_=c_['n']; A_=[c_['rot']+2*math.pi*i/n_ for i in range(n_+1)]; pr=c_['prof']; vs=[];ns=[];f=[]
    for k in range(len(pr)-1):
        (r0,h0),(r1,h1)=pr[k],pr[k+1]
        for i in range(n_):
            q=[(c_['x']+r*math.cos(A_[i+e]),c_['y']+h,c_['z']+r*math.sin(A_[i+e])) for (r,h),e in(((r0,h0),0),((r0,h0),1),((r1,h1),1),((r1,h1),0))]; sl=math.hypot(r1-r0,h1-h0) or 1; g=lambda t:((h1-h0)/sl*math.cos(t),(r0-r1)/sl,(h1-h0)/sl*math.sin(t)); m_=(A_[i]+A_[i+1])/2; b_=len(vs); vs+=q; ns+=[g(A_[i]),g(A_[i+1]),g(A_[i+1]),g(A_[i])] if n_>10 else [g(m_)]*4; f+=[(b_,b_+1,b_+2),(b_,b_+2,b_+3)]
    P=np.array(vs); cc=np.ones((len(P),4)); cc[:,0]=LI['cope']/255.; cc[:,1:4]=c_['col']; f=np.array(f)+len(V); ar=np.linalg.norm(np.cross(P[f[:,1]-len(V)]-P[f[:,0]-len(V)],P[f[:,2]-len(V)]-P[f[:,0]-len(V)]),axis=1)>1e-5; V=np.concatenate([V,P]); N=np.concatenate([N,np.array(ns)]); U=np.concatenate([U,np.stack([P[:,0]+P[:,2],P[:,1]],1)/2]); C=np.concatenate([C,cc]); F=np.concatenate([F,f[ar]])
q=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); w=(q*N[F[:,0]]).sum(1)<0; F[w]=F[w][:,::-1]
for cx,cz,q in group(V,F,BIG): (p,n,u,c),i=compact([V,N,U,C],F[q]); mesh('roof',cx,cz,p,n,u,c,i)
# ---- the walls: pictures far away, real shapes near
FREE=D.get('free',{}); HOF={}      # houses no photograph shows: doors and frames get colours of their own
for w_ in D['wid'].values(): HOF.update(zip(w_[:,0].astype(int).tolist(),w_[:,1].astype(int).tolist()))
q6=lambda c:round(min(max(c/1.5,0),1)*63)/63*1.5
A=np.load(LT+'/walls_uv.npz'); P_,AW,AH=A['P'],int(A['AW']),int(A['AH']); WA=D['walls']
FR=['pgg','shop1','shop2','shop3','pgb','shop5','shop7','pgw','pnl_a','glz_a','caf_a','mal_a','neo_g','arc_a','bnk_a','col_a','mah_a','mah_b','mah_c','mah_e','mah_plain','rus_plain','pub_plain','wst_plain','wbr_plain','wpl_plain','shu_a','pub_b','sac_a','mod_dom','kv_a','alu_a','yb_a','yb_up','kb_a','kb_up','so_a','rc_a','rc_b','gl9','par_a','par_b','sov_u','htl_u','arc_u','neo_m','neo_t','khr_u','twr_u','rib_u','scr_a','dom_2','dom_k','mad_a','fen_a','nbk_u','gat_a','gat_b','gat_c','grg_a','yw_a','yw_u','hov_a','hov_b']; FI={k:i for i,k in enumerate(FR)}; SUN=np.array([.6862,.6293,.3649])
def light_uv(p,w):
    a=WA[w]; d=a[:,2:4]-a[:,0:2]; l2=np.maximum((d**2).sum(1),1e-9); t=((p[:,[0,2]]-a[:,0:2])*d).sum(1)/l2; h=(p[:,1]-a[:,4])/np.maximum(a[:,5]-a[:,4],1e-6); q=P_[w]; return np.stack([(q[:,0]+.5+np.clip(t,0,1)*(q[:,2]-1))/AW,(q[:,1]+q[:,3]-.5-np.clip(h,0,1)*(q[:,3]-1))/AH],1)
V=[];N=[];U=[];C=[];F=[];U2=[];SW=[];m=0
for k,(v,uv,f,c) in D['wall'].items():
    if k=='eave': continue
    t=FI['mah_plain' if k=='gable' else k]; nq=len(v)//4; wd=np.repeat(D['wid'][k][:,0],4); a=WA[wd]; d=a[:,2:4]-a[:,0:2]; l=np.maximum(np.hypot(*d.T),1e-6)[:,None]; d=d/l; n=np.stack([-d[:,1],np.zeros(len(d)),d[:,0]],1)
    p=v[f].astype(float); fn=np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]); fl=(fn*n[f[:,0]]).sum(1)<0; f=f.copy(); f[fl]=f[fl][:,::-1]
    cc=np.ones((len(v),4)); cc[:,:3]=c; cc[:,3]=(t+64*np.repeat([FREE.get(int(h),0) for h in D['wid'][k][:,1]],4))/255.; st=D['wst'].get(k,np.zeros(nq,np.int8)); V.append(v); N.append(n); U.append(uv); U2.append(light_uv(v.astype(float),wd)); C.append(cc); F.append(f+m); m+=len(v); s=st[(f[:,0]//4)]; SW.append(s)
V,N,U,U2,C,F,SW=[np.concatenate(q) for q in(V,N,U,U2,C,F,SW)]; V=V.astype(float)
for kind,sel,cell in(('wall',SW==0,BIG),('street',SW>0,CELL),('streets',SW>0,BIG)):      # (the fronts once more in large pieces: for the distance)
    f=F[sel]
    for cx,cz,q in group(V,f,cell): (p,n,u,u2,c),i=compact([V,N,U,U2,C],f[q]); mesh(kind,cx,cz,p,n,u,c,i,u2,cell=cell)
# ---- the shapes of the fronts and where each one stands
S=np.load(W+'/out/fronts.npz'); SH={}
for k in FR:
    for lod in(0,1):
        if f'{k}_{lod}_p' not in S.files: continue
        p,n,u,s,f=[S[f'{k}_{lod}_{q}'] for q in 'pnusf']; c=np.ones((len(p),4)); c[:,0]=FI[k]/255.; c[:,1]=s; q=p[f].astype(float); fn=np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0]); w=(fn*n[f[:,0]]).sum(1)<0; f=f.copy(); f[w]=f[w][:,::-1]
        r=dict(kind='shape',name=k,lod=lod,p=put(p.astype('<f4')),n=put(n.astype('<f4')),uv=put(u.astype('<f4')),col=put((c*255).round().astype(np.uint8)),i=put(f.ravel().astype('<i4')),nv=len(p),nt=len(f),size=[float(v) for v in S[k+'_size']]); TAB.append(r)
UN=D['units']; cells=collections.defaultdict(list); ID=np.zeros((((len(UN)+1023)//1024),1024,4),np.float32)
for j,(t,ex,y,ez,dx,dz,sx,sy,wd,k0,k1,r_,g_,b_) in enumerate(UN):
    w=WA[wd]; q=P_[wd]; TW,TH=S[t+'_size']; h0=(y-w[4])/(w[5]-w[4]); ID[j//1024,j%1024]=((q[0]+.5+k0*(q[2]-1))/AW,(k1-k0)*(q[2]-1)/AW/TW,(q[1]+q[3]-.5-h0*(q[3]-1))/AH,(-(q[3]-1)/TH/AH*(1-h0) if t[:3]=='par' else -sy*(q[3]-1)/(w[5]-w[4])/AH))      # a gable stands on its parapet: the wall's light is drawn over its whole height
    nx,nz=-dz,dx; th=math.degrees(math.atan2(SUN[0]*dx+SUN[2]*dz,SUN[0]*nx+SUN[2]*nz)); k=int((th+90)//11.25) if abs(th)<89.9 else -1; mx,mz=ex+dx*sx*TW/2,ez+dz*sx*TW/2; cx,cz=int((mx-X0)//CELL),int((mz-Z0)//CELL)
    cells[(cx,cz,t)].append((dx*sx,0,nx,ex-(X0+(cx+.5)*CELL),0,sy,0,y,dz*sx,0,nz,ez-(Z0+(cz+.5)*CELL),q6(r_),q6(g_),q6(b_),1,j%1024,j//1024,k,(wd*37%101)/101*.98+FREE.get(HOF.get(int(wd),-1),0)))      # rows of the matrix, tint, own numbers
for (cx,cz,t),q in cells.items(): TAB.append(dict(kind='units',name=t,o=[X0+(cx+.5)*CELL,0.0,Z0+(cz+.5)*CELL],n=len(q),buf=put(np.array(q,'<f4'))))
idt=put(ID.astype('<f4'))
# ---- what stops a car: the walls of the houses
for w in WA:
    pass
wm=(WA[:,0:2]+WA[:,2:4])/2; y=WA[:,4]; low=(WA[:,5]-WA[:,4]>1.0)&(np.hypot(WA[:,2]-WA[:,0],WA[:,3]-WA[:,1])>.25); low[D.get('nosolid',np.zeros(0,int)).astype(int)]=False; B=WA[low]; top=np.minimum(B[:,5],B[:,4]+14)
Q=np.stack([np.stack([B[:,0],B[:,4],B[:,1]],1),np.stack([B[:,2],B[:,4],B[:,3]],1),np.stack([B[:,2],top,B[:,3]],1),np.stack([B[:,0],B[:,4],B[:,1]],1),np.stack([B[:,2],top,B[:,3]],1),np.stack([B[:,0],top,B[:,1]],1)],1); cx=np.clip((wm[low,0]-X0)//BIG,0,(X1-X0)//BIG).astype(int); cz=np.clip((wm[low,1]-Z0)//BIG,0,(Z1-Z0)//BIG).astype(int)
WS=collections.defaultdict(list)
for i,(a,b) in enumerate(zip(cx,cz)): WS[(int(a),int(b))].append(Q[i])
rv,_,rf=flatset(['flat'],D['roof'],False)[0],0,flatset(['flat'],D['roof'],False)[4]
for cx_,cz_,q in group(rv,rf,BIG): WS[(cx_,cz_)].append(rv[rf[q]].reshape(-1,3))      # flat roofs can be stood on
for k in sorted(set(SOL)|set(WS)):
    o=np.array([X0+(k[0]+.5)*BIG,0,Z0+(k[1]+.5)*BIG]); g=np.concatenate(SOL[k]) if k in SOL else np.zeros((0,3)); w=np.concatenate(WS[k]) if k in WS else np.zeros((0,3)); TAB.append(dict(kind='solid',o=[float(v) for v in o],ground=put((g-o).astype('<f4')),walls=put((w-o).astype('<f4')),ng=len(g)//3,nw=len(w)//3))
BIN.close(); json.dump(dict(area=[X0,Z0,X1,Z1],layers=LAY,fronts=FR,ids=idt,ids_h=ID.shape[0],parts=TAB),open(OUT+'/city.json','w'))
t=collections.Counter(); n=collections.Counter()
for r in TAB: n[r['kind']]+=1; t[r['kind']]+=r.get('nt',0)+r.get('ng',0)+r.get('nw',0)+(r['n'] if r['kind']=='units' else 0)
print(dict(n),dict(t),os.path.getsize(OUT+'/city.bin')//1000000,'MB atlas',AW,AH)
