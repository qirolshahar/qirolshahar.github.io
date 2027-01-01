# vw.py "name x z h tx tz th;..." -> the same with heights over the real land
import sys,numpy as np
H=np.fromfile('/tmp/claude-0/s/512271166213/scratchpad/sun/ground.f32','f4').reshape(1273,1137)
def h(x,z):
    u=(x+4104)/8; v=(z+7608)/8; i=int(u); j=int(v); a=u-i; b=v-j; return float((H[j,i]*(1-a)+H[j,i+1]*a)*(1-b)+(H[j+1,i]*(1-a)+H[j+1,i+1]*a)*b)
o=[]
for w in sys.argv[1].split(';'):
    q=w.split()
    if len(q)!=7: continue
    x,z,e,tx,tz,te=map(float,q[1:]); o.append('%s %.1f %.2f %.1f %.1f %.2f %.1f'%(q[0],x,h(x,z)+e,z,tx,h(tx,tz)+te,tz))
print(';'.join(o))
