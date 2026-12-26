import rasterio,numpy as np,sys
from rasterio.windows import from_bounds
B=(66.9660-2700/85707.86,39.6530-3000/110990,66.9660+2700/85707.86,39.6530+1700/110990)
for u in sys.argv[2:]:
    try:
        with rasterio.Env(GDAL_DISABLE_READDIR_ON_OPEN='EMPTY_DIR',CPL_VSIL_CURL_USE_HEAD='NO',GDAL_HTTP_TIMEOUT='60'):
            r=rasterio.open('/vsicurl/'+u); w=from_bounds(*B,r.transform); a=r.read(1,window=w).astype(float); print(u[-90:],r.crs,r.res,r.dtypes,r.nodata,a.shape,a.min(),a.max(),r.scales,r.offsets)
            np.savez(sys.argv[1],a=a,t=np.array(r.window_transform(w))[:6]); break
    except Exception as e: print('FAIL',u[-80:],str(e)[:200])
