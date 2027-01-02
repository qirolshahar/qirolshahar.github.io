# Bebip's people (30 persons, the owner's own game), the same numbers in an order the engine reads in one go: cast.dat = [u32 head length][json][zstd blocks]
# usage: bebip_people.py <the original bebip folder> cast.dat
# mesh block: pos, normal, uv, part(vec2), 4 blend shapes (vec3 each), bones (i32x4), weights (f32x4), indices (i32); pose block: 4 vec3 per bone and frame, then the 4 face weights of every frame
import sys,struct,json,numpy as np,zstandard
D,OUT=sys.argv[1:3]; r=json.load(open(D+'/cast/roster.json')); B=len(r['bones']); head=dict(people=[]); blob=b''
z=lambda raw: zstandard.ZstdCompressor(level=19,write_content_size=True).compress(raw)
# an Array of packed arrays as the engine's bytes_to_var() reads it (30: whole numbers, 32: floats, 35: pairs, 36: threes)
def array(parts): return struct.pack('<II',28,len(parts))+b''.join(struct.pack('<II',t,a.size//{30:1,32:1,35:2,36:3}[t])+a.astype('<i4' if t==30 else '<f4').tobytes() for a,t in parts)
c=lambda v: np.stack([v[...,0],v[...,2],-v[...,1]],-1)
for i in range(30):
    b=open(f'{D}/cast/person{i:02d}.meshbin','rb').read(); vc,ic=struct.unpack('<II',b[:8]); v=np.frombuffer(b,'<f4',vc*29,8).reshape(vc,29); ix=np.frombuffer(b,'<u4',ic,8+vc*116)
    part=np.stack([v[:,28],0*v[:,28]],-1)
    raw=array([(c(v[:,0:3]),36),(c(v[:,3:6]),36),(v[:,6:8],35),(part,35),*((c(v[:,16+3*m:19+3*m]),36) for m in range(4)),(v[:,8:12],30),(v[:,12:16],32),(ix,30)])
    p=np.frombuffer(open(f'{D}/cast/person{i:02d}.posebin','rb').read(),'<f4').reshape(len(r['modes']),r['frames'],B*12+4); m=p[...,:B*12].reshape(len(r['modes']),r['frames'],B,12)
    # the columns of each bone in the engine's axes, as actor.gd's coords() made them
    col=np.stack([c(m[...,[0,4,8]]),c(m[...,[2,6,10]]),c(-m[...,[1,5,9]]),c(m[...,[3,7,11]])],-2).astype('<f4')
    q=array([(col,36),(p[...,B*12:],32)]); zr,zq=z(raw),z(q)
    head['people'].append(dict(v=vc,i=ic,mesh=[len(blob),len(zr),len(raw)],pose=[len(blob)+len(zr),len(zq),len(q)])); blob+=zr+zq
h=json.dumps(head).encode(); open(OUT,'wb').write(struct.pack('<I',len(h))+h+blob); print('bytes',len(blob)+len(h))
