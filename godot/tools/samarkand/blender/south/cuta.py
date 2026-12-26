# the city's first sheet ends where the second begins: everything south of the seam goes, and the two plans become one for the traffic
# usage: cuta.py CITY SOUTH SEAM   (…/out/layout2.json, …/out/full.pkl of both -> SOUTH/out/A_full.pkl, all_layout.json, all_full.pkl)
import sys,json,pickle,numpy as np,shapely
from shapely.geometry import Polygon,box
from shapely.ops import unary_union
A,B,S=sys.argv[1],sys.argv[2],float(sys.argv[3]); D=pickle.load(open(A+'/out/full.pkl','rb')); L=json.load(open(A+'/out/layout2.json')); D2=pickle.load(open(B+'/out/full.pkl','rb')); L2=json.load(open(B+'/out/layout2.json'))
BL=L['buildings']; cz=[Polygon(b['p'][0],b['p'][1:]).buffer(0).centroid.y for b in BL]; nb=len(BL)
def clip(v,uv,f):
    """triangles cut along the seam: what lies north of it stays"""
    v=np.asarray(v,float); uv=np.asarray(uv,float); f=np.asarray(f); s=v[f][:,:,2]-S; ins=(s<=0).sum(1); keep=f[ins==3]; nv=[v];nu=[uv];nf=[keep]; n=len(v)
    for t,sg in zip(f[(ins>0)&(ins<3)],s[(ins>0)&(ins<3)]):
        P=[];U=[]
        for i in range(3):
            a,b=t[i],t[(i+1)%3]; sa,sb=sg[i],sg[(i+1)%3]
            if sa<=0: P.append(v[a]); U.append(uv[a])
            if (sa<=0)!=(sb<=0): k=sa/(sa-sb); P.append(v[a]+(v[b]-v[a])*k); U.append(uv[a]+(uv[b]-uv[a])*k)
        if len(P)<3: continue
        nv.append(np.array(P)); nu.append(np.array(U)); nf.append(np.array([(n,n+i,n+i+1) for i in range(1,len(P)-1)])); n+=len(P)
    v,uv,f=np.concatenate(nv),np.concatenate(nu),np.concatenate(nf); ix,inv=np.unique(f.ravel(),return_inverse=True); return v[ix].astype(np.float32),uv[ix].astype(np.float32),inv.reshape(-1,3).astype(np.int32)
for k,q in list(D['flat'].items()): D['flat'][k]=clip(*q[:3])+tuple(q[3:]) if len(q)==3 else q
# houses go whole: by where their middle lies
top=max(max(int(w[:,1].max()) for w in D['wid'].values() if len(w)),max(int(b.max()) for b in D['roofb'].values()))+1; W=D['walls']; w=np.unique(np.concatenate([w for w in D['wid'].values() if len(w)]),axis=0); w=w[w[:,0]>=0]; a=W[w[:,0]]; x0,z0,x1,z1=a[:,0].astype(float),a[:,1].astype(float),a[:,2].astype(float),a[:,3].astype(float)
# (a house has a number of its own here, not its place in the plan: the middle comes from its walls, whatever their order)
ox,oz,n_=[np.bincount(w[:,1],v,minlength=top) for v in((x0+x1)/2,(z0+z1)/2,np.ones(len(w)))]; ox/=np.maximum(n_,1); oz/=np.maximum(n_,1); k_=w[:,1]; x0-=ox[k_]; x1-=ox[k_]; z0-=oz[k_]; z1-=oz[k_]; cr=x0*z1-x1*z0; ar=np.bincount(k_,cr,minlength=top)/2; mz=np.bincount(k_,(z0+z1)*cr,minlength=top)/6
zc=oz+np.where(np.abs(ar)>2,mz/np.where(np.abs(ar)>2,ar,1),0); m=n_==0
for k,q in D['roof'].items():
    for b in np.unique(D['roofb'][k]):
        if m[b]: zc[b]=float(np.asarray(q[0])[D['roofb'][k]==b,2].mean())
gone=zc>S; print('houses that go',int(gone.sum()),'of',top,'in the plan',sum(z>S for z in cz),'closest to the seam',np.sort(np.abs(zc-S))[:4].round(2))
wg=np.zeros(len(W),bool)
for k,w in D['wid'].items():
    g=gone[w[:,1]]; wg[w[g&(w[:,0]>=0),0]]=True; ok=~g; v,uv,f,c=[np.asarray(q) for q in D['wall'][k][:4]]; ok4=np.repeat(ok,4); assert len(ok4)==len(v),k
    if g.any(): ren=np.cumsum(ok4)-1; f=f[ok4[f].all(1)]; D['wall'][k]=(v[ok4],uv[ok4],ren[f].astype(np.int32),c[ok4])+tuple(D['wall'][k][4:])
    if k in D['wst']: D['wst'][k]=np.asarray(D['wst'][k])[ok]
    D['wid'][k]=w[ok]
for k,q in D['roof'].items():
    g=gone[D['roofb'][k]]; f=np.asarray(q[2]); D['roof'][k]=(q[0],q[1],f[~g[f].any(1)])+tuple(q[3:])
D['units']=[u for u in D['units'] if not wg[u[8]]]; W[wg,5]=W[wg,4]      # (their numbers stay: the light on the walls goes by them)
D['dome']=[d for d in D['dome'] if d[2]<=S]; D['cap']=[c for c in D['cap'] if c['z']<=S]
pickle.dump(D,open(B+'/out/A_full.pkl','wb'))
# ---- one plan for both
N=box(-9999,-9999,9999,S); pl=lambda g:[q for q in (g.geoms if hasattr(g,'geoms') else [g]) if q.geom_type=='Polygon' and q.area>.02]; J=dict(L); J['area']=[L['area'][0],L['area'][1],L['area'][2],L2['area'][3]]
for k in('carriage','walk','ped','service','parking','green','water'):
    a=[Polygon(q[0],q[1:]).buffer(0) for q in L[k]]; b=[Polygon(q[0],q[1:]).buffer(0) for q in L2[k]]; a=[r for q in a for r in pl(q.intersection(N))]
    if k in('carriage','walk','service'): a=pl(unary_union([q.buffer(.012,join_style=2) for q in a+b]).buffer(-.012,join_style=2)); b=[]
    J[k]=[[[[round(x,3),round(z,3)] for x,z in r.coords] for r in [q.exterior]+list(q.interiors)] for q in a+b]
J['buildings']=[b for b,z in zip(BL,cz) if z<=S]+L2['buildings']; id2={r['id'] for r in L2['roads']}; sp={i for r in L2['roads'] for i in ([r['id']//10] if r['id']%10==1 and r['id']>10**9 else [])}
J['roads']=[r for r in L['roads'] if r['id'] not in id2]+L2['roads']
near=lambda p,q,d:any(abs(p[0]-a[0])<d and abs(p[1]-a[1])<d for a in q)
for k in('crossings','lights'): a=[p for p in L[k] if p[1]<=S]; J[k]=a+[p for p in L2[k] if not near(p,a,1.0)]
J['names']=[n for n in L['names'] if n[1]<=S]+[n for n in L2['names'] if n[1]>S]; J['land']=L2['land']; J['trees']=[t for t in L['trees'] if t[1]<=S]+L2['trees']
json.dump(J,open(B+'/out/all_layout.json','w'),ensure_ascii=False)
D0=pickle.load(open(A+'/out/full.pkl','rb')); M={k:D0[k] for k in('stand',)}
for k,i in dict(trees=2,lamps=2,sign=2,sig=2,cars=2,stops=2,board=2,bench=2).items(): M[k]=[q for q in D0[k] if q[i]<=S]+[q for q in D2[k] if q[i]>S]; print(k,len(D0[k]),'->',len(M[k]),'south',sum(q[i]>S for q in D2[k]))
M['tyaw']=[y for y,t in zip(D0['tyaw'],D0['trees']) if t[2]<=S]+[y for y,t in zip(D2['tyaw'],D2['trees']) if t[2]>S]; M['lots']=D0['lots']; pickle.dump(M,open(B+'/out/all_full.pkl','wb'))
print('roads',len(J['roads']),'carriage',len(J['carriage']),'houses',len(J['buildings']),'crossings',len(J['crossings']),'lights',len(J['lights']))
