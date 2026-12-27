# where each wall lies in the picture of light (as bake.py does it). walluv.py full.pkl LIGHTDIR
import sys,pickle,re,numpy as np
D=pickle.load(open(sys.argv[1],'rb')); OUT=sys.argv[2]; s=open(sys.path[0]+'/bake.py').read(); a=s.index('def walls_mesh'); b=s.index('def bake_walls'); exec(s[a:b]); w,P,AW,AH=walls_mesh(); np.savez(f'{OUT}/walls_uv.npz',P=P,AW=AW,AH=AH); print('walls',len(w),AW,AH)
