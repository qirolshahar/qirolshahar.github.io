# tank.py: the ribbed white vest: cut on the body, then hung on it as cloth (extra length gathers into folds round the waist)
import sys; sys.path.insert(0,'/tmp/claude-0/s/512271166213/scratchpad/hum/py'); from ren import *; import numpy as np,json
S='/tmp/claude-0/s/512271166213/scratchpad/hum/'; r=np.load(S+'out/rig.npz'); V=r['V']; names=list(r['names']); A=r['W']; d=np.load(S+'out/body.npz'); F=d['F'][d['G_body']]; ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
P=json.load(open(S+'out/P.json')); arm=A[:,[i for i,n in enumerate(names) if any(k in n for k in('Arm','Hand'))]].sum(1); HEM=.945
def field(p,am):   # >0 inside the vest, about in metres
    x=np.abs(p[:,0]); y=p[:,1]; z=p[:,2]; front=ss(-.045,.015,z-(-.02)); yt=1.60
    def collar(nb,A_,h,B_):   # signed distance to a round neckline, seen from the front
        t=np.linspace(0,np.pi/2,24); cx=np.r_[A_*np.sin(t),np.linspace(A_,B_,8)[1:]]; cy=np.r_[nb+h*(1-np.cos(t)),np.linspace(nb+h,1.66,8)[1:]]; q=np.stack([x,y],1); D=np.full(len(x),9.)
        for k in range(len(cx)-1): a0=np.array([cx[k],cy[k]]); a1=np.array([cx[k+1],cy[k+1]])-a0; tt=np.clip(((q-a0)@a1)/(a1@a1),0,1); D=np.minimum(D,np.linalg.norm(q-a0-tt[:,None]*a1,axis=1))
        ins=(y>nb)&(x<np.interp(y,cy,cx)); return np.where(ins,-D,D)
    neck=collar(1.448,.103,.090,.118)*front+collar(1.512,.098,.060,.112)*(1-front)
    yy=[1.30,1.335,1.37,1.41,1.46,1.52,1.57,1.62]; bf=np.interp(y,yy,[.30,.215,.178,.156,.146,.148,.156,.160]); bb=np.interp(y,yy,[.30,.225,.190,.165,.150,.147,.153,.160]); b=bf*front+bb*(1-front); g=np.interp(y,[1.30,1.36,1.42],[.45,.6,1.]); armh=(b-x)*g; armh=np.minimum(armh,(.62-am)*.12)
    return np.minimum(np.minimum(neck,armh),y-HEM)
if __name__=='__main__':
    s=fresh()
    keep=(V[F][:,:,1].min(1)>.86)&(V[F][:,:,1].max(1)<1.68)&(arm[F].min(1)<.75)
    ee=np.unique(np.sort(np.concatenate([F[:,[0,1]],F[:,[1,2]],F[:,[2,3]],F[:,[3,0]]]),1),axis=0); dg_=np.bincount(ee.ravel(),minlength=len(V)).clip(1); UV_=d['UV']; FT_=d['FT'][d['G_body']]; nc_=[V[F.ravel()[np.linalg.norm(UV_[FT_.ravel()]-c,axis=1).argmin()]] for c in((.3243,.6979),(.4357,.6979))]; print('nipples',np.round(nc_,3).tolist()); wz_=sum(1-ss(.018,.052,np.linalg.norm(V-c,axis=1)) for c in nc_); V=V.copy()   # no nipples through the cloth
    for _ in range(70): q_=np.zeros_like(V); np.add.at(q_,ee[:,0],V[ee[:,1]]); np.add.at(q_,ee[:,1],V[ee[:,0]]); V+=(q_/dg_[:,None]-V)*(.5*wz_)[:,None]
    me=bpy.data.meshes.new('v'); me.from_pydata(V.tolist(),[],F[keep].tolist()); o=bpy.data.objects.new('vest',me); bpy.context.collection.objects.link(o); vg=me.attributes.new('am','FLOAT','POINT'); vg.data.foreach_set('value',arm.astype(np.float32)); bpy.context.view_layer.objects.active=o; o.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.delete_loose(); bpy.ops.object.mode_set(mode='OBJECT')
    m=o.modifiers.new('s','SUBSURF'); m.levels=2; m.subdivision_type='CATMULL_CLARK'; bpy.ops.object.modifier_apply(modifier='s'); me=o.data; n=len(me.vertices); X=np.zeros(n*3); me.vertices.foreach_get('co',X); X=X.reshape(-1,3); am=np.zeros(n,np.float32); me.attributes['am'].data.foreach_get('value',am); f=field(X,am); fq=np.array([list(p.vertices) for p in me.polygons]); print('verts',n,'inside',int((f>0).sum()))
    # keep a rim of cloth beyond the cut so the edge is clean after the clip
    ok=f>-.022; kf=ok[fq].all(1); fq=fq[kf]; u,inv=np.unique(fq,return_inverse=True); fq=inv.reshape(fq.shape); X=X[u]; f=f[u]; am=am[u]
    nr=np.zeros_like(X); fn=np.cross(X[fq[:,2]]-X[fq[:,0]],X[fq[:,3]]-X[fq[:,1]]); [np.add.at(nr,fq[:,c],fn) for c in range(4)]; nr/=np.linalg.norm(nr,axis=1)[:,None]; X0=X+nr*.004
    # bridge the hollows (breast bone, spine groove, navel): smooth, never into the body
    e=np.unique(np.sort(np.concatenate([fq[:,[0,1]],fq[:,[1,2]],fq[:,[2,3]],fq[:,[3,0]]]),1),axis=0); deg=np.bincount(e.ravel(),minlength=len(X)).astype(float); Y=X0.copy(); bd=np.zeros(len(X),bool); ed,ct=np.unique(np.sort(np.concatenate([fq[:,[0,1]],fq[:,[1,2]],fq[:,[2,3]],fq[:,[3,0]]]),1),axis=0,return_counts=True); bd[ed[ct==1].ravel()]=1
    for it in range(160):
        q=np.zeros_like(Y); np.add.at(q,e[:,0],Y[e[:,1]]); np.add.at(q,e[:,1],Y[e[:,0]]); q/=deg[:,None]; Y2=np.where(bd[:,None],Y,.5*Y+.5*q); out=((Y2-X0)*nr).sum(1); Y=Y2+nr*np.maximum(-out,0)[:,None]
    me2=bpy.data.meshes.new('c'); me2.from_pydata(Y.tolist(),[],fq.tolist()); c=bpy.data.objects.new('cloth',me2); bpy.context.collection.objects.link(c); np.savez(S+'out/vest0.npz',X=Y,F=fq,f=f,B=X,nr=nr)
    from xpbd import drape; from mathutils.bvhtree import BVHTree; import time
    bvh=BVHTree.FromPolygons(V.tolist(),F[(V[F][:,:,1].max(1)>.80)].tolist())
    # the cloth rests on the bridged form, not on the bare skin
    bvh=BVHTree.FromPolygons((Y-nr*.001).tolist(),fq.tolist()); y=Y[:,1]; th=np.arctan2(Y[:,2],Y[:,0])
    def noise(a,b,seed,n=9): rg=np.random.default_rng(seed); k=rg.normal(size=(n,2))*[1,1]; ph=rg.uniform(0,6.28,n); return sum(np.sin(k[j,0]*a+k[j,1]*b+ph[j]) for j in range(n))/np.sqrt(n/2)
    cx=np.cos(th); sx=np.sin(th); low=ss(1.395,1.25,y)*(.55+.45*np.abs(cx))*(1-.45*ss(-.2,-.7,sx)); L=1.12
    R=Y.copy(); lk=1+(L-1)*ss(1.40,1.25,y); R[:,1]=1.40+(y-1.40)*np.where(y<1.40,lk,1); wz=1-.045*ss(1.50,1.36,y); R[:,0]*=wz; R[:,2]*=wz
    top=ss(1.50,1.54,y); w=np.where(y<HEM+.008,0,1-top); w[w<.02]=0
    ph=2*np.pi*(y/.036)+2.4*noise(cx*1.6+3,sx*1.6+y*7,5)+1.5*noise(cx*3,sx*3+y*16,7)+1.6*cx*np.sign(cx)*0; am_=np.clip(.62+.5*noise(cx*2.6+y*9,sx*2.6-y*4,11),0,1.35)
    # near the sides the folds climb towards the armpit
    ph+=np.abs(cx)**3*ss(1.15,1.36,y)*6
    Yn=Y+nr*((np.maximum(np.sin(ph),-.45)+.45)*.0056*am_*low*ss(HEM+.004,HEM+.03,y))[:,None]
    t=time.time(); Z=drape(Yn,fq,R,w,bvh,steps=14,mu=.8,comp=.5,ks=(.9,.3,.10),thr=.001,damp=.96); print('first',np.abs(Z-Y).max().round(3),'start',np.abs(Yn-Y).max().round(3),'rest',np.abs(R-Y).max().round(3)); g_=np.load(S+'out/jeans_geo.npz'); jp,jt=g_['P'],g_['T']; u_,i_=np.unique(jt,return_inverse=True); jp=jp[u_]; jt=i_.reshape(-1,3); jb=BVHTree.FromPolygons(jp.tolist(),jt.tolist())
    dbg=lambda m,Z:print(m,np.abs(Z-Y).max(1)[y>1.2].max().round(3))
    # over the jeans: outside them everywhere, then let the cloth settle once more
    tb=np.linspace(-np.pi,np.pi,49); jth=np.arctan2(jp[:,2],jp[:,0]); ytop=.004+0*tb if False else np.array([jp[np.abs((jth-a+np.pi)%(2*np.pi)-np.pi)<.12][:,1].max() for a in tb]); 
    class Both:
        def find_nearest(self,q):
            a=np.interp(np.arctan2(q[2],q[0]),tb,ytop)
            if q[1]<a-.004: r=jb.find_nearest(q); return r[0],r[1],None,None
            return bvh.find_nearest(q)
    B2=Both(); ext=np.zeros(len(Z)); 
    for i,q in enumerate(Z):
        a=np.interp(np.arctan2(q[2],q[0]),tb,ytop)
        if q[1]<a+.05: 
            r=jb.find_nearest([q[0],min(q[1],a-.004),q[2]]); d_=(np.array([q[0],min(q[1],a-.004),q[2]])-np.array(r[0]))@np.array(r[1]); ext[i]=max(.0045-d_,0)*(1-ss(a-.004,a+.05,q[1]))
    for _ in range(12): q_=np.zeros(len(Z)); np.add.at(q_,e[:,0],ext[e[:,1]]); np.add.at(q_,e[:,1],ext[e[:,0]]); ext=np.maximum(ext,.5*ext+.5*q_/deg)
    out=nr*[1,0,1]; out/=np.maximum(np.linalg.norm(out,axis=1),.3)[:,None]; Z=Z+out*ext[:,None]; dbg('pushed',Z); R2=R.copy(); sc=1+.03*ss(1.12,1.02,y); R2[:,0]*=sc/wz; R2[:,2]*=sc/wz; w2=np.where(y<HEM+.008,0,1)*(1-ss(1.09,1.15,y)); w2[w2<.02]=0; Z=drape(Z,fq,R2,w2,B2,steps=10,mu=.8,comp=.5,ks=(.9,.3,.12),thr=.0035,damp=.95)
    wd_=ss(1.25,1.31,y)*ss(1.44,1.38,y)*(Y[:,2]>0)*.5   # last touch: no dents under the breast
    for _ in range(26): q_=np.zeros_like(Z); np.add.at(q_,e[:,0],Z[e[:,1]]); np.add.at(q_,e[:,1],Z[e[:,0]]); Z=Z+(q_/deg[:,None]-Z)*wd_[:,None]
    print('cloth',round(time.time()-t),'s moved',np.linalg.norm(Z-Y,axis=1).mean().round(4),np.abs(Z-Y).max().round(3)); np.savez(S+'out/vest1.npz',X=Z,F=fq,f=f,X0=Y)
