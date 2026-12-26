# sky.py HDR SKY2K.npy OUT : the upper half of the photographed sky, turned so that its sun stands where the zone's sun does, with far mountains and a town's skyline drawn into the haze -> OUT/sky.webp (colour/2)^(1/2.2)
import bpy,sys,numpy as np,time
from PIL import Image
from scipy import ndimage as nd
HDR,S2,OUT=sys.argv[-3:]; W,H=6144,1536; TO=np.array([-.489,.682,.543]); TO/=np.linalg.norm(TO); t0=time.time()
im=bpy.data.images.load(HDR); im.colorspace_settings.name='Non-Color' if 0 else im.colorspace_settings.name; w,h=im.size; a=np.empty(w*h*4,np.float32); im.pixels.foreach_get(a); a=a.reshape(h,w,4)[h//2:][::-1][...,:3]      # row 0: the zenith
print(w,h,'read',round(time.time()-t0)); a=np.minimum(a,40)
s2=np.load(S2); sc=s2[:s2.shape[0]//2].mean((0,1))/np.maximum(np.minimum(a,1e9).mean((0,1)),1e-9); print('scale against the small one',sc)
def rs(q,W,H): return np.stack([np.asarray(Image.fromarray(q[...,k]).resize((W,H),Image.LANCZOS)) for k in range(3)],-1)
a=np.maximum(rs(a,W,H),0); u0=.60009765625; ug=np.arctan2(TO[0],-TO[2])/(2*np.pi)+.5; a=np.roll(a,int(round((ug-u0)*W)),1)
# weighed as in the light's own reckoning (bake.py)
S=np.load(S2); hh,ww=S.shape[:2]; lum=S@[.3,.59,.11]; S=np.where((lum>6)[...,None],np.minimum(S,6*S/np.maximum(lum,1e-6)[...,None]),S); th=(.5-(np.arange(hh)+.5)/hh)*np.pi; wt=np.maximum(np.sin(th),0)*np.cos(th)*(np.pi/hh)*(2*np.pi/ww); E=(S*wt[:,None,None]).sum((0,1)); KC=np.array([.27,.30,.34]); a=a*(KC*np.pi/E)*1.30
l=a@np.array([.3,.59,.11]); a=l[...,None]+(a-l[...,None])*1.12; a=np.maximum(a,0)
# ---------------------------------------------------------------- far country, painted from the back to the front
az=(np.arange(W)+.5)/W*2*np.pi-np.pi; dx,dz=np.sin(az),-np.cos(az); rng=np.random.default_rng(5); T=[np.fft.fft2(rng.normal(size=(1024,1024))) for _ in range(2)]; f=np.hypot(np.fft.fftfreq(1024)[:,None],np.fft.fftfreq(1024)[None])*1024; f[0,0]=1
def noise(k,b): q=np.real(np.fft.ifft2(T[k]*(f>1.5)/f**b)); return q/q.std()
n1,n2=noise(0,2.25),noise(1,2.0); smp=lambda q,x,z: nd.map_coordinates(q,[np.mod(z,1024),np.mod(x,1024)],order=1,mode='wrap')
def ht(x,z):      # metres; the range stands higher to the far end of the road and on the right
    r=np.hypot(x,z); A=np.arctan2(z,x); base=.55+.45*np.cos(A-.35)**2; u,v=x+260*smp(n2,x/60+90,z/60),z+260*smp(n2,x/60,z/60+90); n=np.clip(1-.80*np.abs(smp(n1,u/34,v/34)),0,1)**1.35; q=1-.8*np.abs(smp(n2,u/13+400,v/13)); m=n*1.02+.20*q*n+.05*smp(n1,x/7,z/7)*n+.10; k=np.clip((r-6500)/9000,0,1); near=np.clip((r-1500)/1500,0,1)*np.clip((7500-r)/3000,0,1); return k*k*(3-2*k)*base*np.maximum(m,0)*1050+near*(24+22*smp(n1,x/14+300,z/14))
hor=a[int(H*.965):int(H*.985)].mean((0,1))*np.array([.98,1,1.04]); hz=nd.gaussian_filter1d(a[int(H*.95):int(H*.985)].mean(0),W*.03,axis=0,mode='wrap')*np.array([.84,.98,1.14]); rows=(1-(np.arange(H)+.5)/H)*90
R=np.concatenate([np.geomspace(1500,30000,900)])[::-1]; out=a.copy(); el=np.radians(rows); y=np.arange(H)[:,None]
cur=np.full(W,H)      # everything above this row is still sky
top=np.full(W,-1.0)
prof=[]
for r in R:
    x,z=dx*r,dz*r; h_=ht(x,z); e=90.0; nx=(ht(x+e,z)-h_)/e; nz=(ht(x,z+e)-h_)/e; nn=np.stack([-nx,np.ones(W),-nz],1); nn/=np.linalg.norm(nn,axis=1)[:,None]; sl=1-nn[:,1]; alb=np.array([.34,.28,.19])*(1-np.clip(sl*3.2,0,1))[:,None]+np.array([.27,.24,.22])*np.clip(sl*3.2,0,1)[:,None]; snow=np.clip((h_-1150)/250,0,1)*np.clip(1.4-sl*2.6,0,1); alb=alb*(1-snow[:,None])+.8*snow[:,None]
    c=alb*(np.array([.74,.68,.57])/.682*np.maximum(nn@TO,0)[:,None]+KC*(.6+.4*nn[:,1])[:,None]); f_=np.exp(-r/np.array([13500.,11500.,9500.])); c=c*f_+hz*.92*(1-f_)
    row=np.clip(((1-np.degrees(np.arctan2(h_-2,r))/90)*H),0,H); prof.append((row,c))
# front to back would be cheaper; back to front keeps it plain
band=int(H*.90)
for row,c in prof: m=np.clip(y[band:]+1-row[None],0,1)[...,None]; out[band:]=out[band:]*(1-m)+c[None]*m
# a town at the far end of the road: towers in the haze
g=np.random.default_rng(12)
for sd,ctr in((0,90.),(1,-90.)):
    for _ in range(70 if sd==0 else 34):
        A=np.radians(ctr+g.normal(0,7 if sd==0 else 10)); r=g.uniform(3200,5200); w_=g.uniform(16,38); hh_=g.uniform(24,70)*(1.9 if g.random()<.14 else 1); i0=(A+np.pi)/(2*np.pi)*W; di=w_/r/(2*np.pi)*W/2; r1=(1-np.degrees(np.arctan2(hh_+18,r))/90)*H; c=np.array([.72,.68,.62])*g.uniform(.6,1)*(np.array([.74,.68,.57])*.75+KC*.6); f_=np.exp(-r/np.array([9000.,7800.,6800.])); 
        cols=np.arange(int(i0-di)-1,int(i0+di)+2); cov=np.clip(np.minimum(cols+1-(i0-di),(i0+di)-cols),0,1); win=np.ones(H); m=(np.clip(y+1-r1,0,1)*cov[None])[...,None]; cc=(c*f_)[None,None]*win[:,None,None]*np.where(cols<i0,1.0,.72)[None,:,None]+hz[cols%W][None]*.92*(1-f_); out[:,cols%W]=out[:,cols%W]*(1-m)+cc*m
ln=nd.gaussian_filter(rng.normal(size=(H,W)),.6)*.004; o=np.clip((out/2),0,1)**(1/2.2)+ln[...,None]; Image.fromarray((np.clip(o,0,1)*255+.5).astype(np.uint8)).save(OUT+'/sky.webp',quality=95,method=4); np.save(OUT+'/hz.npy',hz)
p=np.clip(out*1.0,0,8); p=p*(p*.22+.03)/(p*(p*.22+.3)+.06)*1.25 if 0 else 1-np.exp(-p*1.25); q=Image.fromarray((np.clip(p,0,1)**(1/2.2)*255).astype(np.uint8)); s=Image.new('RGB',(1800,1000)); s.paste(q.resize((1800,450)),(0,0)); c0=int(.75*W); s.paste(q.crop((c0-650,H-390,c0+650,H)).resize((1800,540)),(0,460)); s.save(OUT+'/_sky.jpg',quality=90); print('done',round(time.time()-t0),'horizon',hor)
