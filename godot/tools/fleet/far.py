#!/usr/bin/env python3
"""Far copies of the cars, first half: what can be seen of a car from outside, with the colour of its pictures at every
corner, thinned to about 9 000 triangles. Read by tools/make_car_proxies.gd, which writes cars_far/NAME.res.
  python3 tools/fleet/far.py OUTDIR [NAME ...]          needs numpy, Pillow, gcc and node with meshoptimizer (NODE_PATH)
The alpha of a corner says what it belongs to: 1.0 a colour of its own, 0.75 the same but glossy (a wrapped or printed body),
0.7 glass, 0.9 bare metal, 0.5 the car's paint, 0.25 a tail lamp, 0.1 a headlight."""
import sys, os, io, ctypes, subprocess, json, numpy as np
from PIL import Image
HERE=os.path.dirname(os.path.abspath(__file__)); ROOT=os.path.dirname(os.path.dirname(HERE)); sys.path.insert(0,HERE)
import gltf
TRIS=9000
def lib(tmp):
    so=os.path.join(tmp,'far.so'); subprocess.check_call(['gcc','-O3','-march=native','-shared','-fPIC',HERE+'/far.c','-o',so,'-lm'])
    L=ctypes.CDLL(so); return L
def eyes():
    d=[]
    for el,n in ((0,16),(14,16),(32,12),(58,8)):
        for k in range(n): a=2*np.pi*(k+0.5*(el==14))/n; e=np.radians(el); d.append((np.cos(e)*np.cos(a),np.sin(e),np.cos(e)*np.sin(a)))
    d.append((0.02,1,0.02)); d=np.array(d,np.float32); return d/np.linalg.norm(d,axis=1)[:,None]
def lin(c): c=np.asarray(c,float); return np.where(c<=0.04045,c/12.92,((c+0.055)/1.055)**2.4)
def enc(c): c=np.clip(c,0,1); return np.where(c<=0.0031308,c*12.92,1.055*c**(1/2.4)-0.055)
def picture(s,i):
    g=s.g; t=g['textures'][i]; k=t.get('source',t.get('extensions',{}).get('EXT_texture_webp',{}).get('source')); im=g['images'][k]
    if 'uri' in im: a=Image.open(os.path.join(s.dir,im['uri']))
    else: v=g['bufferViews'][im['bufferView']]; o=v.get('byteOffset',0); a=Image.open(io.BytesIO(s.buf[v['buffer']][o:o+v['byteLength']]))
    a=a.convert('RGBA'); w,h=a.size; q=256.0/max(w,h)          # what a few centimetres of the car average to
    if q<1: a=a.resize((max(1,int(w*q)),max(1,int(h*q))),Image.BOX)
    return np.asarray(a,float)/255
def split(P,A,I,most):
    """cuts long edges in half until none is longer than most"""
    for _ in range(7):
        e=np.stack([np.linalg.norm(P[I[:,k]]-P[I[:,(k+1)%3]],axis=1) for k in range(3)],1); k=e.argmax(1); big=e.max(1)>most
        if not big.any(): break
        T=I[big]; k=k[big]; r=np.arange(len(T)); a,b,c=T[r,k],T[r,(k+1)%3],T[r,(k+2)%3]; key=np.sort(np.stack([a,b],1),1); u,inv=np.unique(key,axis=0,return_inverse=True); inv=inv.reshape(-1)
        m=len(P)+inv; P=np.vstack([P,0.5*(P[u[:,0]]+P[u[:,1]])]); A=np.vstack([A,0.5*(A[u[:,0]]+A[u[:,1]])])
        # an edge is halved in every triangle that has it, or cracks would open: only the longest edges of both sides agree often enough from afar
        I=np.vstack([I[~big],np.stack([a,m,c],1),np.stack([m,b,c],1)])
    return P,A,I
def one(name,out,L):
    s=gltf.Scene(ROOT+'/assets/vehicles/'+name+'.glb'); pics={}; TOP=max(p.P[:,1].max() for p in s.pieces); V=[];K=[];T=[]; base=0
    for p in s.pieces:
        m=s.mats[p.mat]; nm=m['name'].split('#')[0]; b=m.get('pbrMetallicRoughness',{}); f=b.get('baseColorFactor',[1,1,1,1]); rough=b.get('roughnessFactor',1.0); low=nm.lower(); clear=m.get('alphaMode')=='BLEND'; wheel=any(x.startswith('W_') for x in s.path[p.node].split('/'))
        glass='glass' in low and 'mirror' not in low
        t=b.get('baseColorTexture'); P,N,I=p.P,p.N,p.I; UV=p.UV if p.UV is not None else np.zeros((len(P),2),np.float32)
        A=np.hstack([N,UV])
        if t is not None and not glass and nm[:5]!='Plain': P,A,I=split(P,A,I,0.14)
        c=np.tile(lin(f[:3]),(len(P),1)); keep=None
        if t is not None:
            if t['index'] not in pics: pics[t['index']]=picture(s,t['index'])
            a=pics[t['index']]; h,w=a.shape[:2]; uv=A[:,3:5]%1.0; q=a[np.minimum((uv[:,1]*h).astype(int),h-1),np.minimum((uv[:,0]*w).astype(int),w-1)]; c=c*lin(q[:,:3])
            e=m.get('emissiveTexture')
            if e is not None:                                              # some bodies wear their colour as a glow
                if e['index'] not in pics: pics[e['index']]=picture(s,e['index'])
                g=pics[e['index']]; h,w=g.shape[:2]; c=np.minimum(1,c+lin(g[np.minimum((uv[:,1]*h).astype(int),h-1),np.minimum((uv[:,0]*w).astype(int),w-1),:3])*lin(m.get('emissiveFactor',[1,1,1])))
            if clear or m.get('alphaMode')=='MASK': al=q[:,3]*f[3]; keep=al[I].mean(1)>0.3
        elif clear and not glass: keep=np.full(len(I),f[3]>0.25)
        kind=1.0; r_=b.get('metallicRoughnessTexture'); shiny=None
        if r_ is not None:                                              # which corners of it are bare metal
            if r_['index'] not in pics: pics[r_['index']]=picture(s,r_['index'])
            a=pics[r_['index']]; h,w=a.shape[:2]; uv=A[:,3:5]%1.0; q=a[np.minimum((uv[:,1]*h).astype(int),h-1),np.minimum((uv[:,0]*w).astype(int),w-1)]; shiny=(q[:,2]*b.get('metallicFactor',1.0)>0.6)&(q[:,1]*rough<0.6)
        if nm in('Body','Body_Alt') and t is None: kind=0.5; c[:]=1
        elif nm.startswith('Skin'): kind=0.75 if rough<0.5 or 'metallicRoughnessTexture' in b else 1.0
        elif nm.startswith('Lamp_Red'): kind=0.25; c=np.maximum(c*0.8,lin([0.36,0.03,0.03])) if not t else c
        elif nm.startswith('Lamp_White'): kind=0.1
        elif glass:
            kind=0.7; a=f[3] if clear else 1.0; dark=lin([0.055,0.07,0.085]); c=c*min(1,a)*0.55+dark*(1-0.5*a)
            if max(f[:3])-min(f[:3])>0.3: c=np.tile(lin(np.array(f[:3])*0.9),(len(P),1)); kind=0.25 if f[0]>2.5*max(f[1],f[2]) else 1.0      # the coloured lens of a lamp
        if 'metallicRoughnessTexture' not in b and b.get('metallicFactor',1.0)>0.7 and kind==1.0 and not glass: kind=0.9          # bare metal shows the street, which is darker than the sky
        if glass and f[3]<0.95 and clear and kind==0.7:                                  # the lens of a lamp is left out: what is behind it is what one sees
            from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
            _,w=np.unique(np.round(P/0.0015).astype(np.int64),axis=0,return_inverse=True); w=w.reshape(-1); m_=w.max()+1; _,l=connected_components(coo_matrix((np.ones(len(I)*2),(np.r_[w[I[:,0]],w[I[:,1]]],np.r_[w[I[:,1]],w[I[:,2]]])),shape=(m_,m_)),False); l=l[w]; hi=np.full(l.max()+1,-9.0); np.maximum.at(hi,l,P[:,1]); I=I[hi[l[I[:,0]]]>0.66*TOP]
        if keep is not None and not glass: I=I[keep]
        if not len(I): continue
        # paint is one colour in the shader: here only the shape
        V.append(np.hstack([P,A[:,:3],enc(c),np.where(shiny,.9,kind)[:,None] if kind==1.0 and shiny is not None else np.full((len(P),1),kind)])); T.append(I+base); K.append(np.full(len(I),wheel)); base+=len(P)
    V=np.vstack(V).astype(np.float32); T=np.vstack(T).astype(np.int32); K=np.concatenate(K); n0=len(T)
    d=eyes(); seen=np.zeros((len(T),2),np.int32); Q=np.ascontiguousarray(V[T][:,:,:3].reshape(-1),np.float32)
    L.look(Q.ctypes.data_as(ctypes.c_void_p),len(T),d.ctypes.data_as(ctypes.c_void_p),len(d),ctypes.c_float(0.0055),seen.ctypes.data_as(ctypes.c_void_p))
    hit=seen.sum(1); q=np.round(V[:,:3]/0.0015).astype(np.int64); u,w=np.unique(q,axis=0,return_inverse=True); w=w.reshape(-1); vis=np.zeros(len(u),bool); vis[w[T[hit>1]]]=True      # and the slivers between what was seen
    keep=(hit>1)|(vis[w[T]].sum(1)==3); area=0.5*np.linalg.norm(np.cross(V[T[:,1],:3]-V[T[:,0],:3],V[T[:,2],:3]-V[T[:,0],:3]),axis=1); keep&=(hit>0)|(area<2.5e-5)
    # screws, wires and letters: pieces that take up next to nothing in all the views together
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    e=w[T[keep]]; m=len(u); _,lab=connected_components(coo_matrix((np.ones(len(e)*2),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,2]])),shape=(m,m)),False); px=np.bincount(lab[e[:,0]],hit[keep],minlength=m); keep[np.nonzero(keep)[0]]=px[lab[e[:,0]]]>900
    # turned so that the side one sees is the front
    back=seen[:,1]>seen[:,0]; T=T[keep]; back=back[keep]; T[back]=T[back][:,::-1]; g=np.cross(V[T[:,1],:3]-V[T[:,0],:3],V[T[:,2],:3]-V[T[:,0],:3])
    F=V[T.reshape(-1)].copy(); g=np.repeat(g,3,0); turn=(F[:,3:6]*g).sum(1)<0; F[turn,3:6]*=-1
    # one corner where everything about it is nearly the same: flat-shaded sheet turns smooth, and neighbours of a picture agree
    _,w=np.unique(np.round(F[:,:3]/0.0015).astype(np.int64),axis=0,return_inverse=True); w=w.reshape(-1); o=np.argsort(w,kind='stable'); F=F[o]; w=w[o]
    for _ in range(2):
        n=F[:,3:6]/np.maximum(np.linalg.norm(F[:,3:6],axis=1),1e-9)[:,None]; c=F[:,6:9]; S=n.copy(); C=c.copy(); m=np.ones(len(F)); r=np.ones(len(F))
        for k in range(1,28):
            i=np.nonzero(w[:-k]==w[k:])[0]
            if not len(i): break
            j=i+k; a=(n[i]*n[j]).sum(1)>0.80; np.add.at(S,i[a],n[j[a]]); np.add.at(S,j[a],n[i[a]])
            a=(F[i,9]==F[j,9])&(np.abs(c[i]-c[j]).max(1)<0.12); np.add.at(C,i[a],c[j[a]]); np.add.at(C,j[a],c[i[a]]); np.add.at(r,i[a],1); np.add.at(r,j[a],1)
        F[:,3:6]=S; F[:,6:9]=C/r[:,None]
    F[:,3:6]/=np.maximum(np.linalg.norm(F[:,3:6],axis=1),1e-9)[:,None]; back=np.empty(len(o),int); back[o]=np.arange(len(o)); F=F[back]
    k=np.hstack([np.round(F[:,:3]/0.0015),np.round(F[:,3:6]*5),np.round(F[:,6:9]*20),np.round(F[:,9:]*100)]).astype(np.int64); _,a,b=np.unique(k,axis=0,return_index=True,return_inverse=True); b=b.reshape(-1); F=F[a]; I=b.reshape(-1,3).astype(np.uint32)
    I=I[(I[:,0]!=I[:,1])&(I[:,1]!=I[:,2])&(I[:,2]!=I[:,0])]
    raw=os.path.join(out,name); np.concatenate([np.array([len(F),len(I)],np.uint32).view(np.uint8),F.astype(np.float32).reshape(-1).view(np.uint8),I.reshape(-1).view(np.uint8)]).tofile(raw+'.raw')
    r=subprocess.check_output(['node',HERE+'/far.mjs',raw+'.raw',raw+'.far',str(TRIS)]).decode().strip(); os.remove(raw+'.raw'); return '%-32s %7d seen %6d -> %s'%(name,n0,len(I),r)
if __name__=='__main__':
    out=sys.argv[1]; os.makedirs(out,exist_ok=True); L=lib(out); names=sys.argv[2:] or sorted(f[:-4] for f in os.listdir(ROOT+'/assets/vehicles') if f.endswith('.glb'))
    for n in names: print(one(n,out,L),flush=True)
