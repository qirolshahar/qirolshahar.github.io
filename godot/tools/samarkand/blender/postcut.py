# postcut.py BIN TURN.log : posts and signs that stand on the asphalt where the traffic turns (bumptest.gd, TURNS=1) are set back from the street by 1.6 m, or taken away if there is no room (they were in the way of cars)
import json,sys,re,os,numpy as np
B=sys.argv[1]; d=json.load(open(B+'/props.json')); raw=bytearray(open(B+'/props.bin','rb').read())
P=[(float(a),float(c)) for l in open(sys.argv[2]) if 'StaticBody3D' in l for a,c in [re.search(r'at \((\S+), \S+, (\S+)\)',l).groups()]]; P=sorted(set(P)); out=[]
for k,v in d['_place'].items():
    o,n=v['d']; a=np.frombuffer(bytes(raw[o:o+n]),'<f4').reshape(-1,5).copy(); keep=np.ones(len(a),bool)
    for x,z in P:
        q=np.hypot(a[:,0]-x,a[:,2]-z)<(1.3 if k!='st' else 2.6)
        for i in np.where(q)[0]: out.append((k,[round(float(t),1) for t in a[i]],(x,z)))
        keep&=~q
    if not keep.all() and '--cut' in sys.argv: a=np.r_[a[keep],np.repeat([[0,-900,0,0,1.]],int((~keep).sum()),0)].astype('<f4'); raw[o:o+n]=a.tobytes()
for q in out: print(*q)
if '--cut' in sys.argv: open(B+'/props.bin','wb').write(raw)
