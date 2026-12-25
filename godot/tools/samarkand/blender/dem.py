import math,sys,io,urllib.request,json
import numpy as np
from PIL import Image
D=sys.argv[1]; z=14; LAT0,LON0=39.6530,66.9660
n=2**z
def tile(lat,lon): 
    return (lon+180)/360*n,(1-math.asinh(math.tan(math.radians(lat)))/math.pi)/2*n
x0,y0=tile(39.682,66.925); x1,y1=tile(39.628,67.010)
X=range(int(x0),int(x1)+1); Y=range(int(y0),int(y1)+1)
A=np.zeros((256*len(Y),256*len(X)))
for j,y in enumerate(Y):
    for i,x in enumerate(X):
        im=np.asarray(Image.open(io.BytesIO(urllib.request.urlopen(f'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png',timeout=30).read())).convert('RGB')).astype(float)
        A[j*256:j*256+256,i*256:i*256+256]=im[...,0]*256+im[...,1]+im[...,2]/256-32768
KX=111320*math.cos(math.radians(LAT0)); KY=110990
def at(mx,mz):
    lat=LAT0-mz/KY; lon=LON0+mx/KX; tx,ty=tile(lat,lon)
    u=(tx-X[0])*256-.5; v=(ty-Y[0])*256-.5; i,j=int(u),int(v); a,b=u-i,v-j
    return (A[j,i]*(1-a)+A[j,i+1]*a)*(1-b)+(A[j+1,i]*(1-a)+A[j+1,i+1]*a)*b
g=[[round(at(x,zz),2) for x in range(-2600,2601,20)] for zz in range(-1600,1601,20)]
json.dump({'x0':-2600,'z0':-1600,'step':20,'h':g},open(D+'/dem.json','w'))
G=np.array(g); print(G.shape,G.min(),G.max())
for zz in range(-1000,1101,300): print(zz,[int(at(x,zz)) for x in range(-1500,1801,300)])
for n_,x,zz in (('Registon',840,-189),('Temur haykali',-90,280),('Bulvar oxiri',-650,1050),('Gori Amir',280,500)): print(n_,round(at(x,zz),1))
