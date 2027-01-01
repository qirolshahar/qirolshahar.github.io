import json,struct,numpy as np
def gun(name):
    b=open(f'/home/user/oyin/godot/assets/weapons/{name}.glb','rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); B=b[28+n:]; P=[];T=[];M=[];o=0
    ct={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}; nc={'SCALAR':1,'VEC3':3,'VEC2':2,'VEC4':4}
    def ac(i): a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; k=nc[a['type']]; t=np.dtype(ct[a['componentType']]); st=v.get('byteStride') or t.itemsize*k; o_=v.get('byteOffset',0)+a.get('byteOffset',0); return np.ndarray((a['count'],k),t,B,o_,(st,t.itemsize)).copy()
    for m in j['meshes']:
        for p in m['primitives']: q=ac(p['attributes']['POSITION']); P.append(q); T.append(ac(p['indices']).reshape(-1,3).astype(int)+o); M+= [j['materials'][p['material']]['name']]*len(T[-1]); o+=len(q)
    return np.concatenate(P).astype(float),np.concatenate(T),np.array(M)
if __name__=='__main__':
    from PIL import Image,ImageDraw
    W=Image.new('RGB',(1500,620),'white'); d=ImageDraw.Draw(W); C={'poly':(60,60,70),'steel':(110,120,140),'wood':(170,100,40),'mag':(30,90,60)}
    for g,(z0,z1,y0,y1),ox in(('glock',(-.06,.14,-.115,.01),0),('ak47',(-.10,.45,-.21,.07),700)):
        P,T,M=gun(g); K=min(690/(z1-z0),600/(y1-y0)); o=np.argsort(-P[T].mean(1)[:,0]*-1)
        for t in o: d.polygon([(ox+(P[v,2]-z0)*K,(y1-P[v,1])*K) for v in T[t]],fill=tuple(int(c*(.6+.4*abs(np.cross(P[T[t][1]]-P[T[t][0]],P[T[t][2]]-P[T[t][0]])[0])/(np.linalg.norm(np.cross(P[T[t][1]]-P[T[t][0]],P[T[t][2]]-P[T[t][0]]))+1e-12))) for c in C.get(M[t],(90,90,90))))
        s=.01 if g=='glock' else .05
        for z in np.arange(np.ceil(z0/s)*s,z1,s): d.line([(ox+(z-z0)*K,0),(ox+(z-z0)*K,(y1-y0)*K)],fill=(255,150,150)); d.text((ox+(z-z0)*K+1,(y1-y0)*K-11),f'{z*100:.0f}',fill='red')
        for y in np.arange(np.ceil(y0/s)*s,y1,s): d.line([(ox,(y1-y)*K),(ox+(z1-z0)*K,(y1-y)*K)],fill=(150,150,255)); d.text((ox+2,(y1-y)*K),f'{y*100:.0f}',fill='blue')
    W.save('/tmp/claude-0/s/512271166213/scratchpad/hum/p/guns.png')
