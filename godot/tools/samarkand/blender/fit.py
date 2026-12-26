# the ground of the map meets the ground of the scans; what the scan already has is taken out of the plan
import sys,json,math,numpy as np,shapely
from shapely.geometry import Polygon,Point,box
from shapely.ops import unary_union
from scipy import ndimage as nd
W=sys.argv[1]; L=json.load(open(W+'/out/'+(sys.argv[3] if len(sys.argv)>3 else 'layout.json'))); G=L['land']; H=np.array(G['h']); X0,Z0,ST=G['x0'],G['z0'],G['step']
def rings(d): return [Polygon(r[0],r[1:]).buffer(0) for r in d]
C=unary_union(rings(L['carriage'])); res={}
def hs(H,x,z):
    u=np.clip((x-X0)/ST,0,H.shape[1]-1.001); v=np.clip((z-Z0)/ST,0,H.shape[0]-1.001); i=u.astype(int); j=v.astype(int); a=u-i; b=v-j; return (H[j,i]*(1-a)+H[j,i+1]*a)*(1-b)+(H[j+1,i]*(1-a)+H[j+1,i+1]*a)*b
gx=X0+np.arange(H.shape[1])*ST; gz=Z0+np.arange(H.shape[0])*ST; XX,ZZ=np.meshgrid(gx,gz)
for k in sys.argv[2].split(','):
    g=json.load(open(f'{W}/out/gr_{k}.json')); n=g['n']; low=np.array([np.nan if v is None else v for v in g['low']]).reshape(n[1],n[0]); c=g['cell']; m=np.isfinite(low); m=nd.binary_opening(nd.binary_closing(m,iterations=2),iterations=2); lb,q=nd.label(m); 
    if q>1: m=lb==1+np.argmax(nd.sum(m,lb,range(1,q+1)))
    m=nd.binary_fill_holes(m); er=nd.binary_erosion(m,iterations=1)
    cells=[box(g['g0'][0]+i*c,g['g0'][1]+j*c,g['g0'][0]+(i+1)*c,g['g0'][1]+(j+1)*c) for j,i in zip(*np.nonzero(er))]; F=unary_union(cells).buffer(2.2).buffer(-2.2).simplify(.8); cut=unary_union([box(g['g0'][0]+i*c,g['g0'][1]+j*c,g['g0'][0]+(i+1)*c,g['g0'][1]+(j+1)*c) for j,i in zip(*np.nonzero(np.isfinite(low)))]).convex_hull.buffer(-1.0) if k=='temur' else F.difference(C.buffer(2.4)).buffer(-1).buffer(1)
    cut=max(cut.geoms,key=lambda a:a.area) if cut.geom_type!='Polygon' else cut
    # the ground near the rim: low cells that are not on a roof
    lo=np.where(m,low,np.nan); f=np.where(np.isfinite(lo),lo,99); mn=nd.minimum_filter(f,size=11); ok=np.isfinite(lo)&(lo-mn<1.6)
    jj,ii=np.nonzero(ok); px=g['g0'][0]+(ii+.5)*c; pz=g['g0'][1]+(jj+.5)*c; ph=lo[ok]; ins=shapely.contains_xy(cut,px,pz); d=shapely.distance(shapely.points(px,pz),cut.exterior); rim=(d<7)&ins
    y0=float(np.median(hs(H,px[rim],pz[rim])-ph[rim])); rx,rz,rh=px[rim],pz[rim],ph[rim]+y0
    # the land takes the rim's height, and goes back to its own in 45 m
    dd=shapely.distance(shapely.points(XX.ravel(),ZZ.ravel()),cut).reshape(XX.shape); near=np.argwhere(dd<45)
    for j,i in near:
        w=1/((rx-gx[i])**2+(rz-gz[j])**2+4)**1.5; r=(rh*w).sum()/w.sum(); t=1-dd[j,i]/45; t=t*t*(3-2*t); H[j,i]=H[j,i]*(1-t)+(r-(.03 if dd[j,i]>0 else .03))*t
    gone=[b['id'] for b in L['buildings'] if (lambda p:p.intersection(F).area>.35*p.area)(Polygon(b['p'][0]).buffer(0))]
    res[k]={'y0':y0,'cut':[[round(a,2),round(b,2)] for a,b in cut.exterior.coords],'gone':gone}; print('FIT',k,'y0',round(y0,2),'area',round(cut.area),'of',round(F.area),'rim spread',round(float(np.std(rh-hs(H,rx,rz))),2),'houses out',len(gone))
G['h']=np.round(H,3).tolist(); L['land']=G; json.dump(L,open(W+'/out/layout2.json','w')); json.dump(res,open(W+'/out/fit.json','w'))
