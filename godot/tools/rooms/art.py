# Pictures of our own for the rooms: carpets, paintings, screens. python3 art.py OUTDIR
import sys,math,numpy as np
from PIL import Image,ImageDraw,ImageFilter,ImageFont
O=sys.argv[1]+'/'; R=np.random.default_rng(5)
def noise(h,w,s,o=4,seed=0):
    r=np.random.default_rng(seed); a=np.zeros((h,w)); k=1.
    for i in range(o): n=max(2,int(w/s*2**i)); m=max(2,int(h/s*2**i)); a+=k*np.asarray(Image.fromarray(r.random((m,n)).astype(np.float32)).resize((w,h),Image.BICUBIC)); k*=.5
    return (a-a.min())/(a.max()-a.min())
def rgb(h): return np.array([int(h[i:i+2],16) for i in(0,2,4)],float)
def carpet(name,W,H,pal,seed=1):
    """a knotted carpet: border bands, a field of small flowers and a medallion, drawn in one quarter and mirrored"""
    w,h=W//2,H//2; im=Image.new('RGB',(w,h),tuple(pal[0].astype(int))); d=ImageDraw.Draw(im); P=[tuple(p.astype(int)) for p in pal]; r=np.random.default_rng(seed)
    def flower(x,y,q,c1,c2,c3,n=8):
        for k in range(n): a=2*math.pi*k/n; d.ellipse([x+math.cos(a)*q*.62-q*.36,y+math.sin(a)*q*.62-q*.36,x+math.cos(a)*q*.62+q*.36,y+math.sin(a)*q*.62+q*.36],fill=c1)
        d.ellipse([x-q*.45,y-q*.45,x+q*.45,y+q*.45],fill=c2); d.ellipse([x-q*.18,y-q*.18,x+q*.18,y+q*.18],fill=c3)
    b=[(0,P[3]),(8,P[1]),(16,P[2]),(20,P[4]),(74,P[2]),(78,P[1]),(86,P[3]),(90,P[0])]
    for o,c in b: d.rectangle([o,o,w,h],fill=c)
    for x in range(47,w+30,54): flower(x,47,19,P[1],P[3],P[2]); d.line([x+19,47,x+35,47],fill=P[2],width=3); d.polygon([(x+27,40),(x+32,47),(x+27,54),(x+22,47)],fill=P[5])
    for y in range(47,h+30,54): flower(47,y,19,P[1],P[3],P[2]); d.polygon([(40,y+27),(47,y+22),(54,y+27),(47,y+32)],fill=P[5])
    for y in range(112,h+20,34):
        for x in range(112+(y//34%2)*17,w+20,34): c=P[[1,5,2][(x//34+y//34)%3]]; flower(x,y,7,c,P[3],c,6); d.line([x+8,y+8,x+14,y+14],fill=P[4],width=2)
    # corner fans and the middle medallion
    for (cx,cy,k) in((90,90,1.),(w,h,1.45)):
        for q,c in((190,P[2]),(182,P[4]),(150,P[1]),(144,P[0]),(110,P[2]),(104,P[5]),(66,P[3]),(30,P[1])):
            n=16; pts=[(cx+math.cos(a)*q*k*(1+.07*math.cos(a*n)),cy+math.sin(a)*q*k*.82*(1+.07*math.cos(a*n))) for a in np.linspace(0,2*math.pi,200)]; d.polygon(pts,fill=c)
        for q in(165,126,85):
            for a in np.linspace(0,2*math.pi,int(q/7),endpoint=False): flower(cx+math.cos(a)*q*k,cy+math.sin(a)*q*k*.82,8,P[3] if q!=85 else P[2],P[0],P[2],6)
    d.rectangle([0,0,w,88],outline=None); q=np.asarray(im).astype(float)
    # borders again over the corner fans
    im2=Image.fromarray(q.astype(np.uint8)); a=np.concatenate([q,q[:,::-1]],1); a=np.concatenate([a,a[::-1]],0)
    kn=1+.13*(R.random(a.shape[:2])-.5)+.05*np.sin(np.arange(a.shape[0])*2.1)[:,None]; ab=.88+.2*noise(a.shape[0],a.shape[1],90,3,seed)+0; a=a*kn[...,None]*ab[...,None]; Image.fromarray(np.clip(a,0,255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.6)).save(O+name+'.png')
carpet('rug1',1024,704,[rgb('6e1f1c'),rgb('c79a57'),rgb('e6d8bb'),rgb('1f2f4a'),rgb('3a1412'),rgb('a5512f')],1)
carpet('rug2',704,1024,[rgb('8a8f8e'),rgb('b9b3a4'),rgb('ded9cc'),rgb('55606a'),rgb('6f7779'),rgb('a48f74')],2)
def hills(name,W,H,sky,cols,seed):
    y=np.linspace(0,1,H)[:,None]; a=np.zeros((H,W,3)); a[:]=rgb(sky[0])*(1-y[...,None])+rgb(sky[1])*y[...,None]; yy,xx=np.mgrid[0:H,0:W]; s=np.hypot(xx-W*.68,yy-H*.3); a=np.where((s<H*.085)[...,None],rgb(sky[2]),a)
    for i,c in enumerate(cols):
        n=noise(1 if 0 else 2,W,W/(2+i),5,seed+i)[0]; l=H*(.36+.13*i)+n*H*.22-H*.05; m=yy>l; f=np.clip((yy-l)/(H*.3),0,1)[...,None]; a=np.where(m[...,None],rgb(c)*(1-f*.35)+rgb(sky[1])*f*.35*(.6-.1*i),a)
    a*=(.93+.14*noise(H,W,14,3,seed+20))[...,None]; Image.fromarray(np.clip(a,0,255).astype(np.uint8)).save(O+name+'.png')
hills('art1',768,512,('e9d7bd','f0b98a','fff0cf'),['b98a76','8b5f5f','5a4354','33304a'],3)
hills('art2',512,768,('cfdde0','eee6d6','fbf6e6'),['a9bcb8','7b9a94','4f726f','2b4a4c'],8)
def arcs(name,W,H,bg,cols,seed):
    im=Image.new('RGB',(W*2,H*2),tuple(rgb(bg).astype(int))); d=ImageDraw.Draw(im); r=np.random.default_rng(seed)
    for i,(x,y,q,a,b_) in enumerate([(.35,.62,.42,180,360),(.62,.40,.30,0,180),(.70,.76,.24,0,360),(.24,.24,.17,0,360),(.55,.60,.12,90,270)]): X,Y,Q=x*W*2,y*H*2,q*min(W,H)*2; d.pieslice([X-Q,Y-Q,X+Q,Y+Q],a,b_,fill=tuple(rgb(cols[i%len(cols)]).astype(int)))
    for k in range(9): d.line([(W*2*.1,H*2*(.86+k*.008)),(W*2*.9,H*2*(.86+k*.008))],fill=tuple(rgb(cols[0]).astype(int)),width=2)
    a=np.asarray(im.resize((W,H),Image.LANCZOS)).astype(float); a*=(.94+.1*noise(H,W,6,3,seed))[...,None]; Image.fromarray(np.clip(a,0,255).astype(np.uint8)).save(O+name+'.png')
arcs('art3',512,768,'ece4d6',['2f4a4a','c0714a','d9b27c','8d9b86','3b3a38'],1); arcs('art4',768,512,'e7ddcf',['274156','b5563c','e0b978','9aa58f','44403c'],2)
def suzani(name,N):
    im=Image.new('RGB',(N*2,N*2),(236,226,205)); d=ImageDraw.Draw(im); c=[(150,32,30),(28,58,88),(196,120,48),(70,100,60)]
    def fl(x,y,q,k):
        for w,(cc) in((1.,c[k%4]),(.86,(236,226,205)),(.80,c[(k+1)%4]),(.55,(236,226,205)),(.48,c[k%4]),(.2,c[2])):
            n=12; d.polygon([(x+math.cos(a)*q*w*(1+.10*math.cos(n*a)),y+math.sin(a)*q*w*(1+.10*math.cos(n*a))) for a in np.linspace(0,2*math.pi,220)],fill=cc)
    M=N; fl(M,M,N*.46,0)
    for i in range(8): a=i*math.pi/4; fl(M+math.cos(a)*N*.72,M+math.sin(a)*N*.72,N*.17,i%2+1)
    for sx in(.12,1.88):
        for sy in(.12,1.88): fl(N*sx,N*sy,N*.1,0)
    d.rectangle([12,12,2*N-12,2*N-12],outline=c[0],width=12); a=np.asarray(im.resize((N,N),Image.LANCZOS)).astype(float); y,x=np.mgrid[0:N,0:N]; a*=(1+.05*np.sin(x*2.2)*np.sin(y*2.2)+.06*(noise(N,N,60,3,4)-.5))[...,None]; Image.fromarray(np.clip(a,0,255).astype(np.uint8)).save(O+name+'.png')
suzani('suzani',768)
F=lambda s:ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',s)
def screen(name,W,H,kind):
    im=Image.new('RGB',(W,H),(14,20,32)); d=ImageDraw.Draw(im); r=np.random.default_rng(3)
    if kind=='chart':
        d.rectangle([0,0,W,34],fill=(22,32,52)); d.text((12,8),'QIROL BIRJA',font=F(16),fill=(230,200,120)); y=H*.55
        for i in range(56):
            o=y; y=np.clip(y+r.normal(-1.2,11),H*.2,H*.8); x=16+i*(W-32)/56; c=(60,200,120) if y<o else (225,80,80); d.line([x+3,min(o,y)-r.random()*14,x+3,max(o,y)+r.random()*14],fill=c); d.rectangle([x,min(o,y),x+6,max(o,y)+1],fill=c)
        for i in range(5): d.line([12,60+i*(H-90)/4,W-12,60+i*(H-90)/4],fill=(34,46,70))
    else:
        d.rectangle([0,0,W*.2,H],fill=(24,30,44)); d.rectangle([W*.2,0,W,28],fill=(30,38,56))
        for i in range(12): d.rectangle([W*.2+18,46+i*22,W*.2+18+r.integers(120,int(W*.7)),55+i*22],fill=[(110,150,210),(200,205,215),(120,190,150),(210,170,110)][i%4])
        for i in range(9): d.rectangle([12,46+i*26,W*.2-14,56+i*26],fill=(70,84,112))
    im.save(O+name+'.png')
screen('scr_chart',512,300,'chart'); screen('scr_work',512,300,'work')
