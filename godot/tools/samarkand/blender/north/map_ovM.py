import duckdb,sys,json
S='/tmp/claude-0/s/512271166213/scratchpad/sam4/hs/'
W,E=66.9660-1120/85707.86,66.9660+20/85707.86; Sx,N=39.6530+2960/110990,39.6530+4330/110990
c=duckdb.connect(); c.execute("set memory_limit='1500MB'; set threads=2"); c.execute('install httpfs;load httpfs;install spatial;load spatial')
k=sys.argv[1]
import urllib.request,re
H='https://overturemaps-us-west-2.s3.amazonaws.com/'; T={'places':'theme=places/type=place/','buildings':'theme=buildings/type=building/'}[k]
F=[H+x.replace('=','%3D') for x in re.findall('<Key>([^<]+parquet)',urllib.request.urlopen(H+'?list-type=2&max-keys=1000&prefix=release/2026-12-16.0/'+T.replace('=','%3D')).read().decode())]; print(len(F),'files',flush=True)
# only the files whose own statistics reach our square
from concurrent.futures import ThreadPoolExecutor
def hit(u):
    d=duckdb.connect(); d.execute('load httpfs')
    r=d.execute(f"select path_in_schema,min(try_cast(stats_min_value as double)),max(try_cast(stats_max_value as double)) from parquet_metadata('{u}') where path_in_schema like 'bbox%' group by 1").fetchall(); m={a.replace(' ',''):(b,e) for a,b,e in r}
    return u if m['bbox,xmin'][0]<E and m['bbox,xmax'][1]>W and m['bbox,ymin'][0]<N and m['bbox,ymax'][1]>Sx else None
with ThreadPoolExecutor(6) as p: F=[u for u in p.map(hit,F) if u]
print(len(F),'reach us',flush=True)
bb=f"bbox.xmin<{E} and bbox.xmax>{W} and bbox.ymin<{N} and bbox.ymax>{Sx}"
if k=='places': q=f"select id,names.primary n,taxonomy cat,basic_category alt,confidence cf,websites w,socials so,addresses[1].freeform a,ST_X(geometry) lo,ST_Y(geometry) la from read_parquet({F}) where {bb}"
else: q=f"select id,names.primary n,subtype,class,height,num_floors,facade_color,facade_material,roof_shape,sources[1].dataset ds,sources[1].record_id rid,ST_AsGeoJSON(geometry) g from read_parquet({F}) where {bb}"
r=c.execute(q); cols=[d[0] for d in r.description]; L=[dict(zip(cols,x)) for x in r.fetchall()]
json.dump(L,open(S+f'ovM_{k}.json','w'),ensure_ascii=False,default=str); print(k,len(L))
