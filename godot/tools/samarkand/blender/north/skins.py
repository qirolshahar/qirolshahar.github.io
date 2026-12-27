# the light painted on the hills by the station road: where they are flat now they lie in the open sun
import numpy as np,sys
from PIL import Image
S='/tmp/claude-0/s/512271166213/scratchpad/sam3/'; O=sys.argv[1]
q=np.load(S+'mt/new.npz'); xs,zs,W,old,new=q['xs'],q['zs'],q['W'],q['old'],q['new']
def samp(g,x,z):
    u=np.clip((x-xs[0])/10,0,g.shape[1]-1.001); v=np.clip((z-zs[0])/10,0,g.shape[0]-1.001); i=u.astype(int); j=v.astype(int); u=u-i; v=v-j; return (g[j,i]*(1-u)+g[j,i+1]*u)*(1-v)+(g[j+1,i]*(1-u)+g[j+1,i+1]*u)*v
gz,gx=np.gradient(new,10); oz,ox=np.gradient(old,10); L=np.array([.6862,.6293,.3649])
def lit(gx,gz): n=np.sqrt(gx*gx+gz*gz+1); return np.clip((-gx*L[0]+L[1]-gz*L[2])/n,0,1)
ln,lo=lit(gx,gz),lit(ox,oz); flat=(np.hypot(ox,oz)<.08)&(W<.01)
for k,m,bx,bz in(('valley',2800.,.403928574,1.16964284),('far',9000.,.470111101,.708333316)):
    for a in('','_amb'):
        im=Image.open(S+f'mt/origtex/{k}{a}.webp'); print(k+a,im.size,im.mode); p=np.asarray(im).astype(np.float32); h,w=p.shape[:2]
        X=((np.arange(w)+.5)/w-bx)*m; Z=((np.arange(h)+.5)/h-bz)*m; X,Z=np.meshgrid(X,Z); ok=(X>xs[0])&(X<xs[-1])&(Z>zs[0])&(Z<zs[-1]); ww=np.where(ok,samp(W,X,Z),0)[...,None]; f=ok&(samp(flat.astype(np.float32),X,Z)>.99)
        if a=='':
            t=np.median(p[f][:,3]); s=np.clip(samp(ln,X,Z)/L[1],0,1.35); print('level sun',t); aim=np.clip(t*(s if True else 1),0,255)[...,None]; p[...,3:4]=p[...,3:4]*(1-ww)+aim*ww
            c=np.median(p[f][:,:3],0); print('level colour',c); g=p[...,:3].mean(-1,keepdims=True); p[...,:3]=p[...,:3]*(1-ww*.45)+(c*(.75+.25*g/max(c.mean(),1)))*ww*.45
        else: c=np.median(p[f],0); print('level amb',c); p=p*(1-ww)+c*ww
        Image.fromarray(np.clip(p+.5,0,255).astype(np.uint8)).save(f'{O}/{k}{a}.webp',quality=90 if a=='' else 88,method=4,exact=True)
