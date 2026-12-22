# Reads a downloaded glTF scene into plain numpy pieces (one per mesh primitive, in world space) and writes GLBs.
import json, os, struct, hashlib
import numpy as np
CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}
NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def quat(q):
    x,y,z,w=np.asarray(q,float)/np.linalg.norm(q)
    return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
def local(n):
    if 'matrix' in n: return np.array(n['matrix'],float).reshape(4,4).T
    M=np.eye(4); M[:3,:3]=quat(n.get('rotation',[0,0,0,1]))*np.array(n.get('scale',[1,1,1]),float); M[:3,3]=n.get('translation',[0,0,0]); return M
class Piece:                      # triangles of one material under one node
    __slots__=('node','mat','P','N','UV','UV1','C','I','tag','role')
class Scene:
    def __init__(s,path):
        s.dir=os.path.dirname(path); raw=open(path,'rb').read()
        if raw[:4]==b'glTF':                                    # one file with everything in it
            n=int.from_bytes(raw[12:16],'little'); s.g=json.loads(raw[20:20+n]); s.buf=[raw[28+n:]]
        else: s.g=json.loads(raw); s.buf=[open(os.path.join(s.dir,b['uri']),'rb').read() for b in s.g.get('buffers',[])]
        g=s.g
        s.mats=[dict(m) for m in g.get('materials',[])]; s.pieces=[]; s.path={}; s.W={}
        def go(i,M,p):
            n=g['nodes'][i]; s.W[i]=M@local(n); s.path[i]=p+'/'+n.get('name','')
            for c in n.get('children',[]): go(c,s.W[i],s.path[i])
        for r in g['scenes'][g.get('scene',0)]['nodes']: go(r,np.eye(4),'')
        s.lines=0
        for i in s.W:
            n=g['nodes'][i]
            if 'mesh' not in n: continue
            for p in g['meshes'][n['mesh']]['primitives']: s.add(i,n,p)
    def view(s,i,off,ct,nc,count):
        v=s.g['bufferViews'][i]; b=s.buf[v['buffer']]; dt=np.dtype(CT[ct]); o=v.get('byteOffset',0)+off; st=v.get('byteStride',0) or dt.itemsize*nc
        if st==dt.itemsize*nc: return np.frombuffer(b,dt,count*nc,o).reshape(count,nc)
        r=np.frombuffer(b,np.uint8,(count-1)*st+dt.itemsize*nc,o); ix=np.arange(count)[:,None]*st+np.arange(dt.itemsize*nc); return np.frombuffer(r[ix].tobytes(),dt).reshape(count,nc)
    def acc(s,i):
        a=s.g['accessors'][i]; nc=NC[a['type']]; ct=a['componentType']
        d=s.view(a['bufferView'],a.get('byteOffset',0),ct,nc,a['count']) if 'bufferView' in a else np.zeros((a['count'],nc),CT[ct])
        if 'sparse' in a:
            sp=a['sparse']; d=d.copy(); k=s.view(sp['indices']['bufferView'],sp['indices'].get('byteOffset',0),sp['indices']['componentType'],1,sp['count'])[:,0]
            d[k]=s.view(sp['values']['bufferView'],sp['values'].get('byteOffset',0),ct,nc,sp['count'])
        if a.get('normalized') and ct!=5126: d=np.maximum(d.astype(np.float32)/np.iinfo(CT[ct]).max,-1.0)
        return d
    def add(s,i,n,p):
        mode=p.get('mode',4)
        if mode in (0,1,2,3): s.lines+=1; return
        at=p['attributes']; q=Piece(); q.node=i; q.mat=p.get('material',-1); q.tag=''
        P=s.acc(at['POSITION']).astype(np.float64); N=s.acc(at['NORMAL']).astype(np.float64) if 'NORMAL' in at else None
        q.UV=s.acc(at['TEXCOORD_0']).astype(np.float32) if 'TEXCOORD_0' in at else None
        q.UV1=s.acc(at['TEXCOORD_1']).astype(np.float32) if 'TEXCOORD_1' in at else None
        q.C=s.acc(at['COLOR_0']).astype(np.float32) if 'COLOR_0' in at else None
        if q.C is not None and q.C.shape[1]==3: q.C=np.hstack([q.C,np.ones((len(q.C),1),np.float32)])
        I=s.acc(p['indices'])[:,0].astype(np.int64) if 'indices' in p else np.arange(len(P))
        if mode==5: t=np.stack([I[:-2],I[1:-1],I[2:]],1); t[1::2]=t[1::2][:,[1,0,2]]; I=t
        elif mode==6: I=np.stack([np.full(len(I)-2,I[0]),I[1:-1],I[2:]],1)
        else: I=I[:len(I)//3*3].reshape(-1,3)
        M=s.W[i]
        if 'skin' in n and 'JOINTS_0' in at:
            sk=s.g['skins'][n['skin']]; J=s.acc(at['JOINTS_0']).astype(int); w=s.acc(at['WEIGHTS_0']).astype(float); w=w/np.maximum(w.sum(1,keepdims=True),1e-9)
            B=s.acc(sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1).astype(float) if 'inverseBindMatrices' in sk else np.tile(np.eye(4),(len(sk['joints']),1,1))
            T=np.stack([s.W[j]@B[k] for k,j in enumerate(sk['joints'])]); A=np.einsum('vk,vkij->vij',w,T[J])
            P=np.einsum('vij,vj->vi',A[:,:3,:3],P)+A[:,:3,3]; N=np.einsum('vij,vj->vi',A[:,:3,:3],N) if N is not None else None
        else:
            R=M[:3,:3]; P=P@R.T+M[:3,3]
            if N is not None: N=N@np.linalg.inv(R)
            if np.linalg.det(R)<0: I=I[:,::-1]
        # degenerate triangles are nothing to draw
        a,b,c=P[I[:,0]],P[I[:,1]],P[I[:,2]]; cr=np.cross(b-a,c-a); ok=np.linalg.norm(cr,axis=1)>1e-14; I=I[ok]
        if not len(I): return
        if N is None:                                          # as the format asks: flat shaded
            cr=cr[ok]/np.linalg.norm(cr[ok],axis=1)[:,None]; k=I.reshape(-1); P=P[k]; N=np.repeat(cr,3,0)
            for f in ('UV','UV1','C'):
                v=getattr(q,f)
                if v is not None: setattr(q,f,v[k])
            I=np.arange(len(k)).reshape(-1,3)
        q.P=P; q.N=(N/np.maximum(np.linalg.norm(N,axis=1),1e-12)[:,None]).astype(np.float32); q.I=I; s.pieces.append(q)
    def image_file(s,t):                                       # texture index -> file on disk (or None) and the sampler
        x=s.g['textures'][t]; src=x.get('source',x.get('extensions',{}).get('EXT_texture_webp',{}).get('source')); im=s.g['images'][src]
        return (src,os.path.join(s.dir,im['uri']) if 'uri' in im else None,s.g.get('samplers',[{}])[x['sampler']] if 'sampler' in x else {})
def pick(q,ix):                                                # some triangles of a piece as a piece of its own
    r=Piece(); r.node,r.mat,r.tag,r.role=q.node,q.mat,q.tag,getattr(q,'role',None); u,inv=np.unique(q.I[ix],return_inverse=True); r.I=inv.reshape(-1,3); r.P=q.P[u]; r.N=q.N[u]
    for f in ('UV','UV1','C'): v=getattr(q,f); setattr(r,f,None if v is None else v[u])
    return r
class Writer:
    def __init__(s): s.bin=bytearray(); s.g=dict(asset=dict(version='2.0'),scene=0,scenes=[dict(nodes=[])],nodes=[],meshes=[],accessors=[],bufferViews=[],materials=[],textures=[],images=[],samplers=[])
    def blob(s,b,target=None):
        while len(s.bin)%4: s.bin.append(0)
        v=dict(buffer=0,byteOffset=len(s.bin),byteLength=len(b)); s.bin+=b
        if target: v['target']=target
        s.g['bufferViews'].append(v); return len(s.g['bufferViews'])-1
    def acc(s,a,ty,idx=False):
        a=np.ascontiguousarray(a); d=dict(bufferView=s.blob(a.tobytes(),34963 if idx else 34962),componentType={np.dtype('f4'):5126,np.dtype('u4'):5125,np.dtype('u2'):5123}[a.dtype],count=len(a),type=ty)
        if ty=='VEC3' and not idx: d['min']=[float(x) for x in a.min(0)]; d['max']=[float(x) for x in a.max(0)]
        s.g['accessors'].append(d); return len(s.g['accessors'])-1
    def mesh(s,name,prims):                                    # prims: list of (material, dict of arrays, I)
        out=[]
        for m,A,I in prims:
            at={}
            for k,ty in (('POSITION','VEC3'),('NORMAL','VEC3'),('TEXCOORD_0','VEC2'),('TEXCOORD_1','VEC2'),('COLOR_0','VEC4')):
                if A.get(k) is not None: at[k]=s.acc(A[k].astype(np.float32),ty)
            n=len(A['POSITION']); out.append(dict(attributes=at,indices=s.acc(I.reshape(-1).astype(np.uint16 if n<65535 else np.uint32),'SCALAR',True),material=m))
        s.g['meshes'].append(dict(name=name,primitives=out)); return len(s.g['meshes'])-1
    def node(s,name,mesh,at=None,extra=None,turn=None):
        n=dict(name=name,mesh=mesh)
        if turn is not None: n['rotation']=[float(x) for x in turn]
        if at is not None: n['translation']=[float(x) for x in at]
        if extra: n['extras']=extra
        s.g['nodes'].append(n); s.g['scenes'][0]['nodes'].append(len(s.g['nodes'])-1)
    def save(s,path):
        g={k:v for k,v in s.g.items() if v!=[]}; g['buffers']=[dict(byteLength=len(s.bin))]; ex=set()
        def walk(o):
            if isinstance(o,dict):
                for k,v in o.items():
                    if k=='extensions': ex.update(v)
                    walk(v)
            elif isinstance(o,list):
                for v in o: walk(v)
        walk(g)
        if ex: g['extensionsUsed']=sorted(ex)
        j=json.dumps(g,separators=(',',':')).encode(); j+=b' '*(-len(j)%4)
        while len(s.bin)%4: s.bin.append(0)
        with open(path,'wb') as f: f.write(struct.pack('<4sII',b'glTF',2,12+8+len(j)+8+len(s.bin))); f.write(struct.pack('<II',len(j),0x4E4F534A)); f.write(j); f.write(struct.pack('<II',len(s.bin),0x004E4942)); f.write(s.bin)
