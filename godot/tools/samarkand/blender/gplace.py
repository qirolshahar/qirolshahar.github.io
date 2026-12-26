# where the trees stand, how much sun and lamp light each gets; a quick rough light until the real one is worked out
# usage: gplace.py layout2.json full.pkl OUT(bin) [ROUGHLIGHTDIR]
import sys,json,math,pickle,numpy as np
from PIL import Image,ImageDraw
L=json.load(open(sys.argv[1])); D=pickle.load(open(sys.argv[2],'rb')); OUT=sys.argv[3]; X0,Z0,X1,Z1=L['area']; SUN=np.array((.6862,.6293,.3649))
G=L['land']; GX,GZ,ST=G['x0'],G['z0'],G['step']; H=np.array(G['h'])
def hgt(x,z):
    u=(np.asarray(x,float)-GX)/ST; v=(np.asarray(z,float)-GZ)/ST; i=np.clip(u.astype(int),0,H.shape[1]-2); j=np.clip(v.astype(int),0,H.shape[0]-2); a=u-i; b=v-j; h00,h10,h01,h11=H[j,i],H[j,i+1],H[j+1,i],H[j+1,i+1]
    return np.where(a+b<1,h00+(h10-h00)*a+(h01-h00)*b,h11+(h01-h11)*(1-a)+(h10-h11)*(1-b))
W_,H_=int(X1-X0),int(Z1-Z0); top={}
# (the shapes number the houses their own way: a house belongs to the outline its middle lies in)
import shapely; mid={}
for k,w in D['wid'].items():
    for a,b in np.unique(w,axis=0):
        if a>=0: q=D['walls'][int(a)]; m=mid.setdefault(int(b),[0,0,0,-99.]); m[0]+=(q[0]+q[2])/2; m[1]+=(q[1]+q[3])/2; m[2]+=1; m[3]=max(m[3],float(q[5]))
PG=[shapely.Polygon(b['p'][0]).buffer(0) for b in L['buildings']]; TR=shapely.STRtree(PG); M=np.array(list(mid.values())); I_=TR.query(shapely.points(M[:,0]/M[:,2],M[:,1]/M[:,2]),predicate='dwithin',distance=.5)
for a,b in I_.T: top[int(b)]=max(top.get(int(b),-99),float(M[a,3]))
im=Image.new('F',(W_,H_),-999.); d=ImageDraw.Draw(im)
for i,b in enumerate(L['buildings']):
    if i in top: d.polygon([(q[0]-X0-.5,q[1]-Z0-.5) for q in b['p'][0]],fill=top[i])
TOP=np.asarray(im); print('houses with a height',len(top),'of',len(L['buildings']),'highest',max(top.values()))
def seen(x,y,z,far=70):      # does the sun reach it past the houses?
    o=np.ones(len(x),bool); s=np.arange(1.5,far,1.0)
    for t in s:
        i=(x+SUN[0]*t-X0).astype(int); j=(z+SUN[2]*t-Z0).astype(int); k=(i>=0)&(j>=0)&(i<W_)&(j<H_); o[k]&=TOP[j[k],i[k]]<(y+SUN[1]*t)[k]
    return o
T=np.array([t[:5] for t in D['trees']],float); n=len(T); KD={0:[0,1,2],1:[6,7],2:[8,9],3:[10],4:[11],5:[3,4,5],6:[12,13],7:[14,14]}
V=np.array([KD[int(t[3])][i%len(KD[int(t[3])])] for i,t in enumerate(T)]); yaw=np.array([(i*7%4)*1.5707963 if y is None else y for i,y in enumerate(D['tyaw'])]); ii=np.arange(n); k=T[:,3].astype(int); s=T[:,4]*np.where(k==0,.82,1)*np.where(k==7,.20,1); sy=s*(.92+.16*((ii*37)%11)/11)*np.where(k==7,.92,1)
y=T[:,1]-.05-np.where(k==7,.62,0); step=np.round(yaw/(math.pi/8)).astype(int)%16; HGT=np.array([17,17,17,15,15,15,11,11,8,8,17,3.5,14,14,.8]); sun=np.zeros(n)
for f in(.3,.5,.7,.9): sun+=seen(T[:,0],y+HGT[V]*np.where(k==7,1,s)*f,T[:,2])*.25
LH={'park':(0,4.3,60),'road':(2.25,9.35,260),'small':(1.12,7.2,130),'multi':(0,9.6,300)}; lm=np.array([(x+math.cos(w)*LH[q][0],h+LH[q][1],z+math.sin(w)*LH[q][0],LH[q][2]) for x,h,z,w,q in D['lamps']]); lamp=np.zeros(n)
from scipy.spatial import cKDTree
KT=cKDTree(lm[:,[0,2]])
for i,q in enumerate(KT.query_ball_point(T[:,[0,2]],26)):
    if q: a=lm[q]; r2=(a[:,0]-T[i,0])**2+(a[:,2]-T[i,2])**2; lamp[i]=min(1,(a[:,3]/(r2+30)).sum()/8)
far=np.zeros(n); res=np.zeros(n)
FAR=json.load(open(sys.argv[3]+'/../far.json')); row={}
for r,(nm,yw) in enumerate(FAR): row.setdefault(nm,[]).append((yw,r))
NM=['plane0','plane1','plane2','arch0','arch1','arch2','elm0','elm1','mul0','mul1','pop0','jun0','pine0','pine1','hedge']
for i in range(n):
    if V[i]==14: far[i]=-1; continue
    r=row[NM[V[i]]]
    if len(r)==1: far[i]=r[0][1]
    else: b=min(r,key=lambda q:abs((q[0]-step[i]+8)%16-8)); far[i]=b[1]; res[i]=yaw[i]-b[0]*math.pi/8; res[i]=math.atan2(math.sin(res[i]),math.cos(res[i]))
rnd=((ii*7919)%997)/997.
A=np.stack([V,T[:,0],y,T[:,2],yaw,s,sy,step,rnd,sun,lamp,far,res],1).astype('<f4'); A.tofile(OUT+'/trees.bin'); lh=lm.astype('<f4'); lh[:,3]=[('park','road','small','multi').index(q[4]) for q in D['lamps']]; lh.tofile(OUT+'/lamps.bin'); print('trees',A.shape,'sun',sun.mean().round(2),'lamp',lamp.mean().round(2),{NM[v]:int((V==v).sum()) for v in range(15)}); json.dump(dict(trees=n,stand=D['stand']),open(OUT+'/place.json','w'))
if len(sys.argv)>4:
    R=sys.argv[4]; xs,zs=np.meshgrid(X0+(np.arange(W_)+.5),Z0+(np.arange(H_)+.5)); h=hgt(xs,zs); s_=seen(xs.ravel(),h.ravel()+.1,zs.ravel(),80).reshape(H_,W_).astype(np.float32)
    im=Image.fromarray(s_); d=ImageDraw.Draw(im); r_=np.random.default_rng(3)
    for i in np.flatnonzero(k!=7):
        for j in range(14): f=r_.uniform(.45,1)*HGT[V[i]]*s[i]; q=r_.uniform(.5,1.6); x=T[i,0]-SUN[0]/SUN[1]*f+r_.normal(0,HGT[V[i]]*.16*s[i])-X0; z=T[i,2]-SUN[2]/SUN[1]*f+r_.normal(0,HGT[V[i]]*.16*s[i])-Z0; d.ellipse([x-q,z-q,x+q,z+q],fill=.12)
    s_=np.asarray(im); from scipy import ndimage as nd
    b=TOP>-900; big=np.repeat(np.repeat(s_,2,0),2,1); np.save(R+'/g_sun.npy',nd.gaussian_filter(big,.7).astype(np.float16)); np.save(R+'/g_sun_a.npy',(~np.repeat(np.repeat(b,2,0),2,1)).astype(np.uint8)); hh=np.where(b,np.minimum(TOP-h,14),0); sk=1-np.clip(nd.gaussian_filter(hh.astype(np.float32),6)*.09,0,.6)-.35*(1-nd.gaussian_filter(s_,5)); np.save(R+'/g_sky.npy',sk.astype(np.float16)); np.save(R+'/g_sky_a.npy',(~b).astype(np.uint8)); im=Image.new('F',(W_,H_),0); lp=np.zeros((H_,W_),np.float32); lp[np.clip((lm[:,2]-Z0).astype(int),0,H_-1),np.clip((lm[:,0]-X0).astype(int),0,W_-1)]=lm[:,3]; np.save(R+'/g_lamp.npy',(nd.gaussian_filter(lp,5)*.8+nd.gaussian_filter(lp,11)).astype(np.float16)); np.save(R+'/g_lamp_a.npy',(~b).astype(np.uint8)); np.save(R+'/r_sun.npy',np.ones((H_,W_),np.float16)); np.save(R+'/r_sky.npy',np.ones((H_//2,W_//2),np.float16)*.95)
    U=np.load(R+'/walls_uv.npz'); np.save(R+'/wall_sun.npy',np.ones((int(U['AH']),int(U['AW'])),np.float16)); np.save(R+'/wall_sky.npy',np.full((int(U['AH']),int(U['AW'])),.5,np.float16)); np.save(R+'/wall_lamp.npy',np.full((int(U['AH']),int(U['AW'])),.25,np.float16))
