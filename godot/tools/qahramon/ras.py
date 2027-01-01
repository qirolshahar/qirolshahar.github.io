import numba as nb,numpy as np
@nb.njit(cache=True)
def raster(uv,val,H,W,out,mask):   # uv (T,3,2) in pixels, val (T,3,C) -> out (H,W,C)
    for t in range(len(uv)):
        a,b,c=uv[t]; x0=max(0,int(np.floor(min(a[0],b[0],c[0])-.5))); x1=min(W-1,int(np.ceil(max(a[0],b[0],c[0])+.5))); y0=max(0,int(np.floor(min(a[1],b[1],c[1])-.5))); y1=min(H-1,int(np.ceil(max(a[1],b[1],c[1])+.5))); d=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
        if abs(d)<1e-12: continue
        for y in range(y0,y1+1):
            for x in range(x0,x1+1):
                px=x+.5; py=y+.5; w0=((b[1]-c[1])*(px-c[0])+(c[0]-b[0])*(py-c[1]))/d; w1=((c[1]-a[1])*(px-c[0])+(a[0]-c[0])*(py-c[1]))/d; w2=1-w0-w1
                if min(w0,w1,w2)>=-1e-4:
                    for k in range(val.shape[2]): out[y,x,k]=w0*val[t,0,k]+w1*val[t,1,k]+w2*val[t,2,k]
                    mask[y,x]=1
def bake(uv,val,H,W=None):
    W=W or H; o=np.zeros((H,W,val.shape[2]),np.float32); m=np.zeros((H,W),np.uint8); raster(uv.astype(np.float64),val.astype(np.float64),H,W,o,m); return o,m
def pad(img,m,n=24):   # fill round the islands
    import cv2
    img=img.astype(np.float32).copy(); m=(m>0).astype(np.float32)
    for _ in range(n):
        k=cv2.blur(m,(3,3)); s=cv2.blur(img*m[...,None] if img.ndim==3 else img*m,(3,3)); f=(m==0)&(k>0); img[f]=(s[f]/k[f][:,None]) if img.ndim==3 else s[f]/k[f]; m=np.maximum(m,(k>0).astype(np.float32))
    return img
