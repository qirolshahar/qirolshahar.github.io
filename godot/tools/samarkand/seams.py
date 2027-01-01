# seams.py DIR SHEET... : where two asphalts of a street meet and the lawn below shows between them: a gap of a few centimetres, or a step
# (a parking lane lies 2 cm higher than the street). DIR/<sheet>_h.bin for seams_in.gd, nine floats a seam: a xz, b xz, outwards xz, how wide, how far down at a and at b
import numpy as np,sys
from shapely import STRtree,polygons,points
D=sys.argv[1]+'/'
for sh in sys.argv[2:]:
    G=np.fromfile(D+sh+'_g.bin','f4').reshape(-1,10).astype(float); l=G[:,9].astype(int); A=G[:,:9].reshape(-1,3,3); T=A[np.isin(l,(0,1,2,3))]
    def table(T):
        N=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); return T,N/np.where(abs(N[:,1:2])<1e-9,1e-9,N[:,1:2]),STRtree(polygons(T[:,:,[0,2]]))
    R,AL=table(T),table(A)
    def top(tb,p,but=None):                              # the highest there, not counting one's own triangle
        T,N,tree=tb; i,t=tree.query(points(p),predicate='intersects')
        if but is not None: k=but[i]!=t; i,t=i[k],t[k]
        h=T[t,0,1]-(N[t,0]*(p[i,0]-T[t,0,0])+N[t,2]*(p[i,1]-T[t,0,2])); y=np.full(len(p),-1e9); np.maximum.at(y,i,h); return y
    E=np.concatenate([T[:,[0,1]],T[:,[1,2]],T[:,[2,0]]]); own=np.tile(np.arange(len(T)),3); opp=np.concatenate([T[:,2],T[:,0],T[:,1]])
    Q=np.round(E*200).astype(int); o=(Q[:,0,0]>Q[:,1,0])|((Q[:,0,0]==Q[:,1,0])&(Q[:,0,2]>Q[:,1,2])); Q[o]=Q[o][:,::-1]; _,ix,cn=np.unique(Q.reshape(-1,6),axis=0,return_index=True,return_counts=True); ix=ix[cn==1]
    B,w,C=E[ix],own[ix],opp[ix]; d=B[:,1]-B[:,0]; L=np.hypot(d[:,0],d[:,2]); k=L>.05; B,w,C,d,L=B[k],w[k],C[k],d[k],L[k]
    n=np.stack([d[:,2],-d[:,0]],1)/L[:,None]; n*=-np.sign(((C-B[:,0])[:,[0,2]]*n).sum(1))[:,None]; m=B.mean(1); g=m[:,[0,2]]
    y=top(R,g+n*.012,w); step=(m[:,1]-y>.003)&(m[:,1]-y<.32); wide=np.zeros(len(B)); dr=np.zeros((len(B),2)); wide[step]=.03+(m[:,1]-y)[step]
    for e in(0,1):
        q=B[:,e]+(B[:,1-e]-B[:,e])*.03; z=q[:,1]-top(R,q[:,[0,2]]+n*wide[:,None],w)+.003; dr[:,e]=np.where((z>-.02)&(z<.4),z,m[:,1]-y+.003)
    dr[~step]=.003
    for v in(.02,.04,.07,.11,.16,.22,.3):
        k=(y<-1e8)&(wide==0)&(L>.25)&(top(R,g+n*v,w)>-1e8); wide[k]=v+.03
    k=(wide>0); k[k]=step[k]|(top(AL,(g+n*(wide[:,None]-.03)*.5)[k],w[k]*0-1)<m[k][:,1]-.004)       # (no gap if something else fills it)
    print(sh,'steps',(step&k).sum(),'m',round(L[step&k].sum()),'gaps',(k&~step).sum(),'m',round(L[k&~step].sum()))
    np.concatenate([B[k][:,0][:,[0,2]],B[k][:,1][:,[0,2]],n[k],wide[k][:,None],dr[k]],1).astype('f4').tofile(D+sh+'_h.bin')
