import json,numpy as np
from scipy.spatial import cKDTree
import os; g=os.environ['WORK']+'/'; V={}
for d,i,ox,oy,oz,n,m in json.load(open(g+'idx.json')): V.setdefault(d,[]).append(np.fromfile(f'{g}{d}_{i}.bin',np.float32,n*3).reshape(-1,3)+np.array([ox,oy,oz],np.float32))
out={}
for d in V:
    t=cKDTree(np.concatenate(V[d])); m=json.load(open(f'{g}more_{d}.json')); s=np.array(m['seats']).reshape(-1,4); p=np.array(m['posts']).reshape(-1,3)
    ns=np.array([len(x) for x in t.query_ball_point(s[:,:3]+[0,.25,0],.75)]); np_=np.array([len(x) for x in t.query_ball_point(p+[0,1.4,0],1.6)]); print(d,'seats',len(s),'without bench',(ns<8).sum(),'posts',len(p),'without post',(np_<4).sum()); out[d]={'seats':np.where(ns<8)[0].tolist(),'posts':np.where(np_<4)[0].tolist()}
json.dump(out,open(g+'seatsout.json','w'))
