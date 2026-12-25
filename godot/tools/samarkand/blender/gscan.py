# the scanned monuments for the game: light shapes, smaller pictures, one array of pictures for all
# usage: python gscan.py -- W full.pkl OUT(bin folder) TEX(folder)
import bpy,sys,os,json,math,pickle,glob,numpy as np,shapely,bmesh
from PIL import Image
Image.MAX_IMAGE_PIXELS=None
W,PKL,OUT,TEX=sys.argv[sys.argv.index('--')+1:][:4]; FT=json.load(open(W+'/out/fit.json')); ST=pickle.load(open(PKL,'rb'))['stand']
BIN=open(OUT+'/scan.bin','wb'); TAB=[]; PIC={2048:[],1024:[]}
def put(a): a=np.ascontiguousarray(a); o=BIN.tell(); BIN.write(a.tobytes()); return [o,a.nbytes]
def lin(a): return np.where(a<.04045,a/12.92,((a+.055)/1.055)**2.4)
def srgb(a): a=np.clip(a,0,1); return np.where(a<.0031308,a*12.92,1.055*a**(1/2.4)-.055)
for n in FT:
    with bpy.data.libraries.load(f'{W}/out/mon_{n}.blend') as (s_,d_): d_.collections=[c for c in s_.collections if c.endswith('_lo')]
    PG=shapely.Polygon(FT[n]['cut']).buffer(.6); LIFT=FT[n]['y0']; R=1024 if n in('goramir','bibixonim') else 2048; tone=np.array((.60,.585,.55) if n!='temur' else (2.9,1.95,1.32)); lut=[(srgb(lin(np.arange(256)/255.)*t)*255).round().astype(np.uint8) for t in tone]
    for j,ob in enumerate(list(d_.collections[0].objects)):
        me=ob.data; v=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',v); v=v.reshape(-1,3); bad=np.zeros(len(v),bool)
        if n=='temur': r_=np.hypot(v[:,0]+94,v[:,1]+281); zp=float(np.median(v[r_>6.4,2])); bad=(v[:,2]<zp+.12)&(r_>5.0)|(r_>6.0); LIFT=ST-zp-.03
        bad|=~shapely.contains_xy(PG,v[:,0],-v[:,1]); im=next(t.image.filepath for m in me.materials if m for t in m.node_tree.nodes if t.type=='TEX_IMAGE'); im=os.path.basename(im.replace('\\','/'))
        me.calc_loop_triangles(); t=len(me.loop_triangles); li=np.empty(t*3,np.int32); me.loop_triangles.foreach_get('loops',li); lv=np.empty(len(me.loops),np.int32); me.loops.foreach_get('vertex_index',lv); nn=np.empty(len(me.loops)*3,np.float32); me.corner_normals.foreach_get('vector',nn); nn=nn.reshape(-1,3); uv=np.empty(len(me.loops)*2,np.float32); me.uv_layers[0].data.foreach_get('uv',uv); uv=uv.reshape(-1,2)
        ok=~bad[lv[li]].reshape(-1,3).any(1); li=li.reshape(-1,3)[ok].ravel(); p=v[lv[li]]; q=nn[li]; u=uv[li]
        if not len(p): continue
        key=np.concatenate([lv[li][:,None],np.round(u*16384).astype(np.int64),np.round(q*30).astype(np.int64)],1); _,ix,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); inv=inv.ravel().astype(np.int32); p,q,u=p[ix],q[ix],u[ix]; o=np.array([(p[:,0].min()+p[:,0].max())/2,0,-(p[:,1].min()+p[:,1].max())/2]); P=np.stack([p[:,0],p[:,2]+LIFT,-p[:,1]],1)-o
        c=np.ones((len(P),4),np.uint8)*255; f=glob.glob(f'{W}/scan/{n}/src/**/{im}',recursive=True)[0]; a=Image.open(f); a.draft('RGB',(R,R)); a=a.convert('RGB').resize((R,R),Image.LANCZOS); a=np.asarray(a); PIC[R].append(np.dstack([lut[k][a[...,k]] for k in range(3)]))
        TAB.append(dict(kind='scan',mon=n,key=f'{n}_{j}',layer=len(PIC[R])-1,res=R,o=[float(k) for k in o],p=put(P.astype('<f4')),n=put(q[:,[0,2,1]].astype('<f4')*np.array([1,1,-1],'<f4')),uv=put(np.stack([u[:,0],1-u[:,1]],1).astype('<f4')),col=put(c),i=put(inv.astype('<i4')),nv=len(P),nt=len(inv)//3)); print(TAB[-1]['key'],im,len(P),len(inv)//3,int(bad.sum()),flush=True)
    for c in list(bpy.data.collections): bpy.data.collections.remove(c)
BIN.close(); lay={}
for R,L in PIC.items():
    nx=4 if R==2048 else 8; ny=(len(L)+nx-1)//nx; o=np.zeros((ny*R,nx*R,3),np.uint8)
    for i,a in enumerate(L): o[i//nx*R:(i//nx+1)*R,i%nx*R:(i%nx+1)*R]=a
    Image.fromarray(o).save(f'{TEX}/scan{R}.webp',quality=88,method=4); lay[R]=[nx,ny,len(L)]; print(R,o.shape)
json.dump(dict(parts=TAB,lay=lay),open(OUT+'/scan.json','w')); print('SCANOK',sum(t['nt'] for t in TAB))
