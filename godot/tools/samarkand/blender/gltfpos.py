import json,numpy as np,os
def load(d):
    """all triangles of a gltf: positions (world, y up), uv, index, per primitive with its material"""
    g=json.load(open(d+'/scene.gltf')); B=[np.memmap(d+'/'+b['uri'],np.uint8,'r') for b in g['buffers']]
    def acc(i):
        a=g['accessors'][i]; v=g['bufferViews'][a['bufferView']]; t={5126:np.float32,5125:np.uint32,5123:np.uint16,5121:np.uint8}[a['componentType']]; n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
        o=v.get('byteOffset',0)+a.get('byteOffset',0); st=v.get('byteStride') or n*np.dtype(t).itemsize
        r=np.lib.stride_tricks.as_strided(np.frombuffer(B[v['buffer']],np.uint8,count=st*(a['count']-1)+n*np.dtype(t).itemsize,offset=o),(a['count'],n*np.dtype(t).itemsize),(st,1))
        return np.ascontiguousarray(r).view(t).reshape(a['count'],n)
    out=[]
    def walk(i,M):
        n=g['nodes'][i]
        if 'matrix' in n: L=np.array(n['matrix'],float).reshape(4,4).T
        else:
            L=np.eye(4); 
            if 'rotation' in n:
                x,y,z,w=n['rotation']; L[:3,:3]=[[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]]
            if 'scale' in n: L[:3,:3]=L[:3,:3]*np.array(n['scale'])
            if 'translation' in n: L[:3,3]=n['translation']
        M=M@L
        if 'mesh' in n:
            for p in g['meshes'][n['mesh']]['primitives']:
                P=acc(p['attributes']['POSITION']); P=(P@M[:3,:3].T+M[:3,3]).astype(np.float32)
                out.append((P,acc(p['attributes']['TEXCOORD_0']),acc(p['indices']).reshape(-1,3),p.get('material',0)))
        for c in n.get('children',[]): walk(c,M)
    for r in g['scenes'][g.get('scene',0)]['nodes']: walk(r,np.eye(4))
    im=[g['images'][g['textures'][m['pbrMetallicRoughness']['baseColorTexture']['index']]['source']]['uri'] if 'baseColorTexture' in m.get('pbrMetallicRoughness',{}) else None for m in g['materials']]
    return out,im
