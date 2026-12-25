import json,sys,urllib.request,os,concurrent.futures as cf
D=sys.argv[1]
J={'registan':'6a828d5314994cc28e8e14e4b0ede08e','goramir':'fd795227e0bc4f61bc1e4e453d29a74b','bibixonim':'c830abac7e854e22b51b13b807f0c912','temur':'7bed064cd1a946d5aaac1a5cb5adceaa'}
def go(k):
    os.makedirs(f'{D}/{k}',exist_ok=True); p=f'{D}/{k}/{k}.glb'
    if os.path.exists(p): return k,os.path.getsize(p)
    d=json.load(urllib.request.urlopen(f'https://api.sketchfab.com/v3/models/{J[k]}/download',timeout=30))
    with urllib.request.urlopen(d['glb']['url'],timeout=100) as r, open(p+'.part','wb') as f:
        while True:
            b=r.read(1<<20)
            if not b: break
            f.write(b)
    os.rename(p+'.part',p); return k,os.path.getsize(p),d['glb']['size']
with cf.ThreadPoolExecutor(4) as x:
    for f in [x.submit(go,k) for k in J]:
        try: print(f.result(),flush=True)
        except Exception as e: print('FAIL',e,flush=True)
print('DONE',flush=True)
