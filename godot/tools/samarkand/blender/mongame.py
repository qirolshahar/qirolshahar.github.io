# the rebuilt monuments for the game: shapes (mon.json, mon.bin) and the sheet of their tiles. usage: mongame.py W MODELS [shapes,tiles]
import sys,json,numpy as np
from PIL import Image
sys.path.insert(0,sys.argv[1]+'/py'); from monkit import LAY
W,O=sys.argv[1:3]; WHAT=(sys.argv[3] if len(sys.argv)>3 else 'shapes,tiles').split(',')
if 'shapes' in WHAT:
    B=open(W+'/game/bin/mon.bin','wb'); T_=[]
    def put(a): a=np.ascontiguousarray(a); o=B.tell(); B.write(a.tobytes()); return [o,a.nbytes]
    NM=dict(regA='registan',regB='registan',goramir='goramir',bibixonim='bibixonim',eski='eski')
    for s,n in enumerate(('regA','regB','goramir','bibixonim','eski')):
        q=np.load(f'{W}/out/new_{n}.npz')
        for g in np.unique(q['G']):
            t=q['T'][q['G']==g]; u,i=np.unique(t,return_inverse=True); i=i.reshape(-1,3); v=q['V'][u]; o=np.array([(v[:,0].min()+v[:,0].max())/2,0,(v[:,2].min()+v[:,2].max())/2]); c=np.empty((len(u),4),np.uint8); c[:,:3]=np.clip(q['C'][u]/1.5*255,0,255).round(); c[:,3]=q['K'][u]
            T_.append(dict(kind='mon',mon=NM[n],sheet=s,o=o.tolist(),p=put((v-o).astype('<f4')),n=put(q['N'][u].astype('<f4')),uv=put(q['UV'][u].astype('<f4')),uv2=put(q['L'][u].astype('<f4')),col=put(c),i=put(i.astype('<i4')),nv=len(u),nt=len(i))); print(n,g,len(u),len(i),'uv',np.abs(q['UV'][u]).max().round(1))
    B.close(); json.dump(dict(parts=T_),open(W+'/game/bin/mon.json','w')); print('triangles',sum(p['nt'] for p in T_))
if 'tiles' in WHAT:
    o=np.zeros((4*1024,6*1024,4),np.uint8)
    for i,l in enumerate(LAY): a=np.asarray(Image.open(f'{W}/mont/{l}.png').convert('RGBA')); o[i//6*1024:(i//6+1)*1024,i%6*1024:(i%6+1)*1024]=a
    Image.fromarray(o).save(O+'/mon.webp',quality=90,method=4,exact=True,alpha_quality=80); import os; print('mon.webp',os.path.getsize(O+'/mon.webp')//1000,'KB',len(LAY))
