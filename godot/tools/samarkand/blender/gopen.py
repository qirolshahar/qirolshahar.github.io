# Bibi-Khanym's hall is part of the gallery's outline on the plan; the scan stands there, so the plain walls and roof over its place go
# (they ran across the great portal). usage: gopen.py layout2.json GAMEDIR
import sys,json,numpy as np,shapely,mapbox_earcut as earcut
from shapely.geometry import Polygon
L=json.load(open(sys.argv[1])); B=sys.argv[2]+'/bin/'; d=json.load(open(B+'city.json')); f=np.fromfile(B+'city.bin',np.uint8); b=next(b for b in L['buildings'] if b['id']==-17797143); q=[tuple(p) for p in b['p'][1]]
near=lambda p:min(range(len(q)),key=lambda i:(q[i][0]-p[0])**2+(q[i][1]-p[1])**2); a_,b_=near((1138.9,-834.3)),near((1136.1,-860.5)); R=Polygon(q[a_:b_+1]); print('place of the hall',round(R.area),R.is_valid); W=R.buffer(.35)
rd=lambda r,t,k: f[r[0]:r[0]+r[1]].view(t).reshape(-1,k).copy()
add=[]; end=len(f)
def put(x):
    global end
    x=np.ascontiguousarray(x); o=end; add.append(x.tobytes()+b'\0'*((-x.nbytes)%4)); end+=len(add[-1]); return [o,x.nbytes]
def inside(T,poly): return shapely.contains(poly,shapely.points(T[:,:,0].ravel(),T[:,:,2].ravel())).reshape(-1,3).all(1)
K={'p':('<f4',3),'n':('<f4',3),'uv':('<f4',2),'uv2':('<f4',2),'col':(np.uint8,4)}
for r in d['parts']:
    if r['kind'] in('wall','street','roof'):
        o=np.array(r['o'],'<f4'); p=rd(r['p'],'<f4',3)+o
        if p[:,0].max()<1130 or p[:,0].min()>1180 or p[:,2].max()<-880 or p[:,2].min()>-820: continue
        i=rd(r['i'],'<i4',3); T=p[i]
        if r['kind']!='roof':
            m=inside(T,W); 
            if m.any(): r['i']=put(i[~m].astype('<i4')); r['nt']=int((~m).sum()); print(r['kind'],'taken away',int(m.sum()),'of',len(i))
            continue
        tr=[Polygon(t[:,[0,2]]) for t in T]; h=[k for k,t in enumerate(tr) if t.is_valid and t.area>1e-4 and t.intersection(R).area>.02 and T[k][:,1].min()>-9]
        if not h: continue
        A={k:rd(r[k],*v) for k,v in K.items() if k in r}; keep=np.ones(len(i),bool); keep[h]=False; new=[]; ex={k:[] for k in A}; n0=len(p)
        for k in h:
            g=tr[k].difference(R)
            for t in getattr(g,'geoms',[g]):
                if t.is_empty or t.geom_type!='Polygon' or t.area<.01: continue
                v=np.array(t.exterior.coords)[:-1]; e=earcut.triangulate_float64(v,np.array([len(v)],np.uint32)).reshape(-1,3); a,b,c=T[k][:,[0,2]].astype(float); M=np.linalg.inv(np.array([[a[0],b[0],c[0]],[a[1],b[1],c[1]],[1,1,1]])); w=(M@np.vstack([v.T,np.ones(len(v))])).T
                for z in A: s=w@A[z][i[k]].astype(float); ex[z].append(np.rint(s).clip(0,255).astype(np.uint8) if z=='col' else s.astype('<f4'))
                want=np.sign(np.cross(T[k][1]-T[k][0],T[k][2]-T[k][0])[1])
                for t3 in e:
                    s3=np.sign((v[t3[1]][1]-v[t3[0]][1])*(v[t3[2]][0]-v[t3[0]][0])-(v[t3[1]][0]-v[t3[0]][0])*(v[t3[2]][1]-v[t3[0]][1])); new.append([n0+x for x in(t3 if s3==want else t3[::-1])])
                n0+=len(v)
        for z in A: r[z]=put(np.concatenate([A[z]]+ex[z]).astype(K[z][0]))
        I=np.concatenate([i[keep],np.array(new,'<i4').reshape(-1,3)]); r['i']=put(I.astype('<i4')); r['nv']=n0; r['nt']=len(I); print('roof cut',len(h),'->',len(new))
    elif r['kind']=='solid' and r.get('nw'):
        o=np.array(r['o'],'<f4'); w=rd(r['walls'],'<f4',3); T=w.reshape(-1,3,3)+o; m=inside(T,W)
        if m.any(): r['walls']=put(w.reshape(-1,3,3)[~m].astype('<f4')); r['nw']=int(r['nw']*(~m).sum()/len(m)); print('solid taken away',int(m.sum()),'of',len(m),r['nw'])
    elif r['kind']=='units' and 1090<r['o'][0]<1230 and -950<r['o'][2]<-770:      # the fronts' pieces, 20 numbers each (their place: 4th, 8th, 12th)
        u=rd(r['buf'],'<f4',20); x=u[:,3]+r['o'][0]; z=u[:,11]+r['o'][2]; m=shapely.contains(R.buffer(.6),shapely.points(x,z))
        if m.any(): r['buf']=put(u[~m].astype('<f4')); r['n']=int((~m).sum()); print('front pieces',r['name'],'taken away',int(m.sum()),'of',len(m))
d['parts']=[r for r in d['parts'] if not(r['kind']=='units' and r['n']==0)]
if add: f=None; h=open(B+'city.bin','ab'); [h.write(x) for x in add]; h.close(); json.dump(d,open(B+'city.json','w'))
