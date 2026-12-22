"""Render the ARKADA_Play signature. Run from project root with numpy, scipy and ffmpeg."""
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve
import subprocess

rate = 44100
t = np.arange(round(rate*2.65))/rate
tau = 2*np.pi
rng = np.random.default_rng(788)
mix = np.zeros((len(t),2))
def put(x, pan=0):
    mix[:] += x[:,None] * np.sqrt([1-pan,1+pan])
def wind(lo,hi):
    n = sosfilt(butter(3,[lo,hi],fs=rate,btype="bandpass",output="sos"),rng.normal(size=len(t)))
    return n/n.std()
def env(u,a,r):
    return (1-np.exp(-u/a))*np.exp(-u/r)
# A rising bow stroke, followed by a low drum under the seal.
for side in (-1,1):
    put(.072*wind(250,1800)*np.exp(-((t-.43-.062*side)/.17)**2),.75*side)
u = np.maximum(0,t-.54)
for h,amp in [(1,.75),(2,.36),(3,.2),(5,.085)]:
    put(amp*env(u,.004,.32)*np.sin(tau*h*(73.416*u+2.8*(1-np.exp(-38*u)))))
put(.22*wind(140,3800)*env(u,.001,.035))
# Tuned metal with short high partials and a longer open fifth.
for at,freq,level,pan in [(.54,293.66,.35,0),(.86,440,.19,-.42),(1.22,587.33,.18,.38),(1.48,880,.09,.1)]:
    u = np.maximum(0,t-at)
    for harmonic,gain,decay in [(1,1,.61),(2.002,.41,.38),(2.81,.19,.18),(4.19,.12,.11),(6.71,.08,.06)]:
        put(level*gain*env(u,.003,decay)*np.sin(tau*freq*harmonic*u),pan)
    put(.023*wind(2400,9700)*env(u,.001,.027),pan)
for c in range(2):
    ir = wind(250,5300)*np.exp(-5*t)*(t>.026)
    mix[:,c] += .28*fftconvolve(mix[:,c],ir/np.linalg.norm(ir))[:len(t)]
mix *= np.clip((2.65-t)/.52,0,1)[:,None]**2
mix = np.tanh(1.6*mix)
mix *= .77/np.max(abs(mix))
subprocess.run(["ffmpeg","-loglevel","error","-y","-f","f32le","-ar",str(rate),"-ac","2","-i","-","-c:a","libvorbis","-q:a","5","assets/arkada.ogg"],input=mix.astype("<f4").tobytes(),check=True)
