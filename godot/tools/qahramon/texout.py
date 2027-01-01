import cv2,os
S='/tmp/claude-0/s/512271166213/scratchpad/hum/out/'; O='/home/user/oyin/godot/models/qahramon/'
for a,b,q in(('head','yuz',94),('head_n','yuz_n',95),('skin','teri',94),('skin_n','teri_n',95),('cloth','jinsi',92),('cloth_n','jinsi_n',95),('vest_n','mayka_n',96),('vest_a','mayka_a',92),('hair','soch',95)):
    im=cv2.imread(S+a+'.png',cv2.IMREAD_UNCHANGED); cv2.imwrite(O+b+'.webp',im,[cv2.IMWRITE_WEBP_QUALITY,q]); n=b.endswith('_n'); f=O+b+'.webp.import'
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
