# wallsun.py LIGHTDIR : where the sun reaches on every wall (0..1), with the shadows of houses, monuments, trunks and leaves (embree)
import sys,os,re,time
src=open('/tmp/claude-0/s/512271166213/scratchpad/sam/py/lamps.py').read()
src=src[:src.index("if __name__")].replace("near=dn<20","near=dn<1e9").replace("(int(os.environ.get('NP','3')))","3")
exec(compile(src,'lamps','exec'))
SUN=np.array([.6862,.6293,.3649],np.float32);SUN/=np.linalg.norm(SUN);SA=np.cross(SUN,[0,1,0]);SA/=np.linalg.norm(SA);SBB=np.cross(SUN,SA);K_=8
def ws(ids):
    out=[];rng=G['rng'];PP=[];N_=[];I_=[]
    for i in ids:
        nl=WN[i,0]*SUN[0]+WN[i,1]*SUN[2]
        if nl<=.01:continue
        p,n=texels(i);PP.append(p);I_.append((i,len(p)));x,y,nw,nh=P[i];N_.append(np.broadcast_to(np.array([WD[i,0],0,WD[i,1],WL[i]/max(nw,1),(w[i,5]-w[i,4])/max(nh,1)]),(len(p),5)))
    if not PP:return out
    p=np.concatenate(PP).astype(np.float32);q=np.concatenate(N_).astype(np.float32);s=np.zeros(len(p),np.float32)
    for _ in range(K_):
        u=(rng.random((len(p),2)).astype(np.float32)-.5);o=p+q[:,:3]*(u[:,:1]*q[:,3:4]);o[:,1]+=u[:,1]*q[:,4];r=np.sqrt(rng.random(len(p)))*.0060;a=rng.random(len(p))*6.283;d=SUN+SA*(r*np.cos(a))[:,None]+SBB*(r*np.sin(a))[:,None];h=G['s'].run(o,d.astype(np.float32));s+=h<0
    k=0
    for i,m in I_:out.append((i,s[k:k+m]/K_));k+=m
    return out
if __name__=='__main__':
    G['V'],G['F']=solid();say('all',len(G['V']),len(G['F']));o=np.zeros((AH,AW),np.float16);ids=np.array_split(np.arange(len(w)),240)
    with Pool(NP,init) as po:
        for j,r in enumerate(po.imap_unordered(ws,ids)):
            for i,v in r:x,y,nw,nh=P[i];o[y:y+nh,x:x+nw]=v.reshape(nh,nw)
            if j%60==0:say(j)
    np.save(OUT+'/wall_sun.npy',o);say('DONE sunny',float((o>.5).mean()),'some',float((o>0).mean()))
