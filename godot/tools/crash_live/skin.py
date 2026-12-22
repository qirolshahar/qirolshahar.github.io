# Closed outer skin of a car as an even triangle net, with the panel each triangle belongs to.
import numpy as np, trimesh, pymeshlab, sys, time
from scipy import ndimage as ndi
from scipy.spatial import cKDTree
from skimage import measure
import carmesh
VOX=0.02
def solid_of(c,step=0.008):
    rng=np.random.default_rng(1); P,N,W=[],[],[]          # W: 0 body, 1 left door, 2 right door, +10 glass
    for root,mat,V,F in c.parts:
        p,n=carmesh.sample(V,F,step,rng); P.append(p); N.append(n)
        W.append(np.full(len(p),{'D_L':1,'D_R':2}.get(root,0)+(10 if carmesh.is_glass(mat) else 0)))
    P,N,W=np.vstack(P),np.vstack(N),np.concatenate(W)
    lo=np.array([-c.L/2-0.12,-0.04,P[:,2].min()-0.12]); hi=np.array([c.L/2+0.12,c.R+0.12,P[:,2].max()+0.12]); dim=np.ceil((hi-lo)/VOX).astype(int)
    occ=np.zeros(dim,bool); occ[tuple(((P-lo)/VOX).astype(int).T)]=True
    X,Y,Z=[lo[k]+(np.arange(dim[k])+0.5)*VOX for k in range(3)]
    side=[]
    for k,h in c.hub.items():                                  # inner liners of the wheel arches
        z=abs(h['c'][2])-h['hw']-0.05; s=np.sign(h['c'][2]); r=h['r']*1.32
        ix=np.abs(X-h['c'][0])<r; iy=Y<h['c'][1]+r; iz=int((s*z-lo[2])/VOX); m=np.zeros(dim,bool); m[np.ix_(ix,iy,[iz])]=True; occ|=m
    acc=lambda a,ax:np.logical_or.accumulate(a,ax); rev=lambda a,ax:np.flip(np.logical_or.accumulate(np.flip(a,ax),ax),ax)
    s=rev(occ,1)&acc(occ,0)&rev(occ,0)&acc(occ,2)&rev(occ,2)
    doors=np.vstack([V for r,m,V,F in c.parts if r in('D_L','D_R')]); c.door_lo=doors.min(0); c.door_hi=doors.max(0)
    low=np.percentile(P[:,1],0.5); c.floor=max(low+0.02,min(c.door_lo[1]-0.03,low+0.16))
    s[:,Y<c.floor]=False
    for k,h in c.hub.items():                                  # nothing of the shell stands in the wheels
        xx,yy=np.meshgrid(X,Y,indexing='ij'); disc=(xx-h['c'][0])**2+(yy-h['c'][1])**2<(h['r']+0.03)**2
        iz=(np.abs(Z-h['c'][2])<h['hw']+0.05); s[np.ix_(np.arange(dim[0]),np.arange(dim[1]),iz)]&=~disc[:,:,None]
    r=0.045; d=ndi.distance_transform_edt(s)*VOX; core=d>r; s=ndi.distance_transform_edt(~core)*VOX<=r
    lab,n=ndi.label(s); sz=ndi.sum(s,lab,range(1,n+1)); s=lab==1+int(np.argmax(sz)); s=ndi.binary_fill_holes(s)
    c.solid,c.vlo=s,lo; c.pts,c.nrm,c.what=P,N,W
    return s
def remesh(V,F,length,it=6,deg=38.0,sel=None):
    ms=pymeshlab.MeshSet(); ms.add_mesh(pymeshlab.Mesh(V,F)) 
    if sel: ms.compute_selection_by_condition_per_face(condselect=sel)
    ms.meshing_isotropic_explicit_remeshing(targetlen=pymeshlab.PureValue(length),iterations=it,featuredeg=deg,selectedonly=bool(sel),checksurfdist=True,maxsurfdist=pymeshlab.PureValue(0.03))
    m=ms.current_mesh(); return np.array(m.vertex_matrix()),np.array(m.face_matrix())
def skin_of(c,edge=0.088):
    fld=ndi.gaussian_filter(c.solid.astype(np.float32),0.8); v,f,_,_=measure.marching_cubes(np.pad(fld,2),0.5); v=(v-2+0.5)*VOX+c.vlo
    S=trimesh.Trimesh(v,f[:,::-1],process=True)
    if S.volume<0: S.invert()
    trimesh.smoothing.filter_taubin(S,iterations=6); V,F=remesh(S.vertices,S.faces,0.035,4)
    V,F=remesh(V,F,edge,8)
    S=trimesh.Trimesh(V,F,process=True); S.merge_vertices(); S.update_faces(S.nondegenerate_faces()); S.remove_unreferenced_vertices()
    # onto the visible surface
    out=c.nrm; tree=cKDTree(c.pts); d,i=tree.query(S.vertices); near=d<0.035
    S.vertices=np.where(near[:,None],S.vertices+0.8*(c.pts[i]-S.vertices),S.vertices)
    c.S=S; return S
if __name__=='__main__':
    ids=[int(x) for x in sys.argv[1:]] or range(len(carmesh.CARS))
    for i in ids:
        t=time.time(); c=carmesh.load(i); solid_of(c); S=skin_of(c); e=S.edges_unique_length
        print(i,c.glb,'floor',round(c.floor,2),'verts',len(S.vertices),'faces',len(S.faces),'tight',S.is_watertight,'area',round(S.area,1),'edge',e.min().round(3),e.mean().round(3),e.max().round(3),'vol',round(S.volume,2),'t',round(time.time()-t,1),flush=True)
        S.export('work/skin_%02d.ply'%i)
