import json,sys,os,urllib.request,concurrent.futures as cf
D=sys.argv[1]
L={'brick_wall_003':2,'brick_wall_09':1,'brick_wall_11':1,'beige_wall_002':1,'grey_plaster_03':2,'clay_plaster':2,'grey_plaster_02':1,'blue_plaster_weathered':1,'corrugated_iron':1,'asbestos_sheet_02':1,'box_profile_metal_sheet':1,'concrete_pavement':2,'concrete_pavers_03':2,'floor_pavement':1,'granite_tile_03':1,'herringbone_pavement_02':1,'asphalt_04':2,'asphalt_02':2,'leafy_grass':2,'grass_ground':2,'japanese_sycamore':2,'bark_platanus':1,'marble_01':1,'granite_tile_04':1,'dry_decay_leaves':1,'park_dirt':1,'wood_planks':1,'green_rough_planks':1,'blue_painted_planks':1,'brown_planks_03':1,'gravel_concrete_03':1,'bitumen':1}
def raw(u): return urllib.request.urlopen(urllib.request.Request(u,headers={'User-Agent':'asset-fetch/1.0'}),timeout=60).read()
def go(k):
    f=json.loads(raw('https://api.polyhaven.com/files/'+k)); r=f'{L[k]}k'; o=[]
    for m,s in (('Diffuse','c'),('nor_gl','n'),('Rough','r')):
        if m not in f: continue
        q=f[m].get(r if s!='r' else '1k') or f[m]['1k']; q=q.get('jpg') or q['png']; p=f'{D}/{k}_{s}.'+q['url'].rsplit('.',1)[1]
        if not os.path.exists(p): open(p,'wb').write(raw(q['url']))
        o.append(s)
    return k,''.join(o)
with cf.ThreadPoolExecutor(10) as p:
    for k in [p.submit(go,k) for k in L]:
        try: print(*k.result(),end='; ',flush=True)
        except Exception as e: print('FAIL',e,flush=True)
print('DONE')
