# how far the car goes into a flat wall, against the finite-element runs of the 350Z:  cal.py [rig options]
import sys,subprocess,numpy as np,cmp,os
from concurrent.futures import ThreadPoolExecutor
NET='work/06.dat'; FE={64:(0.86,0.88,0.92),100:(1.19,1.32,1.40),270:(1.46,2.57,3.16)}
f,n,F,g,bm=cmp.net(NET); X=f[64:64+4*n[1]].reshape(-1,4)[:,:3]; L=f[1]
bands=[(0.55,0.70),(-0.75,-0.60),(-1.9,-1.7)]; K=[(X[:,0]>a)&(X[:,0]<b)&(X[:,1]>0.2)&(X[:,1]<0.5)&(abs(X[:,2])>0.5) for a,b in bands]
def one(job):
    v,opt=job; o='work/cal_%d_%d.bin'%(v,abs(hash(tuple(opt)))%10**8); t=0.28 if v<200 else 0.16
    r=subprocess.run(['../../native/src/rig',NET,'wall',str(v),str(t),o,'fps=200','grab=1']+opt,capture_output=True,text=True).stdout; R=cmp.runs(o); P0=R[0][0]; d=[max(float(np.mean(p[k,0]-P0[k,0])) for p,_,_ in R)-0.4 for k in K]; os.remove(o); return v,[round(x,2) for x in d],[l for l in r.splitlines() if l.startswith('frames')][0].split('peak')[1][:40]
if __name__=='__main__':
    sets=[a.split(',') if a!='-' else [] for a in (sys.argv[1:] or ['-'])]; jobs=[(v,s) for s in sets for v in FE]
    with ThreadPoolExecutor(4) as ex: res=list(ex.map(one,jobs))
    print('FE   ',FE); i=0
    for s in sets: print(','.join(s) or 'as is'); [print('   ',r) for r in res[i:i+3]]; i+=3
