"""Generate original synthetic lab impacts, mono 32 kHz PCM. Python, NumPy, SciPy."""
from pathlib import Path
import wave
import numpy as np
from scipy.signal import butter, sosfilt
R=32000
def noise(rng,size,lo,hi):
    raw=rng.normal(size=size)
    band=sosfilt(butter(2,[lo,hi],fs=R,btype='bandpass',output='sos'),raw)
    return band/max(band.std(),1e-6)
def fold(seed):
    rng=np.random.default_rng(seed)
    y=np.zeros(int(2.15*R))
    def pulse(start,level,lo,hi,decay):
        pos=int(start*R)
        size=min(len(y)-pos,int(6*decay*R))
        t=np.arange(size)/R
        env=(1-np.exp(-t/.00055))*np.exp(-t/decay)
        y[pos:pos+size]+=noise(rng,size,lo,hi)*env*level
    # Fast bumper strike, collapsing members, mounts bottoming against the rails.
    for onset,level in [(0,1),(.037,.66),(.086,.77),(.143,.48),(.237,.25)]:
        pulse(onset,level,42,145,.089)
        pulse(onset+.001,level*.82,130,710,.04)
        pulse(onset+.002,level*.54,380,4200,.013)
    for _ in range(210):
        a=rng.exponential(.139)
        pulse(min(a,1.4),rng.uniform(.04,.29)*np.exp(-a/.46),rng.uniform(170,620),rng.uniform(1500,7600),rng.uniform(.002,.021))
    # Broader, lower metallic grating followed by loose material bouncing.
    pulse(.048,.22,370,2440,.22)
    for _ in range(56):
        a=rng.uniform(.16,1.54)
        pulse(a,rng.uniform(.04,.26)*np.exp(-a/.81),500,8100,.006)
        pulse(a+.011,.047,320,2600,.013)
    reflected=y.copy()
    for d in [.041,.084,.142,.207,.291,.402,.524,.642]:
        p=int(R*d)
        reflected[p:]+=y[:-p]*.29*np.exp(-d/.27)
    y=np.tanh(reflected*.59)
    y[-1500:]*=np.linspace(1,0,1500)
    return (y*29000).astype('<i2')
if __name__=='__main__':
    dest=Path(__file__).resolve().parents[1]/'sfx'
    for i in range(3):
        with wave.open(str(dest/('crumple_%d.wav'%i)),'wb') as w:
            w.setparams((1,2,R,0,'NONE',''))
            w.writeframes(fold(i+48).tobytes())
