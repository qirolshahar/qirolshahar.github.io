# sunk.py FULL.PKL LAYOUT.json [fix] : on a slope the back of a house stands in the hill. A storey whose windows would be down in the earth
# there is a wall without windows (v156). Heights, walls and roofs stay: the light worked out for them stays right.
import sys,os,json,pickle,collections,numpy as np
PKL=sys.argv[1]; D=pickle.load(open(PKL,'rb')); G=json.load(open(sys.argv[2]))['land']; GX,GZ,ST=G['x0'],G['z0'],G['step']; H=np.array(G['h'])
O=os.path.dirname(PKL); TM=json.load(open(O+'/tmed.json')) if os.path.exists(O+'/tmed.json') else json.load(open(O+'/../../sam/out/tmed.json'))
def hgt(x,z):
    u=(np.asarray(x,float)-GX)/ST; v=(np.asarray(z,float)-GZ)/ST; i=np.clip(u.astype(int),0,H.shape[1]-2); j=np.clip(v.astype(int),0,H.shape[0]-2); a=u-i; b=v-j; h00,h10,h01,h11=H[j,i],H[j,i+1],H[j+1,i],H[j+1,i+1]
    return np.where(a+b<1,h00+(h10-h00)*a+(h01-h00)*b,h11+(h01-h11)*(1-a)+(h10-h11)*(1-b))
W=np.asarray(D['walls'],float); lum=lambda t:np.array(TM[t],float); BRICK=('yw','hov','yb','kb','sov','rc','so_','khr','rus','gat','kv')
Q={}; new=collections.defaultdict(list); n=collections.Counter(); gone=set(); ex=[]
for t,(v,uv,f,c) in D['wall'].items():
    m=len(D['wid'][t]); v=np.asarray(v,float).reshape(m,4,3); uv=np.asarray(uv,float).reshape(m,4,2); c=np.asarray(c,float).reshape(m,4,-1); w=np.asarray(D['wid'][t]).reshape(m,2); s=np.asarray(D['wst'][t]).reshape(m); Q[t]=[v,uv,c,w,s]
    if t.endswith('plain') or t in('eave','gable') or t not in TM: continue
    k=w[:,0].astype(int); d=W[k,2:4]-W[k,0:2]; d/=np.maximum(np.hypot(*d.T),1e-6)[:,None]; out=np.c_[-d[:,1],d[:,0]]*.7; lo,hi=v[:,:,1].min(1),v[:,:,1].max(1); g=np.full(m,-1e9)
    a,b=v[:,0][:,[0,2]],v[:,1][:,[0,2]]
    for q in(.08,.3,.5,.7,.92): p=a+(b-a)*q+out; g=np.maximum(g,hgt(p[:,0],p[:,1]))
    deep=g-lo; bad=(k>=0)&(deep>np.where(s>0,1.15,.75))&(hi>lo+1.5)
    for i in np.flatnonzero(bad):
        p='rus_plain' if t.startswith(BRICK) else 'mah_plain'; l=float(np.hypot(*(b[i]-a[i]))); x=c[i].copy(); x[:,:3]=np.minimum(x[:,:3]*lum(t)/lum(p),1.5); u=np.array(((0,0),(l/6,0),(l/6,1),(0,1)),float)
        low=v[i,:,1]<(lo[i]+hi[i])/2; r=np.hypot(v[i,:,0]-a[i,0],v[i,:,2]-a[i,1])/max(l,1e-6); u=np.c_[r*l/6,np.where(low,0.,1.)]
        new[p].append((v[i],u,x,w[i],0)); n[t]+=1; n['front' if s[i]>0 else 'back']+=1; gone.add((t,int(k[i]),round(lo[i],2)))
        if len(ex)<4 and deep[i]>1.2: ex.append([round(float(q),1) for q in(*a[i],deep[i],l)])
    Q[t]=[z[~bad] for z in Q[t]]
# ---- and where the ground falls away a door or a gate hangs in the air (no steps are that high): windows there
DOOR=dict(pgw=[2.25],pgb=[2.25],pgg=[2.25],mah_a=[2.1],mah_b=[2.6],mah_c=[6.,1.2],mah_e=[5.3,1.6],kv_a=[4.5],yb_a=[4.],kb_a=[5.15],so_a=[6.1],rc_b=[3.45],grg_a=[5.85],gat_a=[2.1],gat_b=[2.1],gat_c=[2.1])      # (where in the front the doors' middles are: doorway.py)
TILE=D['tile']; NU=[]; cut=collections.defaultdict(list)
for t,mid in DOOR.items():
    if t not in Q: continue
    v,uv,c,w,s=Q[t]; m=len(v); bad=np.zeros(m,bool); nt='yw_u' if t.startswith(BRICK) or t in('mah_b','mah_e') else 'htl_u'
    for i in range(m):
        k=int(w[i,0])
        if k<0: continue
        a,b=v[i,0,[0,2]],v[i,1,[0,2]]; l=float(np.hypot(*(b-a))); r=max(1,round(float(uv[i,:,0].max()-uv[i,:,0].min()))); d=(b-a)/max(l,1e-6); o=np.array([-d[1],d[0]])*1.; W0=W[k,0:2]; dw=(W[k,2:4]-W0)/max(np.hypot(*(W[k,2:4]-W0)),1e-6)
        if d@dw<0: o=-o
        lo,hi=float(v[i,:,1].min()),float(v[i,:,1].max()); p=np.array([a+d*(j+x/TILE[t][0])*l/r+o for j in range(r) for x in mid]); h=lo-hgt(p[:,0],p[:,1])
        if h.max()<.75 or hi-lo<2: continue
        bad[i]=True; n['hanging doors']+=1; L=float(np.hypot(*(W[k,2:4]-W0))); s0,s1=sorted((float((a-W0)@dw),float((b-W0)@dw))); g=max(1,round(l/TILE[nt][0])); x=c[i][0].copy(); x[:3]=np.minimum(x[:3]*lum(t)/lum(nt),1.5); cut[t,k].append((lo,s0/L,s1/L))
        for j in range(g):
            e0,e1=s0+(s1-s0)*j/g,s0+(s1-s0)*(j+1)/g; A,B=W0+dw*e0,W0+dw*e1; new[nt].append((np.array(((A[0],lo,A[1]),(B[0],lo,B[1]),(B[0],hi,B[1]),(A[0],hi,A[1]))),np.array(((0,0),(1,0),(1,1),(0,1)),float),np.tile(x,(4,1)),w[i],s[i]))
            if s[i]>0: NU.append((nt,float(A[0]),lo,float(A[1]),float(dw[0]),float(dw[1]),(e1-e0)/TILE[nt][0],(hi-lo)/TILE[nt][1],k,e0/L,e1/L,*[float(q) for q in x[:3]]))
    Q[t]=[z[~bad] for z in Q[t]]
print(os.path.basename(os.path.dirname(O)),{k:n[k] for k in('back','front','hanging doors')},'of',sum(len(q[0]) for q in Q.values()),n.most_common(6),ex)
if len(sys.argv)>3 and sys.argv[3]=='fix':
    for p,x in new.items():
        q=Q[p]; Q[p]=[np.concatenate([q[0],[z[0] for z in x]]),np.concatenate([q[1],[z[1] for z in x]]),np.concatenate([q[2],np.array([z[2] for z in x]).reshape(len(x),4,-1)[:,:,:q[2].shape[2]]]),np.concatenate([q[3],[z[3] for z in x]]),np.concatenate([q[4],[z[4] for z in x]])]
    for t,(v,uv,f,c) in list(D['wall'].items()):
        q=Q[t]; m=len(q[0]); i=np.arange(m)*4; F=np.stack([np.c_[i,i+1,i+2],np.c_[i,i+2,i+3]],1).reshape(-1,3)
        D['wall'][t]=(q[0].reshape(-1,3).astype(np.asarray(v).dtype),q[1].reshape(-1,2).astype(np.asarray(uv).dtype),F.astype(np.asarray(f).dtype),q[2].reshape(m*4,-1).astype(np.asarray(c).dtype)); D['wid'][t]=q[3].astype(np.asarray(D['wid'][t]).dtype); D['wst'][t]=q[4].astype(np.asarray(D['wst'][t]).dtype)
    a=len(D['units']); D['units']=[u for u in D['units'] if not any((u[0],int(u[8]),round(float(u[2])+e,2)) in gone for e in(-.01,0,.01))]
    D['units']=[u for u in D['units'] if not any(abs(float(u[2])-y)<.2 and min(u[9],u[10])>=p-.02 and max(u[9],u[10])<=q+.02 for y,p,q in cut.get((u[0],int(u[8])),()))]; print('shapes taken away',a-len(D['units']),'new',len(NU)); D['units']+=NU
    pickle.dump(D,open(PKL+'.new','wb'),4); os.replace(PKL+'.new',PKL)
