#!/usr/bin/env python3
"""Assemble selected original CC0 Poly Haven apartment-facade modules.

Usage: python build_real_facades.py SOURCE_DIRECTORY OUT.glb OUT_PARTS_DIR
SOURCE_DIRECTORY contains the official 1K glTF and bin, textures/1K ARM,
and optional matching official 2K diffuse and normal textures. Geometry is retained; only mathematically redundant flat wall regions are
retriangulated, with original boundary, normals, UVs and area verified.
The original curved reveals, trim and window geometry are unchanged.
Requires NumPy and SciPy for the offline preparation (not at game runtime).
The ceramic tile panel is newly modeled from the documented Bukhara motif.
"""
import json,struct,numpy as np,gzip,hashlib,math,collections
from scipy.spatial import Delaunay
from pathlib import Path
import sys
root=Path(sys.argv[1])
def glb(j,b,path):
 j['buffers']=[{'byteLength':len(b)}];raw=json.dumps(j,separators=(',',':')).encode();raw+=b' '*((-len(raw))%4);b+=bytes((-len(b))%4)
 path.write_bytes(struct.pack('<III',0x46546c67,2,28+len(raw)+len(b))+struct.pack('<II',len(raw),0x4e4f534a)+raw+struct.pack('<II',len(b),0x004e4942)+b)
def rebuild(r,src,fn):
 j=json.load(open(r/src));orig=(r/j['buffers'][0]['uri']).read_bytes()
 def read(i):
  a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];return np.frombuffer(orig,dtype={5125:'<u4',5126:'<f4',5123:'<u2'}[a['componentType']],count=a['count']*{'VEC2':2,'VEC3':3,'VEC4':4,'SCALAR':1}[a['type']],offset=v.get('byteOffset',0)+a.get('byteOffset',0))
 b=bytearray();views=[];access=[]
 def add(v,typ,index=False):
  v=np.ascontiguousarray(v,dtype='<u4' if index else '<f4');off=len(b);b.extend(v.tobytes());b.extend(bytes((-len(b))%4));vid=len(views);views.append({'buffer':0,'byteOffset':off,'byteLength':v.nbytes,'target':34963 if index else 34962});aid=len(access);access.append({'bufferView':vid,'componentType':5125 if index else 5126,'count':len(v),'type':typ,'min':np.min(v,axis=0).reshape(-1).tolist(),'max':np.max(v,axis=0).reshape(-1).tolist()});return aid
 mats=j['materials'];meshes,nodes,keep=fn(j,read,add)
 # Keep only materials/textures/images needed by the actual selected meshes.
 imap={};tmap={};mmap={};newm=[];newt=[];newi=[]
 def tex(t):
  old=t['index']
  if old not in tmap:
   tex=j['textures'][old].copy();imgnum=tex['source']
   if imgnum not in imap:
    img=j['images'][imgnum].copy();data=(r/img.pop('uri')).read_bytes();i=len(views);off=len(b);b.extend(data);b.extend(bytes((-len(b))%4));views.append({'buffer':0,'byteOffset':off,'byteLength':len(data)});img['bufferView']=i;imap[imgnum]=len(newi);newi.append(img)
   tex['source']=imap[imgnum];tmap[old]=len(newt);newt.append(tex)
  t['index']=tmap[old]
 for i in sorted(keep):
  mat=json.loads(json.dumps(mats[i]));pbr=mat.get('pbrMetallicRoughness',{})
  for k in ['baseColorTexture','metallicRoughnessTexture']:
   if k in pbr:tex(pbr[k])
  for k in ['normalTexture','occlusionTexture','emissiveTexture']:
   if k in mat:tex(mat[k])
  mmap[i]=len(newm);newm.append(mat)
 for mesh in meshes:
  for p in mesh['primitives']:p['material']=mmap[p['material']]
 j['materials']=newm;j['textures']=newt;j['images']=newi;j['nodes']=nodes;j['meshes']=meshes;j['scenes']=[{'name':'Selected CC0 models','nodes':list(range(len(nodes)))}];j['scene']=0;j['accessors']=access;j['bufferViews']=views
 return j,b

def exact_large_wall(p,read):
    """Reduce a purely planar, affine-UV wall ring without approximating a single detail.
    The original window aperture is extracted from actual boundary edges. Retriangulation
    uses the same four outer and four inner corner locations, and the original affine UVs.
    Fail closed if the upstream source no longer has this exact topology.
    """
    v=read(p['attributes']['POSITION']).reshape(-1,3)
    uv=read(p['attributes']['TEXCOORD_0']).reshape(-1,2)
    nor=read(p['attributes']['NORMAL']).reshape(-1,3)
    ix=read(p['indices']).reshape(-1,3)
    assert np.max(np.abs(v[:,2]))<1e-5 and np.max(np.abs(nor-[0,0,1]))<1e-5
    assert set(p['attributes'])=={'POSITION','NORMAL','TEXCOORD_0'}
    mat=np.c_[v[:,:2],np.ones(len(v))]
    fit=np.linalg.lstsq(mat,uv,rcond=None)[0]
    err=np.max(np.abs(mat@fit-uv)); assert err<1e-5
    points,inv=np.unique(np.round(v,5),axis=0,return_inverse=True)
    edges=collections.Counter(tuple(sorted((a,b))) for tri in inv[ix] for a,b in zip(tri,np.roll(tri,1)))
    adj=collections.defaultdict(list)
    for (a,b),count in edges.items():
        if count==1: adj[a].append(b);adj[b].append(a)
    assert all(len(neighbors)==2 for neighbors in adj.values())
    loops=[];seen=set()
    for a in adj:
        if a in seen:continue
        loop=[a];old=-1;cur=a
        while True:
            nxt=next(b for b in adj[cur] if b!=old)
            if nxt==a:break
            assert nxt not in loop
            loop.append(nxt);old,cur=cur,nxt
        seen.update(loop);pts=points[loop,:2]
        prev=pts-np.roll(pts,1,axis=0);nxt=np.roll(pts,-1,axis=0)-pts
        corners=pts[np.abs(prev[:,0]*nxt[:,1]-prev[:,1]*nxt[:,0])>1e-6]
        assert len(corners)==4
        lo=corners.min(0); hi=corners.max(0)
        assert set(map(tuple,corners))=={(lo[0],lo[1]),(lo[0],hi[1]),(hi[0],lo[1]),(hi[0],hi[1])}
        loops.append((lo,hi))
    assert len(loops)==2
    loops.sort(key=lambda r:float(np.prod(r[1]-r[0])),reverse=True)
    (lo,hi),(hole_lo,hole_hi)=loops
    assert np.all(hole_lo>lo) and np.all(hole_hi<hi)
    x0,y0=lo;x1,y1=hi;a,b=hole_lo;c,d=hole_hi
    strips=[(x0,y0,a,y1),(c,y0,x1,y1),(a,y0,c,b),(a,d,c,y1)]
    vv=[];inds=[]
    for l,b,r,t in strips:
        k=len(vv);vv.extend([(l,b,0),(r,b,0),(r,t,0),(l,t,0)])
        inds.extend([k,k+1,k+2,k,k+2,k+3])
    vv=np.asarray(vv);inds=np.asarray(inds,dtype=np.uint32)
    old_tri=v[ix];new_tri=vv[inds.reshape(-1,3)]
    def area(t):return np.abs(np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0])[:,2]).sum()*0.5
    assert abs(area(old_tri)-area(new_tri))<2e-5
    print('EXACT PLANAR WALL',len(ix),'->',len(inds)//3,'triangles, UV error',err,'area',area(new_tri),'original aperture',hole_lo,hole_hi)
    return {'POSITION':vv,'NORMAL':np.tile([0,0,1],(len(vv),1)),'TEXCOORD_0':np.c_[vv[:,:2],np.ones(len(vv))]@fit},inds


def exact_planar_region(p,read,name):
    """Retriangulate strictly planar, affine-UV plaster only; preserve every seam point.
    Curved relief, reveals, rounded corners and their original triangles remain untouched.
    Check boundary-edge equality and source area before accepting the new index set.
    """
    v=read(p['attributes']['POSITION']).reshape(-1,3)
    uv=read(p['attributes']['TEXCOORD_0']).reshape(-1,2)
    nor=read(p['attributes']['NORMAL']).reshape(-1,3)
    ix=read(p['indices']).reshape(-1,3)
    planar=(np.abs(v[:,2])<1e-5)&(np.abs(nor[:,2]-1)<1e-4)
    mask=np.all(planar[ix],axis=1); ids=np.unique(ix[mask]); affine=np.c_[v[ids,:2],np.ones(len(ids))]
    err=np.abs(affine@np.linalg.lstsq(affine,uv[ids],rcond=None)[0]-uv[ids]).max(); assert err<1e-5
    points,first,inv=np.unique(np.round(v[ids],5),axis=0,return_index=True,return_inverse=True)
    original=ids[first]; lookup=np.full(len(v),-1,dtype=np.int32); lookup[ids]=inv
    edges=collections.Counter(tuple(sorted((a,b))) for t in lookup[ix[mask]] for a,b in zip(t,np.roll(t,1)))
    adj=collections.defaultdict(list)
    for (a,b),count in edges.items():
        if count==1:adj[a].append(b);adj[b].append(a)
    assert all(len(n)==2 for n in adj.values())
    loops=[];seen=set()
    for a in adj:
        if a in seen:continue
        loop=[a];old=-1;cur=a
        while True:
            nxt=next(b for b in adj[cur] if b!=old)
            if nxt==a:break
            assert nxt not in loop
            loop.append(nxt);old,cur=cur,nxt
        seen.update(loop);loops.append(original[loop])
    def polygon_area(poly):return .5*abs(np.sum(poly[:,0]*np.roll(poly[:,1],-1)-poly[:,1]*np.roll(poly[:,0],-1)))
    loops.sort(key=lambda ids:polygon_area(v[ids,:2]),reverse=True)
    corners=np.concatenate(loops);pts=v[corners,:2].astype(np.float64);polys=[v[ids,:2] for ids in loops]
    def inside(q,poly):
        x,y=q;hit=False
        for a,b in zip(poly,np.roll(poly,-1,axis=0)):
            if (a[1]>y)!=(b[1]>y) and x<(b[0]-a[0])*(y-a[1])/(b[1]-a[1])+a[0]:hit=not hit
        return hit
    keep=[]
    for tri in Delaunay(pts).simplices:
        xy=pts[tri];c=xy.mean(0)
        if inside(c,polys[0]) and not any(inside(c,p) for p in polys[1:]):
            cross=(xy[1,0]-xy[0,0])*(xy[2,1]-xy[0,1])-(xy[1,1]-xy[0,1])*(xy[2,0]-xy[0,0])
            if abs(cross)>1e-12:keep.append(tri if cross>0 else tri[[0,2,1]])
    keep=np.asarray(keep);new=corners[keep]
    newedges=collections.Counter(tuple(sorted((a,b))) for t in new for a,b in zip(t,np.roll(t,1)))
    expected={tuple(sorted((a,b))) for ids in loops for a,b in zip(ids,np.roll(ids,1))}; actual={k for k,val in newedges.items() if val==1}; assert actual==expected
    def area(t):
        xyz=v[t].astype(np.float64);return .5*np.abs(np.cross(xyz[:,1]-xyz[:,0],xyz[:,2]-xyz[:,0])[:,2]).sum()
    assert abs(area(ix[mask])-area(new))<2e-5
    print('EXACT PLANAR PATCH',name,int(mask.sum()),'->',len(new),'triangles; untouched curved tris',len(ix)-mask.sum(),'UV error',err)
    return np.concatenate([ix[~mask],new]).reshape(-1).astype(np.uint32)


# Original new, physically modeled glazed ceramic panel, inspired by the actual
# Bukhara tile at The Met (object 452379). No photograph or scanned artwork copied.
# Each geometric tile has an independently modeled face and projecting sides.
def ornament(j,add):
    vs=[];ns=[];colors=[];ix=[]
    def linear(hex):
        s=np.asarray([int(hex[i:i+2],16)/255 for i in [0,2,4]])
        return np.where(s<=.04045,s/12.92,((s+.055)/1.055)**2.4)
    def tri(a,b,c,n,col):
        k=len(vs);vs.extend([a,b,c]);ns.extend([n,n,n]);colors.extend([col,col,col]);ix.extend([k,k+1,k+2])
    def polygon(poly,back,front,col):
        poly=np.asarray(poly,dtype=float);center=poly.mean(0);rgb=linear(col)
        # All outlines are CCW and star polygons are radial about their center.
        for a,b in zip(poly,np.roll(poly,-1,axis=0)):
            tri([*center,front],[*a,front],[*b,front],[0,0,1],rgb)
            edge=b-a;normal=np.array([edge[1],-edge[0],0]);normal/=np.linalg.norm(normal)
            tri([*a,back],[*b,back],[*b,front],normal,rgb*.79)
            tri([*a,back],[*b,front],[*a,front],normal,rgb*.79)
    def rect(x0,y0,x1,y1):return [(x0,y0),(x1,y0),(x1,y1),(x0,y1)]
    def radial(cx,cy,r,n,inner=None,rot=0):
        return [(cx+(r if inner is None or i%2==0 else inner)*math.cos(rot+math.tau*i/n),cy+(r if inner is None or i%2==0 else inner)*math.sin(rot+math.tau*i/n)) for i in range(n)]
    polygon(rect(-.34,0,.34,3),0,.014,'d9c8aa')
    polygon(rect(-.318,.025,-.286,2.975),.014,.025,'287b90')
    polygon(rect(.286,.025,.318,2.975),.014,.025,'287b90')
    for y in [.31,.905,1.5,2.095,2.69]:
        polygon(radial(0,y,.235,8,rot=math.pi/8),.014,.027,'326d9d')
        polygon(radial(0,y,.202,16,.098,math.pi/8),.027,.042,'5ac5ca')
        # Four-petal rosette in relief, framed by alternating cream and turquoise diamonds.
        for i in range(4):
            ang=i*math.pi/2
            polygon(radial(.039*math.cos(ang),y+.039*math.sin(ang),.041,4,rot=ang),.042,.054,'f0dfb7')
        for x in [-.236,.236]:
            for zz in [-.215,.215]:
                polygon(radial(x,y+zz,.045,4),.015,.028,'4daeb4' if x*zz>0 else 'f0dfb7')
    mat=len(j['materials']);j['materials'].append({'name':'Bukhara_inspired_glazed_ceramic','doubleSided':False,'pbrMetallicRoughness':{'baseColorFactor':[1,1,1,1],'metallicFactor':0.0,'roughnessFactor':.34}})
    attrs={'POSITION':add(np.asarray(vs),'VEC3'),'NORMAL':add(np.asarray(ns),'VEC3'),'COLOR_0':add(np.asarray(colors),'VEC3')}
    print('AUTHENTIC-INSPIRED CERAMIC',len(ix)//3,'3D triangles, modeled relief up to 54 mm')
    return {'name':'BukharaCeramicPier','primitives':[{'attributes':attrs,'indices':add(np.asarray(ix,dtype=np.uint32),'SCALAR',True),'material':mat}]},mat

# Each building bay consists of the actual CC0 wall with a real window opening,
# corresponding window fitted into that opening, and original cornice profile.
def complete_facades(j, read, add):
    out=[]; nodes=[]; keep=set()
    for img in j['images']:
        path=img.get('uri','')
        if ('_diff_' in path or '_nor_gl_' in path) and (root/path.replace('_1k.','_2k.')).is_file():
            img['uri']=path.replace('_1k.','_2k.')
    variants={
      'ResidentialLarge':['wall_window_centered_large_01','window_centered_large_01','cornice_standard_standard_01'],
      'ClassicSmall':['wall_window_centered_small_03','window_centered_small_03','cornice_standard_standard_01','wall_pier_standard_01'],
      'ResidentialDouble':['wall_window_centered_double_03','window_centered_double_03','cornice_standard_standard_01','wall_pier_standard_01'],
    }
    for variant, names in variants.items():
        prims=[]
        for name in names:
            node=next(n for n in j['nodes'] if n['name']==name)
            for p in j['meshes'][node['mesh']]['primitives']:
                attrs={}
                flat,indices=exact_large_wall(p,read) if name=='wall_window_centered_large_01' else ({},read(p['indices']))
                if name in ['wall_window_centered_double_03','wall_window_centered_small_03']:
                    indices=exact_planar_region(p,read,name)
                for k,ix in p['attributes'].items():
                    typ=j['accessors'][ix]['type']; v=(flat[k] if k in flat else read(ix).reshape(-1,{'VEC2':2,'VEC3':3,'VEC4':4}[typ])).copy()
                    if k=='POSITION':
                        if name=='wall_pier_standard_01':
                            v[:,0]-=1.375; v[:,2]*=2.6
                        else:
                            v[:,0]+=1.5
                        if name.startswith('cornice'):
                            v[:,1]+=2.80; v[:,2]*=2.4
                    attrs[k]=add(v,typ)
                prims.append({'attributes':attrs,'indices':add(indices,'SCALAR',True),'material':p['material']})
                keep.add(p['material'])
        nodes.append({'name':variant,'mesh':len(out)}); out.append({'name':variant,'primitives':prims})
        print(variant,'surfaces',len(prims))
    ceramic,mat=ornament(j,add);nodes.append({'name':ceramic['name'],'mesh':len(out)});out.append(ceramic);keep.add(mat)
    return out,nodes,keep

if __name__=='__main__':
    src=next(root.glob('*_1k.gltf')).name
    j,b=rebuild(root,src,complete_facades)
    out=Path(sys.argv[2]); glb(j,b,out)
    raw=out.read_bytes(); z=gzip.compress(raw,9,mtime=0)
    parts=Path(sys.argv[3]); parts.mkdir(parents=True,exist_ok=True)
    for i,x in enumerate(range(0,len(z),3*1024*1024)):
        (parts/f'part-{i:02d}').write_bytes(z[x:x+3*1024*1024])
    print('GLB bytes',len(raw),'gzip',len(z),'sha256',hashlib.sha256(raw).hexdigest())
