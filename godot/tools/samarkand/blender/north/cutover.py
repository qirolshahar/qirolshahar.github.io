# cutover.py GAME/bin : ground and road paint of the strip that lie past the border z -980 go, the town has its own there
# (two grounds at one height flicker, and the strip's light map does not reach there: black patches)
import json,sys,numpy as np
B=sys.argv[1]+'/'; d=json.load(open(B+'city.json')); f=np.fromfile(B+'city.bin',np.uint8); Z=-979.9; n={}; P=[]
get=lambda r,t,w:np.frombuffer(f[r[0]:r[0]+r[1]].tobytes(),t).reshape(-1,w)
for p in d['parts']:
    if p['kind'] in('ground','edge','paint'):
        v=get(p['p'],'<f4',3); i=get(p['i'],'<u4',3); keep=v[i][:,:,2].mean(1)+p['o'][2]<Z
        if not keep.all():
            n[p['kind']]=n.get(p['kind'],0)+int((~keep).sum()); q=i[keep]; f[p['i'][0]:p['i'][0]+q.nbytes]=np.frombuffer(q.tobytes(),np.uint8); p['i'][1]=q.nbytes; p['nt']=len(q)
            if not len(q): continue
    elif p['kind']=='solid':
        v=get(p['ground'],'<f4',9); keep=v[:,[2,5,8]].mean(1)+p['o'][2]<Z
        if not keep.all(): n['solid']=n.get('solid',0)+int((~keep).sum()); q=v[keep]; f[p['ground'][0]:p['ground'][0]+q.nbytes]=np.frombuffer(q.tobytes(),np.uint8); p['ground'][1]=q.nbytes; p['ng']=len(q)
    P.append(p)
print('gone',n,'pieces',len(d['parts']),'->',len(P)); d['parts']=P; f.tofile(B+'city.bin'); json.dump(d,open(B+'city.json','w'))
