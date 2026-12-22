# Builds the crash net of one car: skin with separable panels, frame, welds, hinges, engine, wheel seats, masses.
import numpy as np, pickle, sys, struct, gzip, carmesh
from scipy.spatial import cKDTree
import skin
RAIL,BOX,FRAME,PILLAR,LIGHT,WELD,HINGE,LATCH,CLIP,SEAM,BOND=range(11)
SHELL,FRONT,WING_L,WING_R,BONNET,DOOR_L,DOOR_R,REAR,SCREEN,GLASS_L,GLASS_R,BACKLIGHT,SPOILER,BOOT,ROOF,SIDEGLASS=range(16)
TRUCKS=('mazda_titan_1992','shacman_x6000_2019'); EV=(12,18,19,20,21)
class Net:
    def __init__(s): s.P=[]; s.B={}; s.R=[]; s.w={}; s.part=[]
    def node(s,p,merge=0.055):
        p=np.asarray(p,float)
        if s.P:
            d=np.linalg.norm(np.array(s.P)-p,axis=1); k=int(np.argmin(d))
            if d[k]<merge: return k
        s.P.append(p); return len(s.P)-1
    def beam(s,a,b,ty,sc=1.0):
        if a==b: return
        k=(min(a,b),max(a,b))
        if k not in s.B or s.B[k][1]<sc: s.B[k]=(ty,sc)
    def line(s,pts,ty,sc=1.0,step=0.165):
        ids=[]
        for p,q in zip(pts[:-1],pts[1:]):
            p,q=np.asarray(p,float),np.asarray(q,float); n=max(1,int(round(np.linalg.norm(q-p)/step)))
            for t in range(n+1):
                k=s.node(p+(q-p)*t/n)
                if not ids or ids[-1]!=k: ids.append(k)
        for a,b in zip(ids[:-1],ids[1:]): s.beam(a,b,ty,sc)
        return ids
    def rods(s,mx=6):
        nb={}
        for (a,b),(ty,sc) in s.B.items(): nb.setdefault(a,[]).append((b,ty,sc)); nb.setdefault(b,[]).append((a,ty,sc))
        P=np.array(s.P); out=[]
        for m,L in nb.items():
            pr=[]
            for i in range(len(L)):
                for j in range(i+1,len(L)):
                    a,b=L[i],L[j]; u=P[a[0]]-P[m]; v=P[b[0]]-P[m]; c=-np.dot(u,v)/(np.linalg.norm(u)*np.linalg.norm(v)); pr.append((-c,a,b))
            pr.sort(key=lambda t:t[0])
            for c,a,b in pr[:mx]:
                w=a if a[2]<=b[2] else b; out.append((a[0],m,b[0],w[1],w[2]*(1.0 if c<-0.8 else 0.7)))
        return out
class Vox:   # distances from the solid of the car
    def __init__(s,c): s.s=c.solid; s.lo=c.vlo; s.V=skin.VOX; n=s.s.shape; s.ax=[s.lo[k]+(np.arange(n[k])+0.5)*s.V for k in range(3)]
    def ix(s,v,k,r=1): i=int((v-s.lo[k])/s.V); return slice(max(0,i-r),max(1,i+r+1))
    def half(s,x,y,sg=1,d=0.8):
        r=s.s[s.ix(x,0),s.ix(y,1)].any((0,1)); z=s.ax[2][r]*sg; z=z[z>0]; return z.max() if len(z) else d
    def top(s,x,z,d=None):
        r=s.s[s.ix(x,0),:,s.ix(z,2)].any((0,2)); y=s.ax[1][r]; return y.max() if len(y) else d
    def front(s,y,z,d=None):
        r=s.s[:,s.ix(y,1),s.ix(z,2)].any((1,2)); x=s.ax[0][r]; return x.max() if len(x) else d
    def rear(s,y,z,d=None):
        r=s.s[:,s.ix(y,1),s.ix(z,2)].any((1,2)); x=s.ax[0][r]; return x.min() if len(x) else d
def panels(c,V,F,o):
    m=c.m; hw=o.hw; C=V[F].mean(1); n=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); n/=np.maximum(np.linalg.norm(n,axis=1),1e-9)[:,None]
    tree=cKDTree(c.pts); d,i=tree.query(C,k=24); w=np.where(d<0.06,c.what[i],-1)
    cnt=lambda S:np.isin(w,S).sum(1)/24.0
    gl=cnt([10])>0.45; dl=cnt([1,11])>0.5; dr=cnt([2,12])>0.5; dgl=cnt([11])>0.4; dgr=cnt([12])>0.4
    # doors are where the door meshes are, but only on the outside
    x,y,z=C.T; g=np.full(len(F),SHELL); az=np.abs(z); cowl,head=m['cowl'],m['head']
    ybon=np.array([o.bon(a) for a in x])
    ymax=min(0.86*o.hood_y,m['yw']+m['rw']+0.16)
    van=o.van
    # bonnet
    if not o.cab: g[(n[:,1]>0.5)&(x>cowl[0]-0.02)&(az<0.74*hw)&(y>o.hood_y-0.16)]=BONNET
    side=(np.abs(n[:,2])>0.42)|((az>0.74*hw)&(n[:,1]>0.2))
    if not o.cab: g[side&(x>o.door1+0.0)&(y<cowl[1]+0.10)&(n[:,1]>-0.55)&(g==SHELL)&((x>cowl[0]-0.02)|(y<cowl[1]-0.02))]=99
    g[(g==99)&(z<0)]=WING_L; g[(g==99)]=WING_R
    xb=m['xf']+m['rw']+0.05
    g[(x>xb)&(y<ymax)&(n[:,0]>-0.6)]=FRONT
    if o.cab: g[(x>o.nose-0.45)&(y<min(ymax,0.62 if not o.truck else 0.95))&(n[:,0]>-0.6)]=FRONT
    # grille and lamps above the bumper go with it, too
    g[(x>o.nose-0.40)&(n[:,0]>0.55)&(y<o.hood_y+0.03)&(az<0.74*hw)&(not o.cab)]=FRONT
    xr=m['xr']-m['rw']-0.05; yr=min(m['yw']+m['rw']+0.16,0.62*(o.deck[1] if o.deck else 1.2)+0.08)
    if not o.truck: g[(x<xr)&(y<yr)&(n[:,0]<0.6)]=REAR
    # tailgate or boot lid
    if o.deck and not o.truck:
        a=(az<0.74*hw)&(y>yr)&((n[:,0]<-0.28)|((n[:,1]>0.5)&(y<o.rhead[1]-0.05)))
        lid=a&(x<(o.deck[0]+0.04 if not o.hatch else o.rhead[0]-0.02)); g[lid&(x<m['xr']+0.35)]=BOOT
    elif van: g[(x<o.tail+0.28)&(n[:,0]<-0.5)&(y>yr)&(az<0.82*hw)]=BOOT
    # wheel arches and liners stay with the body
    for k,h in c.hub.items():
        s=np.sign(h['c'][2]); q=np.stack([x-h['c'][0],y-h['c'][1]],1); r=np.linalg.norm(q,axis=1); tow=-(n[:,0]*q[:,0]+n[:,1]*q[:,1])/np.maximum(r,1e-6)
        g[(z*s>0)&(r<h['r']+0.16)&((tow>0.55)|((az<abs(h['c'][2])-h['hw']+0.03)&(n[:,1]<0.35)))]=SHELL
    g[(n[:,1]<-0.75)&(y<c.floor+0.10)&~np.isin(g,(FRONT,REAR))]=SHELL
    # roof, windscreen and the other panes
    if o.roof: g[(n[:,1]>0.7)&(y>head[1]-0.10)&(x<head[0]+0.02)&(x>o.rend-0.02)&(g!=BOOT)]=ROOF
    g[dl&(np.abs(n[:,2])>0.25)]=DOOR_L; g[dr&(np.abs(n[:,2])>0.25)]=DOOR_R; g[dgl]=GLASS_L; g[dgr]=GLASS_R
    ws=gl&(y>cowl[1]-0.03)&(x>head[0]-0.06)&(n[:,0]>0.10)&(n[:,1]>-0.05)&(np.abs(n[:,2])<0.72)&(x<cowl[0]+0.08); g[ws]=SCREEN
    if o.deck: g[gl&(x<o.rhead[0]+0.06)&(y>o.deck[1]-0.03)&(np.abs(n[:,2])<0.66)&(n[:,0]<0.2)]=BACKLIGHT
    g[gl&(np.abs(n[:,2])>0.6)&(y>m['belt']-0.05)&(x<o.door0+0.12)&(g!=BACKLIGHT)]=SIDEGLASS
    # neighbours vote, small islands go to what surrounds them
    E={}
    for t,f in enumerate(F):
        for j in range(3): E.setdefault((min(f[j],f[(j+1)%3]),max(f[j],f[(j+1)%3])),[]).append(t)
    nb=[[] for _ in F]
    for v in E.values():
        if len(v)==2: nb[v[0]].append(v[1]); nb[v[1]].append(v[0])
    for it in range(4):
        h=g.copy()
        for t in range(len(F)):
            u,k=np.unique(g[nb[t]],return_counts=True)
            if len(k) and k.max()>=2 and u[k.argmax()]!=g[t]: h[t]=u[k.argmax()]
        g=h
    for it in range(3):
        seen=np.full(len(F),-1); comps=[]
        for t in range(len(F)):
            if seen[t]>=0: continue
            st=[t]; seen[t]=len(comps); cc=[t]
            while st:
                a=st.pop()
                for b in nb[a]:
                    if seen[b]<0 and g[b]==g[t]: seen[b]=len(comps); st.append(b); cc.append(b)
            comps.append(cc)
        for cc in comps:
            big=len(cc)>=(14 if g[cc[0]] not in (SIDEGLASS,BACKLIGHT) else 6)
            if big: continue
            o_=[g[b] for a in cc for b in nb[a] if g[b]!=g[cc[0]]]
            if o_: u,k=np.unique(o_,return_counts=True); g[cc]=u[k.argmax()]
    return g,C,n
CL=np.array([0,1,2,3,4,5,6,7,0,5,6,0,12,13,0,0])
class O: pass
def outline(c):
    o=O(); m=c.m; v=Vox(c); o.v=v; o.nose,o.tail=m['nose'],m['tail']; o.hw=m['hw']; o.door0,o.door1=m['door0'],m['door1']; X,T=m['line']
    o.truck=c.glb in TRUCKS; o.deck=m.get('deck'); o.rhead=m.get('rhead'); o.top=m['top']; cowl,head=m['cowl'],m['head']
    o.line=lambda x: float(np.interp(x,X[np.isfinite(T)],T[np.isfinite(T)]))
    o.roof=o.line(0.5*(head[0]+o.door0))>head[1]-0.13 and c.glb!='audi_tt_2014_roadster'
    o.cab=(o.nose-cowl[0])<0.62 or o.truck                              # hardly any bonnet
    o.hood_y=min(o.line(min(o.nose-0.10,m['xf']+m['rw']+0.12)),cowl[1]+0.02) if not o.cab else cowl[1]-0.05
    o.bon=lambda x:o.line(x)
    xs=np.arange(head[0]-0.1,o.tail,-0.05); r=head[0]-0.3
    for x in xs:
        if o.line(x)<head[1]-0.16: break
        r=x
    o.rend=o.rhead[0] if o.rhead and abs(o.rhead[0]-r)<0.6 else r
    if not o.roof: o.rend=head[0]
    if o.truck: o.rend=max(r+0.08,o.door0-0.45)
    o.van=(o.rend<m['xr']-0.35 and not o.truck and (o.deck is None or c.L*c.R>8.5))
    if c.glb in ('gmc_hummer_2021',): o.deck=None; o.rhead=None
    o.hatch=bool(o.deck) and o.deck[0]<m['xr']-0.42 and o.rhead[0]<m['xr']+0.45
    return o
def frame(c,o):
    m=c.m; v=o.v; N=Net(); fl=c.floor; cl,hd=m['cowl'],m['head']; xf,xr,yw,rw=m['xf'],m['xr'],m['yw'],m['rw']; J={}
    zr=float(np.clip(m['zf']-m['tw']-0.14,0.26,0.52)); zq=float(np.clip(m['zr']-m['twr']-0.13,0.26,0.52)); yr=yw+0.13; big=max(1.0,(c.tare/1500)**0.35)
    fw=max(min(cl[0]-0.10,xf-rw-0.04),o.door1-0.25) if not o.cab else min(cl[0]-0.05,o.nose-0.30)
    if o.cab: yr=max(yw+0.13,fl+0.14)
    belt=m['belt']; hood=o.hood_y; ysill=fl+0.075; nose=lambda y,z:v.front(y,z,o.nose); tail=lambda y,z:v.rear(y,z,o.tail)
    sillx1=min(xf-rw-0.07,o.door1+0.12) if not o.cab else min(o.door1-0.02,max(xf-rw-0.07,o.door1-0.9) if xf>o.door1-0.3 else o.door1-0.05); sillx0=xr+rw+0.07
    J['bay']=[]; bump=[]
    for s in (-1,1):
        q=lambda x,y,z:(x,y,s*z); h=lambda x,y,ins=0.07:max(0.25,v.half(x,y,s)-ins)
        # lower side
        ys=[ysill]; zs=min(h(x,ysill+0.03) for x in np.linspace(sillx0+0.1,sillx1-0.1,7)); zs=max(zs,0.5*o.hw)
        J['sill',s]=N.line([q(sillx1,ysill,zs),q(sillx0,ysill,zs)],FRAME,1.25*big)
        yA=min(cl[1]-0.02,belt); xA=min(o.door1+0.05,o.nose-0.2); zA=h(xA,yA-0.05)
        J['apost',s]=N.line([q(sillx1,ysill,zs),q(xA,0.5*(ysill+yA),h(xA,0.5*(ysill+yA))),q(xA-0.02,yA,zA)],PILLAR,1.6*big)
        # front rails
        xbb=nose(yr,zr)-0.09
        if xbb-0.24>fw+0.2:
            a=N.line([q(xbb,yr,zr),q(xbb-0.26,yr,zr)],BOX,big); b=N.line([q(xbb-0.26,yr,zr),q(fw,yr,zr)],RAIL,1.0*big)
        else: a=N.line([q(xbb,yr,zr),q(fw,yr,zr)],BOX,1.4*big); b=[a[-1]]
        J['rail',s]=a+b[1:]
        k=N.line([q(fw,yr,zr),q(fw-0.28,fl+0.05,zr+0.02),q(max(o.door0,xr+rw+0.1),fl+0.05,zr+0.02)],FRAME,0.6*big); J['under',s]=k
        # behind
        xhb=xr+rw+0.02; J['rear',s]=N.line([q(sillx0,ysill,zs),q(xhb-0.12,yr,zq+0.5*(zs-zq)*0.4),q(xr+0.05,max(yr,yw+0.14),zq),q(tail(yr,zq)+0.30,yr,zq)],RAIL,0.95*big)
        J['rbox',s]=N.line([q(tail(yr,zq)+0.30,yr,zq),q(tail(yr,zq)+0.09,yr,zq)],BOX,1.0*big)
        N.line([k[-1] and N.P[k[-1]],q(xhb-0.12,yr,zq+0.5*(zs-zq)*0.4)],FRAME,0.7*big)
        # upper structure of the front end
        if not o.cab:
            xe=min(xf+rw+0.02,o.nose-0.22); yu=lambda x:min(hood,(v.top(x,s*(h(x,yw+rw+0.05,0.10)),hood) or hood))-0.07
            J['shot',s]=N.line([q(xA-0.02,yA,zA),q(cl[0],yu(cl[0]) if yu(cl[0])<yA+0.1 else yA,h(cl[0],yA-0.12,0.10)),q(xf,yu(xf),h(xf,yu(xf)-0.02,0.12)),q(xe,yu(xe)-0.03,h(xe,yu(xe)-0.06,0.14))],LIGHT,3.6*big)
            tw=max(zr+0.06,m['zf']-m['tw']-0.06); yt=min(hood-0.08,yw+rw+0.17); t=N.node(q(xf,yt,tw)); J['tower',s]=t
            ra=N.node(q(xf,yr,zr)); N.beam(t,ra,FRAME,0.9*big)
            for d in (-0.2,0.2): N.beam(t,N.node(q(xf+d,yr,zr),0.10),FRAME,0.6*big)
            P=np.array(N.P); su=np.array(J['shot',s]); 
            for u in su[np.argsort(np.linalg.norm(P[su]-P[t],axis=1))[:3]]: N.beam(t,int(u),FRAME,0.6*big)
        else:
            tw=max(zr+0.05,m['zf']-m['tw']-0.06); yt=yw+rw+0.12; t=N.node(q(xf,yt,tw)); J['tower',s]=t
            for d in (-0.22,0,0.22): N.beam(t,N.node(q(xf+d,yr if xf+d>fw-0.05 else fl+0.05,zr+0.02),0.12),FRAME,0.8*big)
            P=np.array(N.P); ap=np.array(J['apost',s]+J['sill',s]); u=int(ap[np.argmin(np.linalg.norm(P[ap]-P[t],axis=1))]); N.beam(t,u,FRAME,0.8*big)
        # pillars and roof
        if o.roof:
            yh=hd[1]+0.00; zh=h(hd[0]-0.05,hd[1]-0.06,0.05); 
            mid=np.array([0.5*(cl[0]+hd[0]),0.5*(cl[1]+hd[1])]); J['screenpost',s]=N.line([q(xA-0.02,yA,zA),q(cl[0]-0.06,cl[1]+0.03,h(cl[0]-0.06,cl[1]+0.02,0.05)),q(mid[0],mid[1],h(mid[0],mid[1]-0.02,0.05)),q(hd[0],yh,zh)],PILLAR,1.05*big)
            xs=[hd[0]]+list(np.linspace(hd[0],o.rend,max(2,int((hd[0]-o.rend)/0.33))))[1:]; pts=[]
            for x in xs:
                zz=h(x,min(hd[1]-0.06,o.line(x)-0.12),0.05); yy=(v.top(x,s*(zz-0.02),hd[1]) or hd[1])-0.045; pts.append(q(x,yy,zz))
            pts[0]=q(hd[0],yh,zh); J['cant',s]=N.line(pts,PILLAR,1.0*big)
            def near(L,x): P=np.array(N.P); L=np.array(L); return int(L[np.argmin(np.abs(P[L][:,0]-x))])
            posts=[(o.door0-0.05,1.5)]
            if not o.truck:
                x=o.door0-0.88
                while x>o.rend+0.25 and (o.van or x>xr-0.3 or len(posts)<2): posts.append((x,1.0)); x-=0.80
            for x,sc in posts:
                lo_=near(J['sill',s] if x>sillx0-0.1 else J['rear',s]+J['rbox',s],x); up=near(J['cant',s],x); a,b=N.P[lo_],N.P[up]; ym=belt-0.02; xm=x
                if N.P[lo_][1]>belt-0.15: continue
                J['post',s,round(x,2)]=N.line([a,q(xm,0.5*(a[1]+ym),h(xm,0.5*(a[1]+ym),0.08)),q(xm,ym,h(xm,ym-0.03,0.08)),b],PILLAR,sc*big)
            # rear post
            e=N.P[J['cant',s][-1]]
            if o.deck and not o.hatch: dk=(o.deck[0]+0.02,o.deck[1]-0.07)
            elif o.deck: dk=(max(o.deck[0]+0.10,o.tail+0.16),o.deck[1]-0.08)
            elif o.truck: dk=(o.rend-0.02,belt-0.02)
            else: dk=(o.tail+0.12,min(1.15,belt))
            J['cpost',s]=N.line([e,q(dk[0],dk[1],h(dk[0]+0.03,dk[1]-0.02,0.09))],PILLAR,1.2*big); J['cbase',s]=J['cpost',s][-1]
            b=N.P[J['cbase',s]]
            if o.truck:
                lo_=near(J['under',s]+J['rear',s],b[0]); N.line([b,q(b[0],0.5*(b[1]+fl),h(b[0]+0.05,0.5*(b[1]+fl),0.08)),N.P[lo_]],PILLAR,1.0*big)
            else:
                tz=max(zq+0.05,m['zr']-m['twr']-0.06); t=N.node(q(xr,min(yw+rw+0.17,b[1]-0.06),tz)); J['rtower',s]=t
                for d in (-0.2,0,0.2): N.beam(t,N.node(q(xr+d,max(yr,yw+0.14),zq),0.12),FRAME,0.7*big)
                N.line([N.P[t],b],FRAME,0.6*big); re=J['rbox',s][0]; N.line([b,q(max(o.tail+0.13,min(b[0],xr-rw-0.05)),0.5*(b[1]+yr)+0.1,h(max(o.tail+0.13,min(b[0],xr-rw-0.05)),0.5*(b[1]+yr)+0.1,0.09)),N.P[re]],LIGHT,1.6*big)
        else:
            J['screenpost',s]=N.line([q(xA-0.02,yA,zA),q(cl[0]-0.06,cl[1]+0.03,h(cl[0]-0.06,cl[1],0.05)),q(hd[0],hd[1]-0.03,h(hd[0]+0.05,hd[1]-0.08,0.05))],PILLAR,1.6*big)
            x=o.door0-0.05; yb=belt-0.03; J['post',s,0]=N.line([q(x,ysill,zs),q(x,0.5*(ysill+yb),h(x,0.5*(ysill+yb),0.08)),q(x,yb,h(x,yb-0.03,0.08))],PILLAR,1.6*big)
            b=q(xr,yb-0.05,h(xr,yb-0.08,0.12)); N.line([N.P[J['post',s,0][-1]],b,q(o.tail+0.18,yb-0.12,h(o.tail+0.2,yb-0.15,0.14)),N.P[J['rbox',s][0]]],LIGHT,2.0*big)
            tz=max(zq+0.05,m['zr']-m['twr']-0.06); t=N.node(q(xr,yw+rw+0.13,tz)); J['rtower',s]=t; J['cbase',s]=N.node(b)
            for d in (-0.2,0,0.2): N.beam(t,N.node(q(xr+d,max(yr,yw+0.14),zq),0.12),FRAME,0.7*big)
            N.line([N.P[t],b],FRAME,0.6*big)
        if o.truck:
            tz=max(zq+0.05,m['zr']-m['twr']-0.06); t=N.node(q(xr,yw+rw+0.13,tz)); J['rtower',s]=t
            for d in (-0.2,0,0.2): N.beam(t,N.node(q(xr+d,max(yr,yw+0.14),zq),0.12),FRAME,1.0*big)
    # across
    X=lambda a,b,ty,sc:N.line([N.P[a],N.P[b]],ty,sc*big,0.2)
    f=lambda y,z:nose(y,z)-0.075; zb=o.hw*0.72
    J['beam']=N.line([(f(yr,-zb),yr,-zb),(N.P[J['rail',-1][0]][0],yr,-zr),(min(f(yr,0),N.P[J['rail',1][0]][0]+0.09),yr,0),(N.P[J['rail',1][0]][0],yr,zr),(f(yr,zb),yr,zb)],FRAME,1.0*big)
    r=lambda y,z:tail(y,z)+0.08; zb=o.hw*0.70
    J['rbeam']=N.line([(r(yr,-zb),yr,-zb),(N.P[J['rbox',-1][-1]][0],yr,-zq),(max(r(yr,0),N.P[J['rbox',1][-1]][0]-0.07),yr,0),(N.P[J['rbox',1][-1]][0],yr,zq),(r(yr,zb),yr,zb)],FRAME,0.8*big)
    fwy=min(cl[1]-0.10,hood-0.03 if not o.cab else 9); fx=fw-0.02
    J['fire']=N.line([(fx,yr,-zr),(fx,yr,0),(fx,yr,zr)],FRAME,1.0*big)
    ap=[J['apost',s][-1] for s in (-1,1)]; J['cowl']=N.line([N.P[ap[0]],(cl[0]-0.08,fwy+0.02,-0.55*o.hw),(cl[0]-0.05,fwy+0.02,0),(cl[0]-0.08,fwy+0.02,0.55*o.hw),N.P[ap[1]]],FRAME,1.2*big)
    for z in (-zr,0,zr): N.line([(fx,yr,z),(cl[0]-0.07,fwy+0.02,z)],LIGHT,2.0*big)
    J['dash']=N.line([N.P[J['apost',-1][-2]],(min(fw,o.door1)-0.12,belt-0.16,-0.5*o.hw),(min(fw,o.door1)-0.12,belt-0.16,0.5*o.hw),N.P[J['apost',1][-2]]],FRAME,0.8*big)
    if not o.cab:
        xs=N.P[J['rail',1][0]][0]-0.05; e=[J['shot',s][-1] for s in (-1,1)]; yt=min(N.P[e[0]][1]+0.02,hood-0.07)
        J['rad']=N.line([N.P[e[0]],(min(xs+0.02,nose(yt,0)-0.10),yt,-zr),(min(xs+0.02,nose(yt,0)-0.10),yt,zr),N.P[e[1]]],LIGHT,1.8*big)
        for s in (-1,1): u=[k for k in J['rad'] if abs(N.P[k][2]-s*zr)<0.1]; N.line([N.P[u[0]],N.P[J['rail',s][1]]],LIGHT,1.8*big); N.line([N.P[J['rail',s][1]],(xs-0.05,fl+0.07,s*zr)],LIGHT,1.5*big)
        N.line([(xs-0.05,fl+0.07,-zr),(xs-0.05,fl+0.07,zr)],LIGHT,1.6*big)
        N.line([N.P[J['tower',-1]],(xf-0.05,min(hood-0.07,yw+rw+0.2),0),N.P[J['tower',1]]],LIGHT,0.8*big)
        N.line([(xf-0.1,fl+0.06,-zr),(xf-0.1,fl+0.06,zr)],FRAME,0.9*big)
        for s in (-1,1): N.line([(xf-0.1,fl+0.06,s*zr),(xf-0.02,yr,s*zr)],FRAME,0.8*big); N.line([(xf-0.1,fl+0.06,s*zr),N.P[J['under',s][3 if len(J['under',s])>5 else 1]]],FRAME,0.6*big)
    sx=[N.P[k][0] for k in J['sill',1]]
    ys=[x for x in (min(o.door1-0.12,sx[0]-0.15),0.5*(o.door0+o.door1)-0.05,o.door0+0.02,o.door0-0.45) if x>sillx0+0.1]+[sillx0+0.02]
    x=o.door0-1.1
    while x>sillx0+0.3: ys.append(x); x-=0.7
    tun=[]
    for x in ys:
        a,b=[J['sill',s][int(np.argmin(np.abs(np.array([N.P[k][0] for k in J['sill',s]])-x)))] for s in (-1,1)]
        xa=N.P[a][0]; tun.append((xa,fl+0.12 if not o.van else fl+0.07,0)); N.line([N.P[a],(xa,fl+0.05,-zr-0.02),tun[-1],(xa,fl+0.05,zr+0.02),N.P[b]],FRAME,0.75*big,0.2)
    tun=sorted(tun,key=lambda p:-p[0]); N.line([(fx,yr,0)]+tun,FRAME,0.5*big,0.2)
    for x in np.arange(sillx0-0.12,tail(yr,0)+0.35,-0.42): N.line([(x,max(yr,yw+0.14) if abs(x-xr)<0.4 else yr,-zq),(x,yr,0),(x,max(yr,yw+0.14) if abs(x-xr)<0.4 else yr,zq)],LIGHT,1.8*big,0.2)
    if o.roof:
        P=N.P; ca,cb=J['cant',-1],J['cant',1]; n=len(ca); bows=sorted(set([0,n-1]+[int(np.argmin(np.abs(np.array([P[k][0] for k in ca])-x))) for x in [o.door0-0.05]+list(np.arange(hd[0]-0.45,o.rend+0.25,-0.5))]))
        for k in bows:
            a,b=P[ca[k]],P[cb[min(k,len(cb)-1)]]; ym=o.line(a[0])-0.05; N.line([a,(a[0]+(0.03 if k==0 else 0),max(ym,a[1]),-0.35*o.hw),(a[0]+(0.05 if k==0 else 0),max(ym,a[1]),0.35*o.hw),b],LIGHT if k not in (0,n-1) else FRAME,1.5*big if k not in (0,n-1) else 0.7*big,0.22)
    a,b=N.P[J['cbase',-1]],N.P[J['cbase',1]]
    if not o.truck: 
        J['shelf']=N.line([a,(a[0]+0.02,min(a[1],b[1])-0.01,0),b],LIGHT,2.2*big,0.22)
        if a[0]>o.tail+0.35:
            yk=min(o.line(o.tail+0.18)-0.10,a[1]); yk=max(yk,yr+0.16); p=[(tail(yk,s*0.6*o.hw)+0.10,yk,s*0.66*o.hw) for s in (-1,1)]; J['panel']=N.line([p[0],(tail(yk,0)+0.09,yk,0),p[1]],LIGHT,1.8*big,0.22)
            for s,q_ in ((-1,p[0]),(1,p[1])): N.line([q_,N.P[J['rbox',s][-1]]],LIGHT,1.6*big); N.line([q_,(0.5*(q_[0]+a[0]),0.5*(q_[1]+a[1])-0.03,s*v.half(0.5*(q_[0]+a[0]),0.5*(q_[1]+a[1])-0.05,s)-s*0.10 if False else s*(v.half(0.5*(q_[0]+a[0]),0.5*(q_[1]+a[1])-0.05,s)-0.10)),N.P[J['cbase',s]]],LIGHT,1.8*big)
        else: J['panel']=J['shelf']
    else:
        N.line([a,(a[0],a[1],0),b],FRAME,0.8*big); xs=np.arange(o.rend-0.5,o.tail+0.2,-0.6)
        for s in (-1,1): N.line([(o.rend-0.15,fl+0.30,s*zq)]+[(x,fl+0.30,s*zq) for x in xs]+[(o.tail+0.15,fl+0.30,s*zq)],RAIL,1.6*big)
        for x in xs: N.line([(x,fl+0.30,-zq),(x,fl+0.30,zq)],FRAME,1.0*big)
        for s in (-1,1):
            for x in xs: N.beam(N.node((x,fl+0.30,s*zq)),N.node((x,yr,s*zq),0.22),FRAME,1.0*big)
    o.J=J; o.big=big; o.fw=fw; o.zr,o.zq,o.yr=zr,zq,yr
    return N
def build(i,verbose=False):
    c=pickle.load(open('work/c2_%02d.pkl'%i,'rb')); o=outline(c); S=c.S; V,F=np.array(S.vertices),np.array(S.faces); g,C,n=panels(c,V,F,o); cl=CL[g]
    # one node per vertex and separable panel
    key={}; nv=[]; F2=F.copy()
    for t in range(len(F)):
        for j in range(3):
            k=(F[t,j],cl[t])
            if k not in key: key[k]=len(nv); nv.append(k)
            F2[t,j]=key[k]
    nv=np.array(nv); P=V[nv[:,0]].copy(); pc=nv[:,1]; links=[]
    by={}
    for k,(a,p) in enumerate(nv): by.setdefault(a,{})[p]=k
    for a,d in by.items():
        ps=list(d)
        for x in range(len(ps)):
            for y in range(x+1,len(ps)):
                p,q=sorted((ps[x],ps[y])); s={p,q}
                if s=={0,1} or s=={1,2} or s=={1,3}: links.append((d[p],d[q],CLIP,1.0))
                elif s=={0,2} or s=={0,3}: links.append((d[p],d[q],SEAM,1.0))
                elif s=={0,7}: links.append((d[p],d[q],CLIP,1.0))
                elif s in ({0,5},{0,6}): links.append((d[p],d[q],BOND,0.32))
                elif s=={0,13}: links.append((d[p],d[q],BOND,0.35))
                elif s=={0,4}: links.append((d[p],d[q],BOND,0.22))
                elif s in ({4,1},{4,2},{4,3},{13,7},{2,5},{3,6},{1,5},{1,6},{5,7},{6,7}): links.append((d[p],d[q],BOND,0.10))
    N=frame(c,o); R=N.rods(); FP=np.array(N.P); nf=len(FP)
    # the wing of the 350Z: a blade on two posts
    wing=[]; WT=[]; WG=[]
    if c.wing is not None:
        w=c.wing; top=w[w[:,1]>np.percentile(w[:,1],35)]; zz=np.linspace(w[:,2].min()+0.02,w[:,2].max()-0.02,13); x0,x1=np.percentile(top[:,0],[3,97]); yb=np.percentile(top[:,1],50); base=len(P); L=[]
        for z in zz:
            q=top[np.abs(top[:,2]-z)<0.08]; a,b=(np.percentile(q[:,0],[4,96]) if len(q)>10 else (x0,x1)); ya=np.median(q[q[:,0]<a+0.06][:,1]) if len(q)>10 else yb; yc=np.median(q[q[:,0]>b-0.06][:,1]) if len(q)>10 else yb
            L+= [(a,ya,z),(0.5*(a+b),0.5*(ya+yc)+0.012,z),(b,yc,z)]
        L=np.array(L); P=np.vstack([P,L]); pc=np.concatenate([pc,np.full(len(L),12)]); wing=np.arange(base,base+len(L))
        for k in range(12):
            for j in range(2):
                a,b,d,e=base+3*k+j,base+3*k+j+1,base+3*(k+1)+j,base+3*(k+1)+j+1; WT+=[(a,d,b),(b,d,e)]; WG+=[SPOILER]*2
        F2=np.vstack([F2,WT]); g=np.concatenate([g,WG])
    ns=len(P); P=np.vstack([P,FP]); nn=len(P); beams=[(a+ns,b+ns,ty,sc) for (a,b),(ty,sc) in N.B.items()]; rods=[(a+ns,b+ns,d+ns,ty,sc) for a,b,d,ty,sc in R]
    beams+=[(int(a),int(b),t,s) for a,b,t,s in links]
    if len(wing):
        for r in range(3):
            for k in range(11): rods.append((int(wing[3*k+r]),int(wing[3*k+3+r]),int(wing[3*k+6+r]),LIGHT,0.9))
        sh=np.nonzero(np.isin(pc[:ns],(0,13,4)))[0]; t=cKDTree(P[sh]); zpost=0.62*np.abs(P[wing][:,2]).max()
        for s in (-1,1):
            k=int(np.argmin(np.abs(P[wing[1::3]][:,2]-s*zpost))); d,j=t.query(P[wing[3*k+1]]-np.array([0,0.12,0]),k=4)
            for b in sh[j]:
                for r in (0,1,2): beams.append((int(wing[3*k+r]),int(b),LATCH,0.45))
    # welds between skin and frame; doors, lids and bumpers only get the few links they have in a real car
    FT=cKDTree(FP); body=np.nonzero(pc[:ns]==0)[0]; d,j=FT.query(P[body],k=3); W=set()
    for q,k in enumerate(body):
        for a in range(3):
            if d[q,a]<(0.20 if a<2 else 0.13): W.add((int(k),int(j[q,a])+ns))
    BT=cKDTree(P[body]); d,j=BT.query(FP,k=4)
    for f in range(nf):
        for a in range(4):
            if d[f,a]<0.33 and (a<3 or d[f,a]<0.2): W.add((int(body[j[f,a]]),f+ns))
    for a,b in W: beams.append((a,b,WELD,1.0))
    def tie(cluster,p,nodes,ty,sc,k=3,m=1):   # k skin nodes of a panel nearest to p, to the nearest of the given frame nodes
        idx=np.nonzero(pc[:ns]==cluster)[0]
        if not len(idx): return
        e=idx[np.argsort(np.linalg.norm(P[idx]-np.array(p),axis=1))[:k]]; f=np.array(nodes)
        for a in e:
            for b in f[np.argsort(np.linalg.norm(FP[f]-P[a],axis=1))[:m]]: beams.append((int(a),int(b)+ns,ty,sc))
    J=o.J; allf=np.arange(nf)
    for s,cn in ((-1,5),(1,6)):
        ap=J['apost',s]; po=[v for k,v in J.items() if k[0]=='post' and k[1]==s and (k[2]==0 or abs(k[2]-(o.door0-0.05))<0.03)][0]; ya=FP[ap][:,1]; lo,hi=ya.min(),ya.max()
        for y in (lo+0.28*(hi-lo),lo+0.80*(hi-lo)): p=FP[ap[int(np.argmin(np.abs(ya-y)))]]; tie(cn,(o.door1-0.05,p[1],p[2]),ap,HINGE,1.3,3,2)
        yb=FP[po][:,1]; mid=c.m['belt']-0.22; q=FP[po[int(np.argmin(np.abs(yb-mid)))]]; tie(cn,(o.door0+0.05,q[1],q[2]),po,LATCH,1.2,3,2)
        idx=np.nonzero(pc[:ns]==cn)[0]                       # waist rail and bar inside the door
        if len(idx)>20:
            pd=P[idx]; zo=np.sign(s)*pd[:,2]
            for y,sc in ((c.m['belt']-0.05,0.62),(0.5*(c.m['belt']+c.floor)+0.02,0.55)):
                xs=np.linspace(pd[:,0].min()+0.05,pd[:,0].max()-0.05,max(3,int(np.ptp(pd[:,0])/0.2)+1)); ch=[]
                for x in xs:
                    d_=np.hypot(pd[:,0]-x,(pd[:,1]-y)*1.5)+0.6*np.maximum(0,np.percentile(zo,70)-0.15-zo); k=int(idx[np.argmin(d_)])
                    if k not in ch: ch.append(k)
                for a,b in zip(ch[:-1],ch[1:]): beams.append((a,b,FRAME,sc*o.big))
                for a,b,d_ in zip(ch[:-2],ch[1:-1],ch[2:]): rods.append((a,b,d_,FRAME,sc*0.6*o.big))
    if not o.cab:
        for s in (-1,1): tie(4,(c.m['cowl'][0]+0.05,o.hood_y,s*0.60*o.hw),J['cowl']+J['shot',s][:3],HINGE,0.8,3,2)
        tie(4,(o.nose-0.25,o.hood_y,0),J['rad'],LATCH,1.0,3,2)
    if (pc[:ns]==13).any():
        if o.hatch or o.van: tops=J['cant',-1][-2:]+J['cant',1][-2:] ; hy=(o.rend-0.02,(o.rhead[1] if o.rhead else o.top-0.1))
        else: tops=J['shelf']; hy=(o.deck[0]-0.02,o.deck[1])
        for s in (-1,1): tie(13,(hy[0],hy[1],s*0.5*o.hw),tops,HINGE,0.8,3,2)
        tie(13,(o.tail+0.05,o.yr+0.2,0),J['rbeam']+J['panel'],LATCH,1.0,3,2)
    for cn,L in ((1,J['beam']),(7,J['rbeam'])):   # foam and brackets behind the bumpers: push easily, pull little
        idx=np.nonzero(pc[:ns]==cn)[0]
        if not len(idx): continue
        t=cKDTree(P[idx]); f=np.array(L); d,j=t.query(FP[f],k=3)
        for q,a in enumerate(f):
            for b in range(3):
                if d[q,b]<0.30: beams.append((int(idx[j[q,b]]),int(a)+ns,CLIP,1.4))
    # masses
    A=0.5*np.linalg.norm(np.cross(P[F2[:,1]]-P[F2[:,0]],P[F2[:,2]]-P[F2[:,0]]),axis=1); dens=np.full(16,7.5); dens[[FRONT,REAR]]=5.0; dens[[DOOR_L,DOOR_R]]=17.0; dens[[SCREEN,GLASS_L,GLASS_R,BACKLIGHT,SIDEGLASS]]=9.0; dens[[BONNET,BOOT]]=10.0
    M=np.zeros(nn); np.add.at(M,F2.ravel(),np.repeat(A*dens[g]/3,3)); M[:ns]=np.maximum(M[:ns],0.055); M[:ns]*=max(1.0,min(2.6,0.25*c.tare/M[:ns].sum())); M[:ns]=np.maximum(M[:ns],0.45*np.median(M[:ns])); wm=[]; ev=i in EV
    for k in ('W_0_1','W_0_0','W_1_1','W_1_0'): h=c.hub[k]; wm.append(float(np.clip(20*(h['r']/0.33)**2.4*(h['hw']/0.12)**0.6*(1.8 if o.truck and k[2]=='1' else 1),13,160)))
    em=(0.075 if ev else 0.150)*c.tare; rest=c.tare-em-sum(wm)-M[:ns].sum(); lin=np.zeros(nf); wt={RAIL:9.0,BOX:7.0,FRAME:8.0,PILLAR:6.5,LIGHT:3.0}
    for (a,b),(ty,sc) in N.B.items(): l=np.linalg.norm(FP[a]-FP[b])*wt[ty]*sc; lin[a]+=l/2; lin[b]+=l/2
    lin*=0.30*c.tare/lin.sum(); lin=np.maximum(lin,0.35); lump=rest-lin.sum()
    if lump<0.05*c.tare: lin*=(rest-0.05*c.tare)/lin.sum(); lump=rest-lin.sum()
    fl=(FP[:,1]<c.floor+0.30)&(FP[:,0]<o.fw+0.02)&(FP[:,0]>(c.m['xr']-0.25 if not (o.van or o.truck) else o.tail+0.3)); w=fl*1.0; w[FP[:,1]>c.floor+0.16]*=0.6
    dash=np.zeros(nf); dash[J['dash']]=1; w=w/w.sum()*0.86+dash/dash.sum()*0.14; lin+=w*lump; M[ns:]=lin
    # engine
    m=c.m; e=c.tare/1500; r=e**0.33
    if ev: h=np.array([0.20,0.16,0.30]); ec=np.array([m['xf']+0.02,m['yw']+0.10,0.0])
    elif o.cab: h=np.array([0.36*r,0.22*r,0.24*r]); ec=np.array([m['xf']-0.30 if m['xf']>o.fw-0.9 else m['xf'],max(m['yw']+0.18,c.floor+0.24*r),0.0])
    else:
        a,b=o.fw+0.05,FP[J['rad']][:,0].mean()-0.12; l=min(b-a,0.74 if i!=6 else 0.62); h=np.array([max(0.16,0.5*l*0.86),0.215*r,min(0.27*r,o.zr-0.03) if o.zr>0.3 else 0.26]); ex=a+0.5*l+(b-a-l)*0.25; ec=np.array([ex,min(max(m['yw']+0.15,c.floor+0.05+h[1]),min(o.line(ex+h[0]),o.line(ex))-0.09-h[1]),0.0])
    side=np.array(sorted(set(J['rail',-1][1:]+J['under',-1][:4]))),np.array(sorted(set(J['rail',1][1:]+J['under',1][:4]))); mounts=set()
    for L in side:
        for dx in (0.6,-0.6): mounts.add(int(L[np.argmin(np.linalg.norm(FP[L]-(ec+np.array([dx*h[0],0,0])),axis=1))]))
    fx=np.array(J['fire']); mounts.add(int(fx[np.argmin(np.abs(FP[fx][:,2]))])); mounts=[a+ns for a in mounts]
    # wheels hang on the frame around them
    an=[]
    for k,(s,q) in zip(('W_0_1','W_0_0','W_1_1','W_1_0'),((-1,0),(1,0),(-1,1),(1,1))):
        hc=c.hub[k]['c']; L=[a for key_,v in J.items() if isinstance(key_,tuple) and key_[1]==s and key_[0] in (('rail','under','shot') if q==0 else ('rear','rbox')) for a in v]; L=np.array(sorted(set(L+[J['tower' if q==0 else 'rtower',s]]))); dd=np.linalg.norm((FP[L]-hc)*np.array([1,1,0.6]),axis=1); T_=J['tower' if q==0 else 'rtower',s]; pick=[T_]+[int(a) for a in L[np.argsort(dd)] if a!=T_][:7]
        if hc[2]*s<0: print('side?',k,hc)
        an.append([a+ns for a in pick])
    cab=np.nonzero((FP[:,0]<min(o.door1+0.05,o.fw+0.05))&(FP[:,0]>max(o.door0-0.55,m['xr']+0.1))&(FP[:,1]<m['belt']+0.02))[0]+ns
    beams=[b for b in beams if b[0]!=b[1]]; strength=float((c.tare/1500)**0.85)
    if verbose: print(c.glb,'nn',nn,'skin',ns,'frame',nf,'tri',len(F2),'beams',len(beams),'rods',len(rods),'mass',round(M.sum()+em+sum(wm),1),'tare',c.tare,'wheel',[round(x,1) for x in wm],'eng',round(em),ec.round(2),h.round(2),'lump',round(lump),'cab',o.cab,'van',o.van,'hatch',o.hatch,'roof',o.roof,'rend',round(o.rend,2),'groups',np.bincount(g,minlength=16).tolist(),'min skin node',M[:ns].min().round(3),'frame node',M[ns:].min().round(2),M[ns:].max().round(1),'cabin',len(cab))
    # neighbours close together in memory
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import reverse_cuthill_mckee
    e=np.vstack([F2[:,[0,1]],F2[:,[1,2]],F2[:,[2,0]],np.array([b[:2] for b in beams])]); A_=coo_matrix((np.ones(len(e)*2),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),shape=(nn,nn)).tocsr()
    q=reverse_cuthill_mckee(A_[:ns,:ns],True); q=np.r_[q,ns+np.argsort(-P[ns:,0])]; inv=np.empty(nn,int); inv[q]=np.arange(nn)
    P,M=P[q],M[q]; pc=np.r_[pc[:ns],np.full(nf,-1)][q]; F2=inv[F2]; k=np.argsort(F2.min(1),kind='stable'); F2,g=F2[k],g[k]; beams=sorted([(int(inv[a]),int(inv[b]),t,s) for a,b,t,s in beams],key=lambda b:min(b[0],b[1])); rods=[(int(inv[a]),int(inv[b]),int(inv[d]),t,s) for a,b,d,t,s in rods]
    mounts=[int(inv[a]) for a in mounts]; an=[[int(inv[a]) for a in x] for x in an]; cab=inv[cab]
    D=O(); D.c,D.o,D.P,D.F,D.g,D.ns,D.beams,D.rods,D.M,D.ec,D.eh,D.em,D.mounts,D.an,D.wm,D.cab,D.strength,D.pc=c,o,P,F2,g,ns,beams,rods,M,ec,h,em,mounts,an,wm,cab,strength,pc
    return D
def pack(D,path=None):
    c=D.c; f=[c.tare,c.L,c.R,2*D.o.hw,D.strength]+list(D.ec)+list(D.eh)+[D.em]
    for k,w in zip(('W_0_1','W_0_0','W_1_1','W_1_0'),D.wm): h=c.hub[k]; f+=list(h['c'])+[h['r'],h['hw'],w]
    f+=[0.0]*(64-len(f)); f=np.array(f,np.float32); f=np.concatenate([f,np.hstack([D.P,D.M[:,None]]).astype(np.float32).ravel(),np.array([b[3] for b in D.beams],np.float32),np.array([r[4] for r in D.rods],np.float32)])
    n=[c.id,len(D.P),D.ns,len(D.F),len(D.beams),len(D.rods),len(D.cab),len(D.mounts)]+[len(a) for a in D.an]+[0]*4
    k=np.concatenate([n,np.hstack([D.F,D.g[:,None]]).ravel(),np.array([b[:3] for b in D.beams]).ravel(),np.array([r[:4] for r in D.rods]).ravel(),D.cab,D.mounts]+D.an).astype(np.int32)
    b=struct.pack('<4sIII',b'QSLV',1,len(f),len(k))+f.tobytes()+k.tobytes()
    if path: open(path,'wb').write(b)
    return b
def picture(D,path,yaw=35):
    import draw
    P,F,g=D.P,D.F,D.g; ims=[draw.view(P[:D.ns],F,g,y,p,(760,430)) for y,p in ((40,16),(-140,16),(90,8),(0,8))]
    col={RAIL:(200,30,30),BOX:(240,140,20),FRAME:(30,30,30),PILLAR:(20,90,200),LIGHT:(60,150,60),HINGE:(200,0,200),LATCH:(255,0,255)}
    ln=[(a,b,col[t]) for a,b,t,s in D.beams if t in col]
    e=[]; 
    for yaw,p in ((40,18),(90,6),(90,80)): ims.append(draw.view(P,None,None,yaw,p,(760,430),lines=ln,pts=D.mounts+[a for x in D.an for a in x]))
    draw.sheet(ims,2).save(path)
if __name__=='__main__':
    for i in [int(x) for x in sys.argv[1:]]:
        D=build(i,True); b=pack(D,'work/%02d.dat'%i); picture(D,'work/net_%02d.png'%i)
        open(carmesh.ROOT+'/lab/cars/%s_live.dat'%carmesh.CARS[i][1],'wb').write(gzip.compress(b,9,mtime=0))      # what the game reads
