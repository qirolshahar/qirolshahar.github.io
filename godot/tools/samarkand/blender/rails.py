# low iron railings along the lawns of parks where these border a wide street, as street pictures show them; added to props.bin/json
# usage: rails.py layout2.json full.pkl GAMEDIR [picture]
import sys,json,math,pickle,numpy as np,shapely
from shapely.geometry import LineString,Polygon,Point
from shapely.ops import unary_union
from shapely.strtree import STRtree
L=json.load(open(sys.argv[1])); D=pickle.load(open(sys.argv[2],'rb')); B=sys.argv[3]+'/bin/'; T=json.load(open(B+'props.json')); X0,Z0,X1,Z1=L['area']; KERB=.14
G=L['land']; GX,GZ,ST=G['x0'],G['z0'],G['step']; H=np.array(G['h'])
def hg(x,z):
    u=(x-GX)/ST; v=(z-GZ)/ST; i=int(min(max(u,0),H.shape[1]-2)); j=int(min(max(v,0),H.shape[0]-2)); a=u-i; b=v-j; h00,h10,h01,h11=H[j,i],H[j,i+1],H[j+1,i],H[j+1,i+1]
    return float(h00+(h10-h00)*a+(h01-h00)*b if a+b<1 else h11+(h01-h11)*(1-a)+(h10-h11)*(1-b))
PO=lambda k:unary_union([Polygon(a[0],a[1:]).buffer(0) for a in L[k]])
lawn=PO('green'); big=[g for g in lawn.buffer(2.6).buffer(-2.6).geoms if g.area>1500]; park=unary_union(big).intersection(lawn); shapely.prepare(park); C=PO('carriage'); shapely.prepare(C)
no=unary_union([Point(-94,281).buffer(78)]+[PO(k) for k in('ped','walk','service','parking','carriage','water')]+[Polygon(b['p'][0]).buffer(.4) for b in L['buildings']]+[Point(c).buffer(5) for c in L['crossings']]+[Polygon(l['p']).buffer(1) for l in D['lots']]+[Polygon(q['cut']).buffer(2) for q in json.load(open(sys.argv[1].replace('layout2','fit'))).values()]); shapely.prepare(no)
TR=STRtree([Point(t[0],t[2]) for t in D['trees']]+[Point(a[0],a[2]) for k in('lamps','sign','sig','board') for a in D[k]]); FC=STRtree([Point(a[0],a[2]) for a in D['fence']]); HD=[t for t in D['trees'] if t[3]==7]
out=[]; seen=[]
for r in L['roads']:
    if r['kind'] not in('primary','secondary') or len(r['p'])<2: continue
    l=LineString(r['p'])
    for sd in(1,-1):
        run=[]; runs=[]
        for q in np.arange(1,l.length-1,2.0):
            a,b=l.interpolate(q-.4),l.interpolate(q+.4); n=math.hypot(b.x-a.x,b.y-a.y) or 1; ux,uz=(b.x-a.x)/n,(b.y-a.y)/n; c=l.interpolate(q); P=lambda o:(c.x-uz*o*sd,c.y+ux*o*sd); o=r['w']/2+.8; hit=None
            while o<r['w']/2+13:
                p=P(o); pt=Point(p)
                if park.contains(pt): hit=o; break
                if o>r['w']/2+3 and C.contains(pt): break      # another street lies between
                o+=.15
            if hit is None or not(X0+4<P(hit)[0]<X1-4 and Z0+4<P(hit)[1]<Z1-4) or (run and abs(hit-run[-1][0])>.9): runs.append(run); run=[]; 
            if hit is not None: run.append((hit,P(hit+.32)))
        runs.append(run)
        for u in runs:
            u=[p for _,p in u]; good=[]
            for a,b in zip(u,u[1:]):
                s=LineString([a,b]); d=s.length; m=s.interpolate(.5,normalized=True); ok=1.2<d<3.0 and not no.intersects(s) and not len(FC.query(m.buffer(4),predicate='intersects')) and not len(TR.query(s.buffer(.42),predicate='intersects')) and all(m.distance(k)>1.6 for k in seen[-4000:] if abs(k.x-m.x)<2)
                good.append((ok,a,b,d))
            i=0
            while i<len(good):
                j=i
                while j<len(good) and good[j][0]: j+=1
                if j-i>=4:
                    for _,a,b,d in good[i:j]: out.append((a[0],hg(*a)+KERB-.06,a[1],math.atan2(b[1]-a[1],b[0]-a[0]),d,hg(*b)-hg(*a))); seen.append(LineString([a,b]).interpolate(.5,normalized=True))
                i=j+1
print('panels',len(out),'metres',round(sum(o[4] for o in out)))
# ---- the panel: 2 m of it, a post at its start
def mesh(q):
    P=[];N=[];F=[]
    def box(x0,x1,y0,y1,z0,z1,caps=True):
        for ax,(lo,hi) in enumerate(((x0,x1),(y0,y1),(z0,z1))):
            for s,v in((-1,lo),(1,hi)):
                if not caps and ax==(1 if y1-y0>max(x1-x0,z1-z0) else 0 if x1-x0>z1-z0 else 2): continue
                o=[k for k in range(3) if k!=ax]; w=[(x0,x1),(y0,y1),(z0,z1)]; b=len(P); n=[0,0,0]; n[ax]=s
                for i,j in((0,0),(1,0),(1,1),(0,1)): p=[0,0,0]; p[ax]=v; p[o[0]]=w[o[0]][i]; p[o[1]]=w[o[1]][j]; P.append(p); N.append(n)
                f=[(0,1,2),(0,2,3)]; e=np.cross(np.subtract(P[b+1],P[b]),np.subtract(P[b+2],P[b]))
                F.extend([tuple(b+k for k in(t if e[ax]*s>0 else t[::-1])) for t in f])
    box(-.035,.035,0,1.02,-.035,.035); 
    if q: box(-.05,.05,1.02,1.06,-.05,.05); box(-.03,.03,1.06,1.13,-.03,.03)
    for y,h in((.12,.03),(.66,.028),(.86,.034)): box(0,2,y,y+h,-.014 if h<.034 else -.022,.014 if h<.034 else .022,False)
    n=10 if q else 5
    for i in range(n): x=(i+.5)*2/n+.0; box(x-.0085*(1 if q else 1.9),x+.0085*(1 if q else 1.9),.14,.665,-.0085,.0085,False)
    if q:
        for i in range(n):      # rings between the upper rails
            x=(i+.5)*2/n; b=len(P); R=.083
            for k in range(8):
                a=k*math.pi/4
                for rr in(R,R-.017): P.append([x+rr*math.cos(a),.774+rr*math.sin(a),0]); N.append([0,.3,.95])
            for k in range(8): i0,i1=b+k*2,b+(k+1)%8*2; F+= [(i0,i1,i0+1),(i1,i1+1,i0+1),(i0,i0+1,i1),(i1,i0+1,i1+1)]
    return np.array(P,'<f4'),np.array(N,'<f4'),np.array(F,'<i4')
raw=open(B+'props.bin','rb').read(); raw=bytearray(raw[:T.get('_end',len(raw))]); T['_end']=len(raw)
def put(a): a=np.ascontiguousarray(a); o=len(raw); raw.extend(a.tobytes()); return [o,a.nbytes]
for q in(1,0): p,n,f=mesh(q); c=np.tile(np.array([[52,60,55,255]],np.uint8),(len(p),1)); T[f'ra_{1-q}']=dict(p=put(p),n=put(n),uv=put(np.zeros((len(p),2),'<f4')),col=put(c),i=put(f.ravel()),kind='prop',nt=len(f)); print('ra',1-q,len(f))
T['_place']['ra']=dict(n=len(out),d=put(np.array([(*o[:4],1.0) for o in out],'<f4'))); open(B+'props.bin','wb').write(raw); json.dump(T,open(B+'props.json','w'))
if len(sys.argv)>4:
    from PIL import Image,ImageDraw
    im=Image.new('RGB',(int(X1-X0),int(Z1-Z0)),(225,222,215)); d=ImageDraw.Draw(im)
    for k,c in(('green',(150,190,120)),('ped',(215,200,180)),('walk',(200,190,190)),('carriage',(120,120,125))):
        for a in L[k]: d.polygon([(x-X0,z-Z0) for x,z in a[0]],fill=c); [d.polygon([(x-X0,z-Z0) for x,z in h],fill=(225,222,215)) for h in a[1:] if len(h)>2]
    for b in L['buildings']: d.polygon([(x-X0,z-Z0) for x,z in b['p'][0]],fill=(180,150,130))
    for a in D['fence']: d.ellipse([a[0]-X0-1,a[2]-Z0-1,a[0]-X0+1,a[2]-Z0+1],fill=(0,0,255))
    for o in out: d.line([(o[0]-X0,o[2]-Z0),(o[0]-X0+math.cos(o[3])*o[4],o[2]-Z0+math.sin(o[3])*o[4])],fill=(255,0,0),width=3)
    im.save(sys.argv[4])
