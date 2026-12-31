# what stood along the way to the station stays as it was: its houses and trees come from the old plan, the rest from the new one
# splice.py layout  (out/layout_new.json + out/layout_old.json -> out/layout.json)   |   splice.py bld  (hs/bld.json + hs/bld_old.json -> hs/bld.json)
import sys,json,shapely
from shapely.geometry import Polygon,Point
from shapely.ops import unary_union
from shapely.strtree import STRtree
S='/tmp/claude-0/s/512271166213/scratchpad/sam4/'; _o=json.load(open(S+'out/area_old.json')); OLD=Polygon(_o['area'],_o['holes']).buffer(0); shapely.prepare(OLD); R=lambda f:json.load(open(S+f))
if sys.argv[1]=='layout':
    N,O=R('out/layout_new.json'),R('out/layout_old.json'); D={b['id']:b for b in O['buildings']}; same=other=0; B=[]
    car=unary_union([Polygon(q[0],q[1:]).buffer(0) for q in N['carriage']]); shapely.prepare(car)
    for b in N['buildings']:
        o=D.get(b['id'])
        if o and not Polygon(o['p'][0]).intersects(car): B.append(o); same+=1
        else: B.append(b); other+=o is not None
    lost=[i for i in D if i not in {b['id'] for b in N['buildings']}]
    I=OLD.buffer(-3); shapely.prepare(I); bad=unary_union([car.buffer(.8)]); shapely.prepare(bad)
    T=[t for t in O['trees'] if not bad.contains(Point(t[:2]))]; k=len(T); G=STRtree([Point(t[:2]) for t in T])
    T+=[t for t in N['trees'] if not I.contains(Point(t[:2])) and len(G.query(Point(t[:2]).buffer(5.4),predicate='intersects'))==0]
    N['buildings']=B; N['trees']=T; json.dump(N,open(S+'out/layout.json','w')); print('houses kept',same,'changed',other,'lost',lost,'new',len(B)-same-other,'trees kept',k,'of',len(O['trees']),'new',len(T)-k)
    # the streets that were there: the same lines?
    a={r['id']:r for r in O['roads']}; print('streets moved',[r['name'] or r['id'] for r in N['roads'] if r['id'] in a and (r['p']!=a[r['id']]['p'] or r['w']!=a[r['id']]['w'])])
elif sys.argv[1]=='land':
    import numpy as np
    from scipy.ndimage import gaussian_filter1d
    N,O=R('hs/land.json'),R('hs/land_old.json'); H,K=np.array(N['h']),np.array(O['h']); k_=H.copy(); k_[-K.shape[0]:,:K.shape[1]]=K; K=k_; st=N['step']; xs=N['x0']+np.arange(H.shape[1])*st; zs=N['z0']+np.arange(H.shape[0])*st; X,Z=np.meshgrid(xs,zs); P=shapely.points(X,Z)
    D=shapely.distance(OLD,P); t=np.clip((D-25)/130,0,1); t=t*t*(3-2*t); print('new minus old land at its edge',np.percentile((H-K)[(D<30)&(D>0)],[0,10,50,90,100]).round(1)); H=K*(1-t)+H*t
    # the joining streets run evenly: nowhere steeper than 7 in the hundred, level across
    L=R('out/layout.json'); from shapely.geometry import LineString; from shapely.ops import linemerge
    from scipy.interpolate import RegularGridInterpolator as RI
    Q_=20; 
    for it in range(3):
        G=RI((zs,xs),H,bounds_error=False,fill_value=None); num=np.zeros_like(H); den=np.zeros_like(H)
        for n,w in(('Kurchatov',14),('Alisher Navoiy',20),('Gagarin',20),('Shota',12),('Laxutiy',12),('Ekskavator',12),('Ogaxiy',12),('Daxbet',22),('Motrid',22),('Ibn Sino',22),('Rudakiy',22)):
            m=linemerge([LineString(r['p']) for r in L['roads'] if r['name'].startswith(n) and (r['kind'] in('secondary','tertiary','unclassified') or n in('Daxbet','Motrid','Ibn Sino','Rudakiy') and r['kind']=='primary' and max(q[0] for q in r['p'])>-60)]); 
            for l in(m.geoms if hasattr(m,'geoms') else [m]):
                if l.length<40: continue
                d=np.linspace(0,l.length,max(int(l.length/8),6)); A=np.array([l.interpolate(q).coords[0] for q in d]); h=G(A[:,::-1]); up=np.array([(h-.065*np.abs(d-q)).max() for q in d]); dn=np.array([(h+.065*np.abs(d-q)).min() for q in d]); g=gaussian_filter1d((up+dn)/2,3,mode='nearest')
                if it==0: print(n,round(l.length),'heights',g[::12].round(1).tolist(),'steepest before %',round(float(np.abs(np.diff(h)/np.diff(d)).max()*100),1),'after',round(float(np.abs(np.diff(g)/np.diff(d)).max()*100),1))
                for (x,z),y in zip(A,g):
                    i0,j0=int((x-xs[0])/st),int((z-zs[0])/st); a=slice(max(j0-3,0),j0+5); b=slice(max(i0-3,0),i0+5); r=np.hypot(X[a,b]-x,Z[a,b]-z); e=np.exp(-(r/w)**2); num[a,b]+=e*y; den[a,b]+=e
        k=np.clip(den*1.2,0,1)*t*(Z<-985); H=np.where(den>1e-6,H*(1-k)+num/np.maximum(den,1e-9)*k,H)
    # the canal's banks lie level with the bridge over it (the measured land has the bed itself in it)
    d_=R('out/map.json'); r_=LineString([d_['nodes'][str(i)] for i in d_['ways']['113599814'][0] if str(i) in d_['nodes']]); c0=Point(-19,-2808); y0=float(RI((zs,xs),H)([[c0.y,c0.x]])[0]); s0=r_.project(c0); s_=np.array([r_.project(Point(x,z)) for x,z in zip(X.ravel(),Z.ravel())]).reshape(X.shape); d__=shapely.distance(r_,P); near=np.abs(s_-s0)<420
    e=np.clip((95-d__)/62,0,1); e=e*e*(3-2*e)*near*np.clip((420-np.abs(s_-s0))/80,0,1)*(shapely.distance(OLD,P)>60); H=H*(1-e)+(y0-.002*(s_-s0))*e; print('bridge level',round(y0,2))
    N['h']=[[round(float(v),2) for v in a] for a in H]; json.dump(N,open(S+'hs/land.json','w')); A=json.load(open(S+'out/area.json')); A=Polygon(A['area'],A['holes']); m=shapely.contains(A,P)&(D>0); sl=np.hypot(*np.gradient(H,st))*100; print('slopes on the new land %: mean',sl[m].mean().round(1),'p90',np.percentile(sl[m],90).round(1),'max',sl[m].max().round(1),'changed inside the old',np.abs(H-K)[D==0].max())
else:
    N,O=R('hs/bld.json'),R('hs/bld_old.json'); Q=[Polygon(b['p'][0]).buffer(0) for b in O]; T=STRtree(Q); I=OLD.buffer(-1.2); shapely.prepare(I); L={b['id'] for b in O}; out=list(O); n=0
    car=unary_union([Polygon(q[0],q[1:]).buffer(0) for q in R('out/layout.json')['carriage']]); shapely.prepare(car); print('kept but on a street now',[b['id'] for b,q in zip(O,Q) if q.intersects(car)])
    for b in N:
        p=Polygon(b['p'][0]).buffer(0)
        if not b['new'] and b['id'] in L or I.contains(p) or sum(p.intersection(Q[i]).area for i in T.query(p))>.02*p.area: continue
        if b['new']: n+=1; b['id']=9400000000+n
        out.append(b)
    out=[b for b in out if not(b['id']==970065626)]
    json.dump(out,open(S+'hs/bld.json','w'),ensure_ascii=False); print('houses',len(O),'->',len(out))
