# puts the rendered boards in the places of the plain ones, and writes what shines after dark as a second, half-size picture
import json,os,sys,numpy as np; from PIL import Image
S='/tmp/claude-0/s/512271166213/scratchpad/peshl/'; G='/home/user/oyin/godot/models/'; C=json.load(open(S+'cells.json'))
lin=lambda a:np.where(a<=.04045,a/12.92,((a+.055)/1.055)**2.4); srgb=lambda a:np.where(a<=.0031308,a*12.92,1.055*np.clip(a,0,None)**(1/2.4)-.055)
print({k:len(v) for k,v in C.items()}); miss=set()
for sh,cells in C.items():
    d=sh if sh.startswith('samarkand') else {'1':'samarkand','2':'samarkand2','3':'samarkand3'}[sh[-1]]
    im=np.asarray(Image.open(S+f'keep/{d}.webp').convert('RGBA')).astype('f4')/255; rgb=im[...,:3].copy(); e=lin(rgb)*np.clip((im[...,3:]-.16),0,1)*1.0
    for slug,x,y,_ in cells:
        p=S+f'out/{slug}.png'
        if not os.path.exists(p) or not os.path.exists(p[:-4]+'_e.png'): miss.add(slug); continue
        a=np.asarray(Image.open(p).convert('RGB').resize((560,112),Image.LANCZOS)).astype('f4')/255; b=np.asarray(Image.open(p[:-4]+'_e.png').convert('RGB').resize((560,112),Image.LANCZOS)).astype('f4')/255
        pad=lambda q:np.pad(q,((4,4),(4,4),(0,0)),mode='edge')
        x,y=int(x),int(y); H,W=rgb.shape[:2]; y0,x0=max(y-4,0),max(x-4,0); A,B=pad(a),lin(pad(b)); A,B=[q[y0-(y-4):,x0-(x-4):] for q in(A,B)]; h=min(A.shape[0],H-y0); w=min(A.shape[1],W-x0); rgb[y0:y0+h,x0:x0+w]=A[:h,:w]; e[y0:y0+h,x0:x0+w]=B[:h,:w]
    H,W=rgb.shape[:2]; e2=e.reshape(H//2,2,W//2,2,3).mean((1,3))
    Image.fromarray((rgb*255+.5).clip(0,255).astype('uint8')).save(G+d+'/boards.webp',quality=90,method=6); Image.fromarray((srgb(e2)*255+.5).clip(0,255).astype('uint8')).save(G+d+'/boards_e.webp',quality=82,method=6)
    print(d,[os.path.getsize(G+d+'/'+n) for n in('boards.webp','boards_e.webp')])
print('missing',sorted(miss))
