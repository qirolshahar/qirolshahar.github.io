# yardfront.py W FULL.PKL : the yard walls that the photographs show at the pavement, where the house itself lies further back. Once, after reface.py (which notes where).
import sys,json,random,pickle,collections,numpy as np
W_,PKL=sys.argv[1:3]; D=pickle.load(open(PKL,'rb')); Y=D.pop('yardfront',None) or []; TM=json.load(open(W_+'/out/tmed.json'))
hexc=lambda h:np.array([int(h[i:i+2],16)/255 for i in(0,2,4)])
def tf(t,h): c=hexc(h)*.95/np.array(TM[t]); return tuple(float(v) for v in c/max(1,c.max()))
SZ={'pnl_a':(9,3.4),'hov_a':(8,2.6),'pgw':(4.5,3.4),'pgb':(4.5,3.4),'pgg':(4.5,3.4),'gat_a':(4.2,3.3),'gat_b':(4.2,3.3),'gat_c':(4.2,3.4)}
KIND={'pan':('pnl_a','wpl_plain',{'w':'pgw','b':'pgb','g':'pgg','t':'pgg'},3.3),'ybp':('hov_a','rus_plain',{'w':'gat_a','b':'gat_c','g':'gat_b','t':'gat_b'},3.0)}; KIND['ywl']=KIND['ybp']
WL=[list(w) for w in D['walls']]; h=max(max(int(np.asarray(w)[:,1].max()) for w in D['wid'].values() if len(w)),max(int(np.asarray(b).max()) for b in D['roofb'].values() if len(b)))+1
Q=collections.defaultdict(list); NU=[]; CV=[];CU=[];CH=[]; T=.28; tot=0; gates=0
def quad(t,a,b,s0,s1,ya,yb,u0,u1,c,w,st):
    d=b-a; p,q=a+d*s0,a+d*s1; Q[t].append((((p[0],ya,p[1]),(q[0],ya,q[1]),(q[0],yb,q[1]),(p[0],yb,p[1])),((u0,0),(u1,0),(u1,1),(u0,1)),c,(w,h),st))
for (kind,tint,gate),*ws in Y:
    t,pl,G,top=KIND[kind]; r=random.Random(int(abs(ws[0][0])*31+abs(ws[0][1])*17)); top*=r.uniform(.94,1.04); fr=[w for w in ws if w[6]]
    if not fr: continue
    big=max(fr,key=lambda w:np.hypot(w[2]-w[0],w[3]-w[1])); d0=np.array([big[2]-big[0],big[3]-big[1]]); d0/=np.hypot(*d0)
    for ax,az,bx,bz,y0,base,st in ws:
        a,b=np.array([ax,az]),np.array([bx,bz]); l=float(np.hypot(*(b-a)))
        if l<.6: continue
        d=(b-a)/l
        if not st and d@d0<-.6: continue      # (the back of the yard is the house)
        tot+=l; yt=base+top; n=np.array([d[1],-d[0]]); w=len(WL); WL.append([*a,*b,y0,yt]); c=tuple(v*.78 for v in tf(pl,tint)); quad(pl,a,b,0,1,y0,base,0,l/6,c,w,0) if base-y0>.02 else None
        # (the walls run so that n looks into the yard)
        if st:
            seg=[(0,l,None)]; g=G.get(gate) or (G[r.choice('wbg')] if kind!='pan' and l>9 and w%2 else None)
            if g and (ax,az)==(big[0],big[1]) and l>3.6:
                wg=min(SZ[g][0],l); s=(l-wg)*r.uniform(.2,.8); s=0 if s<1.5 else l-wg if l-wg-s<1.5 else s; seg=[q for q in((0,s,None),(s,s+wg,g),(s+wg,l,None)) if q[1]-q[0]>.05]; gates+=1
            for s0,s1,g in seg:
                ln=s1-s0; q=g or t; m=1 if g else max(1,round(ln/SZ[t][0])); cc=tf(q,tint)
                if g is None and ln<4.3: quad(q,a,b,s0/l,s1/l,base,yt,0,max(1,round(ln/3))/3 if t=='pnl_a' else ln/8,cc,w,1); continue
                for e in range(m):
                    u0,u1=s0+ln*e/m,s0+ln*(e+1)/m; quad(q,a,b,u0/l,u1/l,base,yt,0,1,cc,w,1); p=a+d*u0; NU.append((q,float(p[0]),float(base),float(p[1]),float(d[0]),float(d[1]),(u1-u0)/SZ[q][0],(yt-base)/SZ[q][1],w,u0/l,u1/l,*cc))
        else: quad(pl,a,b,0,1,base,yt,0,l/6,tf(pl,tint),w,0)
        # its other face and its cope
        nn=n; A,B=b+nn*T,a+nn*T; w2=len(WL); WL.append([*A,*B,y0,yt]); quad(pl,A,B,0,1,y0,yt,0,l/6,tf(pl,tint),w2,0)
        e=.05; p=[a-d*e-nn*e,b+d*e-nn*e,b+d*e+nn*(T+e),a-d*e+nn*(T+e)]; m=len(CV)
        if (p[1]-p[0])[0]*(p[2]-p[0])[1]-(p[1]-p[0])[1]*(p[2]-p[0])[0]>0: p=p[::-1]
        for yq in(yt+.04,): CV+= [(q[0],yq,q[1]) for q in p]; CU+=[(q[0]/3,q[1]/3) for q in p]; CH+=[h]*4
    h+=1
out=D['wall']
for t,q in Q.items():
    n=len(q); i=np.arange(n)*4; v=np.array([x[0] for x in q],np.float32).reshape(-1,3); u=np.array([x[1] for x in q],np.float32).reshape(-1,2); c=np.repeat(np.array([x[2] for x in q],np.float32),4,0); f=np.concatenate([np.stack([i,i+1,i+2],1),np.stack([i,i+2,i+3],1)]); I=np.array([x[3] for x in q]); s=np.array([x[4] for x in q],np.int8)
    if t in out:
        v0,u0,f0,c0=out[t]; c=c if c0.shape[1]==3 else np.column_stack([c,np.ones((len(c),c0.shape[1]-3),np.float32)]); f=np.concatenate([np.asarray(f0).reshape(-1,3),f+len(v0)]); v,u,c=np.concatenate([v0,v]),np.concatenate([u0,u]),np.concatenate([c0,c]); I=np.concatenate([D['wid'][t],I]); s=np.concatenate([D['wst'].get(t,np.zeros(len(D['wid'][t]),np.int8)),s])
    out[t]=(v.astype(np.float32),u.astype(np.float32),f,c.astype(np.float32)); D['wid'][t]=I; D['wst'][t]=s
if CV:
    v,u,f,*r=D['roof']['cope']; m=np.arange(len(CV)//4)*4+len(v); k=len(CV); D['roof']['cope']=(np.concatenate([v,np.array(CV,np.float32)]),np.concatenate([u,np.array(CU,np.float32)]),np.concatenate([np.asarray(f).reshape(-1,3),np.stack([m,m+1,m+2],1),np.stack([m,m+2,m+3],1)]))+tuple(np.concatenate([q,np.ones((k,q.shape[1]),q.dtype)]) for q in r); D['roofb']['cope']=np.concatenate([D['roofb']['cope'],np.array(CH)])
D['units']=list(D['units'])+NU; D['walls']=np.array(WL,D['walls'].dtype); pickle.dump(D,open(PKL,'wb'),4); print('yards walled',len(Y),'metres',round(tot),'gates',gates,'units',len(NU))
