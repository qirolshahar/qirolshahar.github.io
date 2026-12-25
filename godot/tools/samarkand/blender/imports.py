# the import settings of the city's pictures
import os,sys
D=sys.argv[1]; A={'ground':(6,4),'front':(6,5),'frontn':(6,5),'mask':(8,15),'scan2048':(4,3),'scan1024':(8,5),'l_scan2048':(4,3),'l_scan1024':(8,5),'twigs':(4,6)}
ONE={'signs':(2,0),'far':(2,0),'bark':(2,0),'noise':(0,0),'l_sun':(2,1),'l_amb':(2,1),'l_rsun':(2,1),'l_ramb':(2,1),'l_wall':(2,1),'l_wallamp':(2,1),'dome':(2,0)}
for n in os.listdir(D):
    if not n.endswith('.webp'): continue
    k=n[:-5]; p=f'{D}/{n}.import'; uid=''
    if os.path.exists(p): uid=next((l for l in open(p) if l.startswith('uid=')),'')
    if k in A: t=f'''[remap]

importer="2d_array_texture"
type="CompressedTexture2DArray"
{uid}
[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
slices/horizontal={A[k][0]}
slices/vertical={A[k][1]}
'''
    else:
        m,c=ONE.get(k,(2,0)); t=f'''[remap]

importer="texture"
type="CompressedTexture2D"
{uid}
[params]

compress/mode={m}
compress/high_quality=false
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/normal_map=2
compress/channel_pack={c}
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=1
detect_3d/compress_to=0
'''
    open(p,'w').write(t)
