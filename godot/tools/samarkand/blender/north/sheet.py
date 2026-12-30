# street pictures side by side with the houses' numbers over them: sheet.py from to out
import json,math,sys
from PIL import Image,ImageDraw,ImageFont
from shapely.geometry import Polygon,LineString,Point
from shapely.strtree import STRtree
S='/tmp/claude-0/s/512271166213/scratchpad/'; a,b,o=int(sys.argv[1]),int(sys.argv[2]),sys.argv[3]
B=json.load(open(S+'sam4/hs/bld.json')); P=[Polygon(q['p'][0]).buffer(0) for q in B]; T=STRtree(P); pos={l.split()[0]:list(map(float,l.split()[1:])) for l in open(S+'sam4/hs/sv/pos.txt')}; pk=json.load(open(S+'sam4/hs/pick.json'))
poi=json.load(open(S+'sam4/hs/osm_poi.json')); W,H=495,205; F=ImageFont.truetype('/home/user/oyin/godot/fonts/NotoSans-Bold.ttf',15); R=[]; done=set(open(S+'sam4/hs/seen.txt').read().split()) if __import__('os').path.exists(S+'sam4/hs/seen.txt') else set(); keys=sys.argv[4].split(",") if len(sys.argv)>4 else [v['k'] for v in pk[a:b] if v['k'] in pos and v['k'] not in done][:24]; open(S+'sam4/hs/seen.txt','a').write(' '.join(keys)+' ')
C=4; im=Image.new('RGB',(C*W,((len(keys)+C-1)//C)*(H+20)),(20,20,20)); d=ImageDraw.Draw(im); K={v['k']:v for v in pk}; nr=json.load(open(S+'sam4/hs/nr.json')) if __import__('os').path.exists(S+'sam4/hs/nr.json') else {}
for n,k in enumerate(keys):
    la,lo,fv,h=pos[k]; x=(lo-66.9660)*85707.86; z=(39.6530-la)*110990; q=Image.open(S+f'sam4/hs/sv/{k}.jpg').crop((0,58,1000,472)).resize((W,205)); X,Y=(n%C)*W,(n//C)*(H+20); im.paste(q,(X,Y+20)); see={}
    f=math.radians(fv)/2; hf=math.atan(math.tan(f)*1000/560) if fv<80 else f   # Google's fov is the larger side
    for i in range(-40,41):
        t=math.atan(i/40*math.tan(hf)); an=math.radians(h)+t; l=LineString([(x,z),(x+math.sin(an)*60,z-math.cos(an)*60)]); best=None
        for j in T.query(l):
            e=l.intersection(P[j]); 
            if not e.is_empty: g=e.distance(Point(x,z)); best=min(best,(g,int(j))) if best else (g,int(j))
        if best and best[0]>.5: see.setdefault(best[1],[]).append((i,best[0]))
    d.text((X+3,Y+1),f"{k} {K[k]['s'][:14]} ({x:.0f},{z:.0f})",font=F,fill=(255,220,90)); r=[]
    for j,v in see.items():
        if len(v)<4: continue
        u0,u1=v[0][0],v[-1][0]; xa,xb=X+(u0/40+1)*W/2,X+(u1/40+1)*W/2; c=(90,255,120) if B[j]['new'] else (255,120,60); d.line((xa+2,Y+22,xb-2,Y+22),fill=c,width=4); nm=nr.setdefault(str(B[j]['id']),len(nr)+1); d.text(((xa+xb)/2-12,Y+24),str(nm),font=F,fill=c,stroke_width=2,stroke_fill=(0,0,0)); c_=P[j]
        ps=[p['n'] or p.get('en') or p['t'] for p in poi if c_.distance(Point(p['x'],p['z']))<4][:3]; r.append(f"{nm}:{B[j]['st'] or 'new'}/{B[j]['lv']}/{c_.area:.0f}m2/{min(e for _,e in v):.0f}m"+(' ['+'; '.join(ps)+']' if ps else ''))
    R.append(f'{k} '+' | '.join(r))
im.save(S+'sam4/hs/'+o,quality=86); json.dump(nr,open(S+'sam4/hs/nr.json','w')); print('\n'.join(R))
