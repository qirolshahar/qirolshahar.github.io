# trees whose crowns would hide an advertising screen are left out (as the city's gardeners do): in the strip in front of it
# usage: adclear.py full.pkl ads.json
import sys,json,math,pickle
F=sys.argv[1]; D=pickle.load(open(F,'rb')); A=json.load(open(sys.argv[2])); R={0:6.5,1:7,2:5,3:3,4:1.5,5:6,6:4}; out={}
for n,(sx,sy,sz,w) in enumerate(A):
    c,s=math.cos(w),math.sin(w)
    for i,t in enumerate(D['trees']):
        if t[3]==7: continue
        dx,dz=t[0]-sx,t[2]-sz; f=dx*c+dz*s; l=abs(dx*s-dz*c); r=R.get(int(t[3]),5)*t[4]
        if -r*.6<f<24 and l<4+r*.75*(1-max(f,0)/60): out.setdefault(n+1,[]).append(i)
k={i for v in out.values() for i in v}; print({n:len(v) for n,v in out.items()},'of',len(D['trees']))
D['trees']=[t for i,t in enumerate(D['trees']) if i not in k]; D['tyaw']=[t for i,t in enumerate(D['tyaw']) if i not in k]; pickle.dump(D,open(F,'wb'))
