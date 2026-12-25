# small repairs of the worked-out city: the walls round Bibi-Khanym's court are brick with arches, not an office block
import json,pickle,numpy as np,shapely,os,shutil
from shapely.geometry import Polygon
W='/tmp/claude-0/s/512271166213/scratchpad/sam/';p=W+'out/full.pkl'
if not os.path.exists(W+'out/full_v2.pkl'):shutil.copy(p,W+'out/full_v2.pkl')
D=pickle.load(open(W+'out/full_v2.pkl','rb'));L=json.load(open(W+'out/layout2.json'));w=D['walls']
b=[b for b in L['buildings'] if b['id']==-17797143][0];B=Polygon(b['p'][0],b['p'][1:]).buffer(0).boundary
m=np.flatnonzero((shapely.distance(shapely.points(w[:,0],w[:,1]),B)<.6)&(shapely.distance(shapely.points(w[:,2],w[:,3]),B)<.6))
def move(a,b_,vs):
    v,uv,f,c=D['wall'][a];wid=D['wid'][a];st=D['wst'][a];q=np.flatnonzero(np.isin(wid[:,0],m));rest=np.setdiff1d(np.arange(len(wid)),q);cor=lambda i:(i[:,None]*4+np.arange(4)).ravel()
    fq=f[:,0]//4;assert (f//4==fq[:,None]).all() and (np.bincount(fq)==2).all()
    def cut(i):
        n=np.full(len(wid),-1);n[i]=np.arange(len(i));k=np.isin(fq,i);return v[cor(i)],uv[cor(i)],n[fq[k]][:,None]*4+f[k]%4,c[cor(i)]
    x=cut(q);y=cut(rest);x=(x[0],x[1]*np.array([1,vs],x[1].dtype),x[2],np.ones_like(x[3]) if x[3].dtype.kind=='f' else np.full_like(x[3],255))
    D['wall'][a]=y;D['wid'][a]=wid[rest];sq=st[q];D['wst'][a]=st[rest]
    z=D['wall'][b_];D['wall'][b_]=(np.concatenate([z[0],x[0]]),np.concatenate([z[1],x[1]]),np.concatenate([z[2],x[2]+len(z[0])]).astype(z[2].dtype),np.concatenate([z[3],x[3]]));D['wid'][b_]=np.concatenate([D['wid'][b_],wid[q]]);D['wst'][b_]=np.concatenate([D['wst'][b_],sq]);print(a,'->',b_,len(q))
move('pub_b','sac_a',2);move('pub_plain','rus_plain',1)
s=set(m.tolist());U=[];n=0;TB,TS=(9,9.0),(8,5)
for u in D['units']:
    if u[0]=='pub_b' and u[8] in s:
        t,ex,y,ez,dx,dz,sx,sy,wd,k0,k1,*_=u
        for r in(0,1):U.append(('sac_a',ex,y+r*TB[1]*sy/2,ez,dx,dz,sx*TB[0]/TS[0],sy*TB[1]/(2*TS[1]),wd,k0,k1,1.,1.,1.));n+=1
    else:U.append(u)
D['units']=U;print('units',n);pickle.dump(D,open(p,'wb'))
