# gveg.py GAME : the trees the photographs caught in the scans of the monuments (dark lumps, hollow underneath) are taken
# out of them. Prints where the tall ones stood; writes scan.bin/json (originals: scan_veg.bin/json)
import json,sys,os,shutil,numpy as np
from PIL import Image
from scipy import ndimage as nd
Image.MAX_IMAGE_PIXELS=None
G=sys.argv[1];B=G+'/bin/';DRY='--dry' in sys.argv
if not os.path.exists(B+'scan_veg.bin'):
    shutil.copy(B+'scan.bin',B+'scan_veg.bin');shutil.copy(B+'scan.json',B+'scan_veg.json')
d=json.load(open(B+'scan_veg.json'));f=np.fromfile(B+'scan_veg.bin',np.uint8);FL={q['name']:q for q in json.load(open(B+'floor.json'))}
g=lambda p,k,t,w:np.frombuffer(f[p[k][0]:p[k][0]+p[k][1]].tobytes(),t).reshape(-1,w).copy()
IM={r:np.asarray(Image.open(f'{G}/tex/scan{r}.webp').convert('RGB')) for r in(2048,1024)}
P=d['parts'];A=[dict(p=g(p,'p','<f4',3)+np.array(p['o'],np.float32),n=g(p,'n','<f4',3),uv=g(p,'uv','<f4',2),col=g(p,'col',np.uint8,4),i=g(p,'i','<i4',3)) for p in P]
trees=[];plant=[]
LUMPS=[('goramir',262,297,496,531)]                  # black pieces the photographs left by the kerb
for mon in('registan','goramir','bibixonim'):
    J=[j for j,p in enumerate(P) if p['mon']==mon];q=FL[mon];H=np.array(q['h'],np.float32).reshape(q['d'],q['w']);H[H<-900]=np.nan;H=np.where(np.isfinite(H),H,np.nanmedian(H));H=nd.median_filter(H,15)
    GN=[];DK=[];C=[];VG=[];HT=[];AR=[];WL=[]
    for j in J:
        a=A[j];r=P[j]['res'];nx=d['lay'][str(r)][0];im=IM[r];l=P[j]['layer'];t=a['p'][a['i']];uv=a['uv'][a['i']];S=[]
        for w in((1/3,1/3,1/3),(.7,.15,.15),(.15,.7,.15),(.15,.15,.7)):
            u=(uv*np.array(w)[None,:,None]).sum(1)%1;y=(u[:,1]*r).astype(int).clip(0,r-1)+l//nx*r;x=(u[:,0]*r).astype(int).clip(0,r-1)+l%nx*r;S.append(im[y,x].astype(np.float32))
        s=np.mean(S,0);c=t.mean(1);ar=np.linalg.norm(np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]),axis=1)/2
        ix=(c[:,0]-q['x0']).astype(int).clip(0,q['w']-1);iz=(c[:,2]-q['z0']).astype(int).clip(0,q['d']-1);h=c[:,1]-H[iz,ix];R,G_,B_=s.T;lum=s.mean(1)
        veg=(G_>R*.97)&(G_>B_*1.10)|(lum<34)&(G_>=R*.93)&(G_>=B_);dark=lum<40;wall=(R>G_*1.06)&(lum>60)|(B_>G_*1.0)&(lum>48)
        DK.append(dark);GN.append(G_>R*1.0);C.append(c);VG.append(veg&(a['col'][a['i'][:,0],0]>0));HT.append(h);AR.append(ar);WL.append(wall)
    c,v,h,ar,wl,dk=map(np.concatenate,(C,VG,HT,AR,WL,DK))
    for m0,x0_,x1_,z0_,z1_ in LUMPS:
        if m0==mon:
            b_=(c[:,0]>x0_)&(c[:,0]<x1_)&(c[:,2]>z0_)&(c[:,2]<z1_);v|=b_&dk;wl&=~(b_&dk)
    k=1.0;o=c.min(0)-3;ix=((c-o)/k).astype(int);n=ix.max(0)+4;fl=np.ravel_multi_index(ix.T,n);hi=h>.35
    va=np.bincount(fl,ar*v*hi,n.prod()).reshape(n);al=np.bincount(fl,ar*hi,n.prod()).reshape(n);wa=np.bincount(fl,ar*wl*hi,n.prod()).reshape(n)
    s=lambda a_:nd.uniform_filter(a_,3);core=(s(va)>.55*s(al))&(s(wa)<.22*s(al))&(al>0);lab,m=nd.label(nd.binary_dilation(core,np.ones((3,3,3))));area=np.bincount(lab.ravel(),va.ravel());ok=area>6;ok[0]=False
    L_=lab.ravel()[fl];low=np.full(m+1,99.);np.minimum.at(low,L_[hi],h[hi]);ok&=low<1.6;zone=ok[lab]          # (what grows on roofs and walls belongs to them)
    gone=zone.ravel()[fl]&hi&(~wl|(s(wa).ravel()[fl]<.12*s(al).ravel()[fl]))
    # tall ones: a tree of the game's own there
    for b in np.flatnonzero(ok):
        m_=(lab.ravel()[fl]==b)&gone
        if not m_.any():continue
        top=h[m_].max();e=c[m_];wd=np.ptp(e[:,0]),np.ptp(e[:,2])
        if area[b]>25:print(mon,'clump',b,'area',round(area[b]),'top',round(float(top),1),'mid',e.mean(0).round(1),'size',[round(float(x),1) for x in wd])
        trees.append([mon,round(float(area[b]),1),round(float(top),2),*[round(float(x),2) for x in e.mean(0)],*[round(float(x),2) for x in wd]])
    # where the tall ones stood: the tops of what was taken out, five metres and more apart
    W_,D_=q['w'],q['d'];x_=(c[:,0]-q['x0']).astype(int).clip(0,W_-1);z_=(c[:,2]-q['z0']).astype(int).clip(0,D_-1)
    top=np.zeros((D_,W_));np.maximum.at(top,(z_[gone],x_[gone]),h[gone]);st=np.zeros((D_,W_));kp=~gone&(h>1.0);np.maximum.at(st,(z_[kp],x_[kp]),h[kp]);st=nd.maximum_filter(st,3)
    sm=nd.gaussian_filter(top,1.2);R_=9;pk=(sm==nd.maximum_filter(sm,R_))&(nd.maximum_filter(top,3)>3.6)&(st<.1)
    for z0_,x0_ in np.argwhere(pk):plant.append([mon,x0_+q['x0']+.5,z0_+q['z0']+.5,float(H[z0_,x0_]),float(nd.maximum_filter(top,3)[z0_,x0_])])
    print(mon,'to plant',int(pk.sum()))
    if mon=='registan':
        # what stands alone on the lawns and the square (stumps, stalls, heaps, spikes): out with it, the ground is made good below
        ex=np.concatenate([np.ptp(A[j]['p'][A[j]['i']][:,:,1],axis=1) for j in J]);tp=np.concatenate([A[j]['p'][A[j]['i']][:,:,1].max(1) for j in J])-H[z_,x_]
        occ=np.zeros((D_,W_),bool);up_=(tp>.35)&~gone;occ[z_[up_],x_[up_]]=True;lb,nl=nd.label(occ,np.ones((3,3)));cn=np.bincount(lb.ravel());hm=nd.maximum_filter1d(np.zeros(1),1) if 0 else np.zeros(nl+1);np.maximum.at(hm,lb[z_[up_],x_[up_]],tp[up_])
        small=(cn<170)&(hm<9);small[0]=False;kill=up_&small[lb[z_,x_]]&(h<9);print(mon,'standing alone',int(small.sum()),'triangles',int(kill.sum()),'largest kept',sorted(cn[1:][~small[1:]])[-6:],'smallest kept',sorted(cn[1:][~small[1:]])[:6])
        wn=np.zeros((D_,W_),bool);wn[z_[wl&(h>1.2)&~kill],x_[wl&(h>1.2)&~kill]]=True;wn=nd.binary_dilation(wn)
        kill|=~gone&(v|dk)&(tp>.25)&(h<2.6)&(ex>.25)&~wn[z_,x_];print(mon,'with the spikes',int(kill.sum()));gone|=kill
    near=np.zeros((D_,W_),bool);near[z_[gone],x_[gone]]=True;near=nd.binary_dilation(near,iterations=2);sf=np.zeros(len(c),bool);sf[near[z_,x_]&~gone&(h<1.3)&(v|dk)]=True;k0=0;fl_=0
    for j in J:
        n_=len(A[j]['i']);t=np.unique(A[j]['i'][sf[k0:k0+n_]].ravel());k0+=n_;p=A[j]['p'];ix_=(p[t,0]-q['x0']).astype(int).clip(0,W_-1);iz_=(p[t,2]-q['z0']).astype(int).clip(0,D_-1);hh=p[t,1]-H[iz_,ix_];t=t[(hh>.04)&(hh<1.5)];ix_=(p[t,0]-q['x0']).astype(int).clip(0,W_-1);iz_=(p[t,2]-q['z0']).astype(int).clip(0,D_-1)
        # (all corners at one place go down together)
        if len(t):
            key=lambda a_:np.round(a_/.02).astype(np.int64)@np.array([1,1000003,1000003*1000003%2147483647]);s_=np.isin(key(p),key(p[t]));ix_=(p[s_,0]-q['x0']).astype(int).clip(0,W_-1);iz_=(p[s_,2]-q['z0']).astype(int).clip(0,D_-1);p[s_,1]=H[iz_,ix_]+.02;A[j]['n'][s_]=(0,1,0);fl_+=int(s_.sum())
    print(mon,'stubs pressed flat',fl_)
    # the ground that lay in the trees' shade is black in the photographs, or was never seen: lawn (Registan) or paving
    C2=[];k0=0;pt=0
    zone2=nd.binary_dilation(near,iterations=2);lawn=mon=='registan'
    # lawn where the ground around is green, paving elsewhere
    gn=np.concatenate(GN);lit=(np.abs(h)<.35)&~gone&~dk;la=np.zeros((D_,W_));lg=np.zeros((D_,W_));np.add.at(la,(z_[lit],x_[lit]),ar[lit]);np.add.at(lg,(z_[lit&gn],x_[lit&gn]),ar[lit&gn]);ld=np.zeros((D_,W_));np.add.at(ld,(z_[dk&~wl&(np.abs(h)<.5)],x_[dk&~wl&(np.abs(h)<.5)]),ar[dk&~wl&(np.abs(h)<.5)])
    LW=nd.gaussian_filter(lg+.35*ld,3)>.36*(nd.gaussian_filter(la+ld,3)+1e-6);print(mon,'lawn cells',int(LW.sum()))
    for j in J:
        a=A[j];n_=len(a['i']);sl=slice(k0,k0+n_);k0+=n_;t=a['p'][a['i']];cc_=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]);up=np.abs(cc_[:,1])>.7*np.linalg.norm(cc_,axis=1);hh=t[:,:,1].mean(1)-H[z_[sl],x_[sl]];f_=up&(np.abs(hh)<(1.2 if lawn else .5))&(lawn|zone2[z_[sl],x_[sl]])&~gone[sl]
        for m0,x0_,x1_,z0_,z1_ in LUMPS:
            if m0==mon:ce=t.mean(1);bx=(ce[:,0]>x0_-6)&(ce[:,0]<x1_+6)&(ce[:,2]>z0_)&(ce[:,2]<z1_+6)&(hh<1.0)&dk[sl]&~gone[sl]
        if mon!='goramir':bx=np.zeros(n_,bool)
        m_=(f_&dk[sl]&~wl[sl])|bx;v_=np.unique(a['i'][m_].ravel());a['col'][v_,0]=0;pt+=len(v_)
        if lawn:vl=v_[LW[(a['p'][v_,2]-q['z0']).astype(int).clip(0,D_-1),(a['p'][v_,0]-q['x0']).astype(int).clip(0,W_-1)]];a['col'][vl,1]=0
        nn_=a['n'][a['i'][:,0]];g0=np.sign((cc_[:400]*nn_[:400]).sum());u_=up&(cc_[:,1]*g0>0)&(np.abs(hh)<.8)&~gone[sl];tt=t[u_];ar2=np.linalg.norm(cc_[u_],axis=1)/2;kk=np.maximum(4,np.ceil(ar2*150)).astype(int);i_=np.repeat(np.arange(len(tt)),kk);r_=np.random.default_rng(3).random((len(i_),2));o_=r_.sum(1)>1;r_[o_]=1-r_[o_];C2.append(tt[i_,0]+(tt[i_,1]-tt[i_,0])*r_[:,:1]+(tt[i_,2]-tt[i_,0])*r_[:,1:])
    C2=np.concatenate(C2);sub=np.zeros((D_*4,W_*4),bool);sub[((C2[:,2]-q['z0'])*4).astype(int).clip(0,4*D_-1),((C2[:,0]-q['x0'])*4).astype(int).clip(0,4*W_-1)]=True
    HR=np.array(q['h'],np.float32).reshape(D_,W_);H0=HR>-900;HR=np.where(H0,HR,np.nan);j_=nd.distance_transform_edt(~H0,return_distances=False,return_indices=True);HR=HR[tuple(j_)];HR=nd.median_filter(HR,3)
    full=sub.reshape(D_,4,W_,4).all((1,3));hole=nd.binary_dilation(~full&H0)&H0;rim=nd.binary_dilation(H0,iterations=4)&~H0;hole|=rim
    qz,qx=np.nonzero(hole[:-1,:-1]);w1=W_+1;nn=np.stack([qz*w1+qx,qz*w1+qx+1,(qz+1)*w1+qx+1,(qz+1)*w1+qx],1);tr=np.concatenate([nn[:,[0,1,2]],nn[:,[0,2,3]]]);us,iv=np.unique(tr,return_inverse=True);iv=iv.reshape(-1,3)
    gx_,gz_=us%w1,us//w1;Yh=nd.map_coordinates(HR,[gz_-.5,gx_-.5],order=1,mode='nearest');
    # past the edge of the scan the patch runs on under the city's own ground
    LD=np.load(os.path.dirname(G)+'/tmpl/land.npy');hy=nd.map_coordinates(LD,[(gz_+q['z0']+1600)/20,(gx_+q['x0']+2600)/20],order=1);H1=nd.binary_erosion(H0,iterations=2,border_value=1);inn=H1[np.minimum(gz_,D_-1),np.minimum(gx_,W_-1)];Yh=np.where(inn,Yh-.05,np.minimum(Yh-.05,hy-.10));vv=np.stack([gx_+q['x0'],Yh,gz_+q['z0']],1).astype(np.float32);co=np.full((len(us),4),255,np.uint8);co[:,0]=0
    if lawn:co[LW[np.minimum(gz_,D_-1),np.minimum(gx_,W_-1)],1]=0
    bj=min(J,key=lambda j:np.hypot(*(np.array(P[j]['o'])[[0,2]]-[vv[:,0].mean(),vv[:,2].mean()]))) if len(us) else J[0]
    fill=None
    if len(us):
        a=A[bj];t_=a['p'][a['i'][:400]];agree=np.sign((np.cross(t_[:,1]-t_[:,0],t_[:,2]-t_[:,0])*a['n'][a['i'][:400,0]]).sum());f1=np.cross(vv[iv[0,1]]-vv[iv[0,0]],vv[iv[0,2]]-vv[iv[0,0]])[1]
        if np.sign(f1)!=agree:iv=iv[:,::-1]
        fill=(bj,vv,co,iv)
    print(mon,'ground made good: corners',pt,'holes m2',int(hole.sum()))
    k0=0
    for j in J:
        n_=len(A[j]['i']);A[j]['i']=A[j]['i'][~gone[k0:k0+n_]];k0+=n_
    if fill:
        bj,vv,co,iv=fill;a=A[bj];b_=len(a['p']);A[bj]=dict(p=np.concatenate([a['p'],vv]),n=np.concatenate([a['n'],np.tile(np.array([[0,1,0]],np.float32),(len(vv),1))]),uv=np.concatenate([a['uv'],np.zeros((len(vv),2),np.float32)]),col=np.concatenate([a['col'],co]),i=np.concatenate([a['i'],(iv+b_).astype(a['i'].dtype)]))
    print(mon,'triangles',len(c),'gone',int(gone.sum()),'area',round(float(ar[gone].sum())),'of',round(float(ar.sum())))
json.dump(trees,open(G+'/../tmpl/scan_trees.json','w'))
if not DRY:
    out=open(B+'scan.bin','wb')
    def put(a):a=np.ascontiguousarray(a);o=out.tell();out.write(a.tobytes());return [o,a.nbytes]
    for p,a in zip(P,A):
        o=np.array(p['o'],np.float32);used,inv=np.unique(a['i'].ravel(),return_inverse=True);p.update(p=put((a['p'][used]-o).astype('<f4')),n=put(a['n'][used].astype('<f4')),uv=put(a['uv'][used].astype('<f4')),col=put(a['col'][used]),i=put(inv.ravel().astype('<i4')),nv=len(used),nt=len(a['i']))
    out.close();json.dump(d,open(B+'scan.json','w'))

    # trees of the game's own in their place
    if not os.path.exists(B+'trees_scan.bin'):shutil.copy(B+'trees.bin',B+'trees_scan.bin')
    T=np.fromfile(B+'trees_scan.bin','<f4').reshape(-1,13);r=np.random.default_rng(7);N=[]
    for mon,x,z,y,t in plant:
        if np.hypot(T[:,1]-x,T[:,3]-z).min()<4.5:continue
        v=int(r.integers(2))+(8 if t<6.5 else 6);k=np.clip(t/(7.0 if t<6.5 else 9.5),.62,1.3)*r.uniform(.94,1.06);step=int(r.integers(4))*4
        N.append([v,x+r.uniform(-.4,.4),y-.05,z+r.uniform(-.4,.4),step*np.pi/8,k,k*r.uniform(.95,1.08),step,r.random(),1.0,.25,{6:9,7:10,8:11,9:12}[v],0])
    np.concatenate([T,np.array(N,'<f4')]).astype('<f4').tofile(B+'trees.bin');print('PLANTED',len(N),'of',len(plant))
