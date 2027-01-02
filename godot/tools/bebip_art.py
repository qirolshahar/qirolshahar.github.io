import sys
from PIL import Image,ImageDraw,ImageFont,ImageFilter,ImageEnhance
A='/tmp/claude-0/s/512271166213/scratchpad/bebip/src/bebip/assets/'; F='/home/user/oyin/godot/fonts/Montserrat-ExtraBold.ttf'; w,h=512,816; W=Image.new('RGB',(w*3,h))
def cover(im,x=.5,y=.5):
    s=max(w/im.width,h/im.height); im=im.resize((round(im.width*s),round(im.height*s)),3); a=int((im.width-w)*x); b=int((im.height-h)*y); return im.crop((a,b,a+w,b+h))
def shade(im,top,bot):
    g=Image.new('L',(1,h)); [g.putpixel((0,y),int(255*max(top*min(1,1.6*max(0,1-y/(h*.34))),bot*max(0,1-(h-y)/(h*.42))))) for y in range(h)]; im.paste((4,6,7),(0,0),g.resize((w,h))); return im
def text(d,t,y,size,col,tr=0):
    f=ImageFont.truetype(F,size); ws=[f.getlength(c)+tr for c in t]; x=(w-sum(ws)+tr)/2
    for c,a in zip(t,ws): d.text((x,y),c,font=f,fill=col,stroke_width=0 if size>100 else 4,stroke_fill=(8,8,9)); x+=a
def person(im,n,size,x,y):
    p=Image.open(A+n+'.webp').convert('RGBA').resize((size,size),3); im.paste(p,(x,y),p)
def one(i,bg,who,lines,x=.5,y=.5,light=1.15):
    im=ImageEnhance.Brightness(cover(Image.open(A+bg+'.webp').convert('RGB'),x,y)).enhance(light)
    for q in who: person(im,*q)
    shade(im,.90,.97); d=ImageDraw.Draw(im); text(d,'BEBIP',34,112,(244,238,222),6); text(d,'20 QAVAT  /  1 LIFT',160,25,(250,88,54),3)
    for k,t in enumerate(lines): text(d,t,h-50-44*(len(lines)-k),36,(244,238,222),1)
    d.rectangle((w/2-40,h-34,w/2+40,h-29),fill=(250,88,54)); W.paste(im,(i*w,0))
one(0,'hall-warm',[('p1',560,-24,262)],['ODAMLARNI','QUTQAR'])
one(1,'2',[],['ESHIKNI','O‘Z VAQTIDA YOP'],light=1.7)
one(2,'0',[('p0',560,-20,262)],['HAMMA HAM','ODAM EMAS'])
W.save(sys.argv[1]+'/poster.webp',quality=90)
P=Image.new('RGBA',(1254,627)); P.paste(Image.open(A+'p3.webp').convert('RGBA'),(0,0)); P.paste(Image.open(A+'p2.webp').convert('RGBA'),(627,0)); P.resize((1024,512),3).save(sys.argv[1]+'/riders.webp',quality=88)
T='/tmp/claude-0/s/512271166213/scratchpad/bebip/tex/'
for k,o in (('brick_wall_10','brick'),('granite_tile_03','granite')):
    c=Image.open(T+k+'_Diffuse.jpg').convert('RGB'); a=Image.open(T+k+'_AO.jpg').convert('L'); c.putalpha(a); c.save(sys.argv[1]+f'/{o}.webp',quality=90)          # the colour, and how deep a joint lies
    Image.open(T+k+'_nor_gl.jpg').convert('RGB').save(sys.argv[1]+f'/{o}_n.webp',quality=92)
