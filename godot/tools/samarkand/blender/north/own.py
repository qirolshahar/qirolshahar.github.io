# shapes that carry a picture of light of their own: every band of faces has its strip in it
import math,numpy as np
class Own:
    D=5.0; PAD=2
    def __init__(s,name,TW=2048,D=None): s.name=name; s.TW=TW; s.D=D or Own.D; s.V=[];s.N=[];s.U=[];s.L=[];s.Y=[];s.T=[];s.F=[];s.C=[];s.S=[];s.n=0; s.extra={}
    def add(s,v,uv,layer,tint,want,solid=True,flat=False):
        """a band of quads: v (2,n,3); uv (2,n,2) in metres; want: a direction it should look towards"""
        v=np.asarray(v,float); uv=np.asarray(uv,float); n=v.shape[1]; w=np.linalg.norm(np.diff(v,axis=1),axis=2).mean(0).sum(); h=np.linalg.norm(v[1]-v[0],axis=1).max(); f=[]
        d=v.reshape(2,n,3)[:,1]-v[:,0]; d=d[0] if np.linalg.norm(d[0])>1e-6 else d[1]; e=v[1,0]-v[0,0] if np.linalg.norm(v[1,0]-v[0,0])>1e-6 else v[1,-1]-v[0,-1]; nn=np.cross(d,e)
        if np.linalg.norm(nn)<1e-9: return
        fl=(nn@np.asarray(want,float))<0; t=np.gradient(v,axis=1); x=v[1]-v[0]; x=np.where(np.linalg.norm(x,axis=1)[:,None]<1e-6,e[None],x); c=np.cross(np.where(np.linalg.norm(t,axis=2)[...,None]<1e-6,t[::-1],t),x[None]); c/=np.linalg.norm(c,axis=2,keepdims=True)+1e-12; c=-c if fl else c
        for i in range(n-1): p,r,u,q=s.n+i,s.n+i+1,s.n+n+i+1,s.n+n+i; f+=[(p,u,r),(p,q,u)] if fl else [(p,r,u),(p,u,q)]
        s.V.append(v.reshape(-1,3)); s.N.append(c.reshape(-1,3)); s.U.append(uv.reshape(-1,2)); s.Y.append(np.full(2*n,layer)); s.T.append(np.tile(np.asarray(tint,float),(2*n,1))); s.F.append(np.array(f)); s.S.append(np.full(len(f),solid))
        k=np.linalg.norm(np.diff(v,axis=1),axis=2).mean(0); k=np.r_[0,np.cumsum(k)]/max(k.sum(),1e-9); s.C.append((max(3,math.ceil(w*s.D)),max(3,math.ceil(h*s.D)))); s.L.append(np.stack([np.stack([k,np.zeros(n)],1),np.stack([k,np.ones(n)],1)]).reshape(-1,2)); s.n+=2*n
    def quad(s,a,b,c,d,layer,tint,want,uv=None,step=0,**kw):
        """a b along the bottom, d c along the top"""
        a,b,c,d=[np.asarray(q,float) for q in(a,b,c,d)]; w,h=np.linalg.norm(b-a),np.linalg.norm(d-a); n=max(1,int(round(w/step))) if step else 1; t=np.linspace(0,1,n+1)[:,None]
        s.add(np.stack([a+(b-a)*t,d+(c-d)*t]),np.stack([np.concatenate([t*w,t*0],1),np.concatenate([t*w,t*0+h],1)]) if uv is None else np.stack([np.concatenate([uv[0]+(uv[2]-uv[0])*t,t*0+uv[1]],1),np.concatenate([uv[0]+(uv[2]-uv[0])*t,t*0+uv[3]],1)]),layer,tint,want,**kw)
    def box(s,o,ax,az,w,d,y0,y1,layer,tint,top=True,bottom=False,**kw):
        """a box: its middle o (x,z), along ax and az (unit vectors on the ground)"""
        o=np.asarray(o,float); ax=np.asarray(ax,float); az=np.asarray(az,float); P=lambda i,j,y:(lambda q:(q[0],y,q[1]))(o+ax*w/2*i+az*d/2*j); D3=lambda q,g=1:(q[0]*g,0,q[1]*g)
        s.quad(P(-1,1,y0),P(1,1,y0),P(1,1,y1),P(-1,1,y1),layer,tint,D3(az),**kw); s.quad(P(1,-1,y0),P(-1,-1,y0),P(-1,-1,y1),P(1,-1,y1),layer,tint,D3(az,-1),**kw); s.quad(P(1,1,y0),P(1,-1,y0),P(1,-1,y1),P(1,1,y1),layer,tint,D3(ax),**kw); s.quad(P(-1,-1,y0),P(-1,1,y0),P(-1,1,y1),P(-1,-1,y1),layer,tint,D3(ax,-1),**kw)
        if top: s.quad(P(-1,1,y1),P(1,1,y1),P(1,-1,y1),P(-1,-1,y1),layer,tint,(0,1,0),**kw)
        if bottom: s.quad(P(-1,1,y0),P(1,1,y0),P(1,-1,y0),P(-1,-1,y0),layer,tint,(0,-1,0),**kw)
    def raw(s,v,n,uv,f,layer,tint,solid=False):
        """a loose shape (letters): the whole of it shares one dot of the picture of light"""
        s.V.append(v); s.N.append(n); s.U.append(uv); s.Y.append(np.full(len(v),layer)); s.T.append(np.tile(np.asarray(tint,float),(len(v),1))); s.F.append(np.asarray(f)+s.n); s.S.append(np.full(len(f),solid)); s.C.append(None); s.L.append(None); s.n+=len(v)
    def done(s):
        P=s.PAD; od=sorted([i for i,c in enumerate(s.C) if c],key=lambda i:(-s.C[i][1],-s.C[i][0])); x=y=rh=0; pos={}; mw=max(c[0] for c in s.C if c); assert mw+2*P<=s.TW,(s.name,mw)
        for i in od:
            w,h=s.C[i][0]+2*P,s.C[i][1]+2*P
            if x+w>s.TW: x=0; y+=rh; rh=0
            pos[i]=(x+P,y+P); x+=w; rh=max(rh,h)
        TH=int(math.ceil((y+rh)/64)*64); L=[]; last=None
        for i,c in enumerate(s.C):
            if c: u=s.L[i]; X,Y=pos[i]; L.append(np.stack([(X+.5+u[:,0]*(c[0]-1))/s.TW,(Y+.5+u[:,1]*(c[1]-1))/TH],1)); last=L[-1].mean(0)
            else: L.append(np.tile(last,(len(s.V[i]),1)))
        r=dict(name=s.name,v=np.concatenate(s.V),n=np.concatenate(s.N),uv=np.concatenate(s.U),l2=np.concatenate(L),layer=np.concatenate(s.Y),tint=np.concatenate(s.T),f=np.concatenate(s.F),solid=np.concatenate(s.S),size=(s.TW,TH),strips=[(*pos[i],*s.C[i]) for i in pos],**s.extra)
        print(s.name,'corners',len(r['v']),'triangles',len(r['f']),'strips',len(od),'picture',s.TW,TH); return r
