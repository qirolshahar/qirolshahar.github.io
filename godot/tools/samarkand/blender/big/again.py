# again.py FULL.PKL : walls that stand free now get windows by the rule of v154: opens the plan for one more run of `mahalla.py FULL.PKL walls`
import sys,pickle,random,os; P=sys.argv[1]; D=pickle.load(open(P,'rb')); n0=min(D['raised'][1],D['raised0'][1]); new={int(h) for w in D['wid'].values() for h in set(w[:,1].tolist()) if h>=n0}
D['free'].update({h:random.Random(h*31+3).choices((1,2,3),(45,33,22))[0] for h in new}); D['mahalla']=3 if 'free' in sys.argv else 2; pickle.dump(D,open(P+'.new','wb'),4); os.replace(P+'.new',P); print('new houses',len(new))
