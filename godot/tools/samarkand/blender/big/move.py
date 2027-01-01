# move.py full.pkl : fronts that share a picture since reface.py and came back with a rebuilt house -> under the name of the picture they have now
import sys,pickle,re,os,ast,numpy as np
p=sys.argv[1]; D=pickle.load(open(p,'rb')); s=open('/tmp/claude-0/s/512271166213/scratchpad/sam4/py/reface.py').read(); i=s.index('MOVE={')+5; d=0
for j in range(i,len(s)):
    d+=(s[j]=='{')-(s[j]=='}')
    if d==0: break
M=ast.literal_eval(s[i:j+1]); n=0
for k,to in M.items():
    w=D['wid'].get(k)
    if w is None or not len(w): continue
    t,a,b=to[0]; print(k,'->',to,len(w))
    if len(to)>1 or (a,b)!=(0,1): print('  by hand!'); continue
    V,U,F,C=D['wall'].pop(k); D['wid'].pop(k); st=D['wst'].pop(k,np.zeros(len(w),np.int8)); V2,U2,F2,C2=D['wall'][t]; V=np.concatenate([V2,V]); m=len(V)//4; q=np.arange(m)[:,None]*4; D['wall'][t]=(V,np.concatenate([U2,U]),np.concatenate([q+[0,1,2],q+[0,2,3]]).astype(np.int32),np.concatenate([C2,C])); D['wid'][t]=np.concatenate([D['wid'][t],w]); D['wst'][t]=np.concatenate([D['wst'][t],st]); n+=len(w)
if n: pickle.dump(D,open(p+'.new','wb'),4); os.replace(p+'.new',p)
print('moved',n)
m=0
for j,u in enumerate(D['units']):      # (and their shape: frames, sills, shutters)
    if u[0] in M and len(M[u[0]])==1: D['units'][j]=(M[u[0]][0][0],)+tuple(u[1:]); m+=1
if m: pickle.dump(D,open(p+'.new','wb'),4); os.replace(p+'.new',p)
print('units moved',m,'left',sum(u[0] in M for u in D['units']))
