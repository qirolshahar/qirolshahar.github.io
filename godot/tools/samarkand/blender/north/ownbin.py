# the underpasses and the station -> bin/own.json, own.bin
import pickle,json,numpy as np
S='/tmp/claude-0/s/512271166213/scratchpad/sam4/'; UJ={u['name']:u for u in json.load(open(S+'out/under.json'))}; O=S+'game/bin/'; B=open(O+'own.bin','wb'); T=[]
def put(a): b=np.ascontiguousarray(a).tobytes(); o=B.tell(); B.write(b); return [o,len(b)]
for f in('under','station','rail'):
    d=pickle.load(open(S+f'out/{f}.pkl','rb'))
    for o in(d if isinstance(d,list) else [d]):
        c=np.round((o['v'].min(0)+o['v'].max(0))/2*[1,0,1]); q=np.concatenate([np.clip(o['layer'],0,255)[:,None],np.clip(o['tint']*255+.5,0,255)],1).astype(np.uint8)
        if o['name'] in UJ and (o['layer']==100).any():      # the tiles of the clad walls are counted from the street up
            u=UJ[o['name']]; from_=np.array(u['p'])[:,:2]; m=np.where(o['layer']==100)[0]; j=((o['v'][m][:,None,[0,2]]-from_[None])**2).sum(-1).argmin(1); o['uv'][m,1]=o['v'][m,1]-np.array(u['y'])[j]; print('wall',o['uv'][m,1].min().round(2),o['uv'][m,1].max().round(2))
        t=o['v'][o['f'][o['solid']]].reshape(-1,3)-c
        T.append(dict(name=o['name'],o=[float(x) for x in c],kind='own',p=put((o['v']-c).astype('<f4')),n=put(o['n'].astype('<f4')),uv=put(o['uv'].astype('<f4')),uv2=put(o['l2'].astype('<f4')),col=put(q),i=put(o['f'].astype('<i4')),solid=put(t.astype('<f4')),
            lamps=[[float(x) for x in l[:3]] for l in o['lamps']],size=[int(x) for x in o['size']]))
        for k in('night','net'):
            if o.get(k): T[-1][k]=True
        if 'plinth' in o: T[-1]['plinth']=json.loads(json.dumps(o['plinth'],default=float))
        print(o['name'],len(o['v']),len(t)//3)
json.dump(T,open(O+'own.json','w'))
