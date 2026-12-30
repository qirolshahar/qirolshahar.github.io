# bazget.py OUTDIR : fruit and vegetables from Poly Haven (CC0), 1k textures
import json,sys,os,urllib.request
from concurrent.futures import ThreadPoolExecutor
O=sys.argv[1]; N=['food_apple_01','food_pomegranate_01','lemon','food_lime_01','food_pears_asian_01','sweet_potato','yellow_onion','food_avocado_01']
raw=lambda u:urllib.request.urlopen(urllib.request.Request(u,headers={'User-Agent':'asset-fetch/1.0'}),timeout=60).read()
def one(n):
    g=json.loads(raw('https://api.polyhaven.com/files/'+n))['gltf']['1k']['gltf']; d=f'{O}/{n}'; os.makedirs(d,exist_ok=True); open(f'{d}/m.gltf','wb').write(raw(g['url']))
    for p,q in g['include'].items():
        if '..' in p or p.startswith('/'): continue
        os.makedirs(os.path.dirname(f'{d}/{p}') or d,exist_ok=True); open(f'{d}/{p}','wb').write(raw(q['url']))
    return n
with ThreadPoolExecutor(4) as t: print(list(t.map(one,N)))
