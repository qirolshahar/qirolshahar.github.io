# the last word on which walls go: those that close nothing, and those one still walks round within a few steps; done again until nothing changes
import pickle,subprocess,sys,re
import os; S=os.environ['WORK']+'/'
s=open(S+'close.py').read().replace("good=set(W)\n","FORCE=pickle.load(open(S+'force.pkl','rb'))\ngood=set(W)-FORCE\n"); r=open(S+'round.py').read()
pickle.dump(set(),open(S+'force.pkl','wb'))
for k in range(4):
    exec(compile(s,'close','exec'),{}); exec(compile(r,'round','exec'),{})
    res=pickle.load(open(S+'round.pkl','rb')); F=pickle.load(open(S+'force.pkl','rb')); n={w for w,x in res.items() if x is not None and x[0]<30}
    print('round',k,'more to go',len(n),flush=True)
    if not n: break
    pickle.dump(F|n,open(S+'force.pkl','wb'))
