# the same spot in the photograph and in the game: cmp.py views K016,G118,... -> prints VIEWS; cmp.py sheet K016,... out.jpg
import sys,json,math,numpy as np
S='/tmp/claude-0/s/512271166213/scratchpad/'; ks=sys.argv[2].split(','); pos={l.split()[0]:list(map(float,l.split()[1:])) for l in open(S+'sam4/hs/sv/pos.txt')}
if sys.argv[1]=='views':
    n=json.load(open(S+'sam4/gameD/bin/net.json')); N=n['north']; L=n['land']; a=n['area']; w,d=int(a[2]-a[0]),int(a[3]-a[1]); g=np.memmap(S+'sam4/gameD/bin/net.bin','<f4','r',L['nx']*L['nz']*4+2*w*d,(N['nz'],N['nx']))
    o=['haykal -94 281 -94 -30 281']
    for k in ks:
        la,lo,f,h=pos[k]; x=(lo-66.9660)*85707.86; z=(39.6530-la)*110990; y=float(g[round((z-N['z0'])/N['step']),round((x-N['x0'])/N['step'])]); r=math.radians(h); o.append(f'{k} {x:.1f} {y+2.6:.1f} {z:.1f} {x+30*math.sin(r):.1f} {y+2.6+3.6:.1f} {z-30*math.cos(r):.1f}')
    print(';'.join(o))
else:
    import cv2
    R=[]
    for k in ks:
        p=cv2.imread(S+f'sam4/hs/sv/{k}.jpg'); g=cv2.imread(S+f'sam/shots/{k}.jpg')
        if p is None or g is None: print('missing',k); continue
        p=cv2.resize(p[58:532],(590,280)); H,W=g.shape[:2]; g=cv2.resize(g[int(H*.08):int(H*.08)+int(W*.474)],(590,280)); cv2.putText(p,k,(8,268),0,.8,(0,255,255),2); R.append(np.hstack([p,g]))
    if len(R)%2: R.append(np.zeros_like(R[0]))
    cv2.imwrite(S+'sam4/pv/'+sys.argv[3],np.vstack([np.hstack([R[i],np.full((280,10,3),90,np.uint8),R[i+1]]) for i in range(0,len(R),2)]))
