# measured heights of trees, 1 m (Meta / World Resources Institute, CC BY 4.0) -> cut for the city
import sys,math,rasterio,numpy as np
from rasterio.windows import from_bounds
LON0,LAT0=66.9660,39.6530
def qk(lon,lat,z):
    s=math.sin(math.radians(lat)); n=2**z; x=int((lon+180)/360*n); y=int((.5-math.log((1+s)/(1-s))/(4*math.pi))*n); return ''.join(str((x>>i&1)|((y>>i&1)<<1)) for i in range(z-1,-1,-1))
q=qk(LON0,LAT0,9); print('quadkey',q)
u=f'/vsicurl/https://dataforgood-fb-data.s3.amazonaws.com/forests/v1/alsgedi_global_v6_float/chm/{q}.tif'
with rasterio.open(u) as f:
    print(f.crs,f.shape,f.res,f.dtypes,f.profile.get('blockxsize'),f.bounds)
    a=6378137.0; X=lambda lon:math.radians(lon)*a; Y=lambda lat:math.log(math.tan(math.pi/4+math.radians(lat)/2))*a
    lo=lambda x:LON0+x/85707.86; la=lambda z:LAT0-z/110990
    w=from_bounds(X(lo(-3500)),Y(la(1950)),X(lo(1500)),Y(la(-4000)),f.transform).round_offsets().round_lengths(); d=f.read(1,window=w); t=f.window_transform(w); np.savez_compressed(sys.argv[1],h=d,t=np.array(t)[:6]); print(d.shape,d.dtype,d.max(),(d>3).mean())
