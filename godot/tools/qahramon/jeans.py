import sys; sys.path.insert(0,'/tmp/claude-0/s/512271166213/scratchpad/hum/py'); from ren import *; from mk import *; from clo import *; import cv2
S='/tmp/claude-0/s/512271166213/scratchpad/hum/'; r=np.load(S+'out/rig.npz'); V=r['V']; A=r['W']; names=list(r['names']); d=np.load(S+'out/body.npz'); FB=tri(d['F'][d['G_body']]); C=S+'as/makehuman_system_assets/clothes/'; SZ=2048
P,uv,f,ft=fit(C+'male_casualsuit01',V); f=np.array(f); ft=np.array(ft); uv=np.array(uv); m=uv[ft][:,:,0].mean(1); m=(m>.36)&(m<.712)&(P[f][:,:,1].min(1)<1.004); f=f[m]; ft=ft[m]; print('jeans faces',len(f))
isl=(uv[ft][:,:,1].mean(1)>.505).astype(int); 
def island(k): u=uv[np.unique(ft[isl==k])]; return u.min(0)-.003,u.max(0)+.003
box=[island(0),island(1)]; k=max(max((b[1]-b[0])[1] for b in box)/1390,max((b[1]-b[0])[0] for b in box)/1022)   # uv per pixel
print('px per old px',(1/2048)/k)
u=uv[ft].copy(); w=np.zeros_like(u)
for i in(0,1): q=isl==i; w[q]=np.stack([(u[q][...,0]-box[i][0][0])/k+i*1025+1,(box[i][1][1]-u[q][...,1])/k+1],-1)/SZ
def warp(img,interp=cv2.INTER_CUBIC):
    out=np.zeros((SZ,SZ,3),np.float32); n=img.shape[0]
    for i in(0,1):
        X,Y=np.meshgrid(np.arange(1023)+.5,np.arange(1396)+.5); a=box[i][0][0]+(X-1)*k; b=box[i][1][1]-(Y-1)*k; out[:1396,i*1025:i*1025+1023]=cv2.remap(img.astype(np.float32),(a*n-.5).astype(np.float32),((1-b)*n-.5).astype(np.float32),interp)
    return out
# looser: away from the leg's middle line, straight down to the shoe
T=tri(f); N=normals(P,T); y=P[:,1]; E=np.unique(np.sort(np.concatenate([T[:,[0,1]],T[:,[1,2]],T[:,[2,0]]]),1),axis=0); deg=np.bincount(E.ravel(),minlength=len(P)).clip(1)
def smooth(a,n):
    for _ in range(n): q=np.zeros_like(a); np.add.at(q,E[:,0],a[E[:,1]]); np.add.at(q,E[:,1],a[E[:,0]]); a=.5*a+.5*q/deg[:,None]
    return a
Ns=smooth(N,14); Ns[:,1]=0; Ns/=np.maximum(np.linalg.norm(Ns,axis=1),.35)[:,None]; am=np.interp(y,[.08,.20,.35,.52,.72,.84,.92,1.0,1.1],[.021,.021,.022,.019,.017,.014,.009,.003,0]); inner=ss(.0,.035,np.abs(P[:,0])); P=P+Ns*(am*(.35+.65*inner))[:,None]
# never into the leg
(q,),D=nearest(P,V,FB,V); 
for _ in range(3): 
    (q,),D=nearest(P,V,FB,V); NB=normals(V,FB); (nb,),_=nearest(P,V,FB,NB); P=P+nb*np.maximum(.005-D,0)[:,None]*(D>-.03)[:,None]
N=normals(P,T)
np.savez(S+'out/jeans_geo.npz',P=P,T=T)
# hems: cloth thickness at the bottom
(W,),_=nearest(P,V,FB,A); W=smooth(W,3); tw=[i for i,n in enumerate(names) if 'Hand' in n or 'Arm' in n]; W[:,tw]=0
# below the knee the cloth follows the shin, not the foot
for s in('Left','Right'): b=sum(W[:,names.index(s+x)] for x in('Foot','ToeBase')); 
for s in('Left','Right'):
    for x in('Foot','ToeBase'): W[:,names.index(s+'Leg')]+=W[:,names.index(s+x)]*.85; W[:,names.index(s+x)]*=.15
W/=W.sum(1)[:,None]; uc=np.concatenate([w[:,[0,1,2]],w[:,[0,2,3]]])
sP,suv,sf,sft=fit(C+'shoes06',V); sf=np.array(sf); sft=np.array(sft); suv=np.array(suv); yy=sP[sf][:,:,1].max(1); piece=suv[sft][:,:,0].min(1); sock=(suv[sft][:,:,0].mean(1)>.78)&(suv[sft][:,:,1].mean(1)<.15); sf=sf[~sock]; sft=sft[~sock]; ST=tri(sf); print('shoe faces',len(sf)); SB=645
su=suv[sft]; su=np.stack([su[...,0]*SB,1400+(1-su[...,1])*SB],-1)/SZ; suc=np.concatenate([su[:,[0,1,2]],su[:,[0,2,3]]]); (SW,),_=nearest(sP,V,FB,A); SW=SW/SW.sum(1)[:,None]
AO=shade(P,N,(np.vstack([P,sP]),np.vstack([T,ST+len(P)])),dist=.25); SN=normals(sP,ST); SA=shade(sP,SN,(np.vstack([P,sP,[[-3,0,-3],[3,0,-3],[3,0,3],[-3,0,3]]]),np.vstack([T,ST+len(P),np.array([[0,1,2],[0,2,3]])+len(P)+len(sP)])),dist=.3)
AP=np.vstack([P,sP]); AT=np.vstack([T,ST+len(P)]); AN=np.vstack([N,SN]); AW=np.vstack([W,SW]); AUC=np.vstack([uc,suc]); AA=np.r_[AO,SA]
a,m=bake(AUC*SZ,AA[AT][...,None],SZ); ao=cv2.GaussianBlur(pad(a[...,0],m,10),(0,0),2)
# colours: charcoal denim, dark shoes with a pale sole
j=cv2.imread(C+'male_casualsuit01/male_casualsuit01_diffuse.png'); J=warp(j)/255; g=J@[.114,.587,.299]; mean=g[:1396][m[:1396]>0].mean(); g=(g-mean)*1.12+mean*.70; col=np.stack([g*1.03,g*1.0,g*.985],-1); s=cv2.imread(C+'shoes06/shoes06_diffuse.png'); mk_=np.zeros(s.shape[:2],np.uint8); cv2.ellipse(mk_,(493,831),(26,14),0,0,360,255,-1); s=cv2.inpaint(s,mk_,6,cv2.INPAINT_TELEA); s=cv2.resize(s,(SB,SB),interpolation=cv2.INTER_AREA).astype(np.float32)/255; hsv=cv2.cvtColor(s,cv2.COLOR_BGR2HSV); sg=s@[.114,.587,.299]; blue=ss(.35,.6,hsv[...,1]); blue=cv2.medianBlur((blue*255).astype(np.uint8),15).astype(np.float32)/255; sg=sg*(1-blue)*.80+blue*(np.minimum(s.max(-1),.62)*.15+.012); col[1400:1400+SB,:SB]=np.stack([sg*.97,sg,sg*1.02],-1); 
col=pad(col,m,10); lin=np.clip(col,0,1); lin*=(.42+.58*np.clip(ao*1.25,0,1))[...,None]; cv2.imwrite(S+'out/cloth.png',(np.clip(lin,0,1)*255).astype(np.uint8))
nm=warp(cv2.imread(C+'male_casualsuit01/male_casualsuit01_normal.png'))/255*2-1; nm=nm[...,::-1].copy(); lum=cv2.GaussianBlur(g.astype(np.float32),(0,0),1.2)-cv2.GaussianBlur(g.astype(np.float32),(0,0),9); nm[1396:]=[0,0,1]; nm[m==0]=[0,0,1]; nm[...,:2]*=1.0; nm=bump(nm,lum*.0045,.0011,m); sl=np.zeros((SZ,SZ),np.float32); sl[1400:1400+SB,:SB]=cv2.GaussianBlur(sg.astype(np.float32),(0,0),1); nm=bump(nm,sl*.0016,.0006,m); nm/=np.linalg.norm(nm,axis=-1,keepdims=True); cv2.imwrite(S+'out/cloth_n.png',((nm[...,::-1]*.5+.5)*255).astype(np.uint8))
kp=AP[AT][:,:,1].min(1)<.984; AT=AT[kp]; AUC=AUC[kp]; t2,UV,(P2,N2,W2)=corners(AT,AUC,AP,AN,AW); T4=tangents(P2,N2,UV,t2); Jn,Wt=top4(W2); np.savez(S+'out/part_cloth.npz',P=P2,N=N2,T4=T4,UV=UV,T=t2,J=Jn,W=Wt); print('cloth',len(P2),len(t2))
