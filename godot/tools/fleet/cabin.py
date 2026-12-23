# A cabin for a car that was published without one (or with a plain black box): dashboard, seats, console, door panels and wheel
# of another published car, set to the place of this car's own steering wheel, seat, windscreen and doors. The body stays as its
# author made it. DONORS says where the cabins come from and where things are in them (metres; middle of the car, ground = 0).
# "cabin": {"from": DONOR, "wheel": [ahead, up, to the left], "hip": y, "floor": y, "belt": y, "ws": [x, y] foot of the windscreen, "under": y (of the old shell nothing above this goes), ..}
import os, re, copy, json
import numpy as np
from scipy import ndimage as ndi
import gltf, parts
DONORS={
 "coupe":dict(uid="820a13",fwd="+z",L=4.55,wheel=[0.0,.80,.42],hip=.52,floor=.30,belt=.93,ws=[.60,.90],paint="car-body",cut="wiper|mechanics|Rubber|black-metal",shell=1),
 "suv":dict(uid="5db696",fwd="+z",L=4.45,wheel=[.44,1.04,.38],hip=.70,floor=.38,belt=1.14,ws=[1.08,1.11],paint="^body$|matte|glossy",cut="wiper|mechanics|engine"),
 "tucson":dict(uid="bc6ece",fwd="+z",L=4.63,wheel=[.46,1.06,.37],hip=.70,floor=.36,belt=1.14,ws=[1.06,1.13],paint="CarPaint|door_paint|phong14|phong22|Plastic_Mat|METAL_mat",cut="wiper",mid="phong14"),
 "civic":dict(uid="b9604d",fwd="+z",L=4.18,wheel=[.26,.83,.33],hip=.40,floor=.25,belt=.90,ws=[.86,.88],paint="^Body_MAT$",cut="wiper"),
 "e46":dict(uid="f1b00f",fwd="+z",L=4.492,wheel=[.36,.89,.34],hip=.47,floor=.30,belt=.92,ws=[1.0,.90],paint="Car_Paint|Alu_ext|Window_Border|^Rubber$|Plastic_ext",cut="Wiper|engine|exhaust"),
 "w202":dict(uid="d367d2",fwd="+x",L=4.516,wheel=[.40,.88,.36],hip=.50,floor=.30,belt=.92,ws=[.95,.93],paint="carpaint",cut=""),
 "levin":dict(uid="66dcba",fwd="+z",L=4.245,wheel=[.43,.74,-.32],hip=.45,floor=.27,belt=.86,ws=[.93,.86],paint="^body$|^prastic$|^mekki$|^Ext",cut="wiper"),
 "hakosuka":dict(uid="b00cbb",fwd="+z",L=4.33,wheel=[.50,.66,-.36],hip=.34,floor=.18,belt=.79,ws=[.98,.80],paint="^Body$|^Bumper$|^Parts$|^Wheels$|^Coilover$|^Roll_Cage$|^material$|^Body_Inside$",cut=""),
}
def samples(pc,box,step=.008,seed=2):
    """points spread over the pieces inside a box, with the piece and triangle each belongs to"""
    rng=np.random.default_rng(seed); P=[];O=[];K=[]; lo,hi=np.array(box[0]),np.array(box[1])
    for i,q in enumerate(pc):
        T=q.P[q.I]; k=np.nonzero(((T.max(1)>lo)&(T.min(1)<hi)).all(1))[0]
        if not len(k): continue
        T=T[k]; a=.5*np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1); n=np.minimum((a/step**2).astype(int)+1,60000); r=np.repeat(np.arange(len(k)),n); u=rng.random((len(r),2)); f=u.sum(1)>1; u[f]=1-u[f]
        X=T[r,0]+(T[r,1]-T[r,0])*u[:,:1]+(T[r,2]-T[r,0])*u[:,1:]; ok=((X>lo)&(X<hi)).all(1); P.append(X[ok]); O.append(np.full(ok.sum(),i)); K.append(k[r[ok]])
    return np.vstack(P),np.concatenate(O),np.concatenate(K)
def seen(P,eyes,w=900,near=.02):
    """which points an eye at any of these places sees, looking all around"""
    out=np.zeros(len(P),bool)
    for e in eyes:
        d=P-np.array(e); r=np.linalg.norm(d,axis=1); x=((np.arctan2(d[:,2],d[:,0])/(2*np.pi)+.5)*w).astype(int)%w; y=np.clip(((np.arcsin(np.clip(d[:,1]/np.maximum(r,1e-6),-1,1))/np.pi+.5)*(w//2)).astype(int),0,w//2-1)
        k=x*(w//2)+y; best=np.full(w*(w//2),1e9); np.minimum.at(best,k,r); b=best.reshape(w,w//2); b=np.minimum(b,ndi.minimum_filter(b,3)+.03).reshape(-1); out|=r<b[k]+near
    return out
class Hull:
    """the outside of a car as height maps: from above, from the side and from below"""
    def __init__(s,pc,L,H,W,cell=.02):
        s.c=cell; P,_,_=samples(pc,([-L,-.1,-W],[L,H+1,W]),.011); s.x0=-L/2-.1; nx=int((L+.2)/cell)+1; nz=int((W+.2)/cell/2)+1; ny=int((H+.2)/cell)+1
        ix=np.clip(((P[:,0]-s.x0)/cell).astype(int),0,nx-1); iz=np.clip((np.abs(P[:,2])/cell).astype(int),0,nz-1); iy=np.clip((P[:,1]/cell).astype(int),0,ny-1)
        s.top=np.full((nx,nz),-1.0); np.maximum.at(s.top,(ix,iz),P[:,1]); s.side=np.full((nx,ny),-1.0); np.maximum.at(s.side,(ix,iy),np.abs(P[:,2])); s.bot=np.full((nx,nz),9.0); np.minimum.at(s.bot,(ix,iz),P[:,1])
        s.top=ndi.minimum_filter(ndi.grey_closing(s.top,(5,5)),3); s.side=ndi.minimum_filter(ndi.grey_closing(s.side,(5,5)),3); s.bot=ndi.maximum_filter(ndi.grey_opening(s.bot,(5,5)),3)
    def at(s,m,a,b): return m[np.clip(((a-s.x0)/s.c).astype(int),0,m.shape[0]-1),np.clip((b/s.c).astype(int),0,m.shape[1]-1)]
def eyes(w,hip,z): x,y,l=w; h=hip+.62; return [(x-.45,h,-l),(x-.45,h,l),(x-.35,h-.25,0),(x-1.0,h,0),(x-.25,hip+.1,0),(x-.8,hip+.35,-l*.9),(x-.8,hip+.35,l*.9)]
def donor(src,d):
    sc=gltf.Scene(os.path.join(src,[x for x in sorted(os.listdir(src)) if x.startswith(d['uid']) and os.path.isdir(os.path.join(src,x))][0],'scene.gltf')); pc=sc.pieces; R=parts.FWD[d['fwd']]; nm=lambda q:sc.mats[q.mat].get('name','') if q.mat>=0 else ''
    for q in pc: q.P=q.P@R.T; q.N=(q.N@R.T).astype(np.float32)
    if d.get('size'):
        s_=[q for q in pc if re.search(d['size'],nm(q))]; lo=np.min([q.P.min(0) for q in s_],0); hi=np.max([q.P.max(0) for q in s_],0); e=hi-lo; pc=[q for q in pc if ((q.P.min(0)>lo-e*np.array([.1,.6,.2]))&(q.P.max(0)<hi+e*np.array([.1,.3,.2]))).all()]
    lo=np.min([q.P.min(0) for q in pc],0); hi=np.max([q.P.max(0) for q in pc],0); k=d['L']/(hi[0]-lo[0])
    for q in pc: q.P=(q.P-np.array([(lo[0]+hi[0])/2,lo[1],(lo[2]+hi[2])/2]))*k
    return sc,pc,nm
def inside(sc,pc,nm,d,log):
    """what belongs to the cabin: seen from its seats, not paint nor glass, no headliner and no trim of the windows"""
    x,y,l=d['wheel']; l_=abs(l); box=([x-1.75,.05,-1.1],[x+1.0,1.9,1.1]); P,O,K=samples(pc,box); v=seen(P,eyes(d['wheel'],d['hip'],0)); cnt=[np.bincount(K[(O==i)&v],minlength=len(q.I)) if (O==i).any() else None for i,q in enumerate(pc)]; out=[]; n=0
    for i,q in enumerate(pc):
        m=sc.mats[q.mat] if q.mat>=0 else {}; name=nm(q); path=sc.path[q.node]
        only=bool(d.get('mid') and re.search(d['mid'],name))      # of such a material just the mirror in the middle of the windscreen
        if cnt[i] is None or (re.search(d['paint'],name) and not only) or (d['cut'] and re.search(d['cut'],path+'|'+name)) or re.search('(?i)glass|window',name) or m.get('alphaMode')=='BLEND' and 'glass' in name.lower() or 'KHR_materials_transmission' in m.get('extensions',{}): continue
        c=parts.comps(q.P,q.I); nb=c.max()+1; see=np.bincount(c,cnt[i],nb); T=q.P[q.I]; lo=np.full((nb,3),1e9); hi=-lo; np.minimum.at(lo,c,T.min(1)); np.maximum.at(hi,c,T.max(1)); mid=(lo+hi)/2; az=np.minimum(np.abs(lo[:,2]),np.abs(hi[:,2])); az[(lo[:,2]<0)&(hi[:,2]>0)]=0
        ok=(see>=2)&(mid[:,0]>box[0][0])&(mid[:,0]<box[1][0])&(hi[:,0]<x+1.15)&(np.abs(mid[:,2])<.95)
        above=lo[:,1]>d['belt']-.03; wide=hi[:,2]-lo[:,2]
        ok&=~(above&((az>.42)|(wide>.55)))                       # pillars, headliner
        ok&=~((az>.5)&(hi[:,1]>d['belt']+.17))                    # trims that run up beside a window
        if only: ok&=(lo[:,1]>d['belt']+.15)&(np.abs(mid[:,2])<.12)&(wide<.4)&(lo[:,0]>x-.3)
        # a headliner, pillars and window frames welded to the rest go triangle by triangle: the car has its own roof and pillars
        m=T.mean(1); w_=hi[c,2]-lo[c,2]; big=(w_>.8)|((hi[c]-lo[c])[:,0]>.9); up_=m[:,1]>d['belt']+.05; k=ok[c]&~(big&((up_&(np.abs(m[:,2])>np.where(m[:,0]>x-.25,.42,l_+.22)))|(m[:,1]>d['hip']+.74)|(up_&bool(d.get('shell'))&((hi[c]-lo[c])[:,0]>.9))))
        if k.any(): r=gltf.pick(q,np.nonzero(k)[0]); out.append(r); n+=len(r.I)
    log('   cabin of %s: %d parts, %d triangles'%(d['uid'],len(out),n)); return out
def merge(sc,ds,mark='cab_'):
    """the donor's materials and pictures added to the car's scene; gives (material offset, node offset)"""
    g,h=sc.g,ds.g; ti,ii,si=[len(g.setdefault(k,[])) for k in ('textures','images','samplers')]; mo=len(sc.mats); no=100000+len(sc.path)
    for im in h.get('images',[]): g['images'].append(dict(im,uri=os.path.abspath(os.path.join(ds.dir,im['uri']))))
    g['samplers']+=[dict(s) for s in h.get('samplers',[])]
    for t in h.get('textures',[]):
        t=copy.deepcopy(t)
        if 'source' in t: t['source']+=ii
        if 'sampler' in t: t['sampler']+=si
        w=t.get('extensions',{}).get('EXT_texture_webp')
        if w: w['source']+=ii
        g['textures'].append(t)
    def shift(o):
        if isinstance(o,dict):
            for k,v in o.items():
                if k.endswith('Texture') and isinstance(v,dict) and 'index' in v: v['index']+=ti
                shift(v)
        elif isinstance(o,list): [shift(v) for v in o]
    for m in ds.mats: m=copy.deepcopy(m); shift(m); m['name']=mark+m.get('name',''); sc.mats.append(m)
    for i,p in ds.path.items(): sc.path[no+i]='/cabin'+p
    return mo,no
def fit(sc,pc,cfg,src,L,H,W,w,log):
    """the donor's cabin in this car; pc are the car's own pieces, standing on the ground"""
    c=cfg['cabin']; d=DONORS[c['from']]; ds,dp,nm=donor(src,d); dp=inside(ds,dp,nm,d,log)
    if c.get('not'): r=re.compile(c['not']); dp=[q for q in dp if not r.search(ds.path[q.node]+'|'+nm(q))]
    if c.get('mirror'):                                           # the wheel on the other side
        for q in dp: q.P=q.P*np.array([1,1,-1.0]); q.N=q.N*np.array([1,1,-1],np.float32); q.I=q.I[:,::-1]
    wheel=[x for x in w]; own=[q for q in pc if not any(((q.P-x['c'])[:,[0,1]]**2).sum(1).max()<(x['r']*1.05)**2 for x in wheel)]; h=Hull(own,L,H,W)
    xd,yd,ld=d['wheel']; xt,yt,lt=c['wheel']; ld=abs(ld); lt=abs(lt); A=np.vstack([q.P for q in dp]); zd=np.percentile(np.abs(A[(np.abs(A[:,1]-d['belt']+.12)<.1)&(A[:,0]<xd+.1)&(A[:,0]>xd-.6)][:,2]),99.5); xs=np.linspace(xt-.5,xt+.1,20); zt=np.median(h.at(h.side,xs,np.full(20,c['belt']-.12)))-c.get('skin',.05); sz=np.clip(zt/zd,.84,1.14)
    fx=[(xd-3,xt-3*c.get('back',1.0)),(xd,xt),(d['ws'][0],c['ws'][0]),(d['ws'][0]+1,c['ws'][0]+1)]; fy=[(d['floor']-1,c['floor']-1),(d['floor'],c['floor']),(d['hip'],c['hip']),(d['belt'],c['belt']),(d['belt']+1,c['belt']+1)]
    log('   cabin: width x %.2f, ahead of the wheel %.2f -> %.2f, belt %.2f -> %.2f'%(sz,d['ws'][0]-xd,c['ws'][0]-xt,d['belt'],c['belt'])); pressed=[]
    mo,no=merge(sc,ds); out=[]
    def place(q):
        X=q.P; X=np.stack([np.interp(X[:,0],*zip(*fx)),np.interp(X[:,1],*zip(*fy)),X[:,2]*sz],1); k=parts.comps(q.P,q.I); vb=np.zeros(len(X),int); vb[q.I.reshape(-1)]=np.repeat(k,3); n=k.max()+1; lo=np.full((n,3),1e9); np.minimum.at(lo,vb,X); hi=np.full((n,3),-1e9); np.maximum.at(hi,vb,X)
        hang=(lo[:,1]>c['belt']+.05)&(np.maximum(np.abs(lo[:,2]),np.abs(hi[:,2]))<.35); return X,vb,lo,hi,hang
    low_=0.0
    for q in dp:
        X,vb,lo,hi,hang=place(q); m=hang[vb]
        if m.any(): low_=max(low_,float((X[m,1]-h.at(h.top,X[m,0],np.abs(X[m,2]))+.022).max()))
    log('   cabin: the mirror comes down by %.0f mm'%(1000*low_))
    for q in dp:
        X,vb,lo,hi,hang=place(q); X[:,1]-=np.where(hang[vb],low_,0); lim=h.at(h.top,X[:,0],np.abs(X[:,2]))-.022      # the mirror and what hangs beside it come down together
        lim=np.maximum(lim,c['floor']); p=X[:,1]>lim; pressed.append((X[p,1]-lim[p]).sum()/max(1,len(X))); X[:,1]=np.minimum(X[:,1],lim); X[:,1]=np.maximum(X[:,1],np.minimum(h.at(h.bot,X[:,0],np.abs(X[:,2]))+.012,c['floor']+.02))
        s=h.at(h.side,X[:,0],np.clip(X[:,1],0,None))-.022; s=np.where(s<.3,9,s); X[:,2]=np.sign(X[:,2])*np.minimum(np.abs(X[:,2]),s)
        T=X[q.I].mean(1); keep=T[:,0]>c.get('rear',-9)
        for x in w: keep&=~((np.hypot(T[:,0]-x['c'][0],T[:,1]-x['c'][1])<x['r']+.05)&(T[:,2]*np.sign(x['c'][2])>min(abs(x['z0']),abs(x['z1']))-.05))
        q.P=X; q.mat=q.mat+mo if q.mat>=0 else -1; q.node+=no; q.tag='cab'
        if keep.all(): out.append(q)
        elif keep.any(): out.append(gltf.pick(q,np.nonzero(keep)[0]))
    log('   cabin: pressed under the roof and the bonnet by %.1f mm on average'%(1000*np.mean(pressed))); return out
def clear(sc,pc,more,cfg,log):
    """the plain black box the car had: its own dummy seats, dash and wheel go, and of its shell what would stand in front of the new cabin"""
    c=cfg['cabin']; r=re.compile(c['old']); x,y,l=c['wheel']; nm=lambda q:sc.mats[q.mat].get('name','') if q.mat>=0 else ''; out=[]; gone=cut=0
    P,_,_=samples(more,([x-2,.05,-1.1],[x+1.2,2.4,1.1]),.012); E=eyes(c['wheel'],c['hip'],0); w=700
    def cell(P,e): d=P-np.array(e); q=np.linalg.norm(d,axis=1); return ((np.arctan2(d[:,2],d[:,0])/(2*np.pi)+.5)*w).astype(int)%w*(w//2)+np.clip(((np.arcsin(np.clip(d[:,1]/np.maximum(q,1e-6),-1,1))/np.pi+.5)*(w//2)).astype(int),0,w//2-1),q
    D=[]
    for e in E: k,q=cell(P,e); m=np.full(w*(w//2),1e9); np.minimum.at(m,k,q); D.append(ndi.minimum_filter(m.reshape(w,w//2),3).reshape(-1))
    for q in pc:
        if not r.search(nm(q)): out.append(q); continue
        k=parts.comps(q.P,q.I); n=k.max()+1; T=q.P[q.I]; lo=np.full((n,3),1e9); hi=-lo; np.minimum.at(lo,k,T.min(1)); np.maximum.at(hi,k,T.max(1)); small=(hi[:,0]-lo[:,0]<1.35)&(lo[:,0]>x-1.75)&(hi[:,0]<x+1.0)&(np.maximum(np.abs(lo[:,2]),np.abs(hi[:,2]))<.9)&(hi[:,1]<c['belt']+.62)&(lo[:,1]>.05); ok=~small[k]; gone+=int((~ok).sum())
        if ok.any():
            S,_,K=samples([q],([x-2,.0,-1.2],[x+1.3,2.6,1.2]),.02); f=np.zeros(len(S),bool)
            for e,m in zip(E,D): g,d=cell(S,e); f|=(m[g]<9)&(d<m[g]-.004)&(d>m[g]-.45)
            a=np.bincount(K,minlength=len(q.I)); b=np.bincount(K[f],minlength=len(q.I)); no=(b>c.get('bite',.2)*np.maximum(a,1))&(b>0)&ok&(T.mean(1)[:,1]<c.get('under',9)); cut+=int(no.sum()); ok&=~no
        if ok.all(): out.append(q)
        elif ok.any(): out.append(gltf.pick(q,np.nonzero(ok)[0]))
    log('   old black cabin: %d triangles of its dummies and %d of its shell are gone'%(gone,cut)); return out
def lining(sc,P2,sets,shell,cfg,log):
    """cloth on the inside of a painted shell: a copy of the panels the people in the car see, turned over and set in by some millimetres"""
    c=cfg.get('lining') or cfg.get('cabin') or {}
    if c.get('bare'): return                                      # a racing car shows its bare shell inside
    col=c.get('roof',[.115,.112,.107]); low=c.get('low',[.035,.035,.037]); mo=len(sc.mats)
    for n,k in (('cab_roof',col),('cab_trim',low)): sc.mats.append(dict(name=n,pbrMetallicRoughness=dict(baseColorFactor=[*k,1.0],metallicFactor=0.0,roughnessFactor=.95)))
    body=[(key,i) for key,ids in sets.items() if key[0]!='W' for i in ids if getattr(P2[i],'tag','')!='cab']; pc=[P2[i] for _,i in body]; x,y,l=c['wheel']; box=([x-2.2,.1,-1.2],[x+1.3,3.2,1.2]); P,O,K=samples(pc,box,.007); v=seen(P,eyes(c['wheel'],c['hip'],0),1400); ey=np.array(eyes(c['wheel'],c['hip'],0)); n=0; lo=np.min([q.P.min(0) for q in pc],0); hi=np.max([q.P.max(0) for q in pc],0); hull=Hull(pc,2*max(-lo[0],hi[0]),hi[1],2*max(-lo[2],hi[2])); front=c.get('ws',[c['wheel'][0]+.55,c['belt']])
    for j,(key,i) in enumerate(body):
        q=P2[i]
        if not shell(q): continue
        k=np.unique(K[(O==j)&v]); 
        if not len(k): continue
        T=q.P[q.I[k]]; m=T.mean(1); r=gltf.pick(q,k); r.C=None; r.role=None; T=r.P[r.I]; m=T.mean(1); nn=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); d=ey[np.argmin(np.linalg.norm(m[:,None]-ey[None],axis=2),1)]-m; out_=(nn*d).sum(1)<0; r.I=np.where(out_[:,None],r.I[:,::-1],r.I)
        # the bonnet, the boot lid and the scuttle seen through the windows are the outside of the car and stay paint
        T=r.P[r.I]; m=T.mean(1); nn=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); u_=nn/np.maximum(np.linalg.norm(nn,axis=1),1e-12)[:,None]; outer=(u_[:,1]>.2)&(m[:,1]>hull.at(hull.top,m[:,0],np.abs(m[:,2]))-.05); outer|=(T[:,:,0].max(1)>front[0]-.03)&(m[:,1]>front[1]-.12); outer|=(T[:,:,0].max(1)>front[0]+.25)
        if outer.all(): continue
        r=gltf.pick(r,np.nonzero(~outer)[0])
        T=r.P[r.I]; nn=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); N=np.zeros_like(r.P); [np.add.at(N,r.I[:,e],nn) for e in range(3)]
        u,inv=np.unique(np.round(r.P/2e-4).astype(np.int64),axis=0,return_inverse=True); inv=inv.reshape(-1); S=np.zeros((len(u),3)); np.add.at(S,inv,N); N=S[inv]; N/=np.maximum(np.linalg.norm(N,axis=1),1e-12)[:,None]; r.N=N.astype(np.float32); r.P=r.P+N*.007; r.UV=r.UV1=None; up=r.P[r.I][:,:,1].mean(1)>c['belt']-.02
        for flag,mat in ((up,mo),(~up,mo+1)):
            if flag.any(): t=gltf.pick(r,np.nonzero(flag)[0]); t.mat=mat; t.tag='cab'; P2.append(t); sets[key].append(len(P2)-1); n+=len(t.I)
    log('   lining: %d triangles'%n)
