# roofhue.py FULL.PKL : the roofs of the houses raise.py added get the colour the picture from above shows there, kept as hues.py keeps it
import sys,pickle,os,random,collections,numpy as np,cv2
S='/tmp/claude-0/s/512271166213/scratchpad/'; PKL=sys.argv[1]; D=pickle.load(open(PKL,'rb')); nW,nB=D['raised']; nB=min(nB,D['raised0'][1]) if D.get('raised0') else nB      # (both passes)
M=np.load(S+'size/esri_m.npy',mmap_mode='r'); ox,oz,kx,kz=np.load(S+'size/esri_t.npy'); lin=lambda c:np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
_C,_SM=pickle.load(open(S+'big/shift.pkl','rb')); _MD=np.median(np.array(list(_SM.values())),0)
def moved(x,z):
    """how far the picture from above lies off the map here (metres), shift.py"""
    d=np.array(_SM.get((int(x//_C),int(z//_C)),_MD)); return d if np.abs(d-_MD).max()<3 else _MD
def colour(P):
    P=(P+moved(*P.reshape(-1,2).mean(0)))*[kx,kz]+[ox,oz]; a=np.floor(P.reshape(-1,2).min(0)).astype(int); b=np.ceil(P.reshape(-1,2).max(0)).astype(int)+1
    if (b-a).max()>900: return None
    m=np.zeros((b[1]-a[1],b[0]-a[0]),'u1'); [cv2.fillConvexPoly(m,np.round((t-a)*16).astype('i4'),1,lineType=8,shift=4) for t in P]; e=cv2.erode(m,np.ones((3,3),'u1')); m=(e if e.sum()>12 else m)>0; q=np.asarray(M[a[1]:b[1],a[0]:b[0]])[m][:,::-1].astype('f4')
    r,g,b_=q.T; l=q@np.array([.30,.59,.11],'f4'); ok=~((g>r*1.02)&(g>b_*1.10))&(l>34)
    if ok.sum()<max(8,.3*len(q)): return None
    q=q[ok]; l=l[ok]; lo,hi=np.percentile(l,[42,88]); return lin(np.median(q[(l>=lo)&(l<=hi)],0)/255.)
def vivid(c,k): g=float(np.dot(c,[.30,.59,.11])); return np.maximum(g+(np.asarray(c)-g)*k,.004)
BASE={'zinc':(.26,.279,.281),'slate':(.152,.142,.133),'flat':(.060,.056,.052)}; n=collections.Counter(); last=np.array([.30,.29,.28]); move=collections.defaultdict(list)
for k in('zinc','slate','red','flat'):
    if k not in D['roof']: continue
    r=D['roof'][k]; V,U,F=[np.asarray(q) for q in r[:3]]; F=F.reshape(-1,3); C=np.asarray(r[3]).copy() if len(r)>3 else np.ones((len(V),3),'f4'); B=np.asarray(D['roofb'][k]); fb=B[F[:,0]]; stay=np.ones(len(F),bool)
    for h in np.unique(fb[fb>=nB]):
        t=fb==h; c=colour(V[F[t]][:,:,[0,2]].astype(float)); rn=random.Random(int(h)*13+5)
        if c is None: c=last; n['as beside']+=1
        last=c
        if k=='flat': C[np.unique(F[t])]=np.minimum(vivid(c,1.1)*.8/np.array(BASE['flat']),4.); n['flat']+=1; continue
        mx,mn=float(max(c)),float(min(c)); to='slate' if (mx-mn)/mx<.22 and mx<.20 and rn.random()<.75 else 'zinc'; ix=np.unique(F[t]); j=np.searchsorted(ix,F[t]); move[to].append((V[ix],U[ix],j,np.tile(np.minimum(vivid(c,1.18)/np.array(BASE[to]),4.).astype('f4'),(len(ix),1)),B[ix])); stay&=~t; n[to]+=1
    F=F[stay]; u=np.unique(F); D['roof'][k]=(V[u],U[u],np.searchsorted(u,F).astype('i4'),C[u].astype('f4')); D['roofb'][k]=B[u]
for k,q in move.items():
    for v,uv,f,c,b in q: move_=D['roof'][k]; D['roof'][k]=None; break
    V,U,F,C=move_; at=len(V); A=[[V],[U],[F],[C],[D['roofb'][k]]]
    for v,uv,f,c,b in q: A[0].append(v); A[1].append(uv); A[2].append(f+at); A[3].append(c); A[4].append(b); at+=len(v)
    D['roof'][k]=(np.concatenate(A[0]),np.concatenate(A[1]),np.concatenate(A[2]).astype('i4'),np.concatenate(A[3])); D['roofb'][k]=np.concatenate(A[4])
for k in('red',):
    if k in D['roof'] and not len(D['roof'][k][2]): D['roof'].pop(k); D['roofb'].pop(k)
r=D['roof']['cope']; D['roof']['cope']=tuple(r[:3])+(np.nan_to_num(np.asarray(r[3]),nan=1.).astype('f4'),)
assert all(not np.isnan(np.asarray(q[3])).any() for q in D['roof'].values() if len(q)>3); pickle.dump(D,open(PKL+'.new','wb'),4); os.replace(PKL+'.new',PKL); print('roofs',dict(n),list(D['roof']))
