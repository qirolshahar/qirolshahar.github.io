# the user's 17 banners -> reklama/ekran_NN.jpg, in the order of the screens
import sys
from PIL import Image,ImageFilter
N='bodom_qahva qirol_bank olov_burger samo_telekom buloq samarqand yashil_barg tilla_uzuk qirol_motors samo_texnika karvon_yoli anorzor kamar chinor reklama tog_yoli kitob_bayrami'.split()
for i,n in enumerate(N):
    im=Image.open(f'{sys.argv[1]}/{n}.png').convert('RGB').resize((1600,900),Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.6,45,2)); im.save(f'{sys.argv[2]}/ekran_{i+1:02d}.jpg',quality=92,subsampling=0)
