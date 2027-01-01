import glob,os,sys; sys.path.insert(0,'/tmp/claude-0/s/512271166213/scratchpad/peshl/lib')
from fontTools.ttLib import TTFont
W={'montserrat':(600,800),'playfair-display':(700,),'oswald':(600,),'lobster':(400,),'righteous':(400,),'comfortaa':(700,),'cinzel':(700,),'rubik':(700,900),'kaushan-script':(400,),'russo-one':(400,)}
for k,ws in W.items():
    for w in ws:
        f=glob.glob(f'dl/x/fontsource-{k}-*/package/files/{k}-latin-{w}-normal.woff2')[0]; t=TTFont(f); t.flavor=None; o=f'ttf/{k}-{w}.ttf'; t.save(o); c=t.getBestCmap(); print(k,w,[hex(x) for x in (0x2018,0x2bb,0x27) if x in c])
