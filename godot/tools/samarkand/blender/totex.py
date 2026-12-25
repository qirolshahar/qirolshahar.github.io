import sys; from PIL import Image; Image.MAX_IMAGE_PIXELS=None
s,d,q=sys.argv[1:4]; Image.open(s).save(d,**({'lossless':True} if q=='l' else {'quality':int(q),'exact':True}),method=4)
