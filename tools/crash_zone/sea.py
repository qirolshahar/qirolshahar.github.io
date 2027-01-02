#!/usr/bin/env python3
"""The water of the wave (lab/live_wave.gdshader): one tile of wind waves from an ocean spectrum (Tessendorf) with its
slopes, and the lace that foam makes on water. sea.py OUT_DIR -> sea_slope.png (rg slope, b height, a where it breaks),
sea_foam.png (r lace, g fine bubbles, b thick foam)."""
import sys, numpy as np
from PIL import Image
out=sys.argv[1]; N=512; rng=np.random.default_rng(11)
def norm(a): a=a-a.min(); return a/a.max()
def waves(size,wind,seed,swell=2.0,chop=1.1):
    r=np.random.default_rng(seed); k=np.fft.fftfreq(N,size/N)*2*np.pi; kx,kz=np.meshgrid(k,k); kk=np.hypot(kx,kz); kk[0,0]=1
    L=wind*wind/9.81; d=(kx*0.94+kz*0.34)/kk
    P=np.exp(-1/(kk*L)**2)/kk**4*(0.25+0.75*np.abs(d)**swell)*np.exp(-(kk*size/N*0.55)**2); P[0,0]=0
    h=np.sqrt(P/2)*(r.normal(size=(N,N))+1j*r.normal(size=(N,N)))
    H=np.fft.ifft2(h).real*N*N; s=1/H.std(); H*=s
    sx=np.fft.ifft2(h*1j*kx).real*N*N*s; sz=np.fft.ifft2(h*1j*kz).real*N*N*s
    jx=np.fft.ifft2(h*kx*kx/kk).real*N*N*s; jz=np.fft.ifft2(h*kz*kz/kk).real*N*N*s; fold=jx+jz      # where the crests pinch together
    return H,sx,sz,fold
H,sx,sz,fold=waves(16.0,5.2,3); h2,x2,z2,f2=waves(16.0,2.2,8)
H=H+0.30*h2; sx=sx/sx.std()+0.55*x2/x2.std(); sz=sz/sz.std()+0.55*z2/z2.std(); fold=norm(np.clip(fold/fold.std()+0.5*f2/f2.std(),-2,3.5))
img=np.dstack([np.clip(0.5+sx*0.155,0,1),np.clip(0.5+sz*0.155,0,1),np.clip(0.5+H/H.std()*0.16,0,1)])
Image.fromarray((img*255+0.5).astype(np.uint8)).save(out+'/sea_slope.png')
def blur(a,s):
    f=np.fft.fftfreq(N); fx,fy=np.meshgrid(f,f); return np.fft.ifft2(np.fft.fft2(a)*np.exp(-2*(np.pi*s)**2*(fx*fx+fy*fy))).real
def noise(s,seed): a=blur(np.random.default_rng(seed).normal(size=(N,N)),s); return a/a.std()
def cells(n,seed,wx,wy):      # distance to the nearest and the next nearest cell centre, pulled about so that the net is not a honeycomb
    r=np.random.default_rng(seed); c=r.random((n,2))*N; y,x=np.mgrid[0:N,0:N].astype(float); x=x+wx; y=y+wy; a=np.full((N,N),1e9); b=a.copy()
    for cx,cy in c:
        dx=np.abs(x-cx)%N; dy=np.abs(y-cy)%N; dx=np.minimum(dx,N-dx); dy=np.minimum(dy,N-dy); d=np.hypot(dx,dy); b=np.where(d<a,a,np.minimum(b,d)); a=np.minimum(a,d)
    return a,b
wx=noise(26,1)*15+noise(8,2)*5; wy=noise(26,3)*15+noise(8,4)*5
lace=np.zeros((N,N))
for n,w,g,sd in ((46,9.0,1.0,5),(190,4.2,0.75,6),(700,2.1,0.5,7)):
    a,b=cells(n,sd,wx,wy); e=np.exp(-((b-a)/w)**1.3); lace=np.maximum(lace,e*g*(0.72+0.28*norm(noise(20,sd+20))))
a,b=cells(2600,9,wx*0.5,wy*0.5); fine=np.exp(-((b-a)/1.2)**1.2)
lace=np.clip(lace+0.20*fine-0.05,0,1)
thick=norm(np.clip(0.55*noise(22,31)+0.45*noise(9,32)+0.32*noise(3.5,33)+0.22*noise(1.4,34),-2.3,2.3))
Image.fromarray((np.dstack([lace,np.clip(fine*0.6+0.4*norm(noise(1.0,40)),0,1),thick])*255+0.5).astype(np.uint8)).save(out+'/sea_foam.png')
