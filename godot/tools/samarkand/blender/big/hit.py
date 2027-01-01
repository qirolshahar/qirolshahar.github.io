# hit.py "x,z" … : the triangles of the quarters' ground under a point; with no points: how much of the land to cover has none
import numpy as np,math,sys
S='/tmp/claude-0/s/512271166213/scratchpad/outer/m/'
def sq(a,b):
    f=S+f'ground_{a}_{b}'; v=np.frombuffer(open(f+'.v','rb').read(),'f4').reshape(-1,3); r=open(f+'.i','rb').read(); i=np.frombuffer(r,'u4').reshape(-1,3); i=i if i.max()<len(v) else np.frombuffer(r,'u2').reshape(-1,3); return v[i],np.array([(a+.5)*400,(b+.5)*400]) if abs(v[:,0]).max()<=230 else np.zeros(2)
for s in sys.argv[1:]:
    x,z=map(float,s.split(',')); t,o=sq(math.floor(x/400),math.floor(z/400)); A,B,C=t[:,0],t[:,1],t[:,2]; q=np.array((x,z))-o; c=lambda P,Q:(Q[:,0]-P[:,0])*(q[1]-P[:,2])-(Q[:,2]-P[:,2])*(q[0]-P[:,0]); w=np.stack([c(A,B),c(B,C),c(C,A)],1); h=(w>=-1e-4).all(1)|(w<=1e-4).all(1); print(s,'hits',int(h.sum()),t[h][:,:,1].round(1).tolist()[:3])
