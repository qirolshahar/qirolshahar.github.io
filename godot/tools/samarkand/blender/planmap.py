# the plan from above with the measured trees: planmap.py LAYOUT.json OUT.jpg [x0,z0,x1,z1] [scale]
import json,sys,numpy as np
from PIL import Image,ImageDraw
L=json.load(open(sys.argv[1])); X0,Z0,X1,Z1=[float(v) for v in sys.argv[3].split(',')] if len(sys.argv)>3 else L['area']; k=float(sys.argv[4]) if len(sys.argv)>4 else 1
im=Image.new('RGB',(int((X1-X0)*k),int((Z1-Z0)*k)),(214,196,150)); d=ImageDraw.Draw(im); P=lambda r:[((x-X0)*k,(z-Z0)*k) for x,z in r]
for n,c in(('green',(140,180,90)),('parking',(120,120,130)),('ped',(200,170,190)),('walk',(170,150,150)),('service',(150,150,150)),('carriage',(70,70,75)),('water',(80,130,200))):
    for r in L[n]:
        d.polygon(P(r[0]),fill=c)
        for h in r[1:]: d.polygon(P(h),fill=(214,196,150))
C={'mahalla':(190,110,60),'russian':(200,60,60),'flats':(90,60,160),'public':(40,110,160),'shop':(220,140,20),'hotel':(160,20,120),'sacred':(0,140,140),'shed':(120,90,60)}
for b in L['buildings']: d.polygon(P(b['p'][0]),fill=C[b['st']])
q=np.load('/tmp/claude-0/s/512271166213/scratchpad/chm/chm.npz'); h=q['h']; t=q['t']
import math
W,H=im.size; xs=X0+(np.arange(W)+.5)/k; zs=Z0+(np.arange(H)+.5)/k; a=6378137.; mx=np.radians(66.9660+xs/85707.86)*a; my=np.log(np.tan(np.pi/4+np.radians(39.6530-zs/110990)/2))*a
ci=((mx-t[2])/t[0]).astype(int).clip(0,h.shape[1]-1); ri=((my-t[5])/t[4]).astype(int).clip(0,h.shape[0]-1); c=h[ri[:,None],ci[None]].astype(float); A=np.asarray(im).astype(float); m=(np.clip(c/12,0,.8)*(c>2))[...,None]; A=A*(1-m)+np.array([0,90,0])*m
Image.fromarray(A.astype(np.uint8)).save(sys.argv[2],quality=88)
