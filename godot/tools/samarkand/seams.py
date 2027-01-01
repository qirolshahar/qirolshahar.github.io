# seams.py DIR SHEET... : between two asphalts of a street lies a gap of a few centimetres where the lawn below shows. DIR/<sheet>_h.bin: a xz, b xz, outwards xz, how wide (for seams_in.gd)
import numpy as np,sys,time
from shapely import STRtree,polygons,points,linestrings
D=sys.argv[1]+'/'; T0=time.time()
for sh in sys.argv[2:]:
    G=np.fromfile(D+sh+'_g.bin','f4').reshape(-1,10).astype(float); l=G[:,9].astype(int); T=G[:,:9].reshape(-1,3,3)
    hard=np.isin(l,(0,1,2,3)); H=T[hard][:,:,[0,2]]
    # open edges of the asphalt: those no other asphalt triangle shares
    E=np.concatenate([H[:,[0,1]],H[:,[1,2]],H[:,[2,0]]]); Q=np.round(E*200).astype(int); o=(Q[:,0,0]>Q[:,1,0])|((Q[:,0,0]==Q[:,1,0])&(Q[:,0,1]>Q[:,1,1])); Q[o]=Q[o][:,::-1]; K=Q.reshape(-1,4); _,ix,cn=np.unique(K,axis=0,return_index=True,return_counts=True); B=E[ix[cn==1]]
    L=np.hypot(*(B[:,1]-B[:,0]).T); B=B[L>.25]; L=L[L>.25]; n=np.stack([(B[:,1]-B[:,0])[:,1],-(B[:,1]-B[:,0])[:,0]],1)/L[:,None]; m=B.mean(1)
    ht=STRtree(polygons(H)); at=STRtree(polygons(T[:,:,[0,2]]))
    def cov(p): h=np.zeros(len(p),bool); h[ht.query(points(p),predicate='intersects')[0]]=True; return h
    s=np.where(cov(m+n*.004),-1,1)[:,None]; n=n*s                                            # outwards
    inside=cov(m+n*.004); wid=np.zeros(len(m))
    for w in(.01,.02,.04,.07,.11,.16,.22,.3):
        k=(wid==0)&~inside&cov(m+n*w); wid[k]=w
    g=(wid>0); print(sh,'open edges',len(B),'gaps to asphalt beyond',g.sum(),'metres',round(L[g].sum()),{w:round(L[wid==w].sum()) for w in(.01,.02,.04,.07,.11,.16,.22,.3)},round(time.time()-T0))
    # what lies in it
    p=m[g]+n[g]*wid[g][:,None]*.5; i,t=at.query(points(p),predicate='intersects'); y=T[t].mean(1)[:,1]; o=np.lexsort((y,i)); last=np.r_[i[o][1:]!=i[o][:-1],True]; top=np.full(len(p),-1); top[i[o][last]]=l[t[o][last]]; print('   seen there',{int(a):int(L[g][top==a].sum()) for a in np.unique(top)})
    k=~np.isin(top,(0,1,2,3)); np.concatenate([B[g].reshape(-1,4),n[g],wid[g][:,None]],1)[k].astype('f4').tofile(D+sh+'_h.bin')
