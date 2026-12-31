# the numbers of the labels go with the houses, also when a new house shifts the count (hs/nr_v1.json + hs/bld_v1.json -> hs/nr.json)
import json
from shapely.geometry import Polygon
S='/tmp/claude-0/s/512271166213/scratchpad/sam4/hs/'; O={b['id']:b for b in json.load(open(S+'bld_v1.json'))}; N=json.load(open(S+'bld.json')); I={b['id'] for b in N}; C={}
for b in N: c=Polygon(b['p'][0]).centroid; C.setdefault((round(c.x),round(c.y)),b['id'])
nr=json.load(open(S+'nr_v1.json')); mv=lost=0
for k,v in nr.items():
    v=int(v); b=O.get(v)
    if b is None: continue
    c=Polygon(b['p'][0]).centroid; w=next((C[q] for q in [(round(c.x)+i,round(c.y)+j) for i in(0,-1,1) for j in(0,-1,1)] if q in C),None)
    if w is None: lost+=v not in I
    elif w!=v: nr[k]=w; mv+=1
json.dump(nr,open(S+'nr.json','w')); print('labels moved with their houses',mv,'lost',lost)
