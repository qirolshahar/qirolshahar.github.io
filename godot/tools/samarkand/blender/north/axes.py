# the middle lines of the two underpasses, and how the lanes lie beside them -> out/ax1.json, out/ax2.json
import json,numpy as np
from shapely.geometry import LineString,Point
S='/tmp/claude-0/s/512271166213/scratchpad/sam3/'; d=json.load(open(S+'out/map.json')); N=d['nodes']; ln=lambda k:LineString([N[str(i)] for i in d['ways'][k][0] if str(i) in N])
def prof(ax,ks,s0,s1,step):
    for s in np.arange(s0,s1,step):
        q=ax.interpolate(s); r=ax.interpolate(s+1); o=np.array([q.x,q.y]); t=np.array([r.x-q.x,r.y-q.y]); n=np.array([-t[1],t[0]]); cut=LineString([o-n*40,o+n*40]); row=[]
        for k in ks:
            g=cut.intersection(ln(k))
            if not g.is_empty: g=g if g.geom_type=='Point' else g.geoms[0]; row.append(k[-4:]+':%.1f'%((np.array([g.x,g.y])-o)@n))
        print(round(s),(round(q.x),round(q.y)),*row)
def mid(a,b):
    out=[]
    for s in np.arange(0,a.length,6): p=a.interpolate(s); q=b.interpolate(b.project(p)); out.append(((p.x+q.x)/2,(p.y+q.y)/2))
    return out
J=lambda ks:LineString([c for i,k in enumerate(ks) for c in list(ln(k).coords)[(1 if i else 0):]])
E1=J(['1410559042','1019644092','1019644091']); W1=J(['1019644090','1019644089','1214867347'])
ax=LineString(mid(LineString(list(E1.coords)[::-1]),W1)); print('AX1',ax.length,ax.coords[0],ax.coords[-1]); json.dump([list(p) for p in ax.coords],open(S+'out/ax1.json','w'))
prof(ax,['1410559042','1019644092','1019644091','1019644090','1019644089','1214867347','1204801852','1204801853','1204801854','1204801857','1204801859','1019644085','1019644088','1019644086','1019644087','561583030','1189706745','684258241','684258242','136894992','1293683460','1293683458','1204801850','1204801851','1204801855'],5,400,14)
S2=J(['110296433','1502179022','1502179023','136894990']); N2=J(['143605478','1502179024','110296374']); ax2=LineString(mid(S2,N2)); print('AX2',ax2.length,ax2.coords[0],ax2.coords[-1]); json.dump([list(p) for p in ax2.coords],open(S+'out/ax2.json','w'))
prof(ax2,['110296433','110296374','1502179022','1502179023','1502179024','136894990','143605478','1112465957','1112465958','1502179020','1502179021','110296448','1595232995','110296414','1589105831','1589105832','1589105833','1589105834','684371517','481469458','481469459'],5,350,12)
