# mapbig.py MODELS : the houses that no map has (invented and real ones of raise.py) drawn into the small map's pictures too; again after gamew.sh (town: over map0.webp, the picture of mapimg.py)
import sys,json,numpy as np; from PIL import Image,ImageDraw
S='/tmp/claude-0/s/512271166213/scratchpad/'; M=sys.argv[1]; Kx=4
for f,x0,z0,sh in(('samarkand',-1200,-980,(('sam','in_town'),('sam2','in_south'))),('samarkand3',-3360,-4340,(('sam4','in_strip'),))):
    p=f'{M}/{f}/map.webp'; src=Image.open(S+'big/map0.webp' if f=='samarkand' else p); al=src.convert('RGBA').getchannel('A') if src.mode=='RGBA' else None; im=src.convert('RGB'); w,h=im.size; m=Image.new('L',(w*Kx//2,h*Kx//2),0); d=ImageDraw.Draw(m); k=.5*Kx/2; n=0
    for s,i in sh:
        for b in json.load(open(S+'sam4/inf/'+i+'.json'))+json.load(open(S+s+'/out/layout2.json'))['buildings']:
            if b.get('gate'): continue
            if s=='sam' and b['p'][0][0][1]>1120: continue
            d.polygon([((x-x0)*k,(z-z0)*k) for x,z in b['p'][0]],fill=255); n+=1
    a=np.asarray(im).astype(float); t=np.asarray(m.resize((w,h),Image.BOX)).astype(float)[...,None]/255; road=((a.max(2)-a.min(2)<14)&(a.mean(2)>96))[...,None]; t=np.where(road,0,t); out=a*(1-t)+np.array([88,84,78.])*t; o=Image.fromarray(out.round().astype('u1')); al is not None and o.putalpha(al); assert al is not None or f=='samarkand','the strip lost its see-through part: run gamew.sh first'; o.save(p,quality=88,method=6); print(f,n)
