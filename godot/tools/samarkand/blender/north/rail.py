# the railway below the bridge on Motrid street: a bed of broken stone with two tracks, masts for the wires; it runs on over the
# fields on both sides.   rail.py LAND.dat ROAD.json -> out/rail.pkl   (LAND: the fields as the game draws them, meet_strip.py)
import json,pickle,sys,math,numpy as np,shapely
sys.path.insert(0,'/tmp/claude-0/s/512271166213/scratchpad/sam4/py'); from own import Own
from shapely.geometry import LineString,Polygon,Point
from scipy.ndimage import gaussian_filter1d,maximum_filter1d
S='/tmp/claude-0/s/512271166213/scratchpad/sam4/out/'; lf,rj=sys.argv[1:3]; M=json.load(open(S+'map.json')); ND=M['nodes']; G=json.load(open(S+'layout2.json'))['land']; A=json.load(open(S+'area.json')); AR=Polygon(A['area'],A['holes'])
R=json.load(open(rj))['land']; LD=np.fromfile(lf,'<f4').reshape(int(R['nz']),int(R['nx'])); H=np.array(G['h'])
def samp(h,x0,z0,st,x,z):
    u=np.clip((np.asarray(x)-x0)/st,0,h.shape[1]-1.001); v=np.clip((np.asarray(z)-z0)/st,0,h.shape[0]-1.001); i,j=u.astype(int),v.astype(int); u=u-i; v=v-j; return np.where(u+v<1,h[j,i]+(h[j,i+1]-h[j,i])*u+(h[j+1,i]-h[j,i])*v,h[j+1,i+1]+(h[j+1,i]-h[j+1,i+1])*(1-u)+(h[j,i+1]-h[j+1,i+1])*(1-v))
hgt=lambda x,z:np.where(shapely.contains_xy(AR,x,z),samp(H,G['x0'],G['z0'],G['step'],x,z),samp(LD,R['x'],R['z'],R['step'],x,z))
def line(*ks):
    p=[]
    for k in ks: q=[tuple(ND[str(i)]) for i in M['ways'][k][0] if str(i) in ND]; q=q if q[0][0]<q[-1][0] else q[::-1]; p+=q if not p else q[1:]
    return LineString(p)
a=line('141957498','896761097','221640886'); b=line('896761100','896761098','896761094'); X0,X1=-1180.,-235.
n=int((X1-X0)/3); ax=[]
for i in range(n+1):
    x=X0+(X1-X0)*i/n; v=LineString([(x,-4100),(x,-3600)]); ax.append((x,(a.intersection(v).y+b.intersection(v).y)/2))
P=np.array(ax); P[:,1]=gaussian_filter1d(P[:,1],4,mode='nearest'); s=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]; t=np.gradient(P,axis=0); t/=np.hypot(*t.T)[:,None]; m=np.stack([-t[:,1],t[:,0]],1)
g=np.array([hgt(*(P+m*o).T) for o in np.linspace(-6,6,7)]); top=g.max(0)+.30; y=gaussian_filter1d(maximum_filter1d(top,9),16,mode='nearest'); y=np.maximum(gaussian_filter1d(np.maximum(y,top),8,mode='nearest'),top); y=gaussian_filter1d(y,3,mode='nearest'); print('rail',round(s[-1]),'above the ground',np.percentile(y-g.max(0),[0,50,100]).round(2),'steepest %',(np.abs(np.gradient(y,s)).max()*100).round(1),'heights',y[::60].round(1).tolist())
O=Own('rail',D=1.6); CONC,STEEL,BED=101,103,112; UPV=(0,1,0)
def band(o0,h0,o1,h1,layer,tint,want,**kw):
    f=lambda v:v if isinstance(v,np.ndarray) else np.full(len(s),float(v)); p0,p1=P+m*f(o0)[:,None],P+m*f(o1)[:,None]; v=np.stack([np.stack([p0[:,0],f(h0) if isinstance(h0,np.ndarray) else y+h0,p0[:,1]],1),np.stack([p1[:,0],f(h1) if isinstance(h1,np.ndarray) else y+h1,p1[:,1]],1)]); w=np.asarray(want,float); w=w if w.shape==(3,) else np.array([m[len(s)//2][0]*w[0],w[1],m[len(s)//2][1]*w[0]])
    O.add(v,np.stack([np.stack([s,f(o0)],1),np.stack([s,f(o1)],1)]),layer,tint,w,**kw)
W1=(1,1,1)
band(-4.6,.30,4.6,.30,BED,W1,UPV)
for sg in(-1,1): band(sg*4.6,.30,sg*5.9,np.minimum(hgt(*(P+m*sg*5.9).T)-.25,y-.05),BED,W1,(sg,1.))
for c in(-2.05,2.05):
    for r in(-.76,.76):
        o=c+r; band(o-.036,.47,o+.036,.47,STEEL,(.62,.60,.58),UPV,solid=False)
        for sg in(-1,1): band(o+sg*.036,.47,o+sg*.036,.30,STEEL,(.22,.14,.10),(sg,0),solid=False)
i=8
while i<len(s)-4:
    for sg in(-1,1):
        o=P[i]+m[i]*sg*5.35; yy=y[i]; O.box(o,t[i],m[i],.28,.30,yy-.6,yy+8.6,CONC,(.92,.91,.88)); q=o-m[i]*sg*1.65; O.box(q,m[i],t[i],3.1,.07,yy+6.95,yy+7.03,STEEL,(.42,.45,.46),bottom=True,solid=False); O.box(q,m[i],t[i],3.1,.05,yy+7.95,yy+8.0,STEEL,(.42,.45,.46),bottom=True,solid=False)
    i+=18
O.extra=dict(lamps=[],cols=[]); pickle.dump([O.done()],open(S+'rail.pkl','wb'))
J=json.load(open(rj)); J['rail']=[round(float(v),2) for q in P[::10] for v in q]; json.dump(J,open(rj,'w'),separators=(',',':'))
