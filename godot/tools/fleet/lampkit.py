# What is behind the lens of a lamp, for cars whose lamps were published as a milky shell, a flat grey plate or an empty hole:
# the lens keeps its published outline and becomes clear, and behind it come a dark housing, chrome bowls with a bulb, projectors
# and light bars. Metres in the car's own frame (x ahead, y up, z to the right); every entry is made for both sides.
# "lampkit": [{"lens": MATERIAL, "box": [x0,x1,y0,y1,z0,z1], "gone": MATERIAL.., "units": [[kind, y, z, r], ["bar", y0, z0, y1, z1, h]], "rear": 1}]; "cover": RIM MATERIAL draws the lens over an opening that has none
import re
import numpy as np
import gltf, parts
MATS=dict(lamp_bowl=([.95,.95,.95],1.0,.10),lamp_chrome=([.78,.78,.80],1.0,.16),lamp_house=([.022,.022,.024],0.0,.32),lamp_silver=([.42,.42,.44],.85,.36),lamp_ball=([.012,.014,.020],0.0,.03),lamp_bulb=([.95,.93,.88],0.0,.12),lamp_amber=([.78,.24,.02],0.0,.14),
 lamp_red=([.42,.008,.010],0.0,.12),lamp_redhouse=([.16,.004,.006],.2,.30))
def make(sc,name):
    for i,m in enumerate(sc.mats):
        if m.get('name')==name: return i
    if name=='lamp_lens': m=dict(name=name,alphaMode='BLEND',pbrMetallicRoughness=dict(baseColorFactor=[.80,.86,.90,.10],metallicFactor=0.0,roughnessFactor=.04))
    elif name=='lamp_smoke': m=dict(name=name,alphaMode='BLEND',pbrMetallicRoughness=dict(baseColorFactor=[.03,.03,.035,.38],metallicFactor=0.0,roughnessFactor=.04))
    elif name=='lamp_redlens': m=dict(name=name,alphaMode='BLEND',pbrMetallicRoughness=dict(baseColorFactor=[.50,.006,.010,.66],metallicFactor=0.0,roughnessFactor=.05))
    else: c,me,ro=MATS[name]; m=dict(name=name,doubleSided=True,pbrMetallicRoughness=dict(baseColorFactor=[*c,1.0],metallicFactor=me,roughnessFactor=ro))
    sc.mats.append(m); return len(sc.mats)-1
def smooth(P,I,crease=50):
    """normals that round what bends less than the crease; corners sharper than that stay sharp"""
    T=P[I]; n=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); a=np.linalg.norm(n,axis=1); u=n/np.maximum(a,1e-15)[:,None]; w=np.minimum(a,np.percentile(a,90) if len(a) else 1)
    _,v=np.unique(np.round(P/2e-4).astype(np.int64),axis=0,return_inverse=True); v=v.reshape(-1)[I]; F=np.tile(np.arange(len(I)),3); V=v.T.reshape(-1); o=np.argsort(V,kind='stable'); V,F=V[o],F[o]; st=np.r_[0,np.nonzero(np.diff(V))[0]+1,len(V)]; N=np.zeros((len(I),3,3)); c=np.cos(np.radians(crease)); corner=np.argsort(o)
    cn=np.zeros((len(V),3))
    for s,e in zip(st[:-1],st[1:]):
        f=F[s:e]; g=(u[f]@u[f].T)>c; cn[s:e]=g@(u[f]*w[f][:,None])
    cn/=np.maximum(np.linalg.norm(cn,axis=1),1e-15)[:,None]; N=cn[corner].reshape(3,len(I),3).transpose(1,0,2)
    return N
def soft(q,crease=45):
    """the same piece with rounded normals (its facets were published flat)"""
    N=smooth(q.P,q.I,crease); f=q.I.reshape(-1); K=np.hstack([f[:,None],np.round(N.reshape(-1,3)*500).astype(np.int64)]); _,i,inv=np.unique(K,axis=0,return_index=True,return_inverse=True); r=gltf.pick(q,np.arange(len(q.I))); idx=f[i]
    for a in ('P','UV','UV1','C'):
        v=getattr(q,a,None); setattr(r,a,None if v is None else v[idx])
    r.N=N.reshape(-1,3)[i].astype(np.float32); r.I=inv.reshape(-1,3); return r
def piece(like,P,I,mat,role=None):
    q=gltf.pick(like,np.arange(1)); q.P=np.asarray(P,float); q.I=np.asarray(I,int); q.UV=q.UV1=q.C=None; q.N=np.zeros((len(q.P),3),np.float32); q.mat=mat; q.role=role; q.tag='kit'; return soft(q,48)
def turn(prof,c,ax,n=30):
    """a round thing from its outline [(along the axle, radius)..]"""
    ax=np.array(ax,float); ax/=np.linalg.norm(ax); u=np.cross(ax,[0,1,0]); u/=np.linalg.norm(u); v=np.cross(u,ax); t=np.linspace(0,2*np.pi,n,endpoint=False); P=[]; I=[]
    for a,r in prof: P.append(np.array(c)+ax*a+r*(np.cos(t)[:,None]*u+np.sin(t)[:,None]*v))
    for k in range(len(prof)-1):
        for i in range(n): j=(i+1)%n; a,b,c_,d=k*n+i,k*n+j,(k+1)*n+i,(k+1)*n+j; I+=[[a,b,d],[a,d,c_]]
    P=np.vstack(P); I=np.array(I); T=P[I]; ok=np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1)>1e-10; return P,I[ok]
def build(sc,P2,sets,kits,log):
    nm=lambda q:sc.mats[q.mat].get('name','') if q.mat>=0 else ''
    def boxes(q,box):
        l=parts.comps(q.P,q.I); n=l.max()+1; T=q.P[q.I]; lo=np.full((n,3),1e9); hi=-lo; np.minimum.at(lo,l,T.min(1)); np.maximum.at(hi,l,T.max(1)); return l,lo,hi
    for k in kits:
        b=np.array(k['box'],float); rear=k.get('rear',0); fw=-1 if rear else 1; lens={1:[],-1:[]}; host={}
        rx=re.compile(k['lens']) if k.get('lens') else None; gone=re.compile(k['gone']) if k.get('gone') else None; n0=n1=0
        for key in [x for x in sets if x[0]!='W']:
            for i in list(sets[key]):
                q=P2[i]; a=nm(q)
                if getattr(q,'tag','') in('kit','cab') or not((rx and rx.search(a)) or (gone and gone.search(a))): continue
                T=q.P[q.I]; m=T.mean(1); az=np.abs(m[:,2])
                if k.get('faces') and rx and rx.search(a): sel=(m[:,0]>b[0])&(m[:,0]<b[1])&(m[:,1]>b[2])&(m[:,1]<b[3])&(az>b[4])&(az<b[5])
                else:
                    l,lo,hi=boxes(q,b); mid=(lo+hi)/2; one=(lo[:,2]*hi[:,2]>-1e-4); zi=np.minimum(np.abs(lo[:,2]),np.abs(hi[:,2])); zo=np.maximum(np.abs(lo[:,2]),np.abs(hi[:,2])); sel=((lo[:,0]>b[0])&(hi[:,0]<b[1])&(lo[:,1]>b[2])&(hi[:,1]<b[3])&one&(zi>b[4])&(zo<b[5]))[l]
                if not sel.any(): continue
                sets[key].remove(i)
                if (~sel).any(): P2.append(gltf.pick(q,np.nonzero(~sel)[0])); sets[key].append(len(P2)-1)
                if rx and rx.search(a):
                    for s in (1,-1):
                        f=sel&(np.sign(m[:,2])==s)
                        if f.any(): lens[s].append(gltf.pick(q,np.nonzero(f)[0])); host[s]=key
                    n0+=int(sel.sum())
                else: n1+=int(sel.sum())
        log('   lamp kit: lens of %d triangles, %d old ones gone'%(n0,n1)); made=0
        if k.get('cover'):                                       # no lens was published: one is drawn over the opening, held by the rim around it
            rc=re.compile(k['cover']); pts={1:[],-1:[]}
            for key in [x for x in sets if x[0]!='W']:
                for i in sets[key]:
                    q=P2[i]
                    if getattr(q,'tag','') in('kit','cab') or not rc.search(nm(q)): continue
                    T=q.P[q.I]; m=T.mean(1); az=np.abs(m[:,2]); f=(m[:,0]>b[0])&(m[:,0]<b[1])&(m[:,1]>b[2])&(m[:,1]<b[3])&(az>b[4])&(az<b[5])
                    for s in (1,-1):
                        g=f&(np.sign(m[:,2])==s)
                        if g.any(): pts[s].append(T[g].reshape(-1,3)); host.setdefault(s,q)
            from scipy.spatial import ConvexHull,Delaunay
            for s in (1,-1):
                if not pts[s]: continue
                V=np.vstack(pts[s]); yz=V[:,[2,1]]; h=yz[ConvexHull(yz).vertices]; c0=h.mean(0); h=c0+(h-c0)*k.get('shrink',.985); e=np.vstack([h[i]+(h[(i+1)%len(h)]-h[i])*np.linspace(0,1,max(2,int(np.linalg.norm(h[(i+1)%len(h)]-h[i])/.012)),endpoint=False)[:,None] for i in range(len(h))])
                rim=[]
                for y in e: dd=np.linalg.norm(yz-y,axis=1); near=dd<max(.02,dd.min()+.004); rim.append((V[near,0]*fw).max())
                rim=np.array(rim); A=lambda q:np.stack([np.ones(len(q)),q[:,0],q[:,1],q[:,0]**2,q[:,0]*q[:,1],q[:,1]**2],1); co=np.linalg.lstsq(A(e-c0),rim,rcond=None)[0]; lo,hi=e.min(0),e.max(0); gx,gy=np.meshgrid(np.arange(lo[0],hi[0],.014),np.arange(lo[1],hi[1],.014)); g=np.stack([gx.ravel(),gy.ravel()],1); de=Delaunay(e); g=g[de.find_simplex(g)>=0]; g=g[np.min(np.linalg.norm(g[:,None]-e[None],axis=2),1)>.007]; q2=np.vstack([e,g]); t=Delaunay(q2).simplices; x=A(q2-c0)@co; dist=np.min(np.linalg.norm(q2[:,None]-e[None],axis=2),1); w=np.clip(1-dist/.03,0,1); near=np.array([rim[np.argmin(np.linalg.norm(e-y,axis=1))] for y in q2]); x=x*(1-w)+near*w+k.get('bulge',.006)*(1-w)+k.get('fore',.0)
                L=gltf.pick(host[s],np.arange(1)); L.P=np.stack([x*fw,q2[:,1],q2[:,0]],1); T=L.P[t]; nx=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0])[:,0]; t=np.where((nx*fw<0)[:,None],t[:,::-1],t); L.I=t; L.N=np.zeros_like(L.P,dtype=np.float32); L.UV=L.UV1=L.C=None; lens[s]=[L]; host[s]='Body'
        for s in (1,-1):
            if not lens[s]:
                if rx: continue
            put=lambda q:(P2.append(q),sets['Body'].append(len(P2)-1)); out=np.array([fw,0,.42*s*k.get('wrap',1.0)]); out/=np.linalg.norm(out)
            if lens[s]:
                like=lens[s][0]; V=[];I=[];n=0
                for q in lens[s]: V.append(q.P); I.append(q.I+n); n+=len(q.P)
                V=np.vstack(V); I=np.vstack(I); T=V[I]; nn=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); ar=np.linalg.norm(nn,axis=1); nn/=np.maximum(ar,1e-15)[:,None]; d=nn@out
                if k.get('flip')or np.sum(ar*d)<0 and not (d>.1).any(): I=I[:,::-1]; d=-d
                f=d>.08; I=I[f]; T=V[I]
                # of a lens with two walls only the outer one
                c=T.mean(1); u_=np.cross(out,[0,1,0]); a_=np.round((c@u_)/.012).astype(int); b_=np.round(c[:,1]/.012).astype(int); h=c@out; from collections import defaultdict; top=defaultdict(lambda:-1e9)
                for x,y,z in zip(a_,b_,h): top[x,y]=max(top[x,y],z)
                I=I[[z>max(top[x+i,y+j] for i in(-1,0,1) for j in(-1,0,1))-k.get('wall',.022) for x,y,z in zip(a_,b_,h)]]
                u,inv=np.unique(np.round(V/3e-4).astype(np.int64),axis=0,return_inverse=True); inv=inv.reshape(-1); P=np.zeros((len(u),3)); P[inv]=V; J=inv[I]; J=J[(J[:,0]!=J[:,1])&(J[:,1]!=J[:,2])&(J[:,2]!=J[:,0])]; used=np.unique(J); re_=np.full(len(P),-1); re_[used]=np.arange(len(used)); P=P[used]; J=re_[J]
                kind=k.get('tint','red' if rear else 'clear'); lm={'clear':'lamp_lens','smoke':'lamp_smoke','red':'lamp_redlens'}[kind]; 
                if not k.get('nolens'): put(piece(like,P,J,make(sc,lm),'tail' if kind=='red' else 'glass')); made+=len(J)
                # the lens as a height map ahead, to know how far forward a bowl may come
                E=np.concatenate([P[J[:,0]]*(1-a-b2)+P[J[:,1]]*a+P[J[:,2]]*b2 for a in np.linspace(0,1,14) for b2 in np.linspace(0,1-a,14)])
                def front(y,z,r):
                    w=[]
                    for t in np.linspace(0,2*np.pi,16,endpoint=False):
                        dd=(E[:,1]-(y+r*np.sin(t)))**2+(E[:,2]-(z+r*np.cos(t)))**2; j=np.argmin(dd)
                        if dd[j]<.02**2: w.append(E[j,0]*fw)
                    return (min(w) if w else E[np.argmin((E[:,1]-y)**2+(E[:,2]-z)**2),0]*fw)-.007
            else: like=next(P2[i] for i in sets['Body']); fr=k['front']; front=lambda y,z,r:fr*fw
            deep=k.get('back',.045)
            for un in k.get('units',[]):
                if un[0]=='bar':
                    _,y0,z0,y1,z1,h=un[:6]; mt=un[6] if len(un)>6 else 'lamp_bulb'; t=np.linspace(0,1,9); Q=[]
                    for a in t: y,z=y0+(y1-y0)*a,(z0+(z1-z0)*a)*s; x=(front(y,z,.004)-k.get('barback',.012))*fw; Q+= [[x,y-h/2,z],[x,y+h/2,z],[x-fw*.012,y+h/2+.004,z],[x-fw*.012,y-h/2-.004,z]]
                    F=[]
                    for i in range(8): a,c=i*4,i*4+4; F+=[[a,a+1,c+1],[a,c+1,c],[a+1,a+2,c+2],[a+1,c+2,c+1],[a+3,a,c],[a+3,c,c+3]]
                    F=np.array(F); Q=np.array(Q); T=Q[F]; nn=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); fl=nn[:2,0].sum()*fw<0; F=F[:,::-1] if fl else F
                    put(piece(like,Q,F,make(sc,mt),{'lamp_bulb':'head','lamp_red':'tail'}.get(mt))); made+=len(F); continue
                if un[0]=='case':                                     # a plain box for lamps on brackets: middle, half width, half height, depth
                    _,y,z,r,h,d_=un[:6]; z*=s; x0=k['front']*1.0; x1=x0-fw*d_; Q=np.array([[x,y+v,z+u] for x in(x0,x1) for u,v in((-r,-h),(r,-h),(r,h),(-r,h))]); F=np.array([[4,5,6],[4,6,7],[0,1,5],[0,5,4],[1,2,6],[1,6,5],[2,3,7],[2,7,6],[3,0,4],[3,4,7]]); T=Q[F]; nn=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); out_=((T.mean(1)-Q.mean(0))*nn).sum(1)<0; F=np.where(out_[:,None],F[:,::-1],F); put(piece(like,Q,F,make(sc,'lamp_house'))); made+=len(F); continue
                kind_,y,z,r=un[:4]; z*=s; x=front(y,z,r)+k.get('push',0); ax=[fw,0,0]; c=[x*fw,y,z]; dp=r*un[4] if len(un)>4 else r*.62; middle=front(y,z,.004); deep=max(deep,middle-x+dp+.012)
                def add(prof,mt,role=None,n=30):
                    nonlocal made
                    P_,I_=turn(prof,c,ax,n); g=P_[I_]; nn=np.cross(g[:,1]-g[:,0],g[:,2]-g[:,0]); put(piece(like,P_,I_,make(sc,mt),role)); made+=len(I_)
                w=np.linspace(1,0.06,8); bowl=[(-dp*(1-q*q),r*.93*q) for q in w]
                if kind_ in('bowl','amber','redbowl'):
                    add([(-.003,r*1.02),(0,r*1.0),(0,r*.95),(-.003,r*.93)],'lamp_chrome'); mt,role={'bowl':('lamp_bowl','head'),'amber':('lamp_amber',None),'redbowl':('lamp_red','tail')}[kind_]; add(bowl,mt,role)
                    if kind_!='redbowl': add([(-dp*.98,r*.16),(-dp*.35,r*.16),(-dp*.24,r*.12),(-dp*.2,.0005)],'lamp_chrome' if kind_=='bowl' else 'lamp_amber',None,14)
                elif kind_=='dome':                                   # a round glass of its own, for lamps that stand in the open
                    add([(.016*np.sqrt(max(0,1-q*q)),r*q) for q in np.linspace(1,.02,8)],'lamp_lens','glass')
                elif kind_=='projector':
                    add([(-.004,r*1.04),(0,r*1.0),(0,r*.92),(-dp*.25,r*.84),(-dp*.3,r*.80)],'lamp_chrome'); add([(-dp*.42+dp*.62*np.sqrt(max(0,1-q*q)),r*.82*q) for q in np.linspace(1,.02,9)],'lamp_ball',None); add([(-dp*.5,r*.80),(-dp*.52,.0005)],'lamp_bulb','head')
                elif kind_=='square':                                # a square bowl: the shape of old lamps
                    h=un[5] if len(un)>5 else r; m_=[(1,0),(.92,-.18*dp),(.7,-.62*dp),(.35,-dp),(.0,-dp*1.05)]; Q=[];F=[]
                    for f_,a in m_:
                        for t in np.linspace(0,2*np.pi,32,endpoint=False):
                            cs,sn=np.cos(t),np.sin(t); e=.28+.72*(1-f_); q_=lambda v:np.sign(v)*abs(v)**e; Q.append([c[0]+a*fw,y+h*f_*q_(sn),z+r*f_*q_(cs)])
                    for a in range(len(m_)-1):
                        for i in range(32): j=(i+1)%32; p0,p1,p2,p3=a*32+i,a*32+j,a*32+32+i,a*32+32+j; F+=[[p0,p1,p3],[p0,p3,p2]]
                    Q=np.array(Q); F=np.array(F); T=Q[F]; F=F[np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1)>1e-10]; mt,role={'red':('lamp_red','tail'),'amber':('lamp_amber',None)}.get(un[6] if len(un)>6 else '',('lamp_bowl','head')); put(piece(like,Q,F,make(sc,mt),role)); made+=len(F)
            if lens[s] and not k.get('nohouse'):
                B=P-out*deep; e=np.vstack([J[:,[0,1]],J[:,[1,2]],J[:,[2,0]]]); es=np.sort(e,1); uq,ix,cnt=np.unique(es,axis=0,return_index=True,return_counts=True); edge=e[ix[cnt==1]]; n=len(P)
                hs=k.get('house','lamp_redhouse' if rear and k.get('tint','red')=='red' else 'lamp_house'); put(piece(like,B,J,make(sc,hs)))
                put(piece(like,np.vstack([P-out*.004,B]),np.vstack([np.stack([edge[:,1],edge[:,0],edge[:,0]+n],1),np.stack([edge[:,1],edge[:,0]+n,edge[:,1]+n],1)]),make(sc,k.get('wallmat',hs)))); made+=len(J)+2*len(edge)
        log('   lamp kit: %d new triangles'%made)
def mend(sc,P2,sets,cfg,log):
    """small repairs told by hand: "kill" [[MATERIAL, box]] takes pieces away, "swap" [[MATERIAL, box, {name, c, m, r, a, role}]] gives them another look
    (a box is x0,x1,y0,y1,z0,z1 with z counted from the middle to both sides; pieces whose middle lies in it), "soft" [[MATERIAL, degrees]] rounds flat facets;
    "texel": [r,g,b,tolerance] in a swap takes only the faces whose picture has that colour in their middle (windows painted on a shell)"""
    nm=lambda q:sc.mats[q.mat].get('name','') if q.mat>=0 else ''
    def texel(q,want):
        t=sc.mats[q.mat].get('pbrMetallicRoughness',{}).get('baseColorTexture')
        if t is None or q.UV is None: return np.zeros(len(q.I),bool)
        from PIL import Image
        im=np.asarray(Image.open(sc.image_file(t['index'])[1]).convert('RGB')).astype(float); u=q.UV[q.I]; hit=np.zeros(len(q.I),int)
        for w in ((1/3,1/3,1/3),(.7,.15,.15),(.15,.7,.15),(.15,.15,.7)):
            c=np.einsum('nki,k->ni',u,np.array(w))%1; hit+=(np.abs(im[(c[:,1]*im.shape[0]).astype(int).clip(0,im.shape[0]-1),(c[:,0]*im.shape[1]).astype(int).clip(0,im.shape[1]-1)]-want[:3]).max(1)<=want[3])
        return hit>=3
    def part(rx,b,whole,faces=False,want=None):
        rx=re.compile(rx)
        for key in [x for x in sets if x[0]!='W']:
            for i in list(sets[key]):
                q=P2[i]
                if getattr(q,'tag','')=='cab' or not rx.search(nm(q)): continue
                T=q.P[q.I]
                if faces: m=T.mean(1); sel=(m[:,0]>b[0])&(m[:,0]<b[1])&(m[:,1]>b[2])&(m[:,1]<b[3])&(np.abs(m[:,2])>=b[4])&(np.abs(m[:,2])<b[5])&(True if want is None else texel(q,want))
                else:
                    l=parts.comps(q.P,q.I); n=l.max()+1; lo=np.full((n,3),1e9); hi=-lo; np.minimum.at(lo,l,T.min(1)); np.maximum.at(hi,l,T.max(1)); m=(lo+hi)/2; e=.0 if whole else 9
                    sel=(m[:,0]>b[0])&(m[:,0]<b[1])&(m[:,1]>b[2])&(m[:,1]<b[3])&(np.abs(m[:,2])>=b[4])&(np.abs(m[:,2])<b[5])
                    if whole: sel&=(lo[:,0]>b[0])&(hi[:,0]<b[1])&(lo[:,1]>b[2])&(hi[:,1]<b[3])&(np.maximum(np.abs(lo[:,2]),np.abs(hi[:,2]))<b[5])
                    sel=sel[l]
                if not sel.any(): continue
                sets[key].remove(i)
                if (~sel).any(): P2.append(gltf.pick(q,np.nonzero(~sel)[0])); P2[-1].role=getattr(q,'role',None); sets[key].append(len(P2)-1)
                yield key,gltf.pick(q,np.nonzero(sel)[0])
    for r in cfg.get('kill',[]): log('   kill %s: %d triangles'%(r[0],sum(len(q.I) for _,q in part(r[0],r[1],True,len(r)>2))))
    for r in cfg.get('swap',[]):
        d=r[2]; n=0; m=dict(name=d['name'],pbrMetallicRoughness=dict(baseColorFactor=[*d['c'],d.get('a',1.0)],metallicFactor=d.get('m',0.0),roughnessFactor=d.get('r',.6)))
        if d.get('a',1)<1: m['alphaMode']='BLEND'
        if d.get('two'): m['doubleSided']=True
        k=next((i for i,x in enumerate(sc.mats) if x.get('name')==d['name']),None)
        if k is None: sc.mats.append(m); k=len(sc.mats)-1
        for key,q in list(part(r[0],r[1],False,d.get('faces',False) or 'texel' in d,d.get('texel'))): q.mat=k; q.role=d.get('role'); q.UV=q.UV1=None; P2.append(q); sets[key].append(len(P2)-1); n+=len(q.I)
        log('   swap %s -> %s: %d triangles'%(r[0],d['name'],n))
    for r in cfg.get('soft',[]):
        rx=re.compile(r[0]); n=0
        for key in [x for x in sets if x[0]!='W']:
            for j,i in enumerate(sets[key]):
                q=P2[i]
                if rx.search(nm(q)) and getattr(q,'tag','')!='cab' and len(q.I): t=soft(q,r[1]); t.role=getattr(q,'role',None); P2[i]=t; n+=len(q.I)
        log('   soft %s: %d triangles'%(r[0],n))
