import numpy as np, math
F=1527/1920; Z=15
def px2ll(x,y,clat,clon,cx=763.5,cy=416.5):
    n=256*2**Z
    X0=(clon+180)/360*n; Y0=(1-math.log(math.tan(math.radians(clat))+1/math.cos(math.radians(clat)))/math.pi)/2*n
    X=X0+(np.asarray(x)-cx)/F; Y=Y0+(np.asarray(y)-cy)/F
    lon=X/n*360-180; lat=np.degrees(np.arctan(np.sinh(math.pi*(1-2*Y/n))))
    return lat,lon
def ll2g(lat,lon): return (np.asarray(lon)-66.9660)*85707.86, (39.6530-np.asarray(lat))*110990
