# the houses the open map lacks: in Samarkand's old quarters wall stands by wall along every lane, the map has about half of them.
# Each street of such a quarter is closed with houses, gates between them, and the ground behind is filled house by house round small courts.
# usage: infill.py LAYOUT2.json lots.json parks.json OUT.json [picture.jpg]
import sys,json,math,random,numpy as np,shapely,collections
from shapely.geometry import Polygon,LineString,Point
from shapely.strtree import STRtree
from PIL import Image,ImageDraw
L=json.load(open(sys.argv[1])); LOTS=json.load(open(sys.argv[2])); PK=json.load(open(sys.argv[3])); X0,Z0,X1,Z1=L['area']; K=2; W,H=int((X1-X0)*K),int((Z1-Z0)*K)
def px(r): return [((x-X0)*K,(z-Z0)*K) for x,z in r]
def mask(ps,grow=0):
    im=Image.new('1',(W,H)); d=ImageDraw.Draw(im)
    for r in ps:
        if grow: 
            g=Polygon(r[0],r[1:]).buffer(grow,join_style=2)
            for q in getattr(g,'geoms',[g]):
                d.polygon(px(q.exterior.coords),fill=1); [d.polygon(px(h.coords),fill=0) for h in q.interiors]
        else: d.polygon(px(r[0]),fill=1); [d.polygon(px(h),fill=0) for h in r[1:]]
    return np.array(im)
AR=json.load(open(sys.argv[1].replace('layout2','area'))) if __import__('os').path.exists(sys.argv[1].replace('layout2','area')) else None
out=~mask([[AR['area']]+AR.get('holes',[])]) if AR else np.zeros((H,W),bool)
ROADS=mask(L['carriage']+L['service']+L['parking']+L.get('trambed',[])); PED=mask(L['walk']+L['ped']); GRN=mask(L['green']+L['water']); BLD=mask([b['p'] for b in L['buildings']],.15)
LT=mask([[l['p']] for l in LOTS],1.0) if LOTS else np.zeros((H,W),bool); PARK=mask([[p] for p in PK['open']]) if PK['open'] else np.zeros((H,W),bool)
from scipy import ndimage as nd
GRNW=nd.binary_opening(GRN,iterations=4)      # narrow verges are no obstacle to a row of houses, lawns are
pub=ROADS|PED; busy=nd.binary_dilation(ROADS,iterations=2)|nd.binary_dilation(PED,iterations=1)|GRN|BLD|LT|PARK|out
# trees that are measured there stay: no house in a grove
q=np.load('/tmp/claude-0/s/512271166213/scratchpad/chm/chm.npz'); h=q['h']; t=q['t']; a_=6378137.; xs=X0+(np.arange(W//4)*4+2)/K; zs=Z0+(np.arange(H//4)*4+2)/K
ci=((np.radians(66.9660+xs/85707.86)*a_-t[2])/t[0]).astype(int).clip(0,h.shape[1]-1); ri=((np.log(np.tan(np.pi/4+np.radians(39.6530-zs/110990)/2))*a_-t[5])/t[4]).astype(int).clip(0,h.shape[0]-1); c=h[ri[:,None],ci[None]]>=5
gr=nd.binary_opening(c,iterations=2); gr=nd.uniform_filter(gr.astype(np.float32),13)>.45; gr=np.repeat(np.repeat(gr,4,0),4,1); gr=np.pad(gr,((0,H-gr.shape[0]),(0,W-gr.shape[1])),mode='edge'); busy|=gr
# posts, boards, stops and wells that stand already keep their place
import pickle,os
_d=os.path.dirname(os.path.abspath(sys.argv[1])); PKL=pickle.load(open(_d+('/full_noinf.pkl' if os.path.exists(_d+'/full_noinf.pkl') else '/full.pkl'),'rb')); nob=0
def dot(x,z,r):
    i=int((x-X0)*K); j=int((z-Z0)*K); q_=int(math.ceil(r*K))
    if -9<i<W+9 and -9<j<H+9: busy[max(0,j-q_):j+q_+1,max(0,i-q_):i+q_+1]=True
for k_,r_ in(('lamps',.5),('sign',.5),('board',3.0),('stops',2.5),('bench',.6),('garch',2.0),('bowl',.8),('rail',.6),('fence',.8),('sig',.6)):
    v_=PKL.get(k_)
    for q_ in (v_ if isinstance(v_,(list,np.ndarray)) else []):
        try: dot(float(q_[0]),float(q_[2] if k_!='sig' else q_[-1]),r_) if k_!='sig' else dot(float(q_[-2]),float(q_[-1]),r_); nob+=1
        except Exception: pass
print('things that stand already',nob); del PKL
# which quarter is it? the houses that are known round about, by their number
C=np.array([Polygon(b['p'][0]).centroid.coords[0] for b in L['buildings']]); S_=np.array([{'mahalla':0,'russian':1,'shop':0,'shed':0}.get(b['st'],2) for b in L['buildings']]); AA=np.array([Polygon(b['p'][0]).area for b in L['buildings']])
from scipy.spatial import cKDTree
KT=cKDTree(C)
def zone(x,z):
    d,i=KT.query((x,z),k=9); w=1/(d+8)*np.where(S_[i]==2,1.7,1); s=[(w*(S_[i]==k)).sum() for k in range(3)]; return int(np.argmax(s)) if d[0]<48 else 2
ARGV=list(sys.argv); Rn=random.Random(77); OUT=[]; used=np.zeros((H,W),bool)
sg=np.array([(u,v) for u in np.linspace(-1,1,9) for v in np.linspace(-1,1,7)])
def free(c,u,n,w,d,m=busy):      # c: middle, u along the street, n away from it, half sizes
    p=c+sg[:,:1]*u*(w/2-.1)+sg[:,1:]*n*(d/2-.1); i=((p[:,0]-X0)*K).astype(int); j=((p[:,1]-Z0)*K).astype(int)
    if i.min()<0 or j.min()<0 or i.max()>=W or j.max()>=H: return False
    return not m[j,i].any()
def take(P):
    q=px(P); i0=max(0,int(min(a for a,_ in q))-1); j0=max(0,int(min(b for _,b in q))-1); i1=min(W,int(max(a for a,_ in q))+3); j1=min(H,int(max(b for _,b in q))+3); im=Image.new('1',(i1-i0,j1-j0)); ImageDraw.Draw(im).polygon([(a-i0,b-j0) for a,b in q],fill=1); busy[j0:j1,i0:i1]|=np.array(im)
def put(c,u,n,w,d,**k): P=[c+u*s*w/2+n*t_*d/2 for s,t_ in((-1,-1),(1,-1),(1,1),(-1,1))]; P=[(round(float(a),3),round(float(b),3)) for a,b in P]; take(P); OUT.append(dict(p=P,**k))
RK={'primary':4,'secondary':3,'tertiary':2,'unclassified':1,'residential':1}
lines=[(LineString(r['p']),r['w'],RK.get(r['kind'],0),r) for r in L['roads'] if len(r['p'])>1 and not r.get('low')]; lines.sort(key=lambda q:-q[2]); print('streets',len(lines),collections.Counter(q[2] for q in lines))
# the quiet lanes between the houses that the map draws as ways on foot
nfr=ngt=0
for l,w,rk,r in lines:
    if l.length<9: continue
    for sd in(-1,1):
        s=np.arange(0,l.length,1.0); P=np.array([l.interpolate(v).coords[0] for v in s]); Q=np.array([l.interpolate(min(l.length,v+.6)).coords[0] for v in s])-np.array([l.interpolate(max(0,v-.6)).coords[0] for v in s]); Q/=np.maximum(np.hypot(*Q.T),1e-6)[:,None]; N=np.stack([-Q[:,1],Q[:,0]],1)*sd
        o=np.full(len(s),np.nan)      # where the free ground begins behind the pavement
        for k in np.arange(w/2+.2,w/2+(13 if rk>1 else 7.5),.25):
            p=P+N*k; i=((p[:,0]-X0)*K).astype(int); j=((p[:,1]-Z0)*K).astype(int); ok=(i>=0)&(j>=0)&(i<W)&(j<H); fr=np.zeros(len(s),bool); fr[ok]=~busy[j[ok],i[ok]]; o=np.where(np.isnan(o)&fr,k,o)
        i=0
        def seg(i,w_,tol):
            """a stretch of w_ metres of the street's edge: its line behind the pavement, or nothing"""
            if i+w_>=len(s) or np.isnan(o[i:i+w_+1]).any() or np.ptp(o[i:i+w_+1])>tol: return None
            k=o[i:i+w_+1].max(); A=P[i]+N[i]*k; B=P[i+w_]+N[i+w_]*k; v=B-A; lw=float(np.hypot(*v))
            if lw<.6*w_: return None
            u=v/lw; n=np.array([-u[1],u[0]])*sd; bow=max(abs(float((P[i+q]+N[i+q]*k-A)@n)) for q in range(w_+1)); return (A,B,u,n,lw) if bow<1.0 else None
        def house(i,z_):
            for w_ in Rn.sample([13,12,11,10,9],3)+[8,7,6]:
                g=seg(i,w_,1.6)
                if g is None or g[4]<4.5: continue
                A,B,u,n,lw=g
                for d_ in (Rn.choice([7.5,8.5,6.5]),6,5):
                    c=(A+B)/2+n*(d_/2+.12)
                    if free(c,u,n,lw,d_): put(c,u,n,lw-.02,d_,z=z_,rk=rk,front=1); return w_
            return 0
        def yard(i,z_,ws,gate):
            """the wall of the yard, with its gate where a car can pass"""
            for w_ in ws:
                g=seg(i,w_,1.8)
                if g is None or g[4]<1.6: continue
                A,B,u,n,lw=g; c=(A+B)/2+n*.32
                if free(c,u,n,lw,.5): put(c,u,n,lw+.04,.36,z=z_,rk=rk,front=1,gate=1 if gate and 3.3<lw<5.2 else 2); return w_
            return 0
        want=0
        while i<len(s)-2:
            if np.isnan(o[i]): i+=1; want=0; continue
            z_=zone(*(P[i]+N[i]*(o[i]+4)))
            if z_==2: i+=6; want=0; continue
            if want and rk<3:
                w_=yard(i,z_,(4,),True); want=0
                if w_: i+=w_; ngt+=1; continue
            w_=house(i,z_)
            if w_: i+=w_; nfr+=1; want=1; continue
            if rk>0:      # too tight for a house: does a yard lie open here?
                q=P[i]+N[i]*o[i]; j_=[(q+N[i]*b) for b in(1.5,3,4.5)]; op=sum(not busy[min(H-1,max(0,int((v[1]-Z0)*K))),min(W-1,max(0,int((v[0]-X0)*K)))] for v in j_)
                if op>1:
                    w_=yard(i,z_,(4,),True) if Rn.random()<.45 else 0
                    w_=w_ or yard(i,z_,(9,7,5,4,3,2),False)
                    if w_: i+=w_; ngt+=1; continue
            i+=1
print('along the streets',nfr,'gates and walls',ngt)
# the ground behind: houses round courts, set as the nearest house stands
CC=[np.array(b['p']).mean(0) for b in OUT]+list(C); UU=[]
for b in OUT: v=np.array(b['p'][1])-np.array(b['p'][0]); UU.append(v/np.hypot(*v))
for b in L['buildings']: q=np.array(Polygon(b['p'][0]).minimum_rotated_rectangle.exterior.coords) if Polygon(b['p'][0]).area>1 else np.array([(0,0),(1,0),(1,1)]); v=q[1]-q[0]; UU.append(v/max(np.hypot(*v),1e-6))
KU=cKDTree(np.array(CC)); UU=np.array(UU); n0=len(OUT); gx=np.arange(X0+4,X1-4,2.5); gz=np.arange(Z0+4,Z1-4,2.5); G=np.stack(np.meshgrid(gx,gz),-1).reshape(-1,2); ok=~busy[((G[:,1]-Z0)*K).astype(int),((G[:,0]-X0)*K).astype(int)]; G=G[ok]
dp=nd.distance_transform_edt(~pub)/K; dd=dp[((G[:,1]-Z0)*K).astype(int),((G[:,0]-X0)*K).astype(int)]; G=G[np.argsort(dd+np.random.default_rng(4).uniform(0,3,len(G)))]; zc={}
for sz in((15,8.5),(12,7.5),(9.5,6.5)):
    for g in G:
        if busy[int((g[1]-Z0)*K),int((g[0]-X0)*K)]: continue
        k=(int(g[0]//12),int(g[1]//12))
        if k not in zc: zc[k]=zone(*g)
        if zc[k]==2 or sz[0]<11 and dp[int((g[1]-Z0)*K),int((g[0]-X0)*K)]>26: continue
        u=UU[KU.query(g)[1]]; n=np.array([-u[1],u[0]])
        for a,b in((u,n),(n,u)):
            cs=2.1      # a court or a passage on one side
            if free(g+b*cs/2,a,b,sz[0]+.6,sz[1]+cs): put(g,a,b,sz[0],sz[1],z=zc[k],rk=0,front=0); break
print('behind',len(OUT)-n0)
# ---- what each of them looks like
sys.argv=['x']; src=open(__file__.replace('infill','looks')).read(); g={'random':random,'VAR':[0]}; i=src.index('VAR=[0]'); exec(src[i:src.index("stat=collections.Counter()")].replace("b['look']=lk","b['look']=lk"),g); g['at']={}; g['INST']=(); g['CELL']={}
B=[]
for i,o in enumerate(OUT):
    r=random.Random(i*37+9); b=dict(id=700000000+i,p=[[list(q) for q in o['p']]],st='russian' if o['z']==1 else 'mahalla',lv=1,name='',h=None); A=Polygon(o['p']).area
    BR=['e8cfa6','dfc296','ecd8b4','d9b98c','e4c8a0']; CR=['f6ecd2','f3e3c4','ece7da','f1dcc6','e6ebe2']
    if o.get('gate'):
        L_=max(math.dist(o['p'][0],o['p'][1]),.1); k=(r.choices(['gat_a','gat_b','gat_c'],[.40,.36,.24])[0] if o['gate']==1 else r.choices(['hov_a','hov_b'],[.55,.45])[0]); h_=3.3 if o['gate']==1 else round(r.choice([2.4,2.6,2.6,2.9]),2); t=g['jit'](r.choice(CR if k in('gat_a','hov_b') else BR),r); pl='rus_plain' if k!='hov_b' else 'mah_plain'
        b['look']=dict(k=k,stack=[[k,h_,None]],back=[[pl,h_,None]],tint=[t],plain=pl,roof='flat',kind=None,src='infill',poi=[],inst=None,par=.05,pt=None)
    elif False: g['make'](b,i,'fence',1,[g['jit'](r.choice(g['WORN']),r)],None,'infill',r); b['look']['stack']=[['mah_plain' if o['z']==0 else 'wpl_plain',round(r.uniform(2.3,2.9),2),None]]; b['look']['back']=b['look']['stack']; b['look']['plain']='mah_plain' if o['z']==0 else 'wpl_plain'; b['look']['roof']='flat'; b['look']['par']=.05; b['look']['pt']=None
    elif o['front']:
        if o['rk']>=2: k=r.choices(['rc','yb','glz','arc','htl','kb_a'],[.26,.22,.2,.12,.1,.1])[0]; n=2 if r.random()<.45 else 1
        elif o['z']==1: k=r.choices(['rc','yb','arc','kb_a','so_a'],[.34,.24,.1,.18,.14])[0]; n=2 if r.random()<.18 else 1
        else: k=r.choices(['yw_a','grg_a','so_a','kb_a','yb','mah_a','mah_b','mah_c','mah_e','rc'],[.24,.18,.12,.10,.09,.05,.07,.06,.06,.03])[0]; n=2 if r.random()<.22 else 1
        if k in('yw_a','grg_a'):
            up='yw_u' if k=='yw_a' else 'htl_u'; st_=[[k,3.6,None]]+[[up,3.1,None]]*(n-1); pl='rus_plain' if k=='yw_a' else 'wpl_plain'; bk=[[pl,q[1],None] for q in st_]
            b['look']=dict(k=k,stack=st_,back=bk,tint=[g['jit'](r.choice(BR if k=='yw_a' else CR),r)],plain=pl,roof=r.choice(['zinc','zinc','red','slate']),kind=None,src='infill',poi=[],inst=None,par=.35,pt=None)
        else: g['make'](b,i,k,n,[g['jit'](r.choice(g['BRK'] if k in('yb','arc','kb_a','mah_b','mah_e') else g['WORN'] if k!='rc' else g['PAINT']),r)],None,'infill',r); b['lv']=n; b['look']['par']=.35 if b['look']['roof']=='flat' else b['look']['par']; b['look']['pt']=None
    else:
        pl=r.choices(['mah_plain','rus_plain','wpl_plain'],[.4,.35,.25])[0]; hgt=round(r.choice([3.2,3.4,3.6,3.6,5.9,6.4]),2); lk=dict(k='back',stack=[[pl,hgt,None]],back=[[pl,hgt,None]],tint=[g['jit'](r.choice(g['BRK'] if pl=='rus_plain' else g['WORN']),r)],plain=pl,roof=r.choices(['zinc','slate','red','flat'],[.5,.18,.18,.14])[0],kind=None,src='infill',poi=[],inst=None,par=.25,pt=None); b['look']=lk
    b['a']=A; b['infill']=1+o['front']+(1 if o.get('gate') else 0); b['gate']=o.get('gate',0); B.append(b)


json.dump(B,open(ARGV[4],'w'))
print('houses',len(B),'area',round(sum(b['a'] for b in B)),'of old',round(AA.sum()))
if len(ARGV)>5:
    im=Image.new('RGB',(W//2,H//2),(214,196,150)); d=ImageDraw.Draw(im); P=lambda r:[((x-X0)*K/2,(z-Z0)*K/2) for x,z in r]
    for rs,col in((L['green'],(140,180,90)),([[p] for p in PK['open']],(150,200,110)),(L['ped'],(200,170,190)),(L['walk'],(170,150,150)),(L['service'],(150,150,150)),(L['parking'],(130,130,140)),(L['carriage'],(70,70,75))):
        for q in rs:
            d.polygon(P(q[0]),fill=col); [d.polygon(P(h),fill=(214,196,150)) for h in q[1:]]
    for b in L['buildings']: d.polygon(P(b['p'][0]),fill={0:(150,90,60),1:(170,60,60),2:(60,90,160)}[{'mahalla':0,'russian':1,'shop':0,'shed':0}.get(b['st'],2)])
    for b in B: d.polygon(P(b['p'][0]),fill={1:(230,150,90),2:(250,110,40),3:(0,0,0)}[b['infill']])
    im.save(ARGV[5],quality=88)
