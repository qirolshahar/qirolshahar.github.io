# heights.py DIR SHIRIN OUT : heights.dat for scripts/sunway.gd out of tops.py's pictures of the three sheets, the land and the houses outside
# (tools/samarkand/ground.gd) and Shirin's shapes. One byte a spot: 0.3 m each, 34 is the land itself; near squares also say what is a crown.
import sys,json,math,struct,zlib,numpy as np,numba as nb
from scipy import ndimage as nd
D,SH,OUT=sys.argv[1:4]; X0,Z0,WX,WZ=-4104.,-7608.,9088.,10176.; GS=8.; FAR=2.5; T=128.
nx,nz=int(WX/GS)+1,int(WZ/GS)+1; LAND=np.fromfile(D+'/ground.f32','f4').reshape(nz,nx)
def land(x,z): return nd.map_coordinates(LAND,[(z-Z0)/GS,(x-X0)/GS],order=1,mode='nearest')
@nb.njit(cache=True)
def raster(P,T,W,H,Z):
    for i in range(len(T)):
        a,b,c=P[T[i,0]],P[T[i,1]],P[T[i,2]]
        x0=max(int(math.floor(min(a[0],b[0],c[0]))),0); x1=min(int(math.ceil(max(a[0],b[0],c[0]))),W-1); y0=max(int(math.floor(min(a[1],b[1],c[1]))),0); y1=min(int(math.ceil(max(a[1],b[1],c[1]))),H-1)
        d=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
        if abs(d)<1e-9: continue
        for y in range(y0,y1+1):
            for x in range(x0,x1+1):
                px,py=x+.5,y+.5; w1=((px-a[0])*(c[1]-a[1])-(py-a[1])*(c[0]-a[0]))/d; w2=((b[0]-a[0])*(py-a[1])-(b[1]-a[1])*(px-a[0]))/d
                if w1>=-1e-6 and w2>=-1e-6 and w1+w2<=1+1e-6:
                    z=a[2]+(b[2]-a[2])*w1+(c[2]-a[2])*w2
                    if z>Z[y,x]: Z[y,x]=z
ZERO=34
code=lambda h:np.clip(np.round(np.where(h>48,160+(h-48)/3.5,h/.3))+ZERO,0,255).astype(np.uint8)      # (above 48 m in steps of 3.5: Shirin's towers)
back=lambda u:np.where(u>160,48+(u-160)*3.5,u*.3)
FW,FH=int(WX/FAR)+1,int(WZ/FAR)+1; F=np.full((FH,FW,2),ZERO,np.uint8); tiles={}
def put(h,leaf,x0,z0):
    """h: metres over the land at half a metre, x0,z0 the corner (on a square's border)"""
    H,W=h.shape; q=code(h)
    for j in range(0,H,256):
        for i in range(0,W,256):
            a=q[j:j+256,i:i+256]
            if (a==ZERO).all(): continue
            k=(int(round((x0+i*.5)/T)),int(round((z0+j*.5)/T))); b=np.zeros((256,256,2),np.uint8); b[...,0]=ZERO; b[:a.shape[0],:a.shape[1],0]=a; b[:a.shape[0],:a.shape[1],1]=leaf[j:j+256,i:i+256]*255
            if k in tiles: old=tiles[k]; m=old[...,0]>b[...,0]; b[m]=old[m]
            tiles[k]=b
def far_from():
    """a quarter of a crossing's spots filled is enough: r what is solid, g the crowns"""
    for (i,j),b in tiles.items():
        for ch in(0,1):
            yy,xx=np.nonzero((b[...,0]!=ZERO)&((b[...,1]>127)==bool(ch)))
            if not len(yy): continue
            wx=i*T+(xx+.5)*.5-X0; wz=j*T+(yy+.5)*.5-Z0; a=(wx/FAR).astype(int); c=(wz/FAR).astype(int); a0,c0=a.min(),c.min(); w,h=a.max()-a0+1,c.max()-c0+1; k=(c-c0)*w+a-a0; v=back(b[yy,xx,0].astype(float)-ZERO); n=np.bincount(k,minlength=w*h); s=np.bincount(k,v,minlength=w*h)
            m=code(np.where(n>=9,s/np.maximum(n,1),0).reshape(h,w)).astype(int)-ZERO; s_=F[c0:c0+h,a0:a0+w,ch]; o_=s_.astype(int)-ZERO; s_[:]=np.where(np.abs(m)>np.abs(o_),m,o_)+ZERO
for w in('sam','sam2','sam4'):
    z=np.load(f'{D}/{w}.npz'); y=z['y']; leaf=z['leaf']>127; x0,z0,x1,z1=z['area']
    # onto the squares' own grid
    px,pz=int(round((x0-math.floor(x0/T)*T)*2)),int(round((z0-math.floor(z0/T)*T)*2)); y=np.pad(y,((pz,(-(pz+y.shape[0]))%256),(px,(-(px+y.shape[1]))%256)),constant_values=np.nan); leaf=np.pad(leaf,((pz,(-(pz+leaf.shape[0]))%256),(px,(-(px+leaf.shape[1]))%256))); x0-=px*.5; z0-=pz*.5
    for j in range(0,y.shape[0],1024):
        for i in range(0,y.shape[1],1024):
            a=y[j:j+1024,i:i+1024]
            if np.isnan(a).all(): continue
            g=8; j0,i0=max(j-g,0),max(i-g,0); a=y[j0:j+1024+g,i0:i+1024+g]; l=leaf[j0:j+1024+g,i0:i+1024+g]; zz,xx=np.mgrid[0:a.shape[0],0:a.shape[1]]; gr=land((x0+(i0+xx+.5)*.5).ravel(),(z0+(j0+zz+.5)*.5).ravel()).reshape(a.shape); h=np.nan_to_num(a-gr,nan=0.); h[np.abs(h)<.45]=0
            # a crown is looked at through its gaps: they are closed, its top is one even hill
            c=np.where(l,h,0.); dn=nd.uniform_filter(l.astype('f4'),5); cr=(dn>.34); top=nd.maximum_filter(c,5); top=nd.uniform_filter(top,3); solid=np.where(l,0.,h); up=cr&(top>solid+.3)
            h=np.where(up,top,solid); a_,b_=j-j0,i-i0; put(h[a_:a_+1024,b_:b_+1024],up[a_:a_+1024,b_:b_+1024],x0+i*.5,z0+j*.5)
    print(w,'squares',len(tiles),flush=True)
# Shirin
g=np.load(SH+'/geo.npz'); plan=json.load(open(SH+'/plan.json')); HERE=np.array([342.8,-66.,-6769.3])
DB=np.array([180.,700.])/math.hypot(180,700); NB=np.array([DB[1],-DB[0]]); O=np.array([(67.01045-66.966)*85707.86-342.8,-6769.3-((39.653-39.70178)*110990+52.0)])
def G(P): s=P[:,0]-900.; t=P[:,1]+250.; e=O+s[:,None]*NB+t[:,None]*DB; return np.c_[e[:,0],P[:,2],-e[:,1]]+HERE
lo=np.floor(np.array([2500.,-7160.])/T)*T; n=(int(2560*2),int(1536*2)); Z=np.full((n[1],n[0]),-999.); PX=lambda P:np.c_[(P[:,0]-lo[0])*2,(P[:,2]-lo[1])*2,P[:,1]].astype('f8')
al=np.concatenate([G(g[k+'_p']) for k in('mass','mid')]); print('shirin spans',al.min(0).round(),al.max(0).round(),'picture',lo,lo+np.array(n)/2)
for k in('mass','mid','near'): raster(PX(G(g[k+'_p'])),g[k+'_t'].astype(np.int64),n[0],n[1],Z)
C=np.full_like(Z,-999.); tall={14:7,0:13,1:13,2:13,6:11,7:11,8:7,9:7,10:15,11:6,12:10,13:10}; tr=np.array(plan['trees'],float); q=G(np.c_[tr[:,0],tr[:,1],tr[:,2]])
for (x,y,z),(u,v,h_,k,s,a) in zip(q,tr):
    H=tall.get(int(k),10)*s; r=H*(.36 if k!=10 else .14); i0,i1=int((x-r-lo[0])*2),int((x+r-lo[0])*2)+1; j0,j1=int((z-r-lo[1])*2),int((z+r-lo[1])*2)+1
    if i0<0 or j0<0 or i1>=n[0] or j1>=n[1]: continue
    jj,ii=np.mgrid[j0:j1,i0:i1]; d=np.hypot((ii+.5)/2+lo[0]-x,(jj+.5)/2+lo[1]-z)/r; m=np.where(d<1,y+H*(.62+.36*np.sqrt(np.clip(1-d*d,0,1))),-999.); np.maximum(C[j0:j1,i0:i1],m,out=C[j0:j1,i0:i1])
zz,xx=np.mgrid[0:n[1],0:n[0]]; gr=land((lo[0]+(xx+.5)*.5).ravel(),(lo[1]+(zz+.5)*.5).ravel()).reshape(Z.shape); up=C>Z; h=np.maximum(Z,C)-gr; print('over the land up to',h.max().round(1)); h[h<.6]=0; put(h,up,*lo)
# the streets that run below another one: their floor is cut into the land, a bridge's deck lies over it
c=np.fromfile(D+'/under.f32','f4').reshape(-1,4); g=land(c[:,0]+.25,c[:,1]+.25)
for x,z_,y,u,l in zip(*c.T,g):
    k=(int(math.floor(x/T)),int(math.floor(z_/T)))
    if k not in tiles: b=np.zeros((256,256,2),np.uint8); b[...,0]=ZERO; tiles[k]=b
    i,j=int((x-k[0]*T)*2),int((z_-k[1]*T)*2); v=int(np.clip(round((y-l)/.3)+ZERO,0,255)); t=tiles[k][j,i]
    if abs(v-ZERO)<2: continue
    if u<.5: t[0]=v; t[1]=0
    elif v>t[0]: t[0]=v; t[1]=0
print('cut',len(c))
# the rest of the city (outer/plan.py, mesh.py, light.py): its houses, yard walls and trees
if len(sys.argv)>4:
    import pickle,cv2,shapely
    OD=sys.argv[4]; PL=pickle.load(open(OD+'/plan.pkl','rb')); RR=pickle.load(open(OD+'/m/houses.pkl','rb'))['R']; ho={k[0]:k[3] for r in RR for k in r[4]}; gs=[h['g'] for h in PL['H']]
    from shapely import STRtree
    wl=np.array([c[:4] for r in RR for c in r[3]],float); ht=STRtree(gs); wt=STRtree(shapely.linestrings(wl.reshape(-1,2,2))); TR=np.fromfile(OD+'/m/trees.bin','f4').reshape(-1,8); new=PL['NEW']; shapely.prepare(new); had=len(tiles)
    TALL=[20.6,19.1,23.4,13.0,14.2,15.9,10.6,9.0,6.4,5.7,21.2,5.3,15.3,13.8]; WIDE=[11,10,12,9,10,11,6.4,5.4,4.6,4.5,2.4,1.5,7,6.4]; bx=new.bounds
    for j in range(int(bx[1]//T),int(bx[3]//T)+1):
        for i in range(int(bx[0]//T),int(bx[2]//T)+1):
            sq=shapely.box(i*T,j*T,i*T+T,j*T+T)
            if not new.intersects(sq): continue
            h=np.zeros((256,256),'f4'); q=lambda c:np.round((np.asarray(c)[:,:2]-[i*T,j*T])*32-8).astype('i4')
            for k in sorted(ht.query(sq),key=lambda k:ho.get(k,3.)): cv2.fillPoly(h,[q(gs[k].exterior.coords)]+[q(c.coords) for c in gs[k].interiors],float(ho.get(k,3.)+.9),shift=4)
            for k in wt.query(sq): a=q(wl[k].reshape(2,2)); m=np.zeros((256,256),'u1'); cv2.line(m,tuple(map(int,a[0])),tuple(map(int,a[1])),1,1,shift=4); h=np.where(m>0,np.maximum(h,2.3),h)
            c=np.zeros((256,256),'f4'); n=np.abs(TR[:,1]-(i+.5)*T)<T/2+8; n&=np.abs(TR[:,2]-(j+.5)*T)<T/2+8
            for t_ in TR[n]: k=int(t_[0]); cv2.circle(c,(int((t_[1]-i*T)*2),int((t_[2]-j*T)*2)),max(1,int(WIDE[k]*t_[4]*.8*2)),float(TALL[k]*t_[5]*.93),-1)
            up=c>h; put(np.maximum(h,c),up.astype('f4'),i*T,j*T)
    print('with the rest of the city: squares',had,'->',len(tiles),flush=True)
far_from()
far=zlib.compress(F.tobytes(),9); ld=zlib.compress((np.round(LAND*50)/50).astype('f4').tobytes(),9); T_=[];B=[];o=0
for (i,j),b in sorted(tiles.items(),key=lambda q:(q[0][1],q[0][0])): c=zlib.compress(b.tobytes(),9); T_+=[i,j,o,len(c)]; B.append(c); o+=len(c)
open(OUT,'wb').write(struct.pack('<8i',0x484e5553,len(B),FW,FH,len(far),nx,nz,len(ld))+np.array(T_,'<i4').tobytes()+far+ld+b''.join(B)); print('HEIGHTS squares',len(B),'MB near %.1f far %.1f land %.1f'%(o/1e6,len(far)/1e6,len(ld)/1e6))
np.save(D+'/far.npy',F)
