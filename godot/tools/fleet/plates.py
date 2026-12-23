# Where the number plates sit: python3 -I tools/fleet/plates.py DIR_WITH_GLB OUT.gd
# The heights are read off front and rear views of each model; how far out the body stands there, and how it leans,
# is measured on the model itself. A car left out keeps the plates it was published with (or has none).
import sys,os,json,struct,numpy as np
W,H=.52,.112
# name: (front y, frame height or 0), (rear y, frame height or 0[, z]) ; the frame hides a published plate of another shape
AT=dict(
 chevrolet_gentra=((.455,0),(.745,0)), chevrolet_cobalt_2014=((.455,0),(.72,0)), daewoo_nexia_2=((.305,.15,.62),(.73,.15,.62)),
 mercedes_g_class_2008=((.665,.165,.72),(.635,0)),
 chevrolet_malibu_2022=((.436,.13),(.81,.13)), chevrolet_tahoe_2007=((.64,.165),(1.12,.165)),
 toyota_corolla_2014=((.467,.13,.565),(.80,.13,.565)), hyundai_tucson_2015=((.52,.18),(1.0,.18)), dacia_duster_2010=((.55,0),(.85,0)),
 mini_countryman_2017=((.33,0),(.64,0)), bmw_x4_2014=((.41,0),(.62,0)), audi_tt_2014_roadster=((.49,0),(.70,0)),
 mercedes_sl65amg_2008_black=((.365,0),(.505,0)), volvo_v60_polestar_2013=((.424,0),(.836,0)), honda_prelude_1983=((.34,0),(.65,.16)),
 nissan_skyline_gtr_1989=((.42,0),(.56,0)), tesla_model3_2017=((.406,.165),(.757,.165)), hyundai_ioniq_5_2022=((.485,.13),(.63,.13)),
 gmc_hummer_2021=((.58,.14),(.733,.14)), mercedes_sprinter_2006=((.448,0),(.64,0,0,-.41)), fiat_ducato_2014=((.2,0),(.22,0)),
 iveco_daily_1982=((.527,.125),(.43,.125)), iveco_daily_2019=((.448,.125),(.66,0)), mitsubishi_delica_1986=((.61,.16),(.45,.16)),
 generic_hatchback_2007=((.436,.125),(.467,.125)), generic_hatchback_2011=((.51,0),(.585,0)), generic_sedan_1990=((.34,0),(.52,0)),
 generic_sedan_1994=((.357,.125),(.72,.125)), generic_sedan_1995=((.405,.125),(.764,.125)), generic_sedan_1999=((.36,0),(.527,0)),
 generic_sedan_2003=((.49,0),(.77,0)), generic_suv_1965=((.61,0),(.61,0)), generic_van_1992=((.45,0),(.62,0)), generic_wagon_1980=((.40,0),(.36,.155)))
def tris(path):
    d=open(path,'rb').read(); n=struct.unpack('<I',d[12:16])[0]; g=json.loads(d[20:20+n]); b=d[28+n:]
    def acc(i):
        a=g['accessors'][i]; v=g['bufferViews'][a['bufferView']]; k={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
        t={5121:np.uint8,5123:np.uint16,5125:np.uint32,5126:np.float32}[a['componentType']]; o=v.get('byteOffset',0)+a.get('byteOffset',0); s=v.get('byteStride',0); z=np.dtype(t).itemsize*k
        if s and s!=z: return np.stack([np.frombuffer(b,t,k,o+j*s) for j in range(a['count'])])
        return np.frombuffer(b,t,a['count']*k,o).reshape(-1,k)
    def mat(q):
        if 'matrix' in q: return np.array(q['matrix']).reshape(4,4).T
        x,y,z,w=q.get('rotation',[0,0,0,1]); M=np.eye(4); M[:3,:3]=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])*np.array(q.get('scale',[1,1,1])); M[:3,3]=q.get('translation',[0,0,0]); return M
    out=[]
    def go(i,P):
        q=g['nodes'][i]
        if q.get('name','').startswith('W_'): return
        M=P@mat(q)
        if 'mesh' in q:
            for p in g['meshes'][q['mesh']]['primitives']:
                v=acc(p['attributes']['POSITION']).astype(float)@M[:3,:3].T+M[:3,3]; out.append(v[acc(p['indices']).ravel().astype(int)].reshape(-1,3,3))
        for c in q.get('children',[]): go(c,M)
    for i in g['scenes'][0]['nodes']: go(i,np.eye(4))
    return np.concatenate(out)
def front(T,s,y,z0,h,w):                         # the body's outermost points behind the plate, row by row
    lo,hi=T.min(1),T.max(1); k=(hi[:,1]>y-h/2)&(lo[:,1]<y+h/2)&(hi[:,2]>z0-w/2)&(lo[:,2]<z0+w/2)&(hi[:,0]*s>0); Q=T[k]; a,b,c=Q[:,0],Q[:,1],Q[:,2]
    P=[]
    for yy in np.linspace(y-h/2+.004,y+h/2-.004,7):
        for zz in np.linspace(z0-w/2+.01,z0+w/2-.01,15):
            d=(b[:,1]-c[:,1])*(a[:,2]-c[:,2])+(c[:,2]-b[:,2])*(a[:,1]-c[:,1]); d=np.where(abs(d)<1e-14,np.nan,d)
            u=((b[:,1]-c[:,1])*(zz-c[:,2])+(c[:,2]-b[:,2])*(yy-c[:,1]))/d; v=((c[:,1]-a[:,1])*(zz-c[:,2])+(a[:,2]-c[:,2])*(yy-c[:,1]))/d
            e=(u>=-1e-6)&(v>=-1e-6)&(u+v<=1+1e-6)
            if e.any(): P.append((yy,(s*(u*a[:,0]+v*b[:,0]+(1-u-v)*c[:,0]))[e].max()))
    return np.array(P)
if __name__=='__main__':
    rows=[('nissan_350z_2003',[[2.182,.402,0,0,0,0],[2.2,.722,0,0,0,0]])]      # measured by eye: its front plate bridges an open mouth
    for n,(f,r) in AT.items():
        T=tris(os.path.join(sys.argv[1],n+'.glb')); T=T-0; o=[]
        for s,e in ((1,f),(-1,r)):
            y,h=e[0],e[1]; w=e[2] if len(e)>2 and e[2] else W+.02; z0=e[3] if len(e)>3 else 0; P=front(T,s,y,z0,h or H,W)
            top=max(P[:,1]); P=P[P[:,1]>top-.09]                                       # what lies deeper (a grille's inside) does not carry the plate
            k=np.polyfit(P[:,0]-y,P[:,1],1)[0] if len(set(np.round(P[:,0],4)))>2 else 0; k=float(np.clip(k,-.3,.08)); x=float((P[:,1]-k*(P[:,0]-y)).max())+.004
            o.append([round(x,3),y,round(float(np.degrees(np.arctan(k))),1),z0,h and round(w,3),h])
        rows.append((n,o)); print(n,o)
    with open(sys.argv[2],'w') as q:
        q.write('## Number plates of each model, front and rear: [how far out (m), height, lean (degrees, the top edge outwards), side offset,\n## width and height of the black holder behind it or 0]. Made by tools/fleet/plates.py; a car that is not here keeps its own.\nconst AT := {\n'+''.join('\t"%s": %s,\n'%(n,json.dumps(o)) for n,o in rows)+'}\n')
