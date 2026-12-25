# where the light of every wall lies in the one picture of all walls
import sys,pickle,numpy as np
D=pickle.load(open(sys.argv[1],'rb')); OUT=sys.argv[2]
def walls_mesh(tex=.5):
    w=D['walls']; l=np.hypot(w[:,2]-w[:,0],w[:,3]-w[:,1]); h=w[:,5]-w[:,4]; nw=np.ceil(l/tex).astype(int)+1; nh=np.ceil(h/tex).astype(int)+1; AW=4096; od=np.lexsort((-nw,-nh)); x=y=rh=0; P=np.zeros((len(w),4),np.int32)
    for i in od:
        if x+nw[i]>AW: x=0; y+=rh; rh=0
        P[i]=(x,y,nw[i],nh[i]); x+=nw[i]; rh=max(rh,nh[i])
    AH=y+rh; AH=(AH+3)//4*4; return w,P,AW,AH
w,P,AW,AH=walls_mesh(); np.savez(OUT+'/walls_uv.npz',P=P,AW=AW,AH=AH); print('walls',len(w),AW,AH)
