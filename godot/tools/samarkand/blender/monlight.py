# monlight.py LIGHTDIR : sun, street lamps and floodlights on the rebuilt monuments, on the sheet monkit laid their pieces out on (embree)
import sys,os
src=open('/tmp/claude-0/s/512271166213/scratchpad/sam/py/lamps.py').read(); src=src[:src.index("if __name__")].replace("near=dn<20","near=dn<1e9")
exec(compile(src,'lamps','exec'))
SUN=np.array([.6862,.6293,.3649],np.float32);SUN/=np.linalg.norm(SUN);SA=np.cross(SUN,[0,1,0]);SA/=np.linalg.norm(SA);SBB=np.cross(SUN,SA);H=2048
def sheet(n):
    q=np.load(f'{W}/out/new_{n}.npz'); V,N,L,T=q['V'].astype(np.float64),q['N'],q['L'],q['T']; tri=np.full((H,H),-1,np.int32); bar=np.zeros((H,H,3),np.float32); RR.raster(L.astype(np.float64),T.astype(np.int64),H,H,tri,bar); ok=tri>=0; t=T[tri[ok]]; b=bar[ok][...,None]; p=(V[t]*b).sum(1); nn=(N[t]*b).sum(1); nn/=np.linalg.norm(nn,axis=1,keepdims=True)+1e-9
    e=np.linalg.norm(V[t[:,1]]-V[t[:,0]],axis=1); return ok,p.astype(np.float32),nn.astype(np.float32),q['FL']
def job(a):
    n,i0,i1=a; p,nn,FL=G[n]; p,nn=p[i0:i1],nn[i0:i1]; rng=G['rng']; m=len(p); o=p+nn*.04; t1=np.cross(nn,np.where(np.abs(nn[:,1:2])<.9,[[0,1,0]],[[1,0,0]])); t1/=np.linalg.norm(t1,axis=1,keepdims=True); t2=np.cross(nn,t1); px=G[n+'_px']; s=np.zeros(m,np.float32); nl=nn@SUN; k=np.flatnonzero(nl>.01)
    for _ in range(10):
        u=(rng.random((len(k),2)).astype(np.float32)-.5)*px; r=np.sqrt(rng.random(len(k)))*.0060; f=rng.random(len(k))*6.283; d=SUN+SA*(r*np.cos(f))[:,None]+SBB*(r*np.sin(f))[:,None]; s[k]+=G['s'].run((o[k]+t1[k]*u[:,:1]+t2[k]*u[:,1:]).astype(np.float32),d.astype(np.float32))<0
    s*=np.maximum(nl,0)/SUN[1]/10      # as on level ground: 1 where the sun falls as steeply as there
    l=np.zeros(m,np.float32); lo,hi=p.min(0),p.max(0)
    for li in np.nonzero((LP[:,0]>lo[0]-30)&(LP[:,0]<hi[0]+30)&(LP[:,2]>lo[2]-30)&(LP[:,2]<hi[2]+30))[0]: l+=shine(li,o+nn*.06,nn)
    for f in FL:
        A,B,E=f[:3],f[3:6],f[6]/39.5*FK; ax=B-A; ax/=np.linalg.norm(ax); d=A-o; r=np.linalg.norm(d,axis=1); w=d/r[:,None]; c=(w*nn).sum(1); an=-(w@ax); t=np.clip((an-.42)/.45,0,1); e=E*np.maximum(c,0)/np.maximum(r,3)**2*t*t*(3-2*t); k=np.flatnonzero(e>.004)
        if not len(k): continue
        v=np.zeros(len(k),np.float32)
        for _ in range(4): q=A+rng.normal(size=(len(k),3)).astype(np.float32)*.22; d=q-o[k]; r_=np.linalg.norm(d,axis=1); h=G['s'].run(o[k],(d/r_[:,None]).astype(np.float32),output=True); v+=(h['primID']<0)|(h['tfar']>r_-.4)
        l[k]+=e[k]*v/4
    return n,i0,i1,s,l
FK=float(os.environ.get('FLOOD','.16'))
if __name__=='__main__':
    names=sys.argv[2].split(',') if len(sys.argv)>2 else NEW; G['V'],G['F']=solid(); say('solid',len(G['V'])); J=[]; OK={}
    for n in names:
        ok,p,nn,FL=sheet(n); OK[n]=ok; G[n]=(p,nn,FL); G[n+'_px']={'regA':.135,'regB':.112,'goramir':.066,'bibixonim':.112,'eski':.08}[n]; J+=[(n,i,min(i+60000,len(p))) for i in range(0,len(p),60000)]; say(n,len(p),'floods',len(FL))
    S_={n:np.zeros(len(G[n][0]),np.float32) for n in names}; Lm={n:np.zeros(len(G[n][0]),np.float32) for n in names}
    with Pool(NP,initializer=init) as po:
        for k,(n,a,b,s,l) in enumerate(po.imap_unordered(job,J)):
            S_[n][a:b]=s; Lm[n][a:b]=l
            if k%40==0: say('part',k,len(J))
    for n in names:
        for nm,v in(('sun',S_[n]),('lamp',Lm[n])): im=np.zeros((H,H),np.float32); im[OK[n]]=v; np.save(f'{OUT}/new_{n}_{nm}.npy',im.astype(np.float16))
        np.save(f'{OUT}/new_{n}_ok.npy',OK[n]); say(n,'sunny',float((S_[n]>.3).mean()),'lamp',np.percentile(Lm[n],[50,90,99]).round(2))
    # where one can walk on them: heights, a cell a metre
    s=rs.EmbreeScene(); mv=[];mf=[];k=0
    for n in NEW: q=np.load(f'{W}/out/new_{n}.npz'); mv.append(q['V']); mf.append(q['T']+k); k+=len(q['V'])
    TriangleMesh(s,np.concatenate(mv).astype(np.float32),np.concatenate(mf).astype(np.int32)); FL_=[]
    for nm,x0,z0,x1,z1 in(('registan',700,-345,975,-95),('goramir',215,435,312,530),('bibixonim',1120,-920,1275,-785),('ruhobod',155,222,235,350),('oqsaroy',328,540,358,580)):
        X,Z=np.meshgrid(np.arange(x0,x1)+.5,np.arange(z0,z1)+.5); g=hy(X.ravel(),Z.ravel()); o=np.stack([X.ravel(),g+3.4,Z.ravel()],1).astype(np.float32); r=s.run(o,np.tile(np.array([[0,-1,0]],np.float32),(len(o),1)),output=True); hh=np.where((r['primID']>=0)&(r['tfar']<4.6)&(r['tfar']>.5),o[:,1]-r['tfar'],-999.); hh=np.where(hh>g-.02,hh,-999.); FL_.append(dict(name=nm,x0=x0,z0=z0,w=x1-x0,d=z1-z0,h=[round(float(v),2) for v in hh])); say(nm,'cells',int((hh>-900).sum()))
    json.dump(FL_,open(W+'/game/bin/floor.json','w')); say('MONDONE')
