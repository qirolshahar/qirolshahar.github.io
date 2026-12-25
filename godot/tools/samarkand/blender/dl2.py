import json,sys,urllib.request,os,zipfile,concurrent.futures as cf
D=sys.argv[1]
J={'registan':'6a828d5314994cc28e8e14e4b0ede08e','goramir':'fd795227e0bc4f61bc1e4e453d29a74b','bibixonim':'c830abac7e854e22b51b13b807f0c912','temur':'7bed064cd1a946d5aaac1a5cb5adceaa'}
def go(k):
    d=f'{D}/{k}/src'; os.makedirs(d,exist_ok=True); p=f'{D}/{k}/{k}.zip'
    if not os.path.exists(p):
        u=json.load(urllib.request.urlopen(f'https://api.sketchfab.com/v3/models/{J[k]}/download',timeout=30))['gltf']['url']
        with urllib.request.urlopen(u,timeout=100) as r, open(p+'.part','wb') as f:
            while True:
                b=r.read(1<<20)
                if not b: break
                f.write(b)
        os.rename(p+'.part',p)
    z=zipfile.ZipFile(p); out=[]
    for i in z.infolist():
        n=os.path.normpath(i.filename)
        if n.startswith('..') or os.path.isabs(n) or i.is_dir(): continue
        z.extract(i,d); out.append((n,i.file_size))
    os.remove(p); return k,out[:14]
with cf.ThreadPoolExecutor(2) as x:
    for f in cf.as_completed([x.submit(go,k) for k in ('registan','temur','goramir','bibixonim')]):
        try: print(f.result(),flush=True)
        except Exception as e: print('FAIL',repr(e),flush=True)
print('DONE',flush=True)
