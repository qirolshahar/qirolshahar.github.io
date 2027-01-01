# under.py OUT : how far the hills' coarse ground (40 m net) must sink so that it lies under the finer ground of the rest of the city everywhere -> under.dat (uint8, 2 cm)
import json,numpy as np,sys,struct
R='/home/user/oyin/godot/models/'; import glob,os
D=[p for p in glob.glob(R+'*/land.dat')][0]; j=json.load(open(os.path.dirname(D)+'/road.json'))['land']; lx,lz,ls,ln,lm=j['x'],j['z'],j['step'],int(j['nx']),int(j['nz']) if 'nz' in j else None; A=np.fromfile("/tmp/claude-0/s/512271166213/scratchpad/big/land1.dat",'f4'); lm=lm or len(A)//ln; A=A.reshape(lm,ln); print(D,lx,lz,ls,ln,lm)
f=open(R+'samarkand/outer.dat','rb'); n=struct.unpack('<I',f.read(4))[0]; d=json.loads(f.read(n)); base=f.tell(); print({k:(v if not isinstance(v,(list,dict)) or len(str(v))<80 else '..') for k,v in d.items()})
def blob(a):
    f.seek(base+a[0]); b=f.read(a[1]); 
    if len(a)>2 and a[2]!=a[1] or b[:4]==b'\x28\xb5\x2f\xfd': import zstandard; b=zstandard.ZstdDecompressor().decompress(b,max_output_size=a[2] if len(a)>2 else 1<<28)
    return b
H=np.frombuffer(blob(d['h']),'f4').reshape(int(d['nz']),int(d['nx'])); ON=np.frombuffer(blob(d['on']),'u1'); print(H.shape,ON.shape,ON.mean())
np.savez('/tmp/claude-0/s/512271166213/scratchpad/big/under.npz',A=A,H=H,ON=ON,m=[lx,lz,ls],q=[d['x'],d['z'],d['step']])
S='/tmp/claude-0/s/512271166213/scratchpad/'; nj=json.load(open(S+'sam4/gameD/bin/net.json')); raw=open(S+'sam4/gameD/bin/net.bin','rb').read(); N=nj['north']; a=nj['area']; w,h=int(a[2]-a[0]),int(a[3]-a[1]); o=int(nj['land']['nx']*nj['land']['nz']*4)
TH=np.frombuffer(raw,'f4',o//4,0).reshape(int(nj['land']['nz']),int(nj['land']['nx'])); o2=o+2*w*h; print({k:v for k,v in N.items() if not isinstance(v,(list,dict))}); NH=np.frombuffer(raw,'f4',int(N['nx']*N['nz']),o2).reshape(int(N['nz']),int(N['nx'])); K=np.frombuffer(raw,np.uint8,int(N['w']*N['d']),o2+NH.size*4).reshape(int(N['d']),int(N['w']))
def tri(h,u,v,flip=False):      # as city.gd _tri (diagonal from (1,0) to (0,1)); flip: as land_y
    i=np.clip(u.astype(int),0,h.shape[1]-2); j=np.clip(v.astype(int),0,h.shape[0]-2); a=u-i; b=v-j; p,q,r,s=h[j,i],h[j,i+1],h[j+1,i],h[j+1,i+1]
    return np.where(b>a,p+(s-r)*a+(r-p)*b,p+(q-p)*a+(s-q)*b) if flip else np.where(a+b<1,p+(q-p)*a+(r-p)*b,s+(r-s)*(1-a)+(q-s)*(1-b))
T=2.5; x=np.arange(lx+T/2,lx+(ln-1)*ls,T); z=np.arange(lz+T/2,lz+(lm-1)*ls,T); X,Z=np.meshgrid(x,z); qx,qz,qs=d['x'],d['z'],d['step']; on=ON.reshape(-1,321)[:,:] if ON.size%321==0 else ON.reshape(int(d['nz']),int(d['nx']))
ci=((X-qx)/qs).astype(int); cj=((Z-qz)/qs).astype(int); ok=(X>qx)&(Z>qz)&(ci<d['nx'])&(cj<d['nz']); here=np.zeros(X.shape,bool); here[ok]=on[np.clip(cj[ok],0,on.shape[0]-1),np.clip(ci[ok],0,on.shape[1]-1)]==1
ki=(X-nj['north']['kx']).astype(int); kj=(Z-nj['north']['kz']).astype(int); ins=np.zeros(X.shape,bool); okk=(Z<-980)&(ki>=0)&(kj>=0)&(ki<K.shape[1])&(kj<K.shape[0]); ins[okk]=K[kj[okk],ki[okk]]!=255; town=(X>-1200)&(X<1340)&(Z>-980)&(Z<1800); here&=~ins&~town
Y=tri(A,(X-lx)/ls,(Z-lz)/ls,True); Q=np.full(X.shape,np.nan); Q[here]=tri(H,(X[here]-qx)/qs,(Z[here]-qz)/qs); nx0=N['x0']; nz0=N['z0']; Q[ins]=tri(NH,(X[ins]-nx0)/20,(Z[ins]-nz0)/20); Q[town]=tri(TH,(X[town]+2600)/20,(Z[town]+1600)/20)
gap=np.isnan(Q)&(Z<-980)&(Z>-986)&(X>-1202)&(X<1342); Q[gap]=tri(TH,(X[gap]+2600)/20,(Z[gap]+1600)/20); here|=gap      # (between the two sheets)
cov=~np.isnan(Q); i=((X-lx)/ls).astype(int); j=((Z-lz)/ls).astype(int); n=int(ls/T); ex=np.where(cov,Y-Q,-9.)
c=ex.reshape(lm-1,n,ln-1,n).max((1,3)); full=cov.reshape(lm-1,n,ln-1,n).all((1,3)); some=cov.reshape(lm-1,n,ln-1,n).any((1,3)); hv=here.reshape(lm-1,n,ln-1,n).any((1,3))
print('cells covered',int(full.sum()),'partly',int((some&~full).sum())); 
for nme,m in(('quarters',here),('strip',ins)): e=ex[m&cov]; print(nme,'land above ground by (m) pct 50,90,99,99.9,max',[round(float(v),2) for v in np.percentile(e,[50,90,99,99.9,100])],'share over .6',round(float((e>.55).mean()),4))
np.savez(S+'big/under2.npz',c=c,full=full,some=some)
P=~full&some
for lim in(.3,.6,1,2,4,8): print('cells with more than',lim,':',int((c>lim).sum()),'partly covered',int((c[P]>lim).sum()))
jj,ii=np.where(c>4); print('deep',[(int(lx+ii[k]*ls+20),int(lz+jj[k]*ls+20),round(float(c[jj[k],ii[k]]),1),'part' if P[jj[k],ii[k]] else '') for k in np.argsort(-c[jj,ii])[:25]])
# ---- the new net: where the city has its own ground, never above it (the game itself lowers what is the quarters' by .6)
A=np.fromfile(S+'big/land1.dat','f4').reshape(lm,ln).astype('f8'); vx,vz=np.meshgrid(lx+np.arange(ln)*ls,lz+np.arange(lm)*ls)
near=np.full((lm,ln),np.inf); q=np.where(cov,Q,np.inf)
for a in(-1,0):
    for b in(-1,0):      # the city's height right beside each corner of the net
        jj=np.clip(np.arange(lm)*n+a,0,q.shape[0]-1); ii=np.clip(np.arange(ln)*n+b,0,q.shape[1]-1); near=np.minimum(near,q[np.ix_(jj,ii)])
B=np.where(np.isfinite(near),np.minimum(A,near),A); vci=((vx-qx)/qs).astype(int); vcj=((vz-qz)/qs).astype(int); hv=(vx>qx)&(vz>qz)&(vci<on.shape[1])&(vcj<on.shape[0]); hv[hv]=on[vcj[hv],vci[hv]]==1; kv=(vx-N['kx']).astype(int); kw=(vz-N['kz']).astype(int); sv=(vz<-980)&(kv>=0)&(kw>=0)&(kv<K.shape[1])&(kw<K.shape[0]); sv[sv]=K[kw[sv],kv[sv]]!=255; hv&=~sv; hv&=~((vz>=-980)&(vx>-1200)&(vx<1340)&(vz<1800))
low=.6*hv
for it in range(12):
    ex=np.where(cov,tri(B-low,(X-lx)/ls,(Z-lz)/ls,True)-Q,-9.); e=ex.reshape(lm-1,n,ln-1,n).max((1,3))+.25; e=np.where(e>0,e,0); m=int((e>0).sum()); print(it,'cells to sink',m,'most',round(float(e.max()),2))
    if m==0: break
    D_=np.zeros((lm,ln)); 
    for a in(0,1):
        for b in(0,1): D_[a:a+lm-1,b:b+ln-1]=np.maximum(D_[a:a+lm-1,b:b+ln-1],e)
    B-=D_
print('corners moved',int((np.abs(B-A)>.01).sum()),'outside the city',int(((np.abs(B-A)>.01)&~hv&~sv).sum()),'most there',round(float(np.abs(B-A)[~hv&~sv].max()),2)); B.astype('f4').tofile(R+'shirin/land.dat')
if len(sys.argv)>1:
    px,pz=map(float,sys.argv[1].split(',')); i_=int((px-lx)/T); j_=int((pz-lz)/T); print('sample',X[j_,i_],Z[j_,i_],'city',Q[j_,i_],'hills',tri(B-low,(X[j_:j_+1,i_:i_+1]-lx)/ls,(Z[j_:j_+1,i_:i_+1]-lz)/ls,True),'here',here[j_,i_],'strip',ins[j_,i_]); ci_=int((px-lx)/ls); cj_=int((pz-lz)/ls); print('corners',B[cj_:cj_+2,ci_:ci_+2].round(2).tolist(),'low',low[cj_:cj_+2,ci_:ci_+2].tolist(),'K',K.shape,N['kx'],N['kz'])
