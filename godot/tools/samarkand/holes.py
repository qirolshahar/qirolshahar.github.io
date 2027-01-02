import json,pickle,numpy as np,shapely
from embreex import rtcore_scene; from embreex.mesh_construction import TriangleMesh
w=pickle.load(open('/dev/shm/gr/out/work.pkl','rb')); import os; S=os.environ['WORK']+'/'
def vis(K=('ground',)):
    T=[]
    for dd,i,kk,ox,oy,oz,nv,ni in json.load(open('/dev/shm/gr2/idx.json')):
        if dd!='samarkand' or kk not in K or abs(ox-80)>300 or abs(oz-150)>480: continue
        r=np.fromfile(f'/dev/shm/gr2/{dd}_{i}.bin',np.uint8); v=np.frombuffer(r[:nv*12].tobytes(),np.float32).reshape(-1,3)+np.array([ox,oy,oz],np.float32); x=np.frombuffer(r[nv*48:].tobytes(),np.int32).reshape(-1,3); T.append(v[x])
    return np.concatenate(T)
def sol(D):
    return np.concatenate([np.fromfile(f'{D}/{dd}_{i}.bin',np.float32).reshape(-1,3,3)+np.array([ox,oy,oz],np.float32) for dd,i,k,ox,oy,oz,n in json.load(open(D+'/idx.json')) if k=='ground' and dd=='samarkand' and abs(ox-80)<300 and abs(oz-150)<480])
sc=[]
for T in(vis(),sol('/dev/shm/sol2')): s=rtcore_scene.EmbreeScene(); TriangleMesh(s,T); sc.append(s)
s2=rtcore_scene.EmbreeScene(); TriangleMesh(s2,vis(('ground','edge')))
for q in w:
    Z=q['Z'].buffer(1.5); b=Z.bounds; g=np.mgrid[b[0]:b[2]:.2,b[1]:b[3]:.2].reshape(2,-1).T; g=g[shapely.contains_xy(Z,g[:,0],g[:,1])]+1e-3; o=np.c_[g[:,0],np.full(len(g),60.),g[:,1]].astype(np.float32); d=np.broadcast_to(np.array([0,-1,0],np.float32),o.shape).copy(); h=[60-s.run(o,d,query='DISTANCE') for s in sc]
    print(q['name'],'spots',len(g),'nothing seen',int((h[0]<-500).sum()),'nothing to stand on',int((h[1]<-500).sum()),'stands off what is seen by >6 cm',int((np.abs(h[0]-h[1])>.06).sum()),'max',round(float(np.abs(h[0]-h[1])[(h[0]>-500)&(h[1]>-500)].max()),2)); k=(h[0]<-500)|(np.abs(h[0]-h[1])>.06); print(g[k][::max(1,k.sum()//12)].round(1).tolist())
    from shapely.geometry import Point,MultiPolygon
    k=(h[0]<-500); r=g[k][::max(1,k.sum()//400)]; import collections
    for n in[m for m in('Z','A','K','W') if q.get(m) is not None and not q[m].is_empty and q[m].geom_type!='GeometryCollection']: dd=np.array([q[n].boundary.distance(Point(*p))*(1 if q[n].contains(Point(*p)) else -1) for p in r]); print('  ',n,'distance inside(+)',np.percentile(dd,[0,10,50,90,100]).round(2))
    dl=np.array([min(l.distance(Point(*p)) for l,_ in q['lines']) for p in r]); print('   from the line',np.histogram(dl,bins=[0,1,1.6,1.8,1.9,2,2.2,3,3.5,3.7,4,5,6,7,8,9])[0])
    # the same spots before the road work
    if 'V0' not in globals():
        T=[]
        for dd,i,kk,ox,oy,oz,nv,ni in json.load(open('/dev/shm/gr/idx.json')):
            if dd!='samarkand' or kk!='ground' or abs(ox-80)>300 or abs(oz-150)>480: continue
            rr=np.fromfile(f'/dev/shm/gr/{dd}_{i}.bin',np.uint8); v=np.frombuffer(rr[:nv*12].tobytes(),np.float32).reshape(-1,3)+np.array([ox,oy,oz],np.float32); x=np.frombuffer(rr[nv*48:].tobytes(),np.int32).reshape(-1,3); T.append(v[x])
        V0=rtcore_scene.EmbreeScene(); TriangleMesh(V0,np.concatenate(T))
    h0=60-V0.run(o,d,query='DISTANCE'); print('   holes that were there before',int((h0<-500).sum()),'of the holes now, already there',int(((h0<-500)&k).sum()))
    off=(np.abs(h[0]-h[1])>.06)&(h[0]>-500)&(h[1]>-500); print('   stands off: seen higher',int((h[0]-h[1]>.06)[off].sum()),'seen lower',int((h[1]-h[0]>.06)[off].sum()),'already before (seen moved <1cm)',int((np.abs(h0-h[0])<.01)[off].sum()))
    np.save(S+f"hole_{q['name']}.npy",g[k])
    from PIL import Image
    b=q['Z'].buffer(3).bounds; im=np.zeros((int((b[3]-b[1])/.2)+2,int((b[2]-b[0])/.2)+2,3),np.uint8)
    def put(p,c): im[((p[:,1]-b[1])/.2).astype(int),((p[:,0]-b[0])/.2).astype(int)]=c
    put(g,(60,60,60)); put(g[off],(255,200,0)); put(g[k],(255,0,0)); Image.fromarray(im).save(S+f"hole_{q['name']}.png")
    # and as a driver sees it, at a slant: a step between two pieces is a slit one looks through
    import math
    eye=[]; dr=[]
    for l,_ in q['lines']:
        for t in np.arange(1,l.length,8):
            c=l.interpolate(t); y=60-float(sc[0].run(np.array([[c.x,60,c.y]],np.float32),np.array([[0,-1,0]],np.float32),query='DISTANCE')[0])+1.3
            for az in np.arange(0,360,1.5):
                for dn in(2,2.5,3,4,5,7,10,14,20,30,45): a=math.radians(az); b=math.radians(dn); eye.append((c.x,y,c.y)); dr.append((math.cos(a)*math.cos(b),-math.sin(b),math.sin(a)*math.cos(b)))
    eye=np.array(eye,np.float32); dr=np.array(dr,np.float32); far=eye+dr*(1.9/-dr[:,1:2]); k=shapely.contains_xy(q['Z'],far[:,0],far[:,2])&shapely.contains_xy(q['Z'],(eye+dr*(1.1/-dr[:,1:2]))[:,0],(eye+dr*(1.1/-dr[:,1:2]))[:,2]); eye,dr=eye[k],dr[k]
    top=lambda p:60-s2.run(np.c_[p[:,0],np.full(len(p),60.),p[:,2]].astype(np.float32),np.broadcast_to(np.array([0,-1,0],np.float32),(len(p),3)).copy(),query='DISTANCE')
    d_=s2.run(eye,dr,query='DISTANCE'); k=d_<200; p_=eye+dr*np.minimum(d_,200)[:,None]; p2=p_-dr/np.hypot(dr[:,0],dr[:,2])[:,None]*.02; low=np.minimum(top(p_),top(p2))-p_[:,1]      # (the face of a kerb is looked at from before it)
    at=np.where(k[:,None],p_,eye+dr*(1.3/-dr[:,1:2])); m=(~k|(low>.03))&shapely.contains_xy(q['Z'],at[:,0],at[:,2]); print('   looks at a slant',len(eye),'past everything',int((~k).sum()),'under the surface',int((m&k).sum()),at[m][::max(1,m.sum()//8)][:,[0,2]].round(1).tolist())
