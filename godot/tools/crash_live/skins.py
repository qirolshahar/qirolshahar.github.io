# Second pass over the skins (after marks.py): door mirrors cut off, the wing of the 350Z taken out (it gets a net of its own).
import numpy as np, pickle, sys, carmesh, skin, marks, trimesh, os
from multiprocessing import Pool
def names(i):
    c=carmesh.CARS[i]; p=carmesh.ROOT+'/lab/cars/'+c[1]+'_fe.glb'
    if not os.path.exists(p): p=carmesh.ROOT+'/assets/vehicles/'+c[1]+'.glb'
    s=trimesh.load(p); return list(s.graph.nodes_geometry)
def one(i):
    c=pickle.load(open('work/car_%02d.pkl'%i,'rb')); m=c.m; c.wing=None
    if c.glb=='nissan_350z_2003':
        d=carmesh.load(i); w=[p for p in d.parts if p[1].endswith('#fe12')]; d.parts=[p for p in d.parts if not p[1].endswith('#fe12')]
        c.wing=np.vstack([p[2] for p in w]); skin.solid_of(d); c.solid,c.vlo,c.pts,c.nrm,c.what,c.floor=d.solid,d.vlo,d.pts,d.nrm,d.what,d.floor; c.parts=d.parts
    belt=m.get('belt',m['cowl'][1]-0.02); V=skin.VOX; s=c.solid; nx,ny,nz=s.shape; Z=c.vlo[2]+(np.arange(nz)+0.5)*V; Y=c.vlo[1]+(np.arange(ny)+0.5)*V; X=c.vlo[0]+(np.arange(nx)+0.5)*V
    iy=int((belt-0.12-c.vlo[1])/V); a,b=int((m['door0']-c.vlo[0])/V),int((m['door1']-c.vlo[0])/V); cut=0
    row=s[a:b,iy]; w=np.array([np.abs(Z[r]).max() if r.any() else 0 for r in row]); lim=np.median(w[w>0])+0.005
    x0,x1=int((m['door1']-0.75-c.vlo[0])/V),min(nx,int((m['door1']+0.55-c.vlo[0])/V)); y0=int((belt-0.05-c.vlo[1])/V)
    blk=s[x0:x1,y0:]; out=np.abs(Z)>lim; cut=int((blk&out).sum()); blk[:,:,out]=False
    from scipy import ndimage as ndi
    lab,n=ndi.label(s); sz=ndi.sum(s,lab,range(1,n+1)); c.solid=lab==1+int(np.argmax(sz))
    e=0.092*max(1.0,((c.L*c.R*2.0)/12.5)**0.5); S=skin.skin_of(c,e); c.edge=e; c.m=marks.marks(c); c.m.setdefault('belt',belt)
    c.pts=c.pts[::3]; c.nrm=c.nrm[::3]; c.what=c.what[::3]; c.parts=None
    pickle.dump(c,open('work/c2_%02d.pkl'%i,'wb')); return i,c.glb,len(S.vertices),len(S.faces),S.is_watertight,round(float(c.m['hw']),3),cut
if __name__=='__main__':
    ids=[int(x) for x in sys.argv[1:]]
    with Pool(2) as p:
        for r in p.imap(one,ids): print(*r,flush=True)
