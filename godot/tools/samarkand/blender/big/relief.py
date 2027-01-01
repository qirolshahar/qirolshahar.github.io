# relief.py : the town's relief and the hills' meet along z -980, and were up to 29 m apart beside the town: over 400 m one goes over into the other -> land1.dat (hills, 40 m), outer/h20b.bin (20 m)
import json,numpy as np
S='/tmp/claude-0/s/512271166213/scratchpad/'; nj=json.load(open(S+'sam4/gameD/bin/net.json')); nx,nz=int(nj['land']['nx']),int(nj['land']['nz']); TH=np.frombuffer(open(S+'sam4/gameD/bin/net.bin','rb').read(nx*nz*4),'f4').reshape(nz,nx)
def town(x,z):
    u=np.clip((x+2600)/20,0,nx-1.001); v=np.clip((z+1600)/20,0,nz-1.001); i=u.astype(int); j=v.astype(int); a=u-i; b=v-j; p,q,r,s=TH[j,i],TH[j,i+1],TH[j+1,i],TH[j+1,i+1]; return np.where(a+b<1,p+(q-p)*a+(r-p)*b,s+(r-s)*(1-a)+(q-s)*(1-b))
def go(h,x0,z0,st,name):
    m,n=h.shape; x,z=np.meshgrid(x0+np.arange(n)*st,z0+np.arange(m)*st); t=np.clip((-980-z)/400,0,1); t=t*t*(3-2*t); out=np.where(z<-980,town(x,z)*(1-t)+h*t,np.where(z==-980,town(x,z),h)); print(name,'moved most',round(float(np.abs(out-h).max()),1),'steepest row to row at the seam before',round(float(np.abs(np.diff(h,axis=0))[(z[1:]<=-960)&(z[1:]>-1400)].max()/st),2),'after',round(float(np.abs(np.diff(out,axis=0))[(z[1:]<=-960)&(z[1:]>-1400)].max()/st),2)); return out.astype('f4')
go(np.fromfile(S+'big/land0.dat','f4').reshape(202,267),-4320.,-9020.,40.,'hills').tofile(S+'big/land1.dat')
go(np.fromfile(S+'outer/h20.bin','f4').reshape(451,321),-4300.,-6400.,20.,'quarters').tofile(S+'outer/h20b.bin')
