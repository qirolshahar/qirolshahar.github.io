import sys,numpy as np; from PIL import Image,ImageDraw; sys.path.insert(0,'/tmp/claude-0/s/512271166213/scratchpad/hum/py'); from guns import gun
z=np.load('out/grips.npz'); C={'poly':(70,70,80),'steel':(120,130,150),'wood':(170,100,40),'mag':(40,100,70)}
def view(parts,az,el,c,s,n=480):
    a,e=np.radians(az),np.radians(el); f=-np.array([np.sin(a)*np.cos(e),np.sin(e),np.cos(a)*np.cos(e)]); r=np.cross(f,[0,1,0]); r/=np.linalg.norm(r); u=np.cross(r,f); tr=[]
    for v,t,col in parts:
        q=(v-c); x=q@r/s*n/2+n/2; y=n/2-q@u/s*n/2; d=q@f; nn=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]); nn/=np.linalg.norm(nn,axis=1)[:,None]+1e-12; L=np.clip(nn@np.array([.4,.75,.5]),0,1)*.6+.25+.25*np.clip(nn@-f,0,1); k=np.where(nn@f<0)[0]
        for i in k: tr.append((d[t[i]].mean(),[(x[w],y[w]) for w in t[i]],tuple(int(min(255,h*L[i])) for h in (col[i] if isinstance(col,list) else col))))
    tr.sort(key=lambda o:-o[0]); I=Image.new('RGB',(n,n),(205,212,220)); D=ImageDraw.Draw(I); [D.polygon(p,fill=c_) for _,p,c_ in tr]; return I
gp,gt,gm=gun('glock'); ap,at,am=gun('ak47'); gc=[C[m] for m in gm]; ac=[C[m] for m in am]; sk=(222,165,135); sl=(190,140,190); RT,LT=z['RT'],z['LT']; h=lambda k:(z[k+'_v'],RT if 'R' in k else LT,sk if 'R' in k else sl)
rows=[([(gp,gt,gc),h('gR')],(0,-.05,.0),.13),([(gp,gt,gc),h('gR'),h('gL')],(0,-.05,.0),.13),([(ap,at,ac),h('aR')],(0,-.05,.02),.14),([(ap,at,ac),h('aL')],(0,-.02,.33),.14)]
W=Image.new('RGB',(480*5,480*len(rows)))
for j,(p,c,s) in enumerate(rows):
    for i,(az,el) in enumerate(((90,8),(-90,8),(0,5),(180,20),(90,-60))): W.paste(view(p,az,el,np.array(c),s),(480*i,480*j))
W.resize((1600,320*len(rows)),3).save('p/grips.jpg',quality=88)
