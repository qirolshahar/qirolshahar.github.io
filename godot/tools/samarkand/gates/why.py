import pickle,json,math,collections,numpy as np
from PIL import Image,ImageDraw
import os; S=os.environ['WORK']+'/'
walls,geo,seg,_,own=pickle.load(open(S+'geo.pkl','rb')); good,fl,ends,H=pickle.load(open(S+'close.pkl','rb')); res=pickle.load(open(S+'round.pkl','rb')); W=set(walls); bad=W-good
o=json.load(open(S+'sd.json')); U=[]
for d in('','2','3'): U+=json.load(open(S+'wd/units_samarkand%s.json'%d))
P=np.array([[u[3],u[5]] for u in U]); cnt=collections.Counter(); kind={}
for w in walls:
    (a0,a1),(b0,b1)=ends[w]; c=((a0[0]+b1[0])/2,(a0[1]+b1[1])/2); l=math.dist(a0,b0); u=((b0[0]-a0[0])/l,(b0[1]-a0[1])/l); d=P-np.array(c); al=d@np.array(u); ac=d@np.array([-u[1],u[0]])
    i=np.where((abs(al)<l/2+.15)&(abs(ac)<.35))[0]; i=[k for k in i if abs(U[k][6]*u[1]-U[k][7]*u[0])<.1]
    kind[w]=[int(k) for k in i]; cnt[('bad ' if w in bad else 'good ')+(U[i[0]][0] if len(i) else '-')]+=1
print(cnt.most_common(50)); pickle.dump(kind,open(S+'kind.pkl','wb'))
L=lambda s:np.percentile([math.dist(ends[w][0][0],ends[w][1][0]) for w in s],[5,25,50,75,95]).round(1); hh=lambda s:np.percentile([H[w][1]-H[w][0] for w in s],[5,25,50,75,95]).round(1)
print('len good',L(good),'bad',L(bad),'height',hh(good),hh(bad))
def plot(cx,cz,r,name,k=5):
    im=Image.new('RGB',(int(2*r*k),)*2,(235,235,225)); d=ImageDraw.Draw(im); q=lambda p:((p[0]-cx+r)*k,(p[1]-cz+r)*k)
    for e in o['edges']:
        p=e['p']; d.line([q(a) for a in zip(p[::2],p[1::2])],fill=(170,170,170),width=int(e['w']*k))
    for g,(ks,t) in enumerate(geo):
        if g in W: continue
        for s in ks:
            if abs(s[0][0]-cx)<r+20 and abs(s[0][1]-cz)<r+20: d.line([q(s[0]),q(s[1])],fill=(60,60,60),width=1)
    for w in walls:
        (a0,a1),(b0,b1)=ends[w]
        if abs(a0[0]-cx)<r+10 and abs(a0[1]-cz)<r+10:
            R=res.get(w); c=(220,30,30) if w in bad else (30,140,40) if R is None else (230,140,0); d.polygon([q(a0),q(a1),q(b1),q(b0)],fill=c)
    for w,i,g in fl:
        if abs(g[0][0]-cx)<r+10 and abs(g[0][1]-cz)<r+10: d.polygon([q(x) for x in g],fill=(40,90,230))
    im.save(S+name)
plot(-470,250,60,'p1.png',8); plot(-250,-2400,90,'p2.png',6)
