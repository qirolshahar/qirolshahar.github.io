import json,sys,numpy as np
S='/tmp/claude-0/s/512271166213/scratchpad/'; nj=json.load(open(S+'sam4/gameD/bin/net.json')); nx,nz=int(nj['land']['nx']),int(nj['land']['nz']); TH=np.frombuffer(open(S+'sam4/gameD/bin/net.bin','rb').read(nx*nz*4),'f4').reshape(nz,nx)
L=json.load(open(S+'sam4/out/layout2.json'))['land']; LH=np.array(L['h']); O=np.fromfile(S+'outer/m/h.bin','f4').reshape(451,321); O0=np.fromfile(S+'outer/h20b.bin','f4').reshape(451,321); SF=np.load(S+'outer/seamfix.npz')
def f(H,x0,z0,x,z):
    u=(x-x0)/20; v=(z-z0)/20; i=int(u); j=int(v)
    if not(0<=i<H.shape[1]-1 and 0<=j<H.shape[0]-1): return None
    a=u-i; b=v-j; p,q,r,t=H[j,i],H[j,i+1],H[j+1,i],H[j+1,i+1]; return round(float(p+(q-p)*a+(r-p)*b if a+b<1 else t+(r-t)*(1-a)+(q-t)*(1-b)),1)
for a in sys.argv[1:]:
    x,z=map(float,a.split(',')); i=round((x+4300)/20); j=round((z+6400)/20); print(a,'strip land',f(LH,L['x0'],L['z0'],x,z),'town net',f(TH,-2600,-1600,x,z),'outer',f(O,-4300,-6400,x,z),'before',f(O0,-4300,-6400,x,z),'fixed near',bool(SF['fix'][j-1:j+2,i-1:i+2].any()))
