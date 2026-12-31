# the fronts as light real shapes: from the same models that were photographed, two versions (near, middle); and where the sun falls on them
# usage: fmesh.py -- PH FAC out.npz
import os,sys; os.environ['FDEF']='1'
exec(compile(open(os.path.dirname(os.path.abspath(__file__))+'/facades.py').read(),'facades.py','exec'))
import numpy as np
OUTF=a[2]; RES={}; ONLYF=a[3].split(',') if len(a)>3 else None
SMALLOK={'pipe'}
def tris(o,dg):
    ev=o.evaluated_get(dg); me=ev.to_mesh(); me.calc_loop_triangles(); n=len(me.vertices); v=np.empty(n*3,np.float32); me.vertices.foreach_get('co',v); v=v.reshape(-1,3); m=np.array(o.matrix_world); v=v@m[:3,:3].T+m[:3,3]; t=np.empty(len(me.loop_triangles)*3,np.int32); me.loop_triangles.foreach_get('vertices',t); ev.to_mesh_clear(); return v,t.reshape(-1,3)
for n,(f,W,H) in FR.items():
    if n.endswith('plain') or (ONLYF and n not in ONLYF): continue
    SHOPW=n.startswith('shop') or n in('glz_a','caf_a','neo_g','mal_a','arc_a','alu_a','shu_a')
    reset(); f(W,H); sc=bpy.context.scene
    for o in sc.objects:
        o.modifiers.clear()
        if o.type=='CURVE': o.data.resolution_u=1; o.data.bevel_resolution=0
    dg=bpy.context.evaluated_depsgraph_get(); dg.update(); out={0:[],1:[]}
    for o in list(sc.objects):
        if o.type=='FONT': continue
        mt=o.data.materials[0].name if o.data.materials else ''; v,t=tris(o,dg)
        if not len(t): continue
        lo,hi=v.min(0),v.max(0); w,h,d=hi[0]-lo[0],hi[2]-lo[2],hi[1]-lo[1]; front=-lo[1]      # how far it stands out (y towards the viewer is negative)
        if o.type=='CURVE' and o.data.dimensions=='3D': continue      # rosettes stay in the picture
        if SHOPW and front<-.24 and mt!='pane': continue      # what stands in a shop is seen in the picture of its window
        if mt in('curtain','iron','blind','bronze','warm') or (mt in('frame','brownf','dframe','blue','silver','anth','dwood','blk') and front<.0 and (min(w,h)<.12 or o.type=='CURVE')): continue
        if mt in('frame','brownf','silver','blue','tile','tile2','dark','steel','dwood','blk') and min(w,h)<.075: continue
        area=min(w,W)*min(h,H)
        if area<.012 or (min(w,h)<.05 and mt not in SMALLOK) or (d<.03 and front<.03 and front>-.02 and area<3): continue
        if front<=.012 and front>-.012 and mt=='conc' and min(w,h)<.05: continue
        if mt in('glass','bglass','sky2') and front<0 : v[:,1]-=min(.09,-front*.4)       # the pane is drawn where its frame is
        if mt in('tile','green','gold','red','white','brownm','blue','frame','tile2') and front<-.7: continue      # goods on the shelves
        big=front>=.09 and area>=.25 or front<=-.05 and area>=.6 or area>=W*H*.4
        v[:,0]=np.clip(v[:,0],0,W); v[:,2]=np.clip(v[:,2],0,H); p=v[t]; nr=np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]); l=np.linalg.norm(nr,axis=1); ok=l>2e-5; p,nr=p[ok],nr[ok]/l[ok][:,None]
        ok=(nr[:,1]<.02)|n.startswith('par')                                    # nothing that looks into the house
        edge=((abs(nr[:,0])>.9)&((p[:,:,0].max(1)<.001)|(p[:,:,0].min(1)>W-.001)) | (abs(nr[:,2])>.9)&((p[:,:,2].max(1)<.001)|(p[:,:,2].min(1)>H-.001)))&(p[:,:,1].min(1)>-.005)
        ok&=~edge; p,nr=p[ok],nr[ok]
        if not len(p): continue
        # where in the picture each corner looks: straight on, or just inside the edge for the sides
        side=(nr[:,1]>-.25)[:,None]; q=p-np.where(side[:,:,None],nr[:,None,:]*.016,0); u=np.clip(q[:,:,0]/W,.002,.998) if False else q[:,:,0]/W; vv=q[:,:,2]/H
        P=np.stack([p[:,:,0],p[:,:,2],-p[:,:,1]],-1); N=np.stack([nr[:,0],nr[:,2],-nr[:,1]],-1)       # x along, y up, z out of the wall
        rec=(P.astype(np.float32),np.repeat(N[:,None],3,1).astype(np.float32),np.stack([u,vv],-1).astype(np.float32),np.broadcast_to(side,(len(p),3)).astype(np.float32))
        out[0].append(rec)
        if big: out[1].append(rec)
    for k in(0,1):
        P,N,U,Sd=[np.concatenate([r[i] for r in out[k]]).reshape(-1,*out[k][0][i].shape[2:]) for i in range(4)]
        key=np.round(np.concatenate([P*2000,N*50,U*4000,Sd[:,None]*9],1)).astype(np.int32); _,ix,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); RES[f'{n}_{k}_p']=P[ix]; RES[f'{n}_{k}_n']=N[ix]; RES[f'{n}_{k}_u']=U[ix]; RES[f'{n}_{k}_s']=Sd[ix]; RES[f'{n}_{k}_f']=inv.reshape(-1,3).astype(np.int32)
    RES[n+'_size']=np.array([W,H]); print(n,[len(RES[f'{n}_{k}_f']) for k in(0,1)],flush=True)
np.savez_compressed(OUTF,**RES)
