import json,struct,numpy as np
CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}; NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def load(p):
    b=open(p,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); o=20+n; m=struct.unpack('<I',b[o:o+4])[0]; return j,b[o+8:o+8+m]
def acc(j,bin,i):
    a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; t=CT[a['componentType']]; k=NC[a['type']]; o=v.get('byteOffset',0)+a.get('byteOffset',0); st=v.get('byteStride')
    if st and st!=k*np.dtype(t).itemsize:
        return np.lib.stride_tricks.as_strided(np.frombuffer(bin,t,offset=o,count=(a['count']-1)*st//np.dtype(t).itemsize+k),(a['count'],k),(st,np.dtype(t).itemsize)).copy()
    return np.frombuffer(bin,t,a['count']*k,o).reshape(a['count'],k)
