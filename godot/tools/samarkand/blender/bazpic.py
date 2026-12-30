# bazpic.py MODELS OUT.png : crates of fruit seen from above, the stalls' fronts; colour times what little light gets between them
import bpy,sys,math,random,numpy as np
M,OUT=sys.argv[1:3]; rn=random.Random(7); sc=bpy.context.scene
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
sc.render.engine='CYCLES'; sc.cycles.samples=96; sc.cycles.use_denoising=True; sc.cycles.device='CPU'; sc.view_settings.view_transform='Standard'; w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(1,1,1,1); w.node_tree.nodes['Background'].inputs[1].default_value=.95
N=[('food_apple_01',.086),('food_pomegranate_01',.098),('lemon',.072),('food_lime_01',.062),('food_pears_asian_01',.092),('sweet_potato',.12),('yellow_onion',.082),('food_avocado_01',.085)]
def mat(name,c,r=.8,noise=0):
    m=bpy.data.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=r; b.inputs['Base Color'].default_value=(*c,1)
    if noise:
        t=m.node_tree; n=t.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=9; n.inputs['Detail'].default_value=9; tc=t.nodes.new('ShaderNodeTexCoord'); mp=t.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(1.2,14,14); t.links.new(tc.outputs['Object'],mp.inputs[0]); t.links.new(mp.outputs[0],n.inputs['Vector']); rp=t.nodes.new('ShaderNodeValToRGB'); rp.color_ramp.elements[0].position=.32; rp.color_ramp.elements[1].position=.70; rp.color_ramp.elements[0].color=(*[v*.45 for v in c],1); rp.color_ramp.elements[1].color=(*[v*1.35 for v in c],1); t.links.new(n.outputs[0],rp.inputs[0]); t.links.new(rp.outputs[0],b.inputs['Base Color'])
    return m
WD=mat('wood',(.36,.24,.13),.8,1); DK=mat('dark',(.10,.07,.045),.9,1)
def box(x0,x1,y0,y1,z0,z1,m):
    bpy.ops.mesh.primitive_cube_add(size=1,location=((x0+x1)/2,(y0+y1)/2,(z0+z1)/2)); o=bpy.context.object; o.scale=(x1-x0,y1-y0,z1-z0); bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); o.data.materials.append(m); return o
C=.42
for i,(n,size) in enumerate(N):
    a=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f'{M}/{n}/m.gltf'); new=[o for o in bpy.data.objects if o not in a]; ms=[o for o in new if o.type=='MESH']
    ms=ms[:1] if n not in('food_apple_01',) else ms[:1]; o=ms[0]; me=o.data.copy(); me.transform(o.matrix_world); v=np.array([p.co for p in me.vertices]); c=(v.min(0)+v.max(0))/2; k=size/np.ptp(v,0).max(); from mathutils import Matrix; me.transform(Matrix.Scale(k,4)@Matrix.Translation(-c.tolist().__class__(-c) if 0 else (-c[0],-c[1],-c[2]))); d=np.ptp(v,0)*k; print(n,d.round(3),len(ms))
    for q in new: bpy.data.objects.remove(q)
    ox,oy=(i%4)*C+C/2,-(i//4)*C-C/2; s=float(np.sort(d)[1])*.98
    for z,inset in((0.02,.028),(.02+s*.68,.045),(.02+s*1.32,.09)):
        rows=int((C-2*inset)/(s*.88)); 
        for r in range(rows+1):
            for q in range(int((C-2*inset)/s)+1):
                x=-C/2+inset+s*.45+q*s+(r%2)*s*.5+rn.gauss(0,s*.06); y=-C/2+inset+s*.45+r*s*.88+rn.gauss(0,s*.06)
                if max(abs(x),abs(y))>C/2-inset-s*.30: continue
                h=bpy.data.objects.new('f',me); h.location=(ox+x,oy+y,z+s*.4+rn.gauss(0,s*.05)); h.rotation_euler=(rn.uniform(0,6.28),rn.uniform(0,6.28),rn.uniform(0,6.28)) if n not in('sweet_potato','lemon','food_avocado_01') else (rn.uniform(0,6.28),rn.gauss(0,.25),rn.gauss(.3,.5)); g=rn.uniform(.93,1.05); h.scale=(g,g,g); sc.collection.objects.link(h)
    e=.016; H=.105
    for sgn in(-1,1): box(ox+sgn*(C/2-e/2)-e/2,ox+sgn*(C/2-e/2)+e/2,oy-C/2,oy+C/2,0,H,WD); box(ox-C/2,ox+C/2,oy+sgn*(C/2-e/2)-e/2,oy+sgn*(C/2-e/2)+e/2,0,H,WD)
    box(ox-C/2,ox+C/2,oy-C/2,oy+C/2,-.02,0,DK)
# the front of the counter: two rows of slatted crates, seen from the front (built lying, below the fruit)
y0=-2*C; W=4*C; HF=C
for r in range(2):
    for q in range(4):
        x0=q*C+.004; x1=x0+C-.008; a=y0-(r+1)*HF/2+.004; b=a+HF/2-.008; box(x0,x1,a,b,-.05,-.03,DK)
        for k in range(3): h=(b-a)/3; box(x0,x1,a+k*h+.006,a+(k+1)*h-.004,-.03,-.018,WD)
        for x in(x0,x1-.022): box(x,x+.022,a,b,-.02,-.004,WD)
# and a striped cloth as the silk weavers of the Zarafshan valley make them, for the other stalls
m=mat('cloth',(.5,.05,.1),.9); t=m.node_tree; im=np.zeros((128,512,4),np.float32); im[...,3]=1; cols=[(.55,.03,.10),(.80,.72,.55),(.03,.10,.32),(.78,.36,.04),(.02,.26,.22),(.80,.72,.55)]; x=0; k=0
r2=np.random.default_rng(4); xs=np.arange(512)
for yy in range(128):
    wob=6*np.sin(yy*.35)+3*np.sin(yy*.9+1); 
    for xx in range(512): u=(xx+wob*((xx//43)%2*2-1))/512*24; im[yy,xx,:3]=cols[int(u)%6]
img=bpy.data.images.new('cl',512,128,float_buffer=True); img.pixels=im.ravel(); n=t.nodes.new('ShaderNodeTexImage'); n.image=img; t.links.new(n.outputs[0],t.nodes['Principled BSDF'].inputs['Base Color'])
nx=160; V=[];F=[];U=[]
for i in range(nx+1):
    for j in(0,1): V.append((W*i/nx,y0-HF-j*HF,-.03+.012*math.sin(i*.9)+.008*math.sin(i*2.3+1)*(j*.8+.2))); U.append((i/nx,1-j))
for i in range(nx): F.append((2*i+1,2*i+3,2*i+2,2*i))
me=bpy.data.meshes.new('cloth'); me.from_pydata(V,[],F); uv=me.uv_layers.new(); [setattr(uv.data[l.index],'uv',U[l.vertex_index]) for l in me.loops]; o=bpy.data.objects.new('cloth',me); sc.collection.objects.link(o); me.materials.append(m)
cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; cam.ortho_scale=4*C; c=bpy.data.objects.new('c',cam); c.location=(2*C,-2*C,3); sc.collection.objects.link(c); sc.camera=c; sc.render.resolution_x=sc.render.resolution_y=1024; sc.render.filepath=OUT; sc.render.image_settings.file_format='PNG'; bpy.ops.render.render(write_still=True)
