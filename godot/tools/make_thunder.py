# Makes the thunder sounds in godot/wx (v75): synthesised from noise, no outside recordings.
# python3 tools/make_thunder.py wx
import numpy as np, wave, sys
sr=22050
def lowpass(x, n):  # moving average repeated
    k=np.ones(n)/n
    for _ in range(3): x=np.convolve(x,k,mode='same')
    return x
def make(seed, near, dur):
    r=np.random.default_rng(seed); N=int(sr*dur); t=np.arange(N)/sr
    w=r.standard_normal(N)
    brown=np.cumsum(w); brown-=lowpass(brown,int(sr/25)); brown/=np.abs(brown).max()+1e-9
    rumble=lowpass(brown, int(sr/180))
    rumble/=np.abs(rumble).max()+1e-9
    env=np.zeros(N)
    nb=r.integers(5,10)
    for i in range(nb):
        c=0.15+r.random()**1.6*dur*0.7; wd=0.15+r.random()*0.6; a=(0.4+0.6*r.random())*np.exp(-c/(dur*0.45))
        env+=a*np.exp(-((t-c)/wd)**2)
    env+=0.35*np.exp(-t/(dur*0.35))*(1-np.exp(-t/0.25))
    env/=env.max()
    # slow flutter, like the sound rolling between buildings
    env*=0.75+0.25*np.sin(2*np.pi*(2.3+r.random()*2)*t+r.random()*6)
    out=rumble*env*0.9
    mid=lowpass(w,int(sr/900)); mid/=np.abs(mid).max()
    out+=mid*env**2*0.18
    if near:
        ce=np.exp(-t/0.07)*(t<0.6)
        crack=np.diff(w,prepend=0)*ce
        for k in range(r.integers(4,9)):
            c=r.random()*0.35; crack+=np.diff(w,prepend=0)*np.exp(-np.abs(t-c)/0.008)*(0.5+r.random())
        out+=crack*0.55*near
    out*=np.clip(t/0.01,0,1)*np.clip((dur-t)/1.2,0,1)
    out=np.tanh(out*1.6)
    out/=np.abs(out).max(); out*=0.89
    return (out*32767).astype(np.int16)
for i,(near,dur) in enumerate([(1.0,6.0),(0.5,7.0),(0.0,8.0)]):
    d=make(100+i,near,dur)
    with wave.open(sys.argv[1]+'/thunder_%d.wav'%i,'wb') as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(sr); f.writeframes(d.tobytes())
print('ok')
