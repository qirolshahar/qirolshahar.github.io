# the faces of the road signs, drawn as the traffic rules have them; 8 x 4 cells of 256
import sys,math; from PIL import Image,ImageDraw,ImageFont
OUT=sys.argv[1]; F='/home/user/oyin/godot/fonts/NotoSans-Bold.ttf'; K=4; C=256*K; W=Image.new('RGBA',(8*C,4*C),(0,0,0,0))
BL=(0,72,160,255); RD=(196,22,28,255); WH=(240,240,236,255); BK=(18,18,20,255); YE=(246,190,20,255)
def cell(i):
    im=Image.new('RGBA',(C,C),(0,0,0,0)); return im,ImageDraw.Draw(im),(lambda *a:[v*K for v in a])
def put(i,im): W.paste(im,((i%8)*C,(i//8)*C))
def txt(d,x,y,t,s,c): f=ImageFont.truetype(F,int(s*K)); b=d.textbbox((0,0),t,font=f); d.text((x*K-(b[0]+b[2])/2,y*K-(b[1]+b[3])/2),t,font=f,fill=c)
def man(d,x,y,s,c,leg=1):
    q=lambda *a:[(x+u*s)*K if k%2==0 else (y+u*s)*K for k,u in enumerate(a)]
    d.ellipse(q(-8,-62,8,-46),fill=c); d.line(q(0,-44,-4,-8),fill=c,width=int(13*s*K)); d.line(q(-4,-10,-22,28),fill=c,width=int(9*s*K)); d.line(q(-4,-10,14,8,18,30),fill=c,width=int(9*s*K)); d.line(q(-2,-38,-20,-20),fill=c,width=int(7*s*K)); d.line(q(0,-38,18,-22),fill=c,width=int(7*s*K))
# 0 crossing
im,d,q=cell(0); d.rounded_rectangle(q(10,10,246,246),radius=18*K,fill=WH); d.rounded_rectangle(q(17,17,239,239),radius=14*K,fill=BL); d.polygon(q(128,42,222,212,34,212),fill=WH); man(d,132,152,1.05,BK); [d.line(q(62+i*26,206,72+i*22,186),fill=BK,width=7*K) for i in range(6)]; put(0,im)
# 1 main road
im,d,q=cell(1); d.polygon(q(128,6,250,128,128,250,6,128),fill=WH); d.polygon(q(128,14,242,128,128,242,14,128),outline=BK,fill=WH); d.polygon(q(128,52,204,128,128,204,52,128),fill=YE); put(1,im)
# 2 give way
im,d,q=cell(2); d.polygon(q(6,24,250,24,128,238),fill=RD); d.polygon(q(46,48,210,48,128,190),fill=WH); put(2,im)
# 3 stop
im,d,q=cell(3); pt=lambda r:[(128*K+r*K*math.cos(math.pi*(i+.5)/4),128*K+r*K*math.sin(math.pi*(i+.5)/4)) for i in range(8)]; d.polygon(pt(126),fill=WH); d.polygon(pt(118),fill=RD); txt(d,128,128,'STOP',74,WH); put(3,im)
def limit(i,t):
    im,d,q=cell(i); d.ellipse(q(6,6,250,250),fill=RD); d.ellipse(q(34,34,222,222),fill=WH); txt(d,128,126,t,112,BK); put(i,im)
limit(4,'40'); limit(14,'60')
# 5 no stopping
im,d,q=cell(5); d.ellipse(q(6,6,250,250),fill=RD); d.ellipse(q(30,30,226,226),fill=BL)
for a in(1,-1): c=78; d.line([(128-c)*K,(128-a*c)*K,(128+c)*K,(128+a*c)*K],fill=RD,width=24*K)
put(5,im)
# 6 no entry
im,d,q=cell(6); d.ellipse(q(6,6,250,250),fill=WH); d.ellipse(q(11,11,245,245),fill=RD); d.rectangle(q(42,104,214,152),fill=WH); put(6,im)
def arrow(d,pts,c,w,K=K):
    d.line([v*K for p in pts for v in p],fill=c,width=int(w*K),joint='curve'); (x0,y0),(x1,y1)=pts[-2:]; a=math.atan2(y1-y0,x1-x0); s=w*1.55; d.polygon([((x1+math.cos(a+t)*r)*K,(y1+math.sin(a+t)*r)*K) for t,r in((0,s*1.35),(2.2,s),(-2.2,s))],fill=c)
def blue(i):
    im,d,q=cell(i); d.ellipse(q(6,6,250,250),fill=WH); d.ellipse(q(12,12,244,244),fill=BL); return im,d,q
im,d,q=blue(7); arrow(d,[(72,72),(160,160)],WH,26); put(7,im)
im,d,q=cell(8); d.rounded_rectangle(q(10,10,246,246),radius=18*K,fill=WH); d.rounded_rectangle(q(17,17,239,239),radius=14*K,fill=BL); arrow(d,[(128,218),(128,112)],WH,36); put(8,im)
# 9 bus
im,d,q=cell(9); d.rounded_rectangle(q(34,8,222,248),radius=16*K,fill=WH); d.rounded_rectangle(q(41,15,215,241),radius=12*K,fill=BL); d.rectangle(q(58,62,198,194),fill=WH); d.rounded_rectangle(q(70,84,186,164),radius=10*K,fill=BK); [d.rectangle(q(78+i*26,92,99+i*26,120),fill=WH) for i in range(4)]; [d.ellipse(q(x-11,152,x+11,174),fill=BK) for x in(94,162)]; put(9,im)
def tri(i):
    im,d,q=cell(i); d.polygon(q(128,14,252,232,4,232),fill=RD); d.polygon(q(128,60,212,208,44,208),fill=WH); return im,d,q
im,d,q=tri(10); man(d,106,166,.86,BK); man(d,146,170,.74,BK); put(10,im)
im,d,q=blue(11)
for k in range(3):
    a=[(128+62*math.cos(t),128+62*math.sin(t)) for t in [k*2.094+.2+j*.17 for j in range(9)]]; arrow(d,a,WH,18)
put(11,im)
im,d,q=cell(12); d.rounded_rectangle(q(10,10,246,246),radius=18*K,fill=WH); d.rounded_rectangle(q(17,17,239,239),radius=14*K,fill=BL); txt(d,128,126,'P',176,WH); put(12,im)
im,d,q=cell(13); d.ellipse(q(6,6,250,250),fill=RD); d.ellipse(q(32,32,224,224),fill=WH); d.rectangle(q(58,96,146,150),fill=BK); d.polygon(q(150,112,176,112,194,132,194,150,150,150),fill=BK); [d.ellipse(q(x-13,140,x+13,166),fill=BK) for x in(84,170)]; put(13,im)
im,d,q=cell(15); d.ellipse(q(6,6,250,250),fill=RD); d.ellipse(q(32,32,224,224),fill=WH); arrow(d,[(150,190),(150,104),(92,104)],BK,20); d.line(q(66,190,190,66),fill=RD,width=20*K); put(15,im)
# rows of the great boards: three places, each to the left, ahead, to the right; four across, 512 x 128
for g,t in enumerate(('REGISTON','SIYOB BOZORI','VOKZAL')):
    for a in range(3):
        n=g*3+a; im=Image.new('RGBA',(2*C,C//2),BL); d=ImageDraw.Draw(im); 
        if g==0: d.rectangle([0,0,2*C,5*K],fill=WH)
        if g==2: d.rectangle([0,C//2-5*K,2*C,C//2],fill=WH)
        d.rectangle([0,0,5*K,C//2],fill=WH); d.rectangle([2*C-5*K,0,2*C,C//2],fill=WH)
        if g: d.rectangle([20*K,0,2*C-20*K,2*K],fill=WH)
        ax=62 if a<2 else 450; arrow(d,[[(ax+24,66),(ax-14,66)],[(ax,96),(ax,48)],[(ax-24,66),(ax+14,66)]][a],WH,17); f=ImageFont.truetype(F,50*K); b=d.textbbox((0,0),t,font=f); w=b[2]-b[0]
        if w>370*K: f=ImageFont.truetype(F,int(50*K*370*K/w)); b=d.textbbox((0,0),t,font=f)
        x=(118 if a<2 else 394)*K; d.text((x-b[0] if a<2 else x-b[2],64*K-(b[1]+b[3])/2),t,font=f,fill=WH); W.paste(im,((n%4)*2*C,2*C+(n//4)*C//2))
# a colour under the clear parts so that no dark rim shows
s=W.resize((2048,1024),Image.LANCZOS); import numpy as np; a=np.asarray(s).copy(); m=a[...,3]<8; a[m,:3]=(150,150,150); Image.fromarray(a).save(OUT); print(a.shape)
