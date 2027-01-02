import cv2,os,numpy as np
def hem(im):
    # the vest's seam up the back: its gutter filled from beside it, and the crumpled bit at the hem (glb.py lays it smooth) painted over with the cloth next to it
    f=im.astype(np.float32); h,w=f.shape[:2]; k=w/2048; X=np.arange(w)/k; X=np.minimum(X,2047-X); Y=np.arange(h)/h*2048; ss=lambda a,b,v:(lambda t:t*t*(3-2*t))(np.clip((v-a)/(b-a),0,1))
    for left in(1,0):
        side=(np.arange(w)<w//2) if left else (np.arange(w)>=w//2); at=lambda a,b:f[:,side&(X>=a)&(X<b)].mean(1,keepdims=True)
        wg=(ss(38,33,X)*side)[None,:]; wh=(ss(135,108,X)*side)[None,:]*ss(1835,1862,Y)[:,None]
        if f.ndim==3: wg=wg[...,None]; wh=wh[...,None]
        a,b=at(36,46),at(136,170); b=cv2.GaussianBlur(b.reshape(h,-1),(1,9),0).reshape(b.shape); f=f*(1-wg)+a*wg; f=f*(1-wh)+b*wh
    return np.clip(f+.5,0,255).astype(np.uint8)
S='/tmp/claude-0/s/512271166213/scratchpad/hum/out/'; O='/home/user/oyin/godot/models/qahramon/'
import sys; ONLY=sys.argv[1:]
for a,b,q in(('head','yuz',94),('head_n','yuz_n',95),('skin','teri',94),('skin_n','teri_n',95),('cloth','jinsi',92),('cloth_n','jinsi_n',95),('vest_n','mayka_n',96),('vest_a','mayka_a',92),('hair','soch',95)):
    if ONLY and a not in ONLY: continue
    im=cv2.imread(S+a+'.png',cv2.IMREAD_UNCHANGED); im=hem(im) if a[:4]=='vest' else im; cv2.imwrite(O+b+'.webp',im,[cv2.IMWRITE_WEBP_QUALITY,q]); n=b.endswith('_n'); f=O+b+'.webp.import'
    if not os.path.exists(f):
        open(f,'w').write(f'''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://models/qahramon/{b}.webp"

[params]

compress/mode=2
compress/high_quality={'true' if b in('yuz','teri') else 'false'}
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/normal_map={1 if n else 2}
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/fix_alpha_border={'true' if b=='soch' else 'false'}
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
''')
print(sum(os.path.getsize(O+x) for x in os.listdir(O))/1e6,'MB')
