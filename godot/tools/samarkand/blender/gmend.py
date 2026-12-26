# walls the photographs never saw: Bibi-Khanym's hall has no west side in the scan. Its south wall is set there a second time, turned
# round the axis of the dome (corners with blue 0 get no direct sun: that side looks away from it). Run after gveg.py. usage: gmend.py GAMEDIR
import json,sys,shutil,numpy as np
B=sys.argv[1]+'/bin/'; d=json.load(open(B+'scan.json')); f=np.fromfile(B+'scan.bin',np.uint8)
def rd(r,t,k): return f[r[0]:r[0]+r[1]].view(t).reshape(-1,k).copy()
P=[r for r in d['parts'] if r['mon']=='bibixonim']; A=[]
for r in P: A.append(dict(p=rd(r['p'],'<f4',3)+np.array(r['o'],'<f4'),n=rd(r['n'],'<f4',3),uv=rd(r['uv'],'<f4',2),col=rd(r['col'],np.uint8,4),i=rd(r['i'],'<i4',3)))
if any((a['col'][:,2]==0).any() for a in A): sys.exit('already mended')
V=np.concatenate([a['p'] for a in A]); t_=V[(V[:,1]>31.2)&(V[:,0]<1158)]; ax=np.array([(t_[:,0].min()+t_[:,0].max())/2,(t_[:,2].min()+t_[:,2].max())/2]); g=np.radians(-3.70); S_=np.array([-np.sin(g),np.cos(g)]); S_=np.array([np.sin(-g),np.cos(g)]); W_=np.array([-S_[1],S_[0]]); print('axis',ax.round(2),'south',S_.round(3),'west',W_.round(3),'top',t_[:,1].max())
def loc(p): q=p[:,[0,2]]-ax; return q@S_,q@W_
if len(sys.argv)>2:
    T=np.concatenate([a['p'][a['i']] for a in A]); c=T.mean(1); n=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0])/2; ar=np.linalg.norm(n,axis=1); u=n/np.maximum(ar,1e-9)[:,None]; s,w=loc(c); m=(c[:,1]>-5)&(c[:,1]<1.5)
    for nm,D,co in(('south',S_,s),('north',-S_,s),('west',W_,w),('east',-W_,w)):
        q=m&(u[:,[0,2]]@D>.8); h=np.histogram(co[q],bins=np.arange(-25,30,.5),weights=ar[q]); print(nm,[(float(e),round(float(x))) for e,x in zip(h[1],h[0]) if x>8])
    q=(s>8)&(s<16)&(u[:,[0,2]]@S_>.6); 
    for y in range(-12,8,2): k=q&(c[:,1]>=y)&(c[:,1]<y+2); print(y,'south wall from',w[k].min().round(1) if k.any() else '-','to',w[k].max().round(1) if k.any() else '-','at',np.average(s[k],weights=ar[k]).round(2) if k.any() else '-',round(float(ar[k].sum())))
    q=(w>8)&(w<16)
    for y in range(-12,8,2): k=q&(c[:,1]>=y)&(c[:,1]<y+2)&(abs(s)<13); print(y,'west side: outermost',np.percentile(w[k],99).round(1) if k.any() else '-',round(float(ar[k].sum())))
    sys.exit()
import os
E0,E1=-7.6,12.5; K=11.9/7.6      # from the great portal's side to the free corner; the short half is drawn out to the other corner
out=[]; k0=0
for r,a in zip(P,A):
    s,w=loc(a['p']); F=a['i']; T=a['p'][F]; n=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); u=n/np.maximum(np.linalg.norm(n,axis=1),1e-9)[:,None]; y=a['p'][:,1]
    cs,cw,cy=s[F].mean(1),w[F].mean(1),y[F].mean(1); up_=np.where(cy>4,15.2,13.6)
    ok=(cs>8.7)&(s[F]>7.9).all(1)&(cs<up_)&(cw>E0-1.2)&(w[F]>E0-4).all(1)&(cw<E1+.4)&(cy<7.4)&(u[:,[0,2]]@S_>-.8)&~((abs(u[:,1])>.85)&(y[F].max(1)<-9.5))&~((u[:,1]>.8)&(cy>4.2))
    if not ok.any(): continue
    v,inv=np.unique(F[ok],return_inverse=True); sv,wv=s[v],w[v]; s2=np.clip(np.where(wv<0,-wv*K,-wv*.985),-11.75,11.95); w2=sv+.02; q=ax+s2[:,None]*S_+w2[:,None]*W_; p=np.stack([q[:,0],y[v],q[:,1]],1)
    nn=a['n'][v]; a_,b_=nn[:,[0,2]]@S_,nn[:,[0,2]]@W_; h=(-b_)[:,None]*S_+a_[:,None]*W_; n2=np.stack([h[:,0],nn[:,1],h[:,1]],1); c=a['col'][v].copy(); c[:,2]=0
    # its good end once more, mirrored, a hand behind the torn one
    h=(s2[inv.reshape(-1,3)]>3.5).all(1); sm=-s2*(11.7/11.95); q=ax+sm[:,None]*S_+(w2-.05)[:,None]*W_; b=len(a['p']); a['p']=np.concatenate([a['p'],np.stack([q[:,0],y[v],q[:,1]],1).astype(a['p'].dtype)]); a['n']=np.concatenate([a['n'],n2]); a['uv']=np.concatenate([a['uv'],a['uv'][v]]); a['col']=np.concatenate([a['col'],c]); a['i']=np.concatenate([a['i'],inv.reshape(-1,3)[h][:,::-1]+b])
    b=len(a['p']); a['p']=np.concatenate([a['p'],p]); a['n']=np.concatenate([a['n'],n2]); a['uv']=np.concatenate([a['uv'],a['uv'][v]]); a['col']=np.concatenate([a['col'],c]); a['i']=np.concatenate([a['i'],inv.reshape(-1,3)+b]); k0+=int(ok.sum())
print('west side: triangles',k0)
# plain masonry just behind it, and round the corner, so that no gap shows the sky
a=max(A,key=lambda a:int((a['col'][:,2]==0).sum())); w3=np.flatnonzero((a['col'][a['i']][:,:,2]==0).all(1)); q=a['p'][a['i'][w3]]; k=np.argmin(np.linalg.norm(q.mean(1)-np.array([(ax+11.9*W_)[0],-8.5,(ax+11.9*W_)[1]]),axis=1)+0); u0=a['uv'][a['i'][w3[k]]].mean(0)
def pane(s0,w0,s1,w1,y0,y1,nrm):
    b=len(a['p']); e=[ax+s_*S_+w_*W_ for s_,w_ in((s0,w0),(s1,w1),(s1,w1),(s0,w0))]; p=np.array([(e[i][0],(y0,y0,y1,y1)[i],e[i][1]) for i in range(4)],'<f4'); a['p']=np.concatenate([a['p'],p]); a['n']=np.concatenate([a['n'],np.tile(np.array([[nrm[0],0,nrm[1]]],'<f4'),(4,1))]); a['uv']=np.concatenate([a['uv'],(u0+np.array([(0,0),(.012,0),(.012,.012),(0,.012)])).astype('<f4')]); a['col']=np.concatenate([a['col'],np.tile(np.array([[255,255,0,255]],np.uint8),(4,1))]); a['i']=np.concatenate([a['i'],np.array([(b,b+1,b+2),(b,b+2,b+3)],'<i4')])
pane(-11.35,11.35,11.6,11.35,-12,6.9,W_); pane(-11.35,8.2,-11.35,11.35,-12,6.9,-S_)
# what pokes out through the gallery's west wall (its line on the plan) goes
n_=0
for a in A:
    q=a['p'][a['i']]; k=(q[:,:,0]-(1129.1+10.5*(q[:,:,2]+897.0)/101.8)).min(1)>.12; n_+=int((~k).sum()); a['i']=a['i'][k]
print('outside the wall',n_)
# all parts are written anew
raw=open(B+'scan.new','wb'); 
def put(x): x=np.ascontiguousarray(x); o=raw.tell(); raw.write(x.tobytes()); return [o,x.nbytes]
j=0
for r in d['parts']:
    if r['mon']=='bibixonim': a=A[j]; j+=1; r['p']=put((a['p']-np.array(r['o'],'<f4')).astype('<f4')); r['n']=put(a['n'].astype('<f4')); r['uv']=put(a['uv'].astype('<f4')); r['col']=put(a['col'].astype(np.uint8)); r['i']=put(a['i'].astype('<i4')); r['nv']=len(a['p']); r['nt']=len(a['i'])
    else:
        for k in('p','n','uv','col','i'): r[k]=put(f[r[k][0]:r[k][0]+r[k][1]])
        if 'uv2' in r: r['uv2']=put(f[r['uv2'][0]:r['uv2'][0]+r['uv2'][1]])
raw.close(); os.replace(B+'scan.new',B+'scan.bin'); json.dump(d,open(B+'scan.json','w'))
