# lanefix.py NET.json LANE.log : a lane that runs too near the kerb of the strip in the middle moves over, the others make room
# (LANE.log: what the game measured, HILL="x,z,x,z" godot --headless -- --hilltest, the lines LANEROOM)
import json,sys
N=json.load(open(sys.argv[1])); n=0
for l in open(sys.argv[2]):
    if not l.startswith('LANEROOM'): continue
    i,a,b=l.split()[1:4]
    if int(i)>=len(N['edges']): continue      # (the streets the game adds itself)
    e=N['edges'][int(i)]; lo=e['lo']; a=float(a)
    if len(lo)<2 or a<-20 or a>0: continue
    x=max(lo[0],a+1.28)
    if x<=lo[0]: continue
    r=lo[-1] if len(lo)>2 else max(lo[-1],x+3.1); e['lo']=[round(x+(r-x)*k/(len(lo)-1),2) for k in range(len(lo))]; n+=1; print(i,e['n'],lo,'->',e['lo'])
json.dump(N,open(sys.argv[1],'w')); print('moved',n)
