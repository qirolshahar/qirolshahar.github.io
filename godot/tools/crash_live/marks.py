# Landmarks of a car: where its glass, pillars, axles, bonnet and bumpers are.
import numpy as np
# windows painted on one skin with the body: read off a side view
KNOWN={'volvo_ex30_2024':dict(door1=0.88,cowl=(0.98,0.90),head=(0.22,1.22),deck=(-1.88,0.94),rhead=(-0.76,1.22),belt=0.89),
       'audi_q7_2015':dict(cowl=(0.86,1.31),head=(0.28,1.64),belt=1.28)}
def marks(c):
    P,N,W=c.pts,c.nrm,c.what; m={}
    hw=0.5*np.ptp(c.S.vertices[:,2]); m['hw']=hw
    fr=[h for k,h in c.hub.items() if k[2]=='0']; rr=[h for k,h in c.hub.items() if k[2]=='1']
    m['xf']=np.mean([h['c'][0] for h in fr]); m['xr']=np.mean([h['c'][0] for h in rr]); m['yw']=np.mean([h['c'][1] for h in fr+rr]); m['rw']=max(np.mean([h['r'] for h in fr]),np.mean([h['r'] for h in rr]))
    m['zf']=np.mean([abs(h['c'][2]) for h in fr]); m['zr']=np.mean([abs(h['c'][2]) for h in rr]); m['tw']=np.mean([h['hw'] for h in fr]); m['twr']=np.mean([h['hw'] for h in rr])
    V=c.S.vertices; m['nose'],m['tail']=V[:,0].max(),V[:,0].min(); m['top']=V[:,1].max(); m['floor']=c.floor
    m['door0'],m['door1']=c.door_lo[0],c.door_hi[0]                 # rear and front edge of the front door
    # top line along the middle
    mid=np.abs(c.pts[:,2])<0.25*hw; X=np.arange(m['tail']+0.05,m['nose'],0.05); top=[]
    nz=c.solid.shape[2]//2; sl=c.solid[:,:,nz-6:nz+6].any(2); ys=c.vlo[1]+(np.arange(sl.shape[1])+0.5)*0.02
    for x in X:
        k=int((x-c.vlo[0])/0.02); col=np.nonzero(sl[k])[0]; top.append(ys[col[-1]] if len(col) else np.nan)
    top=np.array(top); m['line']=(X,top)
    dg=P[(W==11)|(W==12)]
    if len(dg)>100: m['belt']=np.percentile(dg[:,1],3)
    side=m.get('belt',KNOWN.get(c.glb,{}).get('belt',0.52*m['top'])); W[(W==10)&(P[:,1]<side-0.10)]=0          # covers of lamps: glass, but not windows
    gl=(W==10); f=P[gl]; n=N[gl]*np.sign(N[gl][:,1:2]+1e-9)         # body glass, normals turned up
    front=(np.abs(n[:,2])<0.75)&(f[:,1]>0.52*m['top'])&(np.abs(f[:,2])<0.55*hw)
    ws=f[front&(f[:,0]>m['door0']+0.25*(m['door1']-m['door0']))&(np.abs(n[:,1])>0.12)&(f[:,0]>0.0 if m['door1']<1.3 else f[:,0]>m['door0'])]
    if len(ws)>200:
        lo,hi=np.percentile(ws[:,1],2),np.percentile(ws[:,1],98); m['cowl']=(np.percentile(ws[:,0],98),lo); m['head']=(np.percentile(ws[:,0],2),hi)
    bk=f[front&(f[:,1]>side-0.02)&(f[:,0]<m['door0']-0.1)&(f[:,0]<m['xr']+1.4)]
    if len(bk)>200: m['deck']=(np.percentile(bk[:,0],2),np.percentile(bk[:,1],2)); m['rhead']=(np.percentile(bk[:,0],98),np.percentile(bk[:,1],98))
    m.update(KNOWN.get(c.glb,{}))
    return m
if __name__=='__main__':
    import sys,carmesh,skin,trimesh,pickle,os
    from multiprocessing import Pool
    again='-again' in sys.argv                                 # only the landmarks, from the surfaces of an earlier run
    def one(i):
        if again:
            c=pickle.load(open('work/car_%02d.pkl'%i,'rb')); m=marks(c); c.m=m; pickle.dump(c,open('work/car_%02d.pkl'%i,'wb')); return i,m
        c=carmesh.load(i); skin.solid_of(c); skin.skin_of(c,0.088*max(1.0,((c.L*c.R*2.0)/12.5)**0.5)); m=marks(c); c.m=m
        pickle.dump(c,open('work/car_%02d.pkl'%i,'wb')); return i,m
    ids=[int(x) for x in sys.argv[1:] if x[0]!='-'] or list(range(len(carmesh.CARS)))
    with Pool(3) as p:
        for i,m in p.imap(one,ids): print(i,carmesh.CARS[i][1],{k:(np.round(v,2).tolist() if k!='line' else '') for k,v in m.items()},flush=True)
