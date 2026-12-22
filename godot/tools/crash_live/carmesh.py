# Geometry of one car of the range in the frame of the game (x forward, y up, z right, ground at y=0), taken
# from the same GLB and scaled the same way as lab/vehicle.gd does.
import trimesh, numpy as np, re, os
ROOT=os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
_src=open(ROOT+'/lab/dynamics.gd').read()
CARS=[(c[0],c[1])+tuple(float(x) for x in c[2:]) for c in re.findall(r'\["([^"]+)","([a-z0-9_]+)",([\d.]+),([\d.]+),([\d.]+),([\d.]+),([\d.]+)',_src)]
RADII=[float(x) for x in re.search(r'const RADII := \[([^\]]+)\]',_src).group(1).split(',')]
class Car: pass
def load(i):
    c=Car(); c.id=i; c.name,c.glb,c.tare,c.wb,c.L,c.R,c.cda=CARS[i]; c.radius=RADII[i]
    p=ROOT+'/lab/cars/'+c.glb+'_fe.glb'
    if not os.path.exists(p): p=ROOT+'/assets/vehicles/'+c.glb+'.glb'
    s=trimesh.load(p); par={}
    for a,b,d in s.graph.to_edgelist(): par[b]=a
    def root(n):
        while par.get(n) not in (None,'world') and not (n in('D_L','D_R','Body') or re.match(r'^W_[01]_[01]$',n)): n=par[n]
        return n
    raw=[]
    for n in s.graph.nodes_geometry:
        T,g=s.graph[n]; m=s.geometry[g]
        mat=getattr(m.visual,'material',None); nm=(getattr(mat,'name','') or '') if mat is not None else ''
        raw.append([root(n),nm,trimesh.transform_points(m.vertices,T),np.asarray(m.faces)])
    lo=np.min([r[2].min(0) for r in raw],0); hi=np.max([r[2].max(0) for r in raw],0); ext=hi-lo
    c.scale=np.array([c.L/ext[0],c.R/ext[1],c.L/ext[0]]); c.shift=-np.array([(lo[0]+hi[0])/2,lo[1],(lo[2]+hi[2])/2])
    for r in raw: r[2]=(r[2]+c.shift)*c.scale
    c.parts=[r for r in raw if not r[0].startswith('W_')]
    c.wheels={}
    for r in raw:
        if r[0].startswith('W_'): c.wheels.setdefault(r[0][:5],[]).append(r[2])
    c.hub={}
    for k,v in c.wheels.items():
        v=np.vstack(v); a,b=v.min(0),v.max(0); c.hub[k]=dict(c=(a+b)/2,r=(b[1]-a[1])/2,hw=(b[2]-a[2])/2)
    return c
def is_glass(nm): return ('lass' in nm or nm.startswith('Tint')) and 'irror' not in nm
def sample(V,F,step,rng):
    a,b,cc=V[F[:,0]],V[F[:,1]],V[F[:,2]]; n=np.cross(b-a,cc-a); A=0.5*np.linalg.norm(n,axis=1); ok=A>1e-10
    k=np.where(ok,np.ceil(A/step**2)+1,0).astype(int); t=np.repeat(np.arange(len(F)),k); u=rng.random((len(t),2)); f=u.sum(1)>1; u[f]=1-u[f]
    return a[t]+(b[t]-a[t])*u[:,:1]+(cc[t]-a[t])*u[:,1:], (n/np.maximum(2*A,1e-12)[:,None])[t]
