# pictures of a run: cmp.py NET.dat RUN.bin OUT.png frame,frame,.. [views]
import numpy as np, sys, struct, draw
def net(p):
    b=open(p,'rb').read(); _,_,nf,ni=struct.unpack('<4sIII',b[:16]); f=np.frombuffer(b,np.float32,nf,16); k=np.frombuffer(b,np.int32,ni,16+4*nf); n=k[:16]; t=k[16:16+4*n[3]].reshape(-1,4); bm=k[16+4*n[3]:16+4*n[3]+3*n[4]].reshape(-1,3); return f,n,t[:,:3],t[:,3],bm
def runs(p):
    b=open(p,'rb').read(); nn,nt=struct.unpack('<ii',b[:8]); s=12*nn+nt+128; out=[]; o=8
    while o+s<=len(b): out.append((np.frombuffer(b,np.float32,3*nn,o).reshape(-1,3),np.frombuffer(b,np.uint8,nt,o+12*nn).astype(bool),np.frombuffer(b,np.float32,32,o+12*nn+nt)[:28].reshape(4,7))); o+=s
    return out
def tyre(w,hw=0.11,n=18):
    c,a,r=w[:3],w[3:6],w[6]; u=np.cross(a,[0,1,0]); u=u/max(np.linalg.norm(u),1e-6) if np.linalg.norm(u)>1e-3 else np.array([1.,0,0]); v=np.cross(u,a); t=np.linspace(0,2*np.pi,n,endpoint=False); ring=c+r*(np.cos(t)[:,None]*u+np.sin(t)[:,None]*v); V=np.vstack([ring-a*hw,ring+a*hw,[c-a*hw],[c+a*hw]]); F=[]
    for i in range(n): j=(i+1)%n; F+=[(i,j,n+i),(j,n+j,n+i),(2*n,j,i),(2*n+1,n+i,n+j)]
    return V,np.array(F)
if __name__=='__main__':
    f,n,F,g,bm=net(sys.argv[1]); R=runs(sys.argv[2]); fr=[int(x) for x in sys.argv[4].split(',')]; vs={'f':(38,16),'s':(90,8),'r':(-140,18),'t':(90,80),'n':(0,8),'l':(-90,8),'u':(60,40),'v':(-60,40)}; ims=[]
    for q in fr:
        P,on,w=R[min(q,len(R)-1)]; V=P.copy(); FF=F.copy(); gg=g.copy(); al=on.copy()
        for k in range(4): tv,tf=tyre(w[k]); FF=np.vstack([FF,tf+len(V)]); V=np.vstack([V,tv]); gg=np.concatenate([gg,np.full(len(tf),12)]); al=np.concatenate([al,np.ones(len(tf),bool)])
        c=np.median(P,0)
        for v in (sys.argv[5] if len(sys.argv)>5 else 'fs'): ims.append(draw.view(V,FF,gg,*vs[v],(760,440),scale=150,center=c,alive=al,edge=False))
    draw.sheet(ims,len(sys.argv[5]) if len(sys.argv)>5 else 2).save(sys.argv[3])
