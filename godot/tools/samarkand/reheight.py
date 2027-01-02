# reheight.py MODELS OUT bad.pkl NEW trees_was.json trees_now.json : heights.dat (the shade of the moving sun) where walls and trees have gone or come, as heights.py would have them
import sys,json,math,struct,zlib,pickle,numpy as np,os
M,OUT,BAD,NEW,TW,TN=sys.argv[1:7]; X0,Z0=-4104.,-7608.; GS=8.; FAR=2.5; T=128.; ZERO=34
r=open(M+'/samarkand/heights.dat','rb').read(); mark,nt,FW,FH,fb,nx,nz,lb=struct.unpack('<8i',r[:32]); L=np.frombuffer(r[32:32+nt*16],'<i4').reshape(-1,4); o=32+nt*16; F=np.frombuffer(zlib.decompress(r[o:o+fb]),np.uint8).reshape(FH,FW,2).copy(); o+=fb; ld=r[o:o+lb]; o+=lb
raw={(int(a),int(b)):r[o+int(c):o+int(c)+int(n)] for a,b,c,n in L}; tiles={}; ch={}
def tile(k):
    if k not in tiles:
        tiles[k]=np.frombuffer(zlib.decompress(raw[k]),np.uint8).reshape(256,256,2).copy() if k in raw else np.full((256,256,2),(ZERO,0),np.uint8); ch[k]=np.zeros((256,256),bool)
    return tiles[k]
def spots(x0,z0,x1,z1):
    for j in range(int(z0//T),int(z1//T)+1):
        for i in range(int(x0//T),int(x1//T)+1):
            a,b=max(int((x0-i*T)*2),0),min(int((x1-i*T)*2)+1,256); c,d=max(int((z0-j*T)*2),0),min(int((z1-j*T)*2)+1,256)
            if a<b and c<d: zz,xx=np.mgrid[c:d,a:b]; yield (i,j),slice(c,d),slice(a,b),i*T+(xx+.5)*.5,j*T+(zz+.5)*.5
code=lambda h:np.clip(np.round(np.where(h>48,160+(h-48)/3.5,h/.3))+ZERO,0,255).astype(np.uint8)
# what still stands: spots with a wall over them stay as they are
W=[]
for dd,i,k,ox,oy,oz,n in json.load(open(NEW+'/idx.json')):
    if k!='ground': W.append((np.fromfile(f'{NEW}/{dd}_{i}.bin',np.float32).reshape(-1,3,3)+np.array([ox,oy,oz],np.float32))[:,:,[0,2]])
W=np.concatenate(W).astype(np.float64); e=np.concatenate([W[:,[0,1]],W[:,[1,2]]]); d=e[:,1]-e[:,0]; n=np.maximum(np.linalg.norm(d,axis=1)/.3,1).astype(int); e,d,n=e[n<400],d[n<400],n[n<400]; idx=np.repeat(np.arange(len(e)),n+1); f=np.concatenate([np.arange(q+1)/q for q in n]); P=e[idx,0]+d[idx]*f[:,None]; st={}; i=np.floor(P/T).astype(int); q=((P-i*T)*2).astype(int); ky=i[:,0]*4096+i[:,1]; od=np.argsort(ky,kind='stable'); ky,q,i=ky[od],q[od],i[od]; c=np.r_[0,np.nonzero(np.diff(ky))[0]+1,len(ky)]
for a,b in zip(c[:-1],c[1:]): g=np.zeros((256,256),bool); g[q[a:b,1],q[a:b,0]]=True; st[tuple(i[a])]=g
NO=np.zeros((256,256),bool); print('squares with walls',len(st))
bad=pickle.load(open(BAD,'rb'))[1]; cut=0
for cx,cz,ux,uz,hl,ht,y0,y1 in bad:
    R=hl+1.; 
    for k,a,b,x,z in spots(cx-R,cz-R,cx+R,cz+R):
        u=(x-cx)*ux+(z-cz)*uz; v=-(x-cx)*uz+(z-cz)*ux; t=tile(k); s=t[a,b]; m=(np.abs(u)<hl+.5)&(np.abs(v)<ht+.55)&(s[...,0]>ZERO)&(s[...,0]<ZERO+15)&(s[...,1]<128); m&=~st.get(k,NO)[a,b]; s[...,0][m]=ZERO; ch[k][a,b]|=m; cut+=int(m.sum())
TALL=[20.6,19.1,23.4,13.0,14.2,15.9,12.4,11.6,8.8,7.3,21.2,5.3,16.3,14.2]; WIDE=[11,10,12,9,10,11,5.2,4.6,4.0,3.9,2.4,1.5,5.4,5.0]
a=np.array(json.load(open(TW))).reshape(-1,13); b=np.array(json.load(open(TN))).reshape(-1,13); key=lambda t:(round(t[1],1),round(t[3],1)); wk={key(t) for t in a}; nk={key(t) for t in b}; out=[t for t in a if key(t) not in nk and t[0]<14]; new=[t for t in b if key(t) not in wk and t[0]<14]; gone=0
for t in out:
    R=WIDE[int(t[0])]*t[5]*1.25
    for k,i,j,x,z in spots(t[1]-R,t[3]-R,t[1]+R,t[3]+R):
        s=tile(k)[i,j]; m=(np.hypot(x-t[1],z-t[3])<R)&(s[...,1]>127)
        for o_ in b:
            if o_[0]<14 and abs(o_[1]-t[1])<22 and abs(o_[3]-t[3])<22 and key(o_) in wk: m&=np.hypot(x-o_[1],z-o_[3])>WIDE[int(o_[0])]*o_[5]
        s[m]=(ZERO,0); ch[k][i,j]|=m; gone+=int(m.sum())
for t in new:
    w=int(t[0]); R=WIDE[w]*t[5]; H=TALL[w]*t[6]
    for k,i,j,x,z in spots(t[1]-R,t[3]-R,t[1]+R,t[3]+R):
        s=tile(k)[i,j]; d=np.hypot(x-t[1],z-t[3])/R; h=code(H*(.62+.36*np.sqrt(np.clip(1-d*d,0,1)))); m=(d<1)&(h>s[...,0]); s[...,0][m]=h[m]; s[...,1][m]=255; ch[k][i,j]|=m
print('walls off',cut,'crowns off',gone,'trees in',len(new),'squares',sum(c.any() for c in ch.values()))
# the coarse picture of the far shade
cells=set()
for (i,j),c in ch.items():
    yy,xx=np.nonzero(c); cells|=set(zip(((i*T+(xx+.5)*.5-X0)/FAR).astype(int).tolist(),((j*T+(yy+.5)*.5-Z0)/FAR).astype(int).tolist()))
back=lambda u:np.where(u>160,48+(u-160)*3.5,u*.3)
for a_,c_ in cells:
    if not(0<=a_<FW and 0<=c_<FH): continue
    v=[]
    for k,i,j,x,z in spots(X0+a_*FAR,Z0+c_*FAR,X0+(a_+1)*FAR-.01,Z0+(c_+1)*FAR-.01):
        m=(((x-X0)/FAR).astype(int)==a_)&(((z-Z0)/FAR).astype(int)==c_); v.append(tile(k)[i,j][m])
    v=np.concatenate(v)
    for g in(0,1): q=v[(v[:,0]!=ZERO)&((v[:,1]>127)==bool(g)),0]; F[c_,a_,g]=code(back(q.astype(float)-ZERO).mean()) if len(q)>=9 else ZERO
for k,c in ch.items():
    if c.any(): raw[k]=zlib.compress(tiles[k].tobytes(),9)
T_=[];B=[];o=0
for (i,j),c in sorted(raw.items(),key=lambda q:(q[0][1],q[0][0])): T_+=[i,j,o,len(c)]; B.append(c); o+=len(c)
far=zlib.compress(F.tobytes(),9); open(OUT,'wb').write(struct.pack('<8i',mark,len(B),FW,FH,len(far),nx,nz,len(ld))+np.array(T_,'<i4').tobytes()+far+ld+b''.join(B)); print('far spots',len(cells),'bytes',len(r),'->',os.path.getsize(OUT))
