import sys; sys.path.insert(0,'/tmp/claude-0/s/512271166213/scratchpad/hum/py'); from ren import *; from mk import *; from tank import field; import cv2,json
S='/tmp/claude-0/s/512271166213/scratchpad/hum/'; r=np.load(S+'out/rig.npz'); V=r['V']; A=r['W']; names=list(r['names']); d=np.load(S+'out/body.npz'); F=d['F'][d['G_body']]; FT=d['FT'][d['G_body']]; UV=d['UV']; hf=set(np.load(S+'out/headuv.npz')['fc'].tolist()); ishead=np.array([i in hf for i in d['G_body']]); PJ={k:np.array(v) for k,v in json.load(open(S+'out/P.json')).items()}; Z=2048
armw=A[:,[i for i,n in enumerate(names) if any(k in n for k in('Arm','Hand'))]].sum(1); fl=field(V,armw); fresh()
hidden=(fl[F].min(1)>.0095)|((V[F][:,:,1].mean(1)<1.30)&(armw[F].mean(1)<.3)); show=~hidden&~ishead; u=UV[FT]; hand=(u[:,:,1].mean(1)<.205)&(u[:,:,0].mean(1)>.355)&(u[:,:,0].mean(1)<.775); arms=(~hand)&(armw[F].mean(1)>.5); torso=~hand&~arms; print('faces hand',(show&hand).sum(),'arms',(show&arms).sum(),'torso',(show&torso).sum()); UC=np.zeros((len(F),4,2))
def fit(box,q,uv,rot=False):
    lo=uv.reshape(-1,2).min(0); hi=uv.reshape(-1,2).max(0); k=min((box[2]-box[0])/(hi-lo)[0],(box[3]-box[1])/(hi-lo)[1]); UC[q]=np.stack([box[0]+(uv[...,0]-lo[0])*k,box[1]+(hi[1]-uv[...,1])*k],-1); return k
lh=show&hand&(V[F][:,:,0].mean(1)>0); rh=show&hand&~lh; print('hand px/m-ish',fit((1405,4,2044,650),lh,u[lh]),fit((1405,660,2044,1306),rh,u[rh])); tq=show&torso; print('torso',fit((4,1314,2044,2044),tq,u[tq]))
for sd in(1,-1):   # arms: opened along one line under the arm
    q=np.where(show&arms&(V[F][:,:,0].mean(1)*sd>0))[0]; vi,inv=np.unique(F[q],return_inverse=True); f=inv.reshape(-1,4); me=bpy.data.meshes.new('a'); me.from_pydata(V[vi].tolist(),[],f.tolist()); o=bpy.data.objects.new('a',me); bpy.context.collection.objects.link(o); bpy.context.view_layer.objects.active=o; o.select_set(True)
    ek={}; 
    for i,g in enumerate(q):
        for c in range(4): a,b=F[g][c],F[g][(c+1)%4]; k=(min(a,b),max(a,b)); x=(UV[FT[g][c]],UV[FT[g][(c+1)%4]]) if a<b else (UV[FT[g][(c+1)%4]],UV[FT[g][c]]); ek.setdefault(k,[]).append(np.r_[x])
    n=0
    for e in me.edges:
        k=tuple(sorted((vi[e.vertices[0]],vi[e.vertices[1]]))); l=ek[k]
        if len(l)==2 and np.abs(l[0]-l[1]).max()>1e-4: e.use_seam=True; n+=1
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.unwrap(method='ANGLE_BASED',margin=0); bpy.ops.object.mode_set(mode='OBJECT'); w=np.zeros(len(me.loops)*2); me.uv_layers.active.data.foreach_get('uv',w); w=w.reshape(-1,4,2)
    # upright: the wrist down
    cen=V[F[q]].mean(1); s_=(cen-PJ['LeftArm' if sd>0 else 'RightArm'])@np.array([.7*sd,-.7,.1]); m=w.mean(1); g=np.array([np.polyfit(m[:,0]-m[:,0].mean(),s_,1)[0],np.polyfit(m[:,1]-m[:,1].mean(),s_,1)[0]]); cv=np.cov(m.T); an=np.linalg.lstsq(np.c_[m-m.mean(0),np.ones(len(m))],s_,rcond=None)[0][:2]; an/=np.linalg.norm(an); w=np.stack([w@np.array([-an[1],an[0]]),-(w@an)],-1); 
    e1_=w[:,1]-w[:,0]; e2_=w[:,2]-w[:,0]; a2=(e1_[:,0]*e2_[:,1]-e1_[:,1]*e2_[:,0]).sum(); w[...,0]*=(1 if a2>0 else -1); print('arm',sd,'seam edges',n,'px/m',fit((4,4,694,1306) if sd>0 else (704,4,1394,1306),q,w),'mirrored' if a2<0 else ''); bpy.data.objects.remove(o)
q=np.where(show)[0]; T=np.concatenate([F[q][:,[0,1,2]],F[q][:,[0,2,3]]]); uc=np.concatenate([UC[q][:,[0,1,2]],UC[q][:,[0,2,3]]])/Z; um=np.concatenate([u[q][:,[0,1,2]],u[q][:,[0,2,3]]]); FB=tri(F); N=normals(V,FB)
t2,UV2,(P2,N2,W2,I2)=corners(T,uc,V,N,A,np.arange(len(V))[:,None]); T4=tangents(P2,N2,UV2,t2); J,W=top4(W2); np.savez(S+'out/part_skin.npz',P=P2,N=N2,T4=T4,UV=UV2,T=t2,J=J,W=W); print('skin',len(P2),len(t2))
# frames of the free texture's own layout, to carry its relief over
tm,UVm,(Pm,Nm)=corners(T,np.stack([um[...,0],1-um[...,1]],-1),V,N); TM=tangents(Pm,Nm,UVm,tm); val=np.concatenate([V[T],N[T],TM[tm],um,armw[T][...,None],T4[t2]],-1); im,m=bake(uc*Z,val,Z); pad_=lambda a,n=14:pad(a,m,n)
P=im[...,0:3]; Nn=im[...,3:6]; Nn/=np.maximum(np.linalg.norm(Nn,axis=-1,keepdims=True),1e-6); aw=im[...,12]; muv=im[...,10:12]
tex=lambda p:cv2.imread(p).astype(np.float32)/255
def samp(t,uv): h,w=t.shape[:2]; return cv2.remap(t,(uv[...,0]*w-.5).astype(np.float32),((1-uv[...,1])*h-.5).astype(np.float32),cv2.INTER_CUBIC,borderMode=cv2.BORDER_REPLICATE)
base=samp(tex(S+'as/makehuman_system_assets/skins/young_caucasian_male2/young_lightskinned_male_diffuse2.png'),muv); nm=samp(tex(S+'as/skins02/skins/mindfront_aksel_skin/Aksel_Skin_NRM.png'),muv)[...,::-1]*2-1
hd=tex(S+'out/head0.png'); hm=np.load(S+'out/headmap.npz'); hp=hm['im'][...,4:7]; 
lo_,hi_=hm['lo'],hm['hi']; hq=np.where(ishead)[0]; hv_=F[hq].ravel(); hu_=(UV[FT[hq]].reshape(-1,2)-lo_)/(hi_-lo_); nb_=set(F[~ishead].ravel().tolist()); bd={}
hs=cv2.GaussianBlur(hd*(hm['m']>0)[...,None].astype(np.float32),(0,0),5)/np.maximum(cv2.GaussianBlur((hm['m']>0).astype(np.float32),(0,0),5),1e-3)[...,None]
for v_,(ux,uy) in zip(hv_,hu_):
    if v_ in nb_ and V[v_][1]>1.4: bd[v_]=hs[int(np.clip((1-uy)*2048,0,2047)),int(np.clip(ux*2048,0,2047))]
bp=np.array([V[v] for v in bd]); bc=np.array(list(bd.values())); print('border points',len(bp),'y',bp[:,1].min().round(3),bp[:,1].max().round(3)); clean=bc.max(1)>.5; tgt=np.median(bc[clean],0)*[1.0,.985,1.0]; ref_=(m>0)&(P[...,1]>1.45)&(aw<.6); src=np.median(base[ref_],0); print('skin tone',tgt[::-1].round(3),'free skin',src[::-1].round(3)); g=(tgt/src); lin=base*g; fine=base-cv2.GaussianBlur(base,(0,0),14); mean=np.median(lin[ref_],0); sk=cv2.GaussianBlur(lin,(0,0),14)*.62+mean*.38+fine*g*1.0
ls=np.concatenate([json.dumps and []]) if False else None
rng=np.random.default_rng(4); gr=cv2.GaussianBlur(rng.normal(size=(Z,Z)).astype(np.float32),(0,0),1.1); gr2=cv2.GaussianBlur(rng.normal(size=(Z,Z)).astype(np.float32),(0,0),6); sk*=(1+gr/gr.std()*.018+gr2/gr2.std()*.014)[...,None]
# the neck carries the face's own colours on, the beard thins out below the chin
from scipy.spatial import cKDTree
nz=np.where((m>0)&(P[...,1]>bp[:,1].min()-.085)&(aw<.4)); pt=P[nz]; dd,ii=cKDTree(bp).query(pt,k=6); w_=1/(dd+.004)**2; cl=(bc[ii]*w_[...,None]).sum(1)/w_.sum(1)[:,None]; d0=dd[:,0]; drk=np.clip((tgt@[.114,.587,.299]-cl@[.114,.587,.299])/(tgt@[.114,.587,.299]),0,1); hr=cv2.GaussianBlur(rng.normal(size=(Z,Z)).astype(np.float32),(0,0),.75,sigmaY=2.6); hr/=hr.std(); h_=hr[nz]; wb=np.exp(-(d0/.026)**1.5); fa=np.exp(-(d0/.0135)**1.6); ha=np.clip(drk*1.15*np.clip(fa*1.15+h_*.33*np.sqrt(fa)*np.clip(d0/.004,0,1),0,1),0,.9); cs=np.where(drk[:,None]>.12,tgt*(.9+.1*(1-drk[:,None])),cl); o_=sk[nz]*(1-wb[:,None])+cs*wb[:,None]*(sk[nz]/np.maximum(cv2.GaussianBlur(sk,(0,0),6)[nz],1e-3)); sk[nz]=o_*(1-ha[:,None])+np.array([.075,.08,.09])*ha[:,None]
# ---- ink
def armframe(s):
    A_,E,H=PJ[s+'Arm'],PJ[s+'ForeArm'],PJ[s+'Hand']; un=lambda v:v/np.linalg.norm(v); a1=un(E-A_); a2=un(H-E); f1=un(a2-a1*(a2@a1)); f2=un(-(a1-a2*(a1@a2))); sg=1 if s=='Left' else -1; l1=np.cross(a1,f1)*-sg; l2=np.cross(a2,f2)*-sg; l1=l1 if l1[0]*sg+l1[1]>0 else -l1; l2=l2 if l2@l1>0 else -l2; return A_,E,H,a1,a2,f1,f2,l1,l2
def coords(s,cu,cf):
    A_,E,H,a1,a2,f1,f2,l1,l2=armframe(s); L1=np.linalg.norm(E-A_); L2=np.linalg.norm(H-E); un=lambda v:v/np.linalg.norm(v); k=ss(-.045,.045,(P-E)@un(a1+a2)); s1=(P-A_)@a1; s2=L1+(P-E)@a2; sc=s1*(1-k)+s2*k; c1=un(f1*cu[0]+l1*cu[1]); c2=un(f2*cf[0]+l2*cf[1]); c1=un(c1-a1*(c1@a1)); c2=un(c2-a2*(c2@a2)); r1=np.cross(-a1,c1); r2=np.cross(-a2,c2); x=((P-A_)@r1)*(1-k)+((P-E)@r2)*k; h=((P-A_)@c1)*(1-k)+((P-E)@c2)*k; vis=(Nn@c1)*(1-k)+(Nn@c2)*k; side=P[...,0]*(1 if s=='Left' else -1)>.02; return sc,x,h,vis,side&(m>0)&(aw>.12),L1,L2
z=np.load(S+'out/tat_raw.npz'); i1=z['i1']; H1,W1=i1.shape
sc,x,h,vis,on,L1,L2=coords('Left',(.50,.86),(.30,.95)); b=np.linspace(-.08,L1+L2+.02,60); lo=np.zeros(60); hi=np.zeros(60)
for i,q_ in enumerate(b): g_=on&(np.abs(sc-q_)<.008)&(aw>.6); lo[i],hi[i]=(np.percentile(x[g_],[.5,99.5]) if g_.sum()>50 else (-.05,.05))
lo=np.interp(sc,b,cv2.GaussianBlur(lo[None].astype(np.float32),(0,0),1.5)[0]); hi=np.interp(sc,b,cv2.GaussianBlur(hi[None].astype(np.float32),(0,0),1.5)[0]); t=(x-lo)/np.maximum(hi-lo,1e-4); row=np.interp(sc,[-.068,L1*.5,L1,L1+L2-.012],[0,.29,.5765,1.0]); col_=(.085+t*.80+.04)/1.08; ink=cv2.remap(i1.astype(np.float32),(col_*W1).astype(np.float32),(row*H1).astype(np.float32),cv2.INTER_CUBIC,borderMode=cv2.BORDER_REPLICATE)
def girih(X,Y,cell):   # eight-pointed stars and crosses, bands of bare skin between dark cells
    X=X/cell; Y=Y/cell; fx=X-np.floor(X)-.5; fy=Y-np.floor(Y)-.5; c=np.sqrt(.5); sq=lambda a,b_:np.minimum(np.maximum(np.abs(a),np.abs(b_)),np.maximum(np.abs(a*c+b_*c),np.abs(-a*c+b_*c)))
    s1=sq(fx,fy); a=np.cos(np.pi/8); b_=np.sin(np.pi/8); s2=sq(fx*a+fy*b_,-fx*b_+fy*a); gx=X-np.round(X); gy=Y-np.round(Y); s3=np.abs(gx)+np.abs(gy); lines=np.minimum(np.abs(fx),np.abs(fy)); lines=np.where((s1>.20)&(s1<.355),np.minimum(np.abs(np.abs(fx)-np.abs(fy)*.414),np.abs(np.abs(fy)-np.abs(fx)*.414))*.92,9)
    return np.minimum(np.minimum(np.minimum(np.abs(s1-.354),np.abs(s2-.185)*1.15),np.abs(s3-.17)),lines*1.5)
th=np.arctan2(x-(lo+hi)/2,h); R=.052; X_=th*R; gd=girih(X_+.35*(sc-.2)*0,sc,.056); n1=cv2.GaussianBlur(rng.normal(size=(Z,Z)).astype(np.float32),(0,0),5); n1/=n1.std(); n2=cv2.GaussianBlur(rng.normal(size=(Z,Z)).astype(np.float32),(0,0),1.3); n2/=n2.std(); line=ss(.028,.046,gd); edge=np.exp(-((gd-.050)/.013)**2); pat=line*(.50+.55*np.exp(-gd/.05)*.35+.12*n1+.05*n2)+edge*.22+.06; mk_=ss(.20,.42,vis); ink=ink*mk_+pat*(1-mk_); lim=ss(.22,.40,aw)*ss(-.088,-.074,sc)*(1-ss(L1+L2-.016,L1+L2-.006,sc)); ink=np.where(on,np.clip(ink-.05,0,1)*lim,0)
sc,x,h,vis,on2,L1,L2=coords('Right',(.8,.5),(.86,.50)); i2=np.clip(z['i2']-.10,0,1)*1.15; p0=np.array([322,97.]); p1=np.array([155,976.]); ax=(p1-p0)/np.linalg.norm(p1-p0); mm=.152/np.linalg.norm(p1-p0); rt=np.array([-ax[1],ax[0]])*-1; rt=np.array([ax[1],-ax[0]]); along=(sc-(L1+.055))/mm; acr=(x-.0)/mm; qx=p0[0]+ax[0]*along+rt[0]*acr; qy=p0[1]+ax[1]*along+rt[1]*acr; k2=cv2.remap(i2.astype(np.float32),qx.astype(np.float32),qy.astype(np.float32),cv2.INTER_CUBIC,borderMode=cv2.BORDER_CONSTANT,borderValue=0); box=ss(-40,10,along)*(1-ss(900,960,along))*(1-ss(150,190,np.abs(acr-10)))*ss(.15,.4,vis); ink2=np.where(on2,k2*box,0)
I=np.clip(np.where(on,np.clip(ink,0,1)**.86*1.08,0)+ink2*1.15,0,1)[...,None]; dark=np.array([.120,.105,.098]); out=sk*(1-I*1.0)+(sk*.10+dark*.55)*I
cv2.imwrite(S+'out/skin.png',(np.clip(pad_(out),0,1)*255).astype(np.uint8))
# ---- relief: muscles and veins of the free skin, turned into this layout
n=Nn; t_=im[...,6:9]; w_=np.sign(im[...,9:10]); bt=np.cross(n,t_)*w_; nm/=np.maximum(np.linalg.norm(nm,axis=-1,keepdims=True),1e-6); nm[...,:2]*=.85; ob=t_*nm[...,:1]+bt*nm[...,1:2]+n*nm[...,2:3]; T_=im[...,13:16]; w2=np.sign(im[...,16:17]); B_=np.cross(n,T_)*w2; ts=np.stack([(ob*T_).sum(-1),(ob*B_).sum(-1),(ob*n).sum(-1)],-1); ts[m==0]=[0,0,1]; ts[...,2]=np.maximum(ts[...,2],.2); po=cv2.GaussianBlur(rng.normal(size=(Z,Z)).astype(np.float32),(0,0),.9)-cv2.GaussianBlur(rng.normal(size=(Z,Z)).astype(np.float32),(0,0),2.2); ts=bump(ts,po*.00016,.0005,m); ts=pad(ts,m,14); ts/=np.linalg.norm(ts,axis=-1,keepdims=True); cv2.imwrite(S+'out/skin_n.png',((ts[...,::-1]*.5+.5)*255).astype(np.uint8))
