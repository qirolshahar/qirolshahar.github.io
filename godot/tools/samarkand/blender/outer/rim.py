# how well the land of the outer quarters meets the town's own ground along its edge, and how wild it is there
import pickle,numpy as np,shapely,sys
from shapely import STRtree
HX,HZ,HS,HN,HM=-4300.,-6400.,20.,321,451; H=np.fromfile(sys.argv[1],'f4').reshape(HM,HN).astype(float); D=pickle.load(open('plan.pkl','rb')); CITY=D['CITY']
def hy(x,z):
    u=(x-HX)/HS; v=(z-HZ)/HS; i=u.astype(int); j=v.astype(int); u=u-i; v=v-j; a=H[j,i];r=H[j,i+1];d=H[j+1,i];b=H[j+1,i+1]; return np.where(u+v<1,a+(r-a)*u+(d-a)*v,b+(d-b)*(1-u)+(r-b)*(1-v))
T=[];LA=[]
for s in('samarkand','samarkand2','samarkand3'):
    G=np.fromfile('/tmp/claude-0/s/512271166213/scratchpad/gut/'+s+'_g.bin','f4').reshape(-1,10).astype(float); T.append(G[:,:9].reshape(-1,3,3)); LA.append(G[:,9])
T=np.concatenate(T); LA=np.concatenate(LA); k=~np.isin(LA,(9,10,11)); T=T[k]; tree=STRtree(shapely.polygons(T[:,:,[0,2]])); N=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); N/=np.where(abs(N[:,1:2])<1e-9,1e-9,N[:,1:2])
P=[]
for g in getattr(CITY,'geoms',[CITY]):
    for r in [g.exterior]+list(g.interiors): P.append(shapely.get_coordinates(shapely.line_interpolate_point(r,np.arange(0,r.length,4.))))
P=np.concatenate(P); inn=shapely.shortest_line(shapely.points(P),CITY.buffer(-.6)); Q=shapely.get_coordinates(inn).reshape(-1,2,2)[:,1]
i,t=tree.query(shapely.points(Q),predicate='intersects'); h=T[t,0,1]-(N[t,0]*(Q[i,0]-T[t,0,0])+N[t,2]*(Q[i,1]-T[t,0,2])); y=np.full(len(Q),1e9); np.minimum.at(y,i,h); ok=(y<1e8)&(P[:,0]>HX+20)&(P[:,0]<HX+HS*(HN-2))&(P[:,1]>HZ+20)&(P[:,1]<HZ+HS*(HM-2)); Q=Q[ok]; y=y[ok]; e=hy(Q[:,0],Q[:,1])-y
np.save('rim.npy',np.c_[Q,y]); print('edge points',len(Q),'land minus town: 1/10/50/90/99 %',np.percentile(e,(1,10,50,90,99)).round(2),'over .5 m',(abs(e)>.5).sum(),'over 2 m',(abs(e)>2).sum())
for p in np.argsort(-abs(e))[:12]: print('  ',Q[p].round(),e[p].round(1),y[p].round(1))
