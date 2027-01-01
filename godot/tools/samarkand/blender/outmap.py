# outmap.py TILES OUT.png : how closely the quarters outside are built and what colour their roofs have, from pictures from above:
# only these numbers are kept (where nothing is built: the ground's colour; blue = 0 there means trees and lawns), every 8 m (r g b = the roof as the eye sees it, a = 0 no picture, else 1 + built 0..254)
import sys,math,os,numpy as np,cv2
T,OUT=sys.argv[1:3]; X0,Z0,X1,Z1=-3200,-4400,2000,2800; M=.5; n=2**18
W,H=int((X1-X0)/8),int((Z1-Z0)/8); R=np.zeros((H,W,4),np.uint8); GR=np.zeros((H,W,4),np.float32)
def tiles(x0,z0,x1,z1):
    w,h=int((x1-x0)/M),int((z1-z0)/M); X=x0+(np.arange(w)+.5)*M; Z=z0+(np.arange(h)+.5)*M; lon=66.9660+X/85707.86; la=np.radians(39.6530-Z/110990)
    px=(lon+180)/360*n*256; py=(1-np.log(np.tan(la)+1/np.cos(la))/math.pi)/2*n*256; i0,i1,j0,j1=int(px[0]//256),int(px[-1]//256),int(py[0]//256),int(py[-1]//256)
    A=np.zeros(((j1-j0+1)*256,(i1-i0+1)*256,4),np.uint8)
    for i in range(i0,i1+1):
        for j in range(j0,j1+1):
            f=f'{T}/{i}_{j}.jpg'
            if os.path.exists(f): q=cv2.imread(f); A[(j-j0)*256:(j-j0+1)*256,(i-i0)*256:(i-i0+1)*256]=np.dstack([q,np.full(q.shape[:2],255,np.uint8)])
    return cv2.remap(A,*np.meshgrid((px-i0*256).astype(np.float32),(py-j0*256).astype(np.float32)),cv2.INTER_LINEAR)
B=800
for z in range(Z0,Z1,B):
    for x in range(X0,X1,B):
        x1,z1=min(x+B,X1),min(z+B,Z1); a=tiles(x-16,z-16,x1+16,z1+16); c=a[...,:3].astype(np.float32); ok=a[...,3]>0
        s=cv2.GaussianBlur(c,(0,0),1.5); L=s.mean(2); hsv=cv2.cvtColor((s/255).clip(0,1),cv2.COLOR_BGR2HSV); hue,sat=hsv[...,0],hsv[...,1]
        green=(s[...,1]>s[...,2]*1.03)&(s[...,1]>s[...,0]*1.08)&(L<120)
        bright=L>cv2.GaussianBlur(L,(0,0),30)*1.10; coloured=(sat>.30)&((hue<16)|(hue>340)|((hue>150)&(hue<260)))&(L>55)
        roof=(bright&(L>105)|coloured)&~green; gx=cv2.Sobel(L,cv2.CV_32F,1,0); gy=cv2.Sobel(L,cv2.CV_32F,0,1); edge=np.hypot(gx,gy)>60
        f=lambda m,r:cv2.blur(m.astype(np.float32),(r,r)); built=np.clip(f(roof,81)*1.9,0,1)*np.clip(f(edge,81)*4.5-.15,0,1)
        w=f(roof,17); w2=f(roof,61)+1e-4; col=np.dstack([np.where(w>.12,f(c[...,k]*roof,17)/(w+1e-4),f(c[...,k]*roof,61)/w2) for k in range(3)])
        gr=np.dstack([f(c[...,k],41) for k in range(3)]); g2=f(green,61)
        h_,w_=(z1-z)//8,(x1-x)//8; yy,xx=(np.arange(h_)*16+8+32),(np.arange(w_)*16+8+32); ix=np.ix_(yy,xx)
        iz,ixx=(z-Z0)//8,(x-X0)//8; R[iz:iz+h_,ixx:ixx+w_,:3]=col[ix].clip(0,255); GR[iz:iz+h_,ixx:ixx+w_]=np.dstack([gr[ix],g2[ix]*255]); R[iz:iz+h_,ixx:ixx+w_,3]=np.where(ok[ix],1+built[ix]*254,0)
k=(R[...,3]>0).astype(np.float32); b=cv2.GaussianBlur(np.where(k>0,(R[...,3].astype(np.float32)-1)/254,0),(0,0),2.2)/(cv2.GaussianBlur(k,(0,0),2.2)+1e-3); R[...,3]=np.where(k>0,1+(b*254).clip(0,254),0)
lo=(R[...,3]>0)&(R[...,3]<93); R[lo,:3]=GR[lo,:3]; R[lo,0]=np.where(GR[lo,3]>90,0,R[lo,0]); cv2.imwrite(OUT,R); print('green',(GR[lo,3]>90).mean()); print(R.shape,'with a picture %.2f'%(R[...,3]>0).mean(),'built>.45 %.2f'%(R[...,3]>115).mean(),os.path.getsize(OUT)//1024,'KB')
