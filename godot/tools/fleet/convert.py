# Published car model (glTF as downloaded) -> the game's car file: the same triangles, materials and textures, only sorted
# into Body, W_<axle>_<side> (wheels), H_0_<side> (the front brakes, which steer but do not turn), D_L and D_R (front doors), turned to face +X and scaled to the car's real length.
# python3 convert.py SCENES_DIR OUT_DIR NAME.. [--mats] : cars.json says which model each car is and what its materials are.
import json, os, re, sys, io, hashlib, copy, time
from scipy.spatial import ConvexHull
import numpy as np
from PIL import Image
Image.MAX_IMAGE_PIXELS=None
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
import gltf, parts, cabin, lampkit
def visible(pieces,skip,cell=0.012,near=0.02,seed=1):
    """for every piece: how much of it is seen from outside, by direction (front, rear, left, right, top)"""
    rng=np.random.default_rng(seed); P=[];O=[]
    for i,q in enumerate(pieces):
        if i in skip: continue
        T=q.P[q.I]; a=0.5*np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1); n=min(400000,int(a.sum()/(0.007**2))+3); k=rng.choice(len(T),n,p=a/a.sum()); u=rng.random((n,2)); f=u.sum(1)>1; u[f]=1-u[f]
        P.append(T[k,0]+(T[k,1]-T[k,0])*u[:,:1]+(T[k,2]-T[k,0])*u[:,1:]); O.append(np.full(n,i))
    P=np.vstack(P); O=np.concatenate(O); out=np.zeros((len(pieces),5))
    for d,dirs in enumerate([[(1,.12,0),(1,.2,.5),(1,.2,-.5)],[(-1,.12,0),(-1,.2,.5),(-1,.2,-.5)],[(0,.12,-1),(.4,.3,-1)],[(0,.12,1),(.4,.3,1)],[(0,1,0)]]):
        for v in dirs:
            v=np.array(v,float); v/=np.linalg.norm(v); a=np.cross(v,[0,1,0] if abs(v[1])<.9 else [1,0,0]); a/=np.linalg.norm(a); b=np.cross(a,v); x=np.floor(P@a/cell).astype(int); y=np.floor(P@b/cell).astype(int); z=P@v
            x-=x.min(); y-=y.min(); k=x*(y.max()+1)+y; top=np.full(k.max()+1,-1e9); np.maximum.at(top,k,z); s=z>top[k]-near
            cells=np.unique(np.stack([k[s],O[s]],1),axis=0); out[:,d]+=np.bincount(cells[:,1],minlength=len(pieces))*cell*cell/len(dirs)
    return out
def srgb(c): c=np.clip(np.asarray(c,float),0,1); return np.where(c<=0.0031308,12.92*c,1.055*c**(1/2.4)-0.055)
def lin(c): c=np.asarray(c,float); return np.where(c<=0.04045,c/12.92,((c+0.055)/1.055)**2.4)
# what a part is made of, for the exports that carry no metal/roughness values (all at 0 and 1): the published colour stays
AMBER=dict(baseColorFactor=[.75,.22,.01,1],metallicFactor=0.0,roughnessFactor=.1)
KIND=dict(chrome=(1.0,0.08),satin=(1.0,0.32),rim=(0.9,0.24),metal=(0.8,0.42),gloss=(0.0,0.08),plastic=(0.0,0.5),rubber=(0.0,0.88),leather=(0.0,0.6),clear=(0.0,0.04),lens=(0.0,0.06))
def match(v,nm): return bool(v) and bool(re.search(v if isinstance(v,str) else '^('+'|'.join(re.escape(x) for x in v)+')$',nm))
class Mats:
    """the published materials, with only what the engine cannot read rewritten (specular-gloss, transmission)"""
    def __init__(s,sc,w,cfg,name,dens={}): s.sc,s.w,s.cfg,s.name=sc,w,cfg,name; s.tex={}; s.done={}; s.kb=0; s.px=0; s.dens=dens
    def role(s,nm):
        for k in ('paint','skin','head','tail','glass'):
            if match(s.cfg.get(k),nm): return k
        return ''
    def image(s,key,im,kind,wrap):
        h=(key,kind,json.dumps(wrap,sort_keys=True))
        if h in s.tex: return s.tex[h]
        big=kind in('color','emissive'); cap=min(s.cfg.get('tex',2048)//(1 if big else 2),max(256,2**int(np.ceil(np.log2(max(1.0,s.want*(1.0 if big else 0.5)))-0.25)))); cap=s.cfg.get('texcap',{}).get(os.path.basename(str(key)),cap)
        if im.width>cap or im.height>cap: k=cap/max(im.size); im=im.resize((max(1,round(im.width*k)),max(1,round(im.height*k))),Image.LANCZOS)
        # sizes the GPU's block compression can take
        a,b=[max(4,4*round(x/4)) for x in im.size]
        if (a,b)!=im.size: im=im.resize((a,b),Image.LANCZOS)
        if im.mode=='RGBA' and (kind in('normal','orm') or np.asarray(im)[:,:,3].min()>=250): im=im.convert('RGB')
        f=io.BytesIO(); im.save(f,'WEBP',**(dict(lossless=True,quality=60) if kind=='normal' and max(im.size)<=512 else dict(quality=95 if kind=='normal' else 91,method=5)))
        data=f.getvalue(); s.kb+=len(data)//1000; s.px+=im.width*im.height*(1.0 if im.mode=='RGBA' or kind=='normal' else 0.5)*1.33
        g=s.w.g; n=len(g['images']); base=re.sub(r'[^A-Za-z0-9]+','_',os.path.splitext(os.path.basename(str(key)))[0])[:28].strip('_') or 't'
        g['images'].append(dict(name='%s_%02d_%s_%s'%(s.name,n,base,kind[0]),mimeType='image/webp',bufferView=s.w.blob(data)))
        sm=dict(wrap); 
        if sm not in g['samplers']: g['samplers'].append(sm)
        g['textures'].append(dict(sampler=g['samplers'].index(sm),extensions=dict(EXT_texture_webp=dict(source=n)))); s.tex[h]=len(g['textures'])-1; return s.tex[h]
    def load(s,t):
        src,f,sm=s.sc.image_file(t); im=Image.open(f); im.load(); im=im.convert('RGBA' if im.mode in('RGBA','LA','P','PA') or 'transparency' in im.info else 'RGB')
        wrap={k:sm[k] for k in ('wrapS','wrapT') if k in sm}; wrap['minFilter']=9987; wrap['magFilter']=9729; return f,im,wrap
    def flat(s,info):                                            # the colour of a picture that is one colour all over, else nothing
        f,im,_=s.load(info['index']); a=np.asarray(im.resize((min(im.width,256),min(im.height,256)),Image.BOX)).reshape(-1,len(im.getbands())).astype(float)
        return np.append(a.mean(0),[255])[:4]/255 if (a.max(0)-a.min(0)).max()<5 else None
    def ref(s,info,kind):
        f,im,wrap=s.load(info['index']); r=dict(index=s.image(f,im,kind,wrap))
        if info.get('texCoord'): r['texCoord']=info['texCoord']
        if 'KHR_texture_transform' in info.get('extensions',{}): r['extensions']=dict(KHR_texture_transform=info['extensions']['KHR_texture_transform'])
        return r
    def get(s,i,as_=None):
        if (i,as_) in s.done: return s.done[i,as_]
        s.want=s.dens.get(i,1e9)*s.cfg.get('pxm',560)                # pixels this material's pictures need across
        m=copy.deepcopy(s.sc.mats[i]) if i>=0 else {}; nm=m.get('name') or 'mat%d'%i; ex=m.get('extensions',{}); p=m.get('pbrMetallicRoughness',{}); o=dict(name=nm); q={}
        solid=as_=='solid'; role=(as_ if as_ and not solid else '') or s.role(nm); over=dict(s.cfg.get('set',{}).get(nm,{})); over.update(s.cfg.get('set',{}).get('%s:%s'%(role,nm),{})); kind=next((k for k,v in s.cfg.get('kind',{}).items() if match(v,nm)),None)
        sg=ex.get('KHR_materials_pbrSpecularGlossiness')
        if sg is not None:
            d=np.array(sg.get('diffuseFactor',[1,1,1,1]),float); sp=np.array(sg.get('specularFactor',[1,1,1]),float); gl=float(sg.get('glossinessFactor',1)); q['baseColorFactor']=[float(x) for x in d]
            if 'diffuseTexture' in sg: q['baseColorTexture']=s.ref(sg['diffuseTexture'],'color')
            if 'specularGlossinessTexture' in sg:
                f,im,wrap=s.load(sg['specularGlossinessTexture']['index']); a=np.asarray(im.convert('RGBA')).astype(float)/255; sb=(lin(a[:,:,:3])*sp).max(2); met=np.clip((sb-0.18)/0.5,0,1); ro=1-a[:,:,3]*gl
                orm=np.stack([np.ones_like(ro),ro,met],2); q['metallicRoughnessTexture']=dict(index=s.image(f+'.orm',Image.fromarray((orm*255+0.5).astype(np.uint8)),'orm',wrap)); q['metallicFactor']=1.0; q['roughnessFactor']=1.0
            else:
                sb=sp.max(); q['metallicFactor']=float(np.clip((sb-0.18)/0.5,0,1)); q['roughnessFactor']=float(1-gl)
                if q['metallicFactor']>0.3 and 'baseColorTexture' not in q: q['baseColorFactor']=[float(max(a,b*q['metallicFactor'])) for a,b in zip(d[:3],sp)]+[float(d[3])]
        else:
            q={k:v for k,v in p.items() if not k.endswith('Texture')}
            if 'baseColorTexture' in p:
                fl=s.flat(p['baseColorTexture'])
                if fl is None: q['baseColorTexture']=s.ref(p['baseColorTexture'],'color')
                else: q['baseColorFactor']=[float(a*b) for a,b in zip(q.get('baseColorFactor',[1,1,1,1]),list(lin(fl[:3]))+[fl[3]])]
            if 'metallicRoughnessTexture' in p:
                fl=s.flat(p['metallicRoughnessTexture'])
                if fl is None: q['metallicRoughnessTexture']=s.ref(p['metallicRoughnessTexture'],'orm')
                else: q['roughnessFactor']=float(q.get('roughnessFactor',1)*fl[1]); q['metallicFactor']=float(q.get('metallicFactor',1)*fl[2])
        if 'normalTexture' in m and s.flat(m['normalTexture']) is None: o['normalTexture']=s.ref(m['normalTexture'],'normal'); o['normalTexture'].update({k:v for k,v in m['normalTexture'].items() if k=='scale'})
        if 'emissiveTexture' in m and max(m.get('emissiveFactor',[0,0,0]))>0: o['emissiveTexture']=s.ref(m['emissiveTexture'],'emissive')
        if max(m.get('emissiveFactor',[0,0,0]))>0: o['emissiveFactor']=m['emissiveFactor']
        if 'KHR_materials_emissive_strength' in ex and 'emissiveFactor' in o: o.setdefault('extensions',{})['KHR_materials_emissive_strength']=ex['KHR_materials_emissive_strength']
        if m.get('occlusionTexture') and not s.cfg.get('noao') and s.flat(m['occlusionTexture']) is None: o['occlusionTexture']=s.ref(m['occlusionTexture'],'orm')
        for k in ('doubleSided','alphaCutoff','alphaMode'):
            if k in m: o[k]=m[k]
        tr=float(ex.get('KHR_materials_transmission',{}).get('transmissionFactor',0)); c=list(q.get('baseColorFactor',[1,1,1,1]))
        if tr>0.25:                                               # see-through by transmission: the engine only knows blending, so what the tint would hold back is covered instead
            a0=c[3] if o.get('alphaMode')=='BLEND' and c[3]<=0.9 else 1-0.8*tr
            def tint(v): lo_,hi_=v.min(-1),v.max(-1); st=(hi_-lo_)/np.maximum(hi_,1e-3); return np.clip(1-(1-a0)*(0.2+0.8*lo_),0.16,0.92),0.35+0.5*st
            if 'baseColorTexture' in q:
                f,im,wrap=s.load(p['baseColorTexture']['index']) if sg is None else s.load(sg['diffuseTexture']['index']); im.thumbnail((2048,2048),Image.LANCZOS); v=np.asarray(im.convert('RGBA')).astype(float)/255; r_=lin(v[:,:,:3])*np.array(c[:3]); a_,k_=tint(srgb(r_)); rgb=srgb(r_*k_[:,:,None]); a_=a_*v[:,:,3]
                q['baseColorTexture']=dict(q['baseColorTexture'],index=s.image(f+'.tint',Image.fromarray((np.dstack([rgb,a_])*255+.5).astype(np.uint8),'RGBA'),'color',wrap)); c=[1,1,1,1]
            else: a_,k_=tint(np.asarray(srgb(c[:3]))); c=[float(x*k_) for x in c[:3]]+[float(a_)]
            o['alphaMode']='BLEND'; q['baseColorFactor']=c; role=role or 'glass'
        if o.get('alphaMode')=='BLEND' and c[3]>=0.995 and not over.get('keepblend'):  # blended without anything see-through in it
            t=q.get('baseColorTexture'); im=s.w.g['images'][s.w.g['textures'][t['index']]['extensions']['EXT_texture_webp']['source']] if t else None
            if im is None or 'A' not in Image.open(io.BytesIO(bytes(s.w.bin[s.w.g['bufferViews'][im['bufferView']]['byteOffset']:][:s.w.g['bufferViews'][im['bufferView']]['byteLength']]))).mode: o.pop('alphaMode',None)
        if nm.startswith('cab_') and nm not in ('cab_roof','cab_trim') and role!='glass' and not re.search('media|screen|emis',nm,re.I):
            up=float(s.cfg.get('cabin',{}).get('lift',.32)); t=p.get('baseColorTexture') if sg is None else sg.get('diffuseTexture')
            if 'baseColorTexture' in q and t:
                f,im,wrap=s.load(t['index']); v=np.asarray(im.convert('RGBA')).astype(float)/255; v[:,:,:3]=up+(1-up)*srgb(lin(v[:,:,:3])*np.array(c[:3])); q['baseColorTexture']=dict(q['baseColorTexture'],index=s.image(f+'.day',Image.fromarray((v*255+.5).astype(np.uint8),'RGBA'),'color',wrap)); q['baseColorFactor']=[1.0,1.0,1.0,c[3]]
            elif q.get('metallicFactor',1)<.5 or max(c[:3])<.2: q['baseColorFactor']=[float(lin(np.array([up+(1-up)*float(srgb(np.array([x]))[0])]))[0]) for x in c[:3]]+[c[3]]; q['metallicFactor']=0.0 if max(c[:3])<.2 else q.get('metallicFactor',0)
        if role=='window':                                        # a pane one looks through: seen into from outside and out of from the driver's seat, tinted as published but never a black board
            see=lambda a:np.clip(s.cfg.get('pane',.13)+.34*a,0,.6); role='glass'; nm=nm+'_window'; t=p.get('baseColorTexture') if sg is None else sg.get('diffuseTexture')
            if 'baseColorTexture' in q and t:
                f,im,wrap=s.load(t['index']); im.thumbnail((1024,1024),Image.LANCZOS); v=np.asarray(im.convert('RGBA')).astype(float)/255; a_=v[:,:,3]*c[3]; solid_=(a_>.97)&(v[:,:,3].min()<.9) if im.mode=='RGBA' else np.zeros(a_.shape,bool)
                q['baseColorTexture']=dict(q['baseColorTexture'],index=s.image(f+'.pane',Image.fromarray((np.dstack([v[:,:,:3],np.where(solid_,1,see(a_))])*255+.5).astype(np.uint8),'RGBA'),'color',wrap)); c=[*c[:3],1.0]
            else: c=[min(float(x),.10) for x in c[:3]]+[float(see(c[3] if o.get('alphaMode')=='BLEND' else .9))]
            q['baseColorFactor']=c; q.pop('metallicRoughnessTexture',None); q['metallicFactor']=0.0; q['roughnessFactor']=.04; o['alphaMode']='BLEND'; o.pop('alphaCutoff',None)
        if role=='amber': over=dict(AMBER,**over); role=''; nm=nm+'_amber'
        if solid: o.pop('alphaMode',None); role='' if role=='glass' else role; nm=nm+'_solid'
        o['pbrMetallicRoughness']=q
        if role in('head','tail','amber') or nm.endswith('_amber'): [o.pop(k,None) for k in('emissiveFactor','emissiveTexture')]; o.get('extensions',{}).pop('KHR_materials_emissive_strength',None)   # a lamp shines when the game switches it on
        if kind: q['metallicFactor'],q['roughnessFactor']=KIND[kind]; q.pop('metallicRoughnessTexture',None)
        for k,v in over.items():
            if k in ('baseColorFactor','metallicFactor','roughnessFactor'): q[k]=v
            elif k=='drop': [q.pop(x,None) for x in v]; [o.pop(x,None) for x in v]
            elif k!='keepblend': o[k]=v
        # the few names the game acts on: paint, headlamps, tail lamps; glass keeps its own look under a lower-case name
        o['name']={'paint':'Body','head':'Lamp_White','tail':'Lamp_Red'}.get(role) or ('Skin_'+re.sub('(?i)glass','Glas',nm) if role=='skin' else '') or (re.sub('glass','glass',nm if re.search('glass',nm,re.I) else nm+'_glass',flags=re.I) if role=='glass' else re.sub('(?i)glass|^(Tire|Rim|Body|Body_Alt|Body_Black|Lamp_White|Lamp_Red|Brake_Disc|Chrome_Satin|Trim_Black|Black_Plastic|Grey_Plastic|Seat_Fabric|Tint_Black)$',lambda k:('Glas' if k.group(0).lower()=='glass' else k.group(0)+'_'),nm))
        o['extras']=dict(role=role or kind or '',was=nm); s.w.g['materials'].append(o); s.done[i,as_]=len(s.w.g['materials'])-1; return s.done[i,as_]
def uses_uv1(m):
    t=json.dumps(m); return '"texCoord": 1' in t
def join(pieces,ids,mats,off=None):
    by={}
    for i in ids: by.setdefault(mats.get(pieces[i].mat,getattr(pieces[i],'role',None)),[]).append(pieces[i])
    out=[]
    for m,qs in sorted(by.items()):
        A=dict(POSITION=np.vstack([q.P for q in qs])-(0 if off is None else off),NORMAL=np.vstack([q.N for q in qs]))
        def col(f,w,d): return np.vstack([getattr(q,f)[:,:w] if getattr(q,f) is not None else np.full((len(q.P),w),d,np.float32) for q in qs]) if any(getattr(q,f) is not None for q in qs) else None
        tx='Texture' in json.dumps(mats.w.g['materials'][m]); A['TEXCOORD_0']=col('UV',2,0) if tx else None; A['TEXCOORD_1']=col('UV1',2,0) if tx and uses_uv1(mats.w.g['materials'][m]) else None
        c=col('C',4,1.0); A['COLOR_0']=c if c is not None and np.abs(c-1).max()>0.004 else None
        I=[];n=0
        for q in qs: I.append(q.I+n); n+=len(q.P)
        out.append((m,A,np.vstack(I)))
    return out
FRONT=re.compile(r'head_?l|front|hood|bonnet|kapot|capot|windshield|windscreen|grill|fara|dash|steer|engine|radiator|wiper',re.I); REAR=re.compile(r'tail|rear|trunk|boot|exhaust|back_?l|stop|hatch|bagaj',re.I)
def facing(pc,nm,sc):
    """which way the car looks: by the names of its parts and by where its red lamps are"""
    lo=np.min([q.P.min(0) for q in pc],0); hi=np.max([q.P.max(0) for q in pc],0); e=hi-lo; ax=0 if e[0]>e[2] else 2; m=(lo+hi)/2; s=0
    for q in pc:
        x=((q.P[:,ax].min()+q.P[:,ax].max())/2-m[ax])/e[ax]*2; n=nm(q); t=n.split('/')[-1]
        if FRONT.search(t) and not REAR.search(t): s+=np.clip(x*2,-1,1)
        if REAR.search(t) and not FRONT.search(t): s-=np.clip(x*2,-1,1)
        c=(sc.mats[q.mat].get('pbrMetallicRoughness',{}).get('baseColorFactor',[1,1,1]) if q.mat>=0 else [1,1,1])[:3]
        if c[0]>0.25 and c[1]<0.12*c[0]/0.25 and c[2]<0.12 and abs(x)>0.75 and len(q.I)<20000: s-=3*np.sign(x)
    return ('+' if s>=0 else '-')+'xyz'[ax],s
def build(src,out,name,cfg,look=False,log=print):
    t0=time.time(); d=[x for x in os.listdir(src) if x.startswith(cfg['uid'])][0]; sc=gltf.Scene(os.path.join(src,d,'scene.gltf')); pc=sc.pieces; nm=lambda q:sc.path[q.node]+'|'+(sc.mats[q.mat].get('name','') if q.mat>=0 else '')
    for part,axis,deg,*at in cfg.get('turn',[]):                  # a part published open is shut about its hinge (scene axes)
        i0=next(i for i in sc.path if sc.path[i].split('/')[-1]==part); c=np.array(at[0],float) if at else sc.W[i0][:3,3]; a=np.radians(deg); k=dict(x=0,y=1,z=2)[axis]; T=np.eye(3); i,j=[(1,2),(2,0),(0,1)][k]; T[i,i]=T[j,j]=np.cos(a); T[i,j]=-np.sin(a); T[j,i]=np.sin(a)
        for q in pc:
            if '/'+part+'/' in sc.path[q.node]+'/': q.P=(q.P-c)@T.T+c; q.N=(q.N@T.T).astype(np.float32)
    if cfg.get('drop'): r=re.compile(cfg['drop']); pc=[q for q in pc if not r.search(nm(q))]
    if cfg.get('keep'): r=re.compile(cfg['keep']); pc=[q for q in pc if r.search(nm(q))]
    # the same piece published twice in the same place is drawn once
    seen=set(); un=[]
    for q in pc:
        h=(q.mat,len(q.P),len(q.I),hashlib.md5(np.round(q.P,4).tobytes()).hexdigest())
        if h not in seen: seen.add(h); un.append(q)
    dup=len(pc)-len(un); pc=un
    if cfg.get('fwd','auto')=='auto': f,sc_=facing(pc,nm,sc); log('%s: faces %s (score %.1f)'%(name,f,sc_)); cfg=dict(cfg,fwd=f)
    R=parts.FWD[cfg['fwd']]
    if cfg.get('yaw'): a=np.radians(cfg['yaw']); R=R@np.array([[np.cos(a),0,np.sin(a)],[0,1,0],[-np.sin(a),0,np.cos(a)]])
    lo=np.min([(q.P@R.T).min(0) for q in pc],0); hi=np.max([(q.P@R.T).max(0) for q in pc],0)
    cut=cfg.get('box')                                           # only what stands inside this box (one car of a scene with several things in it), in fractions of the scene
    if cut:
        a,b=[lo+(hi-lo)*np.array(v,float) for v in cut]; un=[]
        for q in pc:
            l=parts.comps(q.P,q.I); X=q.P@R.T; n=l.max()+1; c0=np.full((n,3),1e9); c1=-c0; T=X[q.I]; np.minimum.at(c0,l,T.min(1)); np.maximum.at(c1,l,T.max(1)); m_=(c0+c1)/2; ok=((m_>a)&(m_<b)).all(1)[l]
            if ok.any(): un.append(gltf.pick(q,np.nonzero(ok)[0]))
        pc=un; lo=np.min([(q.P@R.T).min(0) for q in pc],0); hi=np.max([(q.P@R.T).max(0) for q in pc],0)
    if cfg.get('size'): r=re.compile(cfg['size']); s_=[q for q in pc if r.search(nm(q))]; l2=np.min([(q.P@R.T).min(0) for q in s_],0); h2=np.max([(q.P@R.T).max(0) for q in s_],0); k=cfg['L']/(h2[0]-l2[0])
    else: k=cfg['L']/(hi[0]-lo[0])
    for q in pc: q.P=(q.P@R.T)*k; q.N=(q.N@R.T).astype(np.float32)
    skin_=cfg.get('skin'); shell=cfg.get('paint') or skin_
    if shell is None:                                             # the paint: what most of the outside is made of
        v=visible(pc,set(),cell=0.03,near=0.03).sum(1); T={}
        for i,q in enumerate(pc):
            m=sc.mats[q.mat] if q.mat>=0 else {}
            if m.get('alphaMode')!='BLEND' and 'KHR_materials_transmission' not in m.get('extensions',{}): T[m.get('name','')]=T.get(m.get('name',''),0)+v[i]
        t=sorted(T.items(),key=lambda z:-z[1]); log('   paint? '+', '.join('%s %.1f'%x for x in t[:4])); cfg=dict(cfg,paint=[t[0][0]]); shell=cfg['paint']
    names=[nm(q) for q in pc]; b=parts.Bits(pc); lo,hi=b.lo.min(0),b.hi.max(0); L,H,Wd=hi-lo; hw=Wd/2; zc=(lo[2]+hi[2])/2; xc=(lo[0]+hi[0])/2
    for q in pc: q.P=q.P-np.array([xc,0,zc])
    b=parts.Bits(pc); w=parts.tyres(b,cfg['L'],H,cfg,names)
    w=w+[dict(c=np.array(x[:3],float),r=x[3],z0=x[2]-x[4]/2,z1=x[2]+x[4]/2,bits=[]) for x in cfg.get('addwheel',[])]      # a tyre published in rags, not found by its shape
    if cfg.get('outward'):                                        # flat panels of these materials published inside out (one mirrored half) are turned to face outwards
        n_=0
        for i,q in enumerate(pc):
            if q.mat<0 or not match(cfg['outward'],sc.mats[q.mat].get('name','')): continue
            T=q.P[q.I]; nn=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); m=T.mean(1)
            for l in np.unique(b.of[i]):
                for half in (m[:,2]>0,m[:,2]<=0):
                    k=(b.of[i]==l)&half
                    if not k.any(): continue
                    d=nn[k].sum(0); e=int(np.argmax(np.abs(d)))
                    if d[e]*m[k][:,e].mean()<0 and e!=1: v=np.unique(q.I[k]); q.N[v]=-q.N[v]; q.I[k]=q.I[k][:,::-1]; n_+=int(k.sum())
        log('   turned outwards: %d triangles'%n_)
    log('%s: %d pieces, %d bits, %d triangles (%d doubles dropped), size %.2f x %.2f x %.2f, %d round things on the ground'%(name,len(pc),b.n,sum(len(q.I) for q in pc),dup,L,H,Wd,len(w)))
    if cfg.get('wheels'): w=[dict(c=np.array(x[:3],float),r=x[3],z0=x[2]-x[4]/2,z1=x[2]+x[4]/2,bits=[]) for x in cfg['wheels']]
    elif len(w)>=4:                                               # stand on the ground, the middle between the wheels
        d_=np.array([0,-min(x['c'][1]-x['r'] for x in w),-(min(x['z0'] for x in w)+max(x['z1'] for x in w))/2])
        for q in pc: q.P=q.P+d_
        for x in w: x['c']=x['c']+d_; x['z0']+=d_[2]; x['z1']+=d_[2]
        b.lo+=d_; b.hi+=d_; b.mid+=d_; b.cg+=d_; hw=max(abs(b.lo[:,2].min()),abs(b.hi[:,2].max())) if abs(d_[2])>0.02 else hw
    for x in w: log('   wheel at %s r %.3f width %.3f %s'%(np.round(x['c'],3),x['r'],x['z1']-x['z0'],names[b.own[x['bits'][0]]][-60:] if x['bits'] else ''))
    xs=sorted(x['c'][0] for x in w); mid=(xs[0]+xs[-1])/2 if xs else 0
    for x in w: x['front']=x['c'][0]>mid
    cab=np.zeros(b.n,bool)
    if cfg.get('cabin',{}).get('from'):                           # a cabin from another car, for one that was published without
        more=cabin.fit(sc,pc,cfg,src,cfg['L'],H,Wd,w,log); pc=cabin.clear(sc,pc,more,cfg,log) if cfg['cabin'].get('old') else pc; own_=len(pc); pc=pc+more; names=[nm(q) for q in pc]; old_=b; b=parts.Bits(pc); cab=b.own>=own_; box_=np.hstack([b.lo,b.hi])
        for x in w: x['bits']=[int(np.argmin(np.abs(box_-np.hstack([old_.lo[j],old_.hi[j]])).sum(1)+9*cab)) for j in x['bits']]
    group=np.full(b.n,'Body',dtype=object); taken=np.zeros(b.n,bool)
    def panels(key,poly):                                         # the door panels of a fitted cabin are parted along the door of the car and go with it
        z_=1 if key=='D_R' else -1; wx,wy,wl=cfg['cabin']['wheel']; wl=abs(wl); near=np.where(b.lo[:,2]*b.hi[:,2]>0,np.minimum(np.abs(b.lo[:,2]),np.abs(b.hi[:,2])),0); far=np.maximum(np.abs(b.lo[:,2]),np.abs(b.hi[:,2])); side=cab&(b.mid[:,2]*z_>0)&(near>.2)&(far>wl+.29)&~((b.lo[:,0]>wx-.05)&(far<far[cab].max()-.1)); n_=0
        card_=cfg['cabin'].get('card',9); weld=cab&(near<=.2)&(far>card_+.09)&(b.lo[:,0]<wx-.3)        # panels welded to the floor or to those of the other side
        for i in range(own_,len(pc)):
            on=lambda:(side[b.of[i]]&(np.abs(pc[i].P[pc[i].I][:,:,2]).min(1)>.40))|(weld[b.of[i]]&((pc[i].P[pc[i].I][:,:,2]*z_).min(1)>card_))
            if not on().any(): continue
            for e in range(len(poly)): b.of[i],b.key[i]=parts.split(pc[i],[b.of[i],b.key[i]],on(),poly[e],poly[(e+1)%len(poly)])
            c_=pc[i].P[pc[i].I].mean(1); g_=on()&parts.inside(c_[:,0],c_[:,1],poly); b.key[i][g_]=1 if key=='D_L' else 2; n_+=int(g_.sum())
        log('   %s: %d triangles of the fitted panels go with it'%(key,n_))
    order=[]
    for x in w:
        v_=parts.axle(pc,b,x['bits']) if x['bits'] and not (cfg.get('straight') and (cfg['straight']=='all' or (x['front'],x['c'][2]>0)==tuple(cfg['straight']))) else np.array([0,0,1.0]); x['yaw']=float(np.degrees(np.arctan2(v_[0],v_[2]))); x['cam']=float(np.degrees(np.arctan2(v_[1],np.hypot(v_[0],v_[2])))); x['R']=parts.upright(v_) if max(abs(x['yaw']),abs(x['cam']))>0.6 else None
        if x['R'] is None: kb=parts.wheel_bits(b,x,names,cfg,w)
        else:                                                     # a steered or leaning wheel is looked at from its own axle
            t_=parts.Turned(pc,b,x['c'],x['R'],1.3*x['r']); j_=x['bits']; lo_,hi_=t_.lo[j_].min(0),t_.hi[j_].max(0); kb=parts.wheel_bits(t_,dict(x,c=(lo_+hi_)/2,r=(hi_[1]-lo_[1])/2,z0=lo_[2],z1=hi_[2]),names,cfg,w)
        go_,in_,on_=parts.brake_bits(b if x['R'] is None else t_,x if x['R'] is None else dict(x,c=(lo_+hi_)/2,r=(hi_[1]-lo_[1])/2,z0=lo_[2],z1=hi_[2]),kb,names,cfg); kb=(kb&~go_)|on_
        kb=kb&~taken&~cab; taken|=kb; ax=0 if x['front'] else 1
        same=[y for y in w if y['front']==x['front'] and np.sign(y['c'][2])==np.sign(x['c'][2])]; same.sort(key=lambda y:-y['c'][0]); n=[y is x for y in same].index(True); x['name']='W_%d_%d'%(ax if n==0 else ax+n,0 if x['c'][2]>0 else 1); group[kb]=x['name']; x['n']=int(kb.sum())
        br_=(go_|in_)&~taken&~cab if x['front'] else np.zeros(b.n,bool); group[br_]='H'+x['name'][1:]; taken|=br_       # the front brakes steer with the wheel but do not turn; the rear ones stay on the body
        if os.environ.get('BRK'): log('   brake names',sorted({names[b.own[j]] for j in np.nonzero(go_|br_)[0]}))
        if go_.any() or br_.any() or on_.any(): log('   %s: %d nuts more, %d brake bits (%d triangles) no longer turn with it, %d in all beside it'%(x['name'],on_.sum(),go_.sum(),b.tri[go_].sum(),br_.sum()))
    painted=np.array([match(shell,sc.mats[q.mat].get('name','') if q.mat>=0 else '') for q in pc])
    dr={}
    if cfg.get('doorpoly') and len(w)>=4:                         # doors drawn by their outline (metres from the middle of the car and from the ground)
        pol=cfg['doorpoly']; sk=[bool(painted[i]) or match(cfg.get('glass'),sc.mats[q.mat].get('name','') if q.mat>=0 else '') for i,q in enumerate(pc)]; keep=re.compile(cfg['stay'],re.I) if cfg.get('stay') else None; still=np.array([bool(keep.search(names[o])) for o in b.own]) if keep else np.zeros(b.n,bool); still|=cab
        for sgn,key in ((-1,'D_L'),(1,'D_R')):
            l_,h_=parts.cut(pc,b,~taken,pol.get(key) if isinstance(pol,dict) else pol,sgn,sk,cfg.get('doordeep',.16),cfg.get('doorband',.05),log,still); dr[key]=dict(lo=np.minimum(l_,h_),hi=np.maximum(l_,h_),how='outline')
            if cab.any(): panels(key,pol.get(key) if isinstance(pol,dict) else pol)
    elif len(w)>=4 and not cfg.get('nodoors'): dr=parts.doors(b,names,w,hw,cfg,painted,taken)
    for key,v in dr.items():
        if 'sel' not in v: continue
        if cab.any():
            G=np.concatenate([pc[i].P[pc[i].I[v['sel'][b.of[i]]]].reshape(-1,3) for i in range(own_) if v['sel'][b.of[i]].any()]); G=G[np.abs(G[:,2])<np.percentile(np.abs(G[:,2]),99)][:,:2]; hull_=G[ConvexHull(G).vertices]; m_=hull_.mean(0); panels(key,[tuple(p) for p in m_+(hull_-m_)*(1+.012/np.linalg.norm(hull_-m_,axis=1))[:,None]])
        group[v['sel']&~taken]=key; log('   %s by %s: x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f, %d bits'%(key,v['how'],v['lo'][0],v['hi'][0],v['lo'][1],v['hi'][1],v['lo'][2],v['hi'][2],int((group==key).sum())))
    if os.environ.get('SIDE'):
        for j in np.nonzero((np.abs(b.mid[:,2])>0.45*hw)&(b.ext[:,0]>0.35)&(b.ext[:,1]>0.25)&(b.mid[:,2]>0)|(b.ext[:,2]>0.8*2*hw)&(b.ext[:,0]>1.2))[0]: log('   side %s| %s %s | %d tri %.2f m2 | %s'%('P ' if painted[b.own[j]] else '  ',np.round(b.lo[j],2),np.round(b.hi[j],2),b.tri[j],b.area[j],names[b.own[j]][-70:]))
        return
    if look:
        see=[i for i,q in enumerate(pc) if q.mat>=0 and ('KHR_materials_transmission' in sc.mats[q.mat].get('extensions',{}) or sc.mats[q.mat].get('alphaMode')=='BLEND')]
        v=visible(pc,set()); v2=visible(pc,set(see)) if see else v; T={}
        for i,q in enumerate(pc):
            r=T.setdefault(q.mat,[np.zeros(5),np.zeros(5),0,np.full(3,1e9),np.full(3,-1e9)]); r[0]+=v[i]; r[1]+=v2[i]; r[2]+=len(q.I); r[3]=np.minimum(r[3],q.P.min(0)); r[4]=np.maximum(r[4],q.P.max(0))
        log('   material: seen m2 front rear left right top | behind the glass | triangles | box | look')
        for m,r in sorted(T.items(),key=lambda z:-z[1][0].sum()):
            if r[0].max()<0.006 and r[1][:2].max()<0.012: continue
            mm=sc.mats[m] if m>=0 else {}; p=mm.get('pbrMetallicRoughness',{}); e=mm.get('extensions',{}); sg=e.get('KHR_materials_pbrSpecularGlossiness',{})
            log('   %-34s %s | %s | %6d | %s %s | %s'%(mm.get('name','?')[:34],' '.join('%5.2f'%z for z in r[0]),' '.join('%4.2f'%z for z in r[1][:2]),r[2],np.round(r[3],2),np.round(r[4],2),' '.join([str(np.round(p.get('baseColorFactor',sg.get('diffuseFactor',[1,1,1,1])),2)),'m%.1f r%.1f'%(p.get('metallicFactor',1),p.get('roughnessFactor',1)),'T:'+','.join(sorted(set(re.findall(r'"(\w+)Texture"',json.dumps(mm))))),mm.get('alphaMode',''),'tr%.1f'%e['KHR_materials_transmission'].get('transmissionFactor',0) if 'KHR_materials_transmission' in e else '','em' if max(mm.get('emissiveFactor',[0]))>0 else '','SG' if sg else ''])))
        return
    # sorted triangles
    dens={}
    for m in {q.mat for q in pc}:
        A=[];U=[]
        for q in pc:
            if q.mat!=m or q.UV is None: continue
            T=q.P[q.I]; t=q.UV[q.I]; a=0.5*np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1); u=t[:,1]-t[:,0]; v=t[:,2]-t[:,0]; A.append(a); U.append(0.5*np.abs(u[:,0]*v[:,1]-u[:,1]*v[:,0]))
        if A: A=np.concatenate(A);U=np.concatenate(U); ok=(A>1e-9)&(U>1e-12); d_=np.sqrt(A[ok]/U[ok]) if ok.any() else np.array([1e9]); o_=np.argsort(d_); w_=np.cumsum(A[ok][o_]) if ok.any() else np.array([1.0]); dens[m]=float(d_[o_][np.searchsorted(w_,0.5*w_[-1])])   # metres the picture's full width spans, over the middle of the area
    W=gltf.Writer(); M=Mats(sc,W,cfg,name,dens); sets={}
    alpha={}
    for m in {q.mat for q in pc if q.mat>=0}:
        mm=sc.mats[m]; t=mm.get('pbrMetallicRoughness',{}).get('baseColorTexture'); c=mm.get('pbrMetallicRoughness',{}).get('baseColorFactor',[1,1,1,1])
        if mm.get('alphaMode')=='BLEND' and t and c[3]>0.97 and not t.get('texCoord') and 'KHR_materials_transmission' not in mm.get('extensions',{}):
            im=Image.open(sc.image_file(t['index'])[1])
            if 'A' in im.getbands() or 'transparency' in im.info: a_=np.asarray(im.convert('RGBA').getchannel('A').resize((min(1024,im.width),min(1024,im.height)),Image.BOX)); alpha[m]=a_
    P2=[]
    for i,q in enumerate(pc):
        g=group[b.of[i]].copy(); g[b.key[i]==1]='D_L'; g[b.key[i]==2]='D_R'
        for key in np.unique(g): P2.append(gltf.pick(q,np.nonzero(g==key)[0])); sets.setdefault(key,[]).append(len(P2)-1)
    for key in list(sets):
        for i in list(sets[key]):
            q=P2[i]
            if q.mat not in alpha or q.UV is None: continue
            a_=alpha[q.mat]; h_,w_=a_.shape; l=parts.comps(q.P,q.I); lowest=np.full(l.max()+1,255)
            for bc in ((1/3,1/3,1/3),(.8,.1,.1),(.1,.8,.1),(.1,.1,.8),(.45,.45,.1),(.1,.45,.45),(.45,.1,.45)): uv=np.einsum('k,nkj->nj',np.array(bc),q.UV[q.I]); np.minimum.at(lowest,l,a_[(np.floor(uv[:,1]*h_)%h_).astype(int),(np.floor(uv[:,0]*w_)%w_).astype(int)])
            ok=(lowest>240)[l]
            if ok.any():
                sets[key].remove(i); x_=gltf.pick(q,np.nonzero(ok)[0]); x_.role='solid'; P2.append(x_); sets[key].append(len(P2)-1)
                if (~ok).any(): P2.append(gltf.pick(q,np.nonzero(~ok)[0])); sets[key].append(len(P2)-1)
    stat=dict(name=name,L=round(float(L),3),H=0,W=round(float(Wd),3)); ground=min(P2[i].P[:,1].min() for key,ids in sets.items() if key[0]=='W' for i in ids) if w else 0; low0=0
    for q in P2: q.P[:,1]-=ground
    for x in w:
        ids=sets.get(x['name'],[]); c=x['c'].copy(); c[1]-=ground; V=np.vstack([P2[i].P for i in ids if np.abs(P2[i].P[:,1].max()-P2[i].P[:,1].min())>1.7*x['r']] or [P2[i].P for i in ids]); c2=(V.min(0)+V.max(0))/2; ty=V
        # a steered wheel is turned straight and a leaning one stood upright about its own middle; the lean itself stays in the file as the turn of the wheel's node
        if x['R'] is not None and ids:
            for i in ids+sets.get('H'+x['name'][1:],[]): P2[i].P=(P2[i].P-c2)@x['R'].T+c2; P2[i].N=(P2[i].N@x['R'].T).astype(np.float32)
            V=np.vstack([P2[i].P for i in ids]); c2=(V.min(0)+V.max(0))/2
            log('   %s stood %.1f deg steered, %.1f deg leaning'%(x['name'],x['yaw'],x['cam']))
        x['c']=c2; x['r']=float((V[:,1].max()-V[:,1].min())/2)
    for a_ in w:                                                  # steering about the king pins had moved the left and the right wheel apart: back to one axle
        for b_ in w:
            if a_ is not b_ and a_['front'] and a_['name'][:-1]==b_['name'][:-1] and a_['name'][-1]=='0' and abs(a_['yaw'])>2:
                m_=(a_['c'][0]+b_['c'][0])/2; z_=(abs(a_['c'][2])+abs(b_['c'][2]))/2
                for y_ in (a_,b_):
                    d_=np.array([m_-y_['c'][0],0,np.sign(y_['c'][2])*z_-y_['c'][2]])
                    for i in sets.get(y_['name'],[])+sets.get('H'+y_['name'][1:],[]): P2[i].P=P2[i].P+d_
                    y_['c']=y_['c']+d_
    low=min(x['c'][1]-x['r'] for x in w) if w else 0
    for q in P2: q.P[:,1]-=low
    for x in w: x['c'][1]-=low
    # lamps that share their material with other parts: the pieces inside a box become a lamp material of their own
    for role,rx,*bx in cfg.get('lamps',[]):
        for key in list(sets):
            for i in list(sets[key]):
                q=P2[i]; nm_=sc.mats[q.mat].get('name','') if q.mat>=0 else ''
                if getattr(q,'role',None) not in (None,'solid') or not re.search(rx,nm_): continue
                l=parts.comps(q.P,q.I); n=l.max()+1; c0=np.full((n,3),1e9); c1=-c0; T=q.P[q.I]; np.minimum.at(c0,l,T.min(1)); np.maximum.at(c1,l,T.max(1)); m_=(c0+c1)/2; m_[:,2]=np.abs(m_[:,2]); ok=((m_>np.array(bx[0::2]))&(m_<np.array(bx[1::2]))).all(1)[l]
                if not ok.any(): continue
                a_=gltf.pick(q,np.nonzero(ok)[0]); a_.role=role; sets[key].remove(i)
                if (~ok).any(): P2.append(gltf.pick(q,np.nonzero(~ok)[0])); sets[key].append(len(P2)-1)
                P2.append(a_); sets[key].append(len(P2)-1); log('   lamp %s: %d triangles of %s at %s'%(role,int(ok.sum()),nm_[:40],np.round(m_[np.unique(l[ok])].mean(0),2)))
    for q in P2:
        if q.UV is None or np.ptp(q.UV,0).max()<=1.5 or 'KHR_texture_transform' in json.dumps(sc.mats[q.mat] if q.mat>=0 else {}) or not all(sm_.get(k,10497)==10497 for t in re.findall(r'"index": (\d+)',json.dumps(sc.mats[q.mat] if q.mat>=0 else {})) for sm_ in [sc.image_file(int(t))[2]] for k in('wrapS','wrapT')): continue
        l=parts.comps(q.P,q.I); used=np.unique(q.I.reshape(-1)*(l.max()+1)+np.repeat(l,3)); v_=used//(l.max()+1); c_=used%(l.max()+1); lo_=np.full((l.max()+1,2),1e9); np.minimum.at(lo_,c_,q.UV[v_]); q.UV=q.UV.copy()
        if len(v_)==len(np.unique(v_)): q.UV[v_]-=np.floor(lo_[c_])
    if any(cfg.get(k) for k in('kill','swap','soft')): lampkit.mend(sc,P2,sets,cfg,log)
    if cfg.get('lampkit'): lampkit.build(sc,P2,sets,cfg['lampkit'],log)
    top_=max(P2[i].P[:,1].max() for i in sets['Body'])
    for key in [k for k in sets if k[0]!='W']:
        for i in list(sets[key]):
            q=P2[i]
            if q.mat<0 or getattr(q,'role',None) or not match(cfg.get('window',cfg.get('glass')),sc.mats[q.mat].get('name','')) and M.role(sc.mats[q.mat].get('name',''))!='glass' and 'KHR_materials_transmission' not in sc.mats[q.mat].get('extensions',{}): continue
            l=parts.comps(q.P,q.I); n=l.max()+1; c0=np.full((n,3),1e9); c1=-c0; T=q.P[q.I]; np.minimum.at(c0,l,T.min(1)); np.maximum.at(c1,l,T.max(1)); m_=(c0+c1)/2; e_=c1-c0; ok=((m_[:,1]>.56*top_)&(np.abs(m_[:,0])<cfg.get('panes',.41)*L)&(np.sort(e_,1)[:,1]>.12)&(c1[:,1]>.68*top_))[l]
            if not ok.any(): continue
            a_=gltf.pick(q,np.nonzero(ok)[0]); a_.role='window'; sets[key].remove(i); P2.append(a_); sets[key].append(len(P2)-1); log('   window: %d triangles of %s in %s'%(int(ok.sum()),sc.mats[q.mat].get('name','')[:40],key))
            if (~ok).any(): P2.append(gltf.pick(q,np.nonzero(~ok)[0])); sets[key].append(len(P2)-1)
    if cfg.get('lining') or cfg.get('cabin'): cabin.lining(sc,P2,sets,lambda q:q.mat>=0 and (match(shell,sc.mats[q.mat].get('name','')) or match((cfg.get('lining') or cfg.get('cabin')).get('also'),sc.mats[q.mat].get('name',''))),cfg,log)
    W.node('Body',W.mesh('Body',join(P2,sets['Body'],M)))
    for key in ('D_L','D_R'):
        if key not in sets: continue
        v=dr[key]; s=-1 if key=='D_L' else 1; lo_,hi_=v['lo'],v['hi']; z=(lo_[2]+0.08) if s<0 else (hi_[2]-0.08); hinge=np.array([hi_[0]-0.02,(lo_[1]+hi_[1])/2-ground-low,z]); W.node(key,W.mesh(key,join(P2,sets[key],M,hinge)),hinge)
    for x in w:
        cam=x['cam']; pair=[y['cam'] for y in w if y is not x and y['name'][:-1]==x['name'][:-1]]
        if abs(x['yaw'])>4: cam=np.sign(cam)*(abs(cam)+abs(pair[0]))/2 if pair and pair[0]*cam<0 else 0      # (steered over, the king pins had added to one side and taken from the other)
        lean=-np.radians(cam)/2 if abs(cam)>0.6 and not cfg.get('nolean') else 0
        if sets.get(x['name']): W.node(x['name'],W.mesh(x['name'],join(P2,sets[x['name']],M,x['c'])),x['c'],turn=[np.sin(lean),0,0,np.cos(lean)] if lean else None)
        hub='H'+x['name'][1:]
        if sets.get(hub): W.node(hub,W.mesh(hub,join(P2,sets[hub],M,x['c'])),x['c'],turn=[np.sin(lean),0,0,np.cos(lean)] if lean else None)
    A=np.vstack([P2[i].P for i in range(len(P2))]); stat['H']=round(float(A[:,1].max()),3)
    fr=[x for x in w if x['name'][2]=='0']; rr=[x for x in w if x['name'][2]=='1']; stat['wb']=round(float(np.mean([x['c'][0] for x in fr])-np.mean([x['c'][0] for x in rr])),3) if fr and rr else 0; stat['r']=round(float(np.mean([x['r'] for x in w])),3) if w else 0
    stat['tri']=int(sum(len(q.I) for q in P2)); stat['prims']=sum(len(m['primitives']) for m in W.g['meshes']); stat['mats']=len(W.g['materials']); stat['tex']=len(W.g['images']); stat['texKB']=M.kb; stat['vramMB']=round(M.px/1e6,1); stat['doors']=''.join(k[-1] for k in dr); stat['wheels']={x['name']:x['n'] for x in w}; stat['lean']={x['name']:round(x['cam'],1) for x in w if abs(x['cam'])>0.6}
    W.g['asset']['generator']='qirolshahar tools/fleet/convert.py'; a=sc.g['asset'].get('extras',{}); W.g['asset']['extras']={k:a.get(k,'') for k in ('title','author','license','source')}; stat.update({k:a.get(k,'') for k in ('title','author','license','source')})
    os.makedirs(out,exist_ok=True); W.save(os.path.join(out,name+'.glb')); json.dump(stat,open(os.path.join(out,name+'.json'),'w')); log('   ',json.dumps(stat),'%.0fs'%(time.time()-t0)); return stat
if __name__=='__main__':
    a=[x for x in sys.argv[1:] if not x.startswith('--')]; C=json.load(open(os.environ.get('FLEET_CARS',os.path.join(HERE,'cars.json'))))
    for n in a[2:]:
        try: build(a[0],a[1],n,C[n],'--mats' in sys.argv)
        except Exception as e:
            import traceback; print(n,'FAILED'); traceback.print_exc()
        sys.stdout.flush()
