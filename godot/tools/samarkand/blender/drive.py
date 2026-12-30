# a driver's eyes: views from the lane of the longest pieces of streets. usage: drive.py NET.json LAYOUT.json,... "street name|n" ... -> VIEWS string
import json,sys,math,numpy as np
n=json.load(open(sys.argv[1])); Ls=[json.load(open(p)) for p in sys.argv[2].split(',')]
def h(x,z):
    for L in Ls:
        X0,Z0,X1,Z1=L['area']; G=L['land']; H=G['h']; u=(x-G['x0'])/G['step']; v=(z-G['z0'])/G['step']; i,j=int(u),int(v)
        if X0<x<X1 and Z0<z<Z1 and 0<=j<len(H)-1 and 0<=i<len(H[0])-1:
            a,b=u-i,v-j; return H[j][i]*(1-a)*(1-b)+H[j][i+1]*a*(1-b)+H[j+1][i]*(1-a)*b+H[j+1][i+1]*a*b
    return 0
W={}
for e in n['edges']:
    p=[(e['p'][i],e['p'][i+1]) for i in range(0,len(e['p']),2)]; l=sum(math.dist(a,b) for a,b in zip(p,p[1:])); W.setdefault(e.get('n') or 'k%d'%e['k'],[]).append((l,p,e['w']))
out=[]
for i,q in enumerate(sys.argv[3:]):
    nm,k=(q.split('|')+['0'])[:2]; o=sorted(W.get(nm,[]),key=lambda t:-t[0])
    if not o: print('no',nm,file=sys.stderr); continue
    l,p,w=o[min(int(k),len(o)-1)]; t=l*.35; s=0
    for a,b in zip(p,p[1:]):
        d=math.dist(a,b)
        if s+d>=t: break
        s+=d
    f=(t-s)/max(d,1e-6); dx,dz=(b[0]-a[0])/d,(b[1]-a[1])/d; x=a[0]+dx*f*d-dz*min(w/4,2.2); z=a[1]+dz*f*d+dx*min(w/4,2.2); y=h(x,z)
    out.append(f"D{i:02d} {x:.1f} {y+2.6:.1f} {z:.1f} {x+dx*30:.1f} {h(x+dx*30,z+dz*30)+1.9:.1f} {z+dz*30:.1f}")
print(';'.join(['haykal -94 281 -94 -30 281']+out))
