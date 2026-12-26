# the big advertising screens: a free corner at every large crossroads. usage: ads.py W full.pkl  -> W/game/bin/ads.json/.bin (shape), W/out/ads.json (places)
import sys,json,math,pickle,numpy as np
from PIL import Image,ImageDraw
from shapely.geometry import Point,Polygon,LineString,box
from shapely.strtree import STRtree
from shapely import affinity
W,PKL=sys.argv[1:3]; L=json.load(open(W+'/out/layout2.json')); D=pickle.load(open(PKL,'rb')); SW,SH,FOOT=8.0,4.5,5.2
MAIN=[(-655,-314),(-345,76),(-375,-114),(-287,-672),(-1059,-332),(-839,-325),(-803,447),(-230,425),(432,-248),(416,-487),(354,70),(1201,-72),(-616,1139),(815,-930),(393,896),(-476,796),(-1003,98)]
BP=STRtree(bp:=[Polygon(b['p'][0]).buffer(0) for b in L['buildings']]); TR=np.array([(t[0],t[2]) for t in D['trees'] if t[3] not in(7,)]); PO=np.array([(a[0],a[2]) for k in('lamps','sign','sig','board') for a in D[k]])
KEEP=[Polygon(p) for s in L.get('sites',[]) for p in s.get('block',[])] if isinstance(L.get('sites'),list) else []
CLS={'asphalt':1,'asphalt2':1,'service':1,'parking':1,'lane':1,'ariq':1,'water':1,'walk':2,'ped':2,'yard':2,'stone':2,'green':3,'soil':3,'kerb':1}
R=70.; PX=5
def local(cx,cz):
    n=int(2*R*PX); im=Image.new('L',(n,n),0); d=ImageDraw.Draw(im); yy=Image.new('F',(n,n),-99.); e=ImageDraw.Draw(yy)
    for k in('green','soil','yard','walk','ped','stone','service','parking','lane','asphalt','asphalt2','ariq','water','kerb'):
        if k not in D['flat']: continue
        v,_,f=D['flat'][k][:3]; p=v[f]; m=(np.abs(p[:,:,0].mean(1)-cx)<R+8)&(np.abs(p[:,:,2].mean(1)-cz)<R+8)
        for t in p[m]: q=[((a[0]-cx+R)*PX,(a[2]-cz+R)*PX) for a in t]; d.polygon(q,fill=CLS[k]); e.polygon(q,fill=float(t[:,1].mean()))
    return np.asarray(im),np.asarray(yy)
RD=[(LineString(r['p']),r) for r in L['roads'] if r['kind'] in('primary','trunk','secondary','tertiary','residential','unclassified')]; RT=STRtree([r[0] for r in RD])
out=[]
for cx,cz in MAIN:
    C=Point(cx,cz); m,yy=local(cx,cz); best=None
    # directions the cars come from
    ax=[]
    for i in RT.query(C.buffer(30)):
        g,r=RD[i]
        for s in(-40,40):
            q=g.interpolate(min(max(g.project(C)+s,0),g.length)); l=math.hypot(q.x-cx,q.y-cz)
            if l>22 and r['kind'] in('primary','trunk','secondary','tertiary'): ax.append(((q.x-cx)/l,(q.y-cz)/l,r['w']))
    for rr in np.arange(13,46,2.):
        for a in np.arange(0,360,6.):
            x,z=cx+rr*math.cos(math.radians(a)),cz+rr*math.sin(math.radians(a)); i,j=int((x-cx+R)*PX),int((z-cz+R)*PX)
            w=m[max(j-4,0):j+5,max(i-4,0):i+5]
            if w.min()<2: continue
            for ux,uz,wd in ax or [((cx-x)/rr,(cz-z)/rr,8)]:
                # it looks up the street: over the crossing at those who drive towards it
                f=((cx-x)/rr*.55+ux*.45,(cz-z)/rr*.55+uz*.45); l=math.hypot(*f); 
                if l<.75: continue
                f=(f[0]/l,f[1]/l); t=(-f[1],f[0]); rect=Polygon([(x+t[0]*s*(SW/2+.4)+f[0]*k,z+t[1]*s*(SW/2+.4)+f[1]*k) for s,k in((-1,-.6),(1,-.6),(1,.7),(-1,.7))])
                if any(bp[q].intersects(rect.buffer(.8)) for q in BP.query(rect.buffer(.8))): continue
                if len(PO) and np.hypot(PO[:,0]-x,PO[:,1]-z).min()<1.6: continue
                over=0
                for s in np.linspace(-1,1,9):
                    ii,jj=int((x+t[0]*s*SW/2-cx+R)*PX),int((z+t[1]*s*SW/2-cz+R)*PX); over+=(0<=ii<m.shape[1] and 0<=jj<m.shape[0] and m[jj,ii]==1)
                see=0; tc=0
                for dist in(20,40,65):
                    v=(x+f[0]*dist,z+f[1]*dist); ln=LineString([(x,z),v]).buffer(1.6); see+=sum(bp[q].intersects(ln) for q in BP.query(ln)); o=TR-[x,z]; u=o@np.array(f); s_=np.abs(o@np.array(t)); tc+=((u>-1)&(u<dist)&(s_<4.5+u*.02)).sum()*{20:1.,40:.5,65:.25}[dist]
                near=(np.hypot(TR[:,0]-x,TR[:,1]-z)<4.2).sum() if len(TR) else 0
                sc=rr*.05+over*1.3+see*4+tc*1.1+near*2.5-wd*.12
                if any(math.hypot(o[0]-x,o[2]-z)<60 for o in out): continue
                if best is None or sc<best[0]: best=(sc,x,float(yy[j,i]),z,math.atan2(f[1],f[0]),f,over,see,tc,near)
    if best is None or best[0]>14: print('no place at',cx,cz,best and round(best[0],1)); continue
    sc,x,y,z,yw,f,*q=best; out.append((x,y,z,yw)); print(len(out),(cx,cz),'at',round(x,1),round(y,2),round(z,1),'score',round(sc,1),q)
json.dump(out,open(W+'/out/ads.json','w'))
# ---- the screen: x to the front, y up, z along
P=[];N=[];CO=[];F=[]
def quad(p,col,code=255):
    p=np.array(p,float); n=np.cross(p[1]-p[0],p[2]-p[0]); n/=np.linalg.norm(n); b=len(P); P.extend(p); N.extend([n]*4); CO.extend([(*col,code)]*4); F.extend([(b,b+1,b+2),(b,b+2,b+3)])
def bx(c,s,col,code=255):
    x,y,z=c; a,b,d=[v/2 for v in s]
    quad([(x+a,y-b,z+d),(x+a,y-b,z-d),(x+a,y+b,z-d),(x+a,y+b,z+d)],col,code); quad([(x-a,y-b,z-d),(x-a,y-b,z+d),(x-a,y+b,z+d),(x-a,y+b,z-d)],col,code)
    quad([(x-a,y+b,z+d),(x+a,y+b,z+d),(x+a,y+b,z-d),(x-a,y+b,z-d)],col,code); quad([(x-a,y-b,z-d),(x+a,y-b,z-d),(x+a,y-b,z+d),(x-a,y-b,z+d)],col,code)
    quad([(x-a,y-b,z+d),(x+a,y-b,z+d),(x+a,y+b,z+d),(x-a,y+b,z+d)],col,code); quad([(x+a,y-b,z-d),(x-a,y-b,z-d),(x-a,y+b,z-d),(x+a,y+b,z-d)],col,code)
def tube(x,z,y0,y1,r0,r1,col,n=12):
    for i in range(n):
        a,b=[2*math.pi*k/n for k in(i,i+1)]; p=[(x+r0*math.cos(a),y0,z+r0*math.sin(a)),(x+r1*math.cos(a),y1,z+r1*math.sin(a)),(x+r1*math.cos(b),y1,z+r1*math.sin(b)),(x+r0*math.cos(b),y0,z+r0*math.sin(b))]; quad(p,col); k=len(P)-4
        for j,q in enumerate((a,a,b,b)): N[k+j]=np.array([math.cos(q),0,math.sin(q)])
DK,GR,LG,CN=(.16,.165,.18),(.30,.31,.33),(.62,.63,.65),(.52,.51,.49); cy=FOOT+SH/2; fr=.16
bx((-.05,cy,0),(.42,SH+2*fr,SW+2*fr),DK)
for s in(-1,1): bx((.185,cy+s*(SH/2+fr/2),0),(.07,fr,SW+2*fr),GR); bx((.185,cy,s*(SW/2+fr/2)),(.07,SH,fr),GR)
bx((-.02,FOOT+SH+fr+.03,0),(.60,.06,SW+2*fr+.1),LG)
for k in range(8): bx((-.29,cy,-SW/2+.5+k),(.06,SH-.1,.07),GR)      # ribs of the back, fans between them
for k in range(4): bx((-.29,cy+.9,-SW/2+1.0+k*2),(.05,.62,.62),(.09,.09,.10))
for q in(-1.45,1.45): bx((-.42,cy+q,0),(.20,.24,SW-.6),GR)
for z in(-1.9,1.9): tube(-.46,z,.30,FOOT+SH*.72,.19,.15,LG); bx((-.46,.02,z),(.95,.66,.95),CN); bx((-.46,.37,z),(.52,.04,.52),GR)
bx((-.46,2.0,0),(.12,.14,3.6),LG); bx((-.72,1.25,1.9),(.24,.8,.55),LG)      # a tie between the legs, the switch box
B=open(W+'/game/bin/ads.bin','wb')
def put(a): a=np.ascontiguousarray(a); o=B.tell(); B.write(a.tobytes()); return [o,a.nbytes]
Q=np.array(P); c=np.array(CO,float); c[:,:3]*=255; json.dump(dict(shape=dict(kind='mon',p=put(Q.astype('<f4')),n=put(np.array(N).astype('<f4')),uv=put(np.zeros((len(Q),2),'<f4')),col=put(np.clip(c,0,255).round().astype(np.uint8)),i=put(np.array(F).astype('<i4')),nv=len(Q),nt=len(F)),face=[.225,cy,SW,SH],at=[[float(v) for v in a] for a in out]),open(W+'/game/bin/ads.json','w')); B.close(); print(len(out),'screens',len(F),'triangles')
