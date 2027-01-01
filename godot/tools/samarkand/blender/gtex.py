# pictures for the game: ground and roofs as layers of one array, fronts as layers of another
# usage: python3 -I gtex.py SAMDIR OUT what
import sys,os,json,numpy as np
from PIL import Image,ImageEnhance,ImageFilter
W,OUT,WHAT=sys.argv[1:4]; PH,FAC=W+'/ph',W+'/fac'; SUN=np.array([.6862,-.3649,.6293]); R=1024
def lin(a): return np.where(a<.04045,a/12.92,((a+.055)/1.055)**2.4)
def srgb(a): a=np.clip(a,0,1); return np.where(a<.0031308,a*12.92,1.055*a**(1/2.4)-.055)
def grid(L,nx,mode):
    ny=(len(L)+nx-1)//nx; h,w=L[0].shape[:2]; o=np.zeros((ny*h,nx*w,L[0].shape[2]),np.uint8)
    for i,a in enumerate(L): o[i//nx*h:(i//nx+1)*h,i%nx*w:(i%nx+1)*w]=a
    return Image.fromarray(o,mode)
#   layer: photo, metres, tint, saturation, strength of the small relief
G={'asphalt':('asphalt_04',3.0,(.62,.62,.63),.35,.8),'asphalt2':('asphalt_02',3.4,(1.02,1.0,.97),.5,.8),'service':('asphalt_02',3.0,(.95,.94,.92),.5,.8),'parking':('asphalt_04',3.0,(.72,.71,.70),.35,.8),'walk':('concrete_pavers_03',2.2,(.95,.93,.92),.45,1),'lane':('gravel_concrete_03',2.6,(1.0,.97,.90),.5,.8),'ped':('floor_pavement',2.4,(1.05,1.0,.95),.55,1),'green':('leafy_grass',2.6,(.52,.88,.34),1.15,.7),'yard':('park_dirt',3.0,(1.15,1.12,1.05),.6,.8),'stone':('grey_plaster_02',2.0,(1.35,1.33,1.28),.25,.6),'kerb':('grey_plaster_02',2.0,(1.05,1.03,1.0),.3,.6),'ariq':None,'paint':None,'granite':('granite_tile_04',2.0,(1.05,1.02,1.0),.35,.8),'gdark':('granite_tile_03',1.6,(.42,.42,.43),.35,.8),'gred':('granite_tile_03',1.8,(1.75,1.28,1.08),1.25,.8),'soil':('park_dirt',1.6,(.42,.36,.30),.8,.8),'water':None,'zinc':('corrugated_iron',2.0,(.62,.64,.66),.4,0),'slate':('asbestos_sheet_02',2.0,(.95,.95,.94),.4,0),'red':('box_profile_metal_sheet',2.0,(.75,.55,.5),.8,0),'flat':('bitumen',3.0,(1.5,1.45,1.4),.4,0),'cope':('grey_plaster_02',2.0,(1.1,1.08,1.04),.3,0),'rbrick':('brick_wall_11',1.6,(1.45,1.22,.86),.8,1),'slab':('concrete_pavement',2.4,(1.484,1.484,1.484),.22,1)}
PLAIN={'ariq':(.045,.050,.042),'paint':(.62,.62,.60),'water':(.03,.07,.075)}
if WHAT=='ground':
    L=[]; meta={}
    for k,q in G.items():
        if q is None: a=np.zeros((R,R,4),np.uint8); a[...,:3]=(srgb(np.array(PLAIN[k]))*255).round(); a[...,3]=128; L.append(a); meta[k]=[2.0,*PLAIN[k]]; continue
        im,size,gain,sat,ns=q; c=lin(np.asarray(Image.open(f'{PH}/{im}_c.jpg').convert('RGB').resize((R,R),Image.LANCZOS)).astype(float)/255); y=c.mean(2,keepdims=True); c=(y+(c-y)*sat)*np.array(gain); n=np.asarray(Image.open(f'{PH}/{im}_n.jpg').convert('RGB').resize((R,R),Image.LANCZOS)).astype(float)/255*2-1; n[...,:2]*=ns; n/=np.linalg.norm(n,axis=2,keepdims=True); s=np.clip((n@SUN)/SUN[2],0,2)/2
        a=np.zeros((R,R,4),np.uint8); a[...,:3]=(srgb(c)*255).round(); a[...,3]=(s*255).round(); L.append(a); meta[k]=[size,*[float(v) for v in c.mean((0,1))]]; print(k,np.round(c.mean((0,1)),3),round(float(s.std()),3))
    grid(L,6,'RGBA').save(OUT+'/ground.png'); json.dump(meta,open(OUT+'/ground.json','w'))
FR=['pgg','shop1','shop2','shop3','pgb','shop5','shop7','pgw','pnl_a','glz_a','caf_a','mal_a','neo_g','arc_a','bnk_a','col_a','mah_a','mah_b','mah_c','mah_e','mah_plain','rus_plain','pub_plain','wst_plain','wbr_plain','wpl_plain','shu_a','pub_b','sac_a','mod_dom','kv_a','alu_a','yb_a','yb_up','kb_a','kb_up','so_a','rc_a','rc_b','gl9','par_a','par_b','sov_u','htl_u','arc_u','neo_m','neo_t','khr_u','twr_u','rib_u','scr_a','dom_2','dom_k','mad_a','fen_a','nbk_u','gat_a','gat_b','gat_c','grg_a','yw_a','yw_u','hov_a','hov_b']
if WHAT in('front','frontn'):
    L=[]
    for k in FR:
        if WHAT=='front':
            c=Image.open(f'{FAC}/{k}_c.png').convert('RGB').resize((R,R),Image.LANCZOS); g=Image.open(f'{FAC}/{k}_g.png').convert('L').resize((R,R),Image.LANCZOS); a=np.dstack([np.asarray(c),np.asarray(g)])
        else:
            n=np.asarray(Image.open(f'{FAC}/{k}_n.png').convert('RGB').resize((R//2,R//2),Image.LANCZOS)); h=np.asarray(Image.open(f'{FAC}/{k}_h.png').convert('RGB').convert('L').resize((R//2,R//2),Image.LANCZOS)); a=np.dstack([n[...,0],n[...,1],h,np.full_like(h,255)])
        L.append(a)
    grid(L,8,'RGBA').save(OUT+f'/{WHAT}.png')
if WHAT=='mask':
    z=np.load(W+'/out/sunmask.npz'); L=[]
    for k in FR:
        m=z[k] if k in z.files else np.full((16,256,256),255,np.uint8)
        for q in range(4): L.append(np.ascontiguousarray(m[q*4:q*4+4,::-1].transpose(1,2,0)))
    im=grid(L,8,'RGBA'); print(len(L),im.size); im.save(OUT+'/mask.png')
if WHAT=='trim':      # what in every front has a colour of its own (red), its doors and gates (green), its frames (blue); and how light they are in the picture
    L=[]; lum={'door':[],'frame':[]}; lin=lambda c:np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
    for k in FR:
        t=np.asarray(Image.open(f'{sys.argv[4]}/{k}_t.png').convert('RGB').resize((512,512),Image.BOX)); c=lin(np.asarray(Image.open(f'{FAC}/{k}_c.png').convert('RGB').resize((512,512),Image.BOX))/255.)@np.array([.30,.59,.11]); L.append(np.ascontiguousarray(t))
        for q,b in(('door',1),('frame',2)): m=t[...,b]>200; lum[q].append(round(float(np.median(c[m])),4) if m.sum()>150 and not (q=='frame' and k.startswith(('shop','glz','caf','mal','alu','neo','bnk','gl9','sov','col','twr','rib','pub','htl','arc','shu'))) else 0.)
    im=Image.fromarray(np.concatenate([np.concatenate(L[i:i+8],1) for i in range(0,64,8)])); im.save(OUT+'/trim.webp',lossless=True); json.dump(lum,open(OUT+'/trim.json','w')); print(im.size,{k:v for k,v in zip(FR,zip(lum['door'],lum['frame'])) if sum(v)})
