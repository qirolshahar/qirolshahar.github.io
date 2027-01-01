# what mesh.py, ground.py and light.py left -> one file for the game, a square of 400 m at a time.   usage: pack.py DIR plan.pkl OUT.dat
import sys,os,json,pickle,numpy as np,zstandard,shapely,struct
W,PL,OUT=sys.argv[1:4]; D=pickle.load(open(PL,'rb')); PIECE=400.; HX,HZ,HS,HN,HM=-4300.,-6400.,20.,321,451
H=np.fromfile(W+'/h.bin','f4').reshape(HM,HN)
def hy(x,z):
    u=np.clip((np.asarray(x,float)-HX)/HS,0,HN-1.001); v=np.clip((np.asarray(z,float)-HZ)/HS,0,HM-1.001); i=u.astype(int); j=v.astype(int); u=u-i; v=v-j
    a=H[j,i];r=H[j,i+1];d=H[j+1,i];b=H[j+1,i+1]
    return np.where(u+v<1,a+(r-a)*u+(d-a)*v,b+(d-b)*(1-u)+(r-b)*(1-v))
z=zstandard.ZstdCompressor(level=17,threads=4); T=np.fromfile(W+'/trees.bin','f4').reshape(-1,8); tc=np.floor(T[:,1:3]/PIECE).astype(int)
names=sorted({f.split('_',1)[1][:-2] for f in os.listdir(W) if f.startswith(('house_','ground_')) and f.endswith('.v')}); out=[]; at=0; idx=[]; tot={}
poles=pickle.load(open(W+'/poles.pkl','rb')) if os.path.exists(W+'/poles.pkl') else {}
wires=pickle.load(open(W+'/wires.pkl','rb')) if os.path.exists(W+'/wires.pkl') else {}
def put(b):
    global at
    c=z.compress(b); r=[at,len(c),len(b)]; out.append(c); at+=len(c); return r
def var(*arrs):
    """the way Godot writes down an Array of packed arrays (bytes_to_var reads it back in one go)"""
    o=[struct.pack('<II',28,len(arrs))]
    for a,ty,per,f in arrs: o.append(struct.pack('<II',ty,a.size//per)); o.append(a.astype(f).tobytes())
    return b''.join(o)
def q(a,s): return (np.round(a*s)/s).astype('f4')
poles={} if not poles else poles
for n in names:
    kx,kz=map(int,n.split('_')); e=dict(k=[kx,kz])
    for what in('ground','house','trim'):
        f=W+'/%s_%s'%(what,n)
        if not os.path.exists(f+'.v'): continue
        v=q(np.fromfile(f+'.v','f4').reshape(-1,3),128); nn=q(np.fromfile(f+'.n','f4').reshape(-1,3),64); a=q(np.fromfile(f+'.a','f4').reshape(-1,2),64); b=np.fromfile(f+'.b','f4').reshape(-1,2); b=np.stack([q(b[:,0],128),q(b[:,1],4)],1).astype('f4'); i=np.fromfile(f+'.i','i4').reshape(-1,3)
        c=np.zeros((0,4),'f4') if what=='ground' else q(np.fromfile(f+'.c','f4').reshape(-1,4),128)
        # the triangles by squares of 100 m, for what one bumps into; what nobody can touch comes last
        ce=v[i].mean(1); cell=np.clip(((ce[:,[0,2]]+PIECE/2)//100).astype(int),0,3); cell=cell[:,1]*4+cell[:,0]; l=np.floor(b[i[:,0],1]); cell[(l==67)|(l==68)]=16
        if what=='ground': cell[(l==8)|(l==9)|(l>=10)]=16
        o=np.argsort(cell,kind='stable'); i=i[o]; off=np.searchsorted(cell[o],np.arange(18)).tolist()
        # corners in the order they are used: they pack better so
        u,fi=np.unique(i.ravel(),return_index=True); r=u[np.argsort(fi)]; inv=np.empty(len(v),'i4'); inv[r]=np.arange(len(r)); i=inv[i]; v,nn,a,b=v[r],nn[r],a[r],b[r]; c=c[r] if len(c) else c
        e[what]=dict(n=len(v),i=i.size,cells=off,at=put(var((v,36,3,'f4'),(nn,36,3,'f4'),(c,37,4,'f4'),(a,35,2,'f4'),(b,35,2,'f4'),(i,30,1,'i4')))); tot[what]=tot.get(what,0)+e[what]['at'][1]
    k=(tc[:,0]==kx)&(tc[:,1]==kz)
    if k.any():
        t=T[k]; y=hy(t[:,1],t[:,2]); b=np.stack([t[:,0],q(t[:,1],32),q(y,64),q(t[:,2],32),t[:,3],q(t[:,4],64),q(t[:,5],64),q(t[:,6],64),t[:,7]],1).astype('f4'); e['trees']=dict(n=len(b),at=put(b.tobytes())); tot['trees']=tot.get('trees',0)+e['trees']['at'][1]
    if (kx,kz) in poles: 
        p=poles[(kx,kz)].astype('f4'); e['poles']=dict(n=len(p),at=put(p.tobytes())); tot['poles']=tot.get('poles',0)+e['poles']['at'][1]
    if (kx,kz) in wires: w_=wires[(kx,kz)].astype('f4'); e['wires']=dict(n=len(w_),at=put(w_.tobytes()))
    idx.append(e)
# where the new ground lies (a number for every 20 m) and how high
gx,gz=np.meshgrid(HX+(np.arange(HN)+.5)*HS,HZ+(np.arange(HM)+.5)*HS); m=shapely.intersects(D['NEW'],shapely.box(gx-HS/2,gz-HS/2,gx+HS/2,gz+HS/2)).astype('u1')
head=json.dumps(dict(x=HX,z=HZ,step=HS,nx=HN,nz=HM,h=put(np.round(H*128)/128 if False else (np.round(H*128)/128).astype('f4').tobytes()),on=put(m.tobytes()),light=[-4260.,-6250.,5072*1.25,7040*1.25],lot=[*D['LOT']['at'],*D['LOT']['way']],net=put(open(W+'/net.json','rb').read()),squares=idx)).encode()
with open(OUT,'wb') as f: f.write(struct.pack('<I',len(head))); f.write(head); [f.write(c) for c in out]
print('squares',len(idx),{k:round(v/1e6,1) for k,v in tot.items()},'MB; file',round(os.path.getsize(OUT)/1e6,1))
