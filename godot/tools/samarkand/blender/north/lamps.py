# lamps.py LIGHTDIR : the street lamps' light on the ground, on every wall and on the monuments, with the shadows of houses, trunks and leaves (embree)
import numpy as np,json,pickle,sys,os,time,math
from multiprocessing import Pool
import embreex.rtcore_scene as rs;from embreex.mesh_construction import TriangleMesh
sys.path.insert(0,'/tmp/claude-0/s/512271166213/scratchpad/bl/game2');import rk_raster as RR
W=os.environ.get('SAMW','/tmp/claude-0/s/512271166213/scratchpad/sam4');OUT=sys.argv[1];T0=time.time();D=pickle.load(open(W+'/out/full.pkl','rb'));X0,Z0,X1,Z1=json.load(open(W+'/out/layout2.json'))['area'];NP=int(os.environ.get('NP','3'))
def say(*a):print(round(time.time()-T0,1),*a,flush=True)
L=json.load(open(W+'/out/layout2.json'))['land'];LH=np.array(L['h'],float);L.update(nx=LH.shape[1],nz=LH.shape[0])
def hy(x,z):
    u=np.clip((x-L['x0'])/L['step'],0,L['nx']-1.001);v=np.clip((z-L['z0'])/L['step'],0,L['nz']-1.001);i=u.astype(int);j=v.astype(int);u=u-i;v=v-j;a=LH[j,i];b=LH[j,i+1];c=LH[j+1,i];d=LH[j+1,i+1];return np.where(u+v<1,a+(b-a)*u+(c-a)*v,d+(c-d)*(1-u)+(b-d)*(1-v))
KD={0:['plane0','plane1','plane2'],1:['elm0','elm1'],2:['mul0','mul1'],3:['pop0'],4:['jun0'],5:['arch0','arch1','arch2'],6:['pine0','pine1'],7:['mul0','mul1']}
SC=json.load(open(W+'/game/bin/scan.json'))['parts'] if os.path.exists(W+'/game/bin/scan.json') else [];SB=np.memmap(W+'/game/bin/scan.bin',np.uint8,'r') if SC else None
def part(p):
    g=lambda k,ty,w:np.frombuffer(SB[p[k][0]:p[k][0]+p[k][1]].tobytes(),ty).reshape(-1,w);return g('p','<f4',3)+np.array(p['o'],np.float32),g('n','<f4',3),g('uv','<f4',2),g('i','<i4',3)
# the lamps as things that shine: place, strength, how wide (cosine), blend
KIND={'park':(0,4.3,60,None),'road':(2.25,9.35,1500,152),'small':(1.12,7.2,520,152),'multi':(0,9.6,420,None)}
LP=np.array([(x+math.cos(yw)*KIND[k][0],y+KIND[k][1],z+math.sin(yw)*KIND[k][0]) for x,y,z,yw,k in D['lamps']],np.float32);LI=np.array([KIND[k][2]/(4*math.pi**2) for *_,k in D['lamps']],np.float32);LS=np.array([KIND[k][3] is not None for *_,k in D['lamps']]);LR=np.where(LS,np.where(LI>20,34.,24.),np.where(LI>5,26.,13.))
NEW=()
def solid():
    V=[];F=[];n=0
    def add(v,f):
        nonlocal n;V.append(np.asarray(v,np.float32));F.append(np.asarray(f,np.int32)+n);n+=len(v)
    for g in('wall','roof'):
        for q in D[g].values():add(q[0],q[2])
    for p in SC:
        if p['mon']=='temur':v,_,_,f=part(p);add(v,f)
    for n_w in NEW:q=np.load(f'{W}/out/new_{n_w}.npz');add(q['V'],q['T'])
    for f_o in('under.pkl','station.pkl'):
        o_=pickle.load(open(f'{W}/out/{f_o}','rb'))
        for r_ in (o_ if isinstance(o_,list) else [o_]):add(r_['v'],r_['f'])
    say('solid',n);lf=np.load(W+'/tmpl/leaf.npz');rng=np.random.default_rng(3)
    from scipy.spatial import cKDTree
    kt=cKDTree(LP[:,[0,2]]);tr=[(i,t) for i,t in enumerate(D['trees'])];xy=np.array([(t[0],t[2]) for _,t in tr]);dn,_=kt.query(xy);near=dn<20;Q=[];SZ=[]
    for (i,(x,y,z,k,s)),ok in zip(tr,near):
        if not ok:continue
        nm=KD[k][i%len(KD[k])];a=(i*7%4)*1.5707963 if D['tyaw'][i] is None else D['tyaw'][i];q=s*(1 if k!=0 else .82)*(.20 if k==7 else 1);P=lf[nm]*[q,q,q*(.92+.16*((i*37)%11)/11)*(.92 if k==7 else 1)];ca,sa=math.cos(a),math.sin(a);bx=x+P[:,0]*ca-P[:,1]*sa;by=-z+P[:,0]*sa+P[:,1]*ca;bz=y-.05+P[:,2]-(.62 if k==7 else 0)
        Q.append(np.stack([bx,bz,-by],1));ar=float(lf[nm+'_a'])*q*q;SZ.append(np.full(160,math.sqrt(min(ar*0.30,160*1.1)/160)*.5))
        r=.16*s;add([(x-r,y,z),(x+r,y,z),(x+r,y+4*s,z),(x-r,y+4*s,z),(x,y,z-r),(x,y,z+r),(x,y+4*s,z+r),(x,y+4*s,z-r)],[(0,1,2),(0,2,3),(4,5,6),(4,6,7)])
    Q=np.concatenate(Q);SZ=np.concatenate(SZ);a=rng.normal(size=Q.shape);a/=np.linalg.norm(a,axis=1,keepdims=True);b=np.cross(a,rng.normal(size=Q.shape));b/=np.linalg.norm(b,axis=1,keepdims=True);a*=SZ[:,None];b*=SZ[:,None];v=np.stack([Q-a-b,Q+a-b,Q+a+b,Q-a+b],1).reshape(-1,3);i=np.arange(len(Q))[:,None]*4;add(v,np.concatenate([i+[0,1,2],i+[0,2,3]]));say('leaves',len(Q),'trees',near.sum());return np.concatenate(V),np.concatenate(F)
G={}
def init():
    s=rs.EmbreeScene();TriangleMesh(s,G['V'],G['F']);G['s']=s;G['rng']=np.random.default_rng(os.getpid())
def shine(li,p,n):                                               # what lamp li gives the points p (normals n)
    d=LP[li]-p;l=np.linalg.norm(d,axis=1);w=d/l[:,None];c=(w*n).sum(1) if n is not None else w[:,1];e=LI[li]*np.maximum(c,0)/np.maximum(l,.5)**2
    if LS[li]:
        h=math.cos(math.radians(76));t=np.clip((w[:,1]-h)/((1-h)*.7),0,1);e=e*t*t*(3-2*t)
    e=e*np.clip(1-(l/LR[li])**4,0,1);k=e>.0025;o=np.zeros(len(p),np.float32)
    if k.any():
        q=p[k];m=len(q);s=np.zeros(m,np.float32)
        for _ in range(3):
            t=LP[li]+G['rng'].normal(size=(m,3)).astype(np.float32)*.13+[0,-.12,0];d=t-q;l=np.linalg.norm(d,axis=1);r=G['s'].run(q.astype(np.float32),(d/l[:,None]).astype(np.float32),output=True);s+=((r['primID']<0)|(r['tfar']>l-.3))
        o[k]=e[k]*s/3
    return o
STEP=.8;NX,NZ=round((X1-X0)/STEP),round((Z1-Z0)/STEP)
def ground(ids):
    out=[]
    for li in ids:
        x,_,z=LP[li];r=LR[li]*.85;i0,i1=max(0,int((x-r-X0)/STEP)),min(NX,int((x+r-X0)/STEP)+1);j0,j1=max(0,int((z-r-Z0)/STEP)),min(NZ,int((z+r-Z0)/STEP)+1)
        if i1<=i0 or j1<=j0:continue
        X,Z=np.meshgrid(X0+(np.arange(i0,i1)+.5)*STEP,Z0+(np.arange(j0,j1)+.5)*STEP);p=np.stack([X.ravel(),hy(X.ravel(),Z.ravel())+.10,Z.ravel()],1);out.append((i0,j0,shine(li,p,None).reshape(X.shape)))
    return out
w=D['walls'];WL=np.maximum(np.hypot(w[:,2]-w[:,0],w[:,3]-w[:,1]),1e-6);WD=np.stack([w[:,2]-w[:,0],w[:,3]-w[:,1]],1)/WL[:,None];WN=np.stack([-WD[:,1],WD[:,0]],1);wu=np.load(OUT+'/walls_uv.npz');P,AW,AH=wu['P'],int(wu['AW']),int(wu['AH'])
def texels(i):
    x,y,nw,nh=P[i];u=np.arange(nw)/max(nw-1,1)*WL[i];v=np.arange(nh)/max(nh-1,1);U,V=np.meshgrid(u,v);n=np.array([WN[i,0],0,WN[i,1]]);return np.stack([w[i,0]+WD[i,0]*U,w[i,5]-(w[i,5]-w[i,4])*V,w[i,1]+WD[i,1]*U],-1).reshape(-1,3)+n*.09,n
def walls(ids):
    out=[];LX=LP[:,[0,2]]
    for i in ids:
        a=w[i,0:2];t=np.clip(((LX-a)*WD[i]).sum(1),0,WL[i]);d=np.hypot(*(LX-a-t[:,None]*WD[i]).T);f=((LX-a)*WN[i]).sum(1);c=np.nonzero((d<LR*.95)&(f>0))[0]
        if not len(c):continue
        p,n=texels(i);n=np.broadcast_to(n,p.shape);o=np.zeros(len(p),np.float32)
        for li in c:o+=shine(li,p,n)
        out.append((i,o))
    return out
def scan(j):
    p=SC[j];v,n,uv,t=part(p);uv=uv-np.floor(uv.min(0)+1e-3);H=512;tri=np.full((H,H),-1,np.int32);bar=np.zeros((H,H,3),np.float32);RR.raster(uv.astype(np.float64),t.astype(np.int64),H,H,tri,bar);ok=tri>=0
    if not ok.any():return j,np.zeros((H,H),np.float16)
    q=t[tri[ok]];b=bar[ok][...,None];pp=(v[q]*b).sum(1);nn=(n[q]*b).sum(1);nn/=np.linalg.norm(nn,axis=1,keepdims=True)+1e-9;pp=pp+nn*.12;o=np.zeros(len(pp),np.float32);lo,hi=pp.min(0),pp.max(0)
    for li in np.nonzero((LP[:,0]>lo[0]-34)&(LP[:,0]<hi[0]+34)&(LP[:,2]>lo[2]-34)&(LP[:,2]<hi[2]+34))[0]:o+=shine(li,pp,nn)
    # the monuments are lit up at night by lamps at their feet: light from low all round, less the higher one looks
    f=np.zeros(len(pp),np.float32);rng=G['rng'];m=len(pp);up=nn[:,1];h=pp[:,1]-hy(pp[:,0],pp[:,2]);K=20
    for _ in range(K):
        d=rng.normal(size=(m,3));d/=np.linalg.norm(d,axis=1,keepdims=True);d=d+nn*1.0;d/=np.linalg.norm(d,axis=1,keepdims=True);r=G['s'].run(pp.astype(np.float32),d.astype(np.float32),output=True);reach=np.where(d[:,1]<-.02,np.minimum(h/np.maximum(-d[:,1],.02),60),60);fr=(r['primID']<0)|(r['tfar']>reach);el=d[:,1];g=np.exp(-np.maximum(el+.05,0)*7)*np.where(el<0,np.clip(1.15+el*.6,.4,1.2),1.15);f+=np.where(fr,g,.22*np.exp(-np.maximum(el,0)*2))
    k={'registan':.50,'goramir':.46,'goriamir':.46,'bibixonim':.44}.get(p['mon'],.30);o=o+k*f/K*np.exp(-np.maximum(h,0)/34);im=np.zeros((H,H,1),np.float32);im[ok,0]=o;im=RR.grow(im,ok,8)[...,0];return j,im.astype(np.float16)
if __name__=='__main__':
    what=sys.argv[2].split(',');G['V'],G['F']=solid()
    with Pool(NP,initializer=init) as pool:
        say('ready');A=np.zeros((NZ,NX),np.float32);ids=np.arange(len(LP))
        if 'ground' in what:
            for r in pool.imap_unordered(ground,[ids[i:i+40] for i in range(0,len(ids),40)]):
                for i0,j0,o in r:A[j0:j0+o.shape[0],i0:i0+o.shape[1]]+=o
            import cv2
            A=A+cv2.GaussianBlur(A,(0,0),5/STEP)*.12;np.save(OUT+'/g_lamp.npy',A.astype(np.float16));np.save(OUT+'/g_lamp_a.npy',np.load(OUT+'/g_sky_a.npy'));say('ground',A.max(),np.percentile(A[A>.01],[10,50,90,99]))
        else:A=np.load(OUT+'/g_lamp.npy').astype(np.float32)
        if 'wall' in what:
            B=np.zeros((AH,AW),np.float32);c=0;od=np.arange(len(w))
            for r in pool.imap_unordered(walls,[od[i:i+160] for i in range(0,len(od),160)]):
                for i,o in r:x,y,nw,nh=P[i];B[y:y+nh,x:x+nw]=o.reshape(nh,nw)
                c+=1
                if c%60==0:say('walls',c*160)
            import cv2
            Bl=cv2.GaussianBlur(A,(0,0),4/STEP)
            for i in range(len(w)):                              # light thrown up by the lit ground
                mx=(w[i,0]+w[i,2])/2+WN[i,0]*3;mz=(w[i,1]+w[i,3])/2+WN[i,1]*3;gx,gz=int((mx-X0)/STEP),int((mz-Z0)/STEP)
                if 0<=gx<NX and 0<=gz<NZ and Bl[gz,gx]>.01:x,y,nw,nh=P[i];hh=(w[i,5]-w[i,4])*(1-np.arange(nh)/max(nh-1,1));B[y:y+nh,x:x+nw]+=(Bl[gz,gx]*.16*np.exp(-hh/7))[:,None]
            np.save(OUT+'/wall_lamp.npy',B.astype(np.float16));say('walls',B.max(),np.percentile(B[B>.01],[10,50,90,99]))
        if 'scan' in what:
            for j,im in pool.imap_unordered(scan,range(len(SC))):np.save(f"{OUT}/scanlamp_{SC[j]['key']}.npy",im);say('scan',SC[j]['key'],im.max(),im[im>0].mean() if (im>0).any() else 0)
    say('LAMPSDONE')
