"""Original creature call synthesized from a pulsed glottal source and moving vocal resonances."""
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve
import subprocess
sr=44100
t=np.arange(3*sr)/sr
rng=np.random.default_rng(232)
def contour(knots,values):
    return np.interp(t,knots,values)
def band(signal,lo,hi):
    return sosfilt(butter(2,[lo,hi],fs=sr,btype="bandpass",output="sos"),signal)
def air(lo,hi):
    v=band(rng.normal(size=len(t)),lo,hi)
    return v/v.std()
def voice(offset):
    pitch=contour([0,.23,.36,.65,.93,1.28,1.63,1.95,2.44,3],[37,49,83,73,85,69,56,65,36,30])
    pitch*=offset*(1+0.044*air(3,10)+.02*air(15,33))
    phase=np.cumsum(pitch)*np.pi*2/sr
    source=np.exp(6*(np.cos(phase)-1))*(1+.56*np.cos(phase*.5)+.15*air(8,36))
    source+=.06*air(90,3500)*(.45+source)
    opened=contour([0,.23,.45,1,1.8,2.6],[0,.23,1,.88,.42,0])
    return (band(source,62,215)*1.35+band(source,240,420)*(.8-opened*.36)+band(source,490,730)*opened+band(source,930,1440)*.52*opened+band(source,1720,2600)*.23)
envelope=contour([0,.16,.3,.41,.58,.89,1.21,1.55,1.79,1.97,2.45,2.65],[0,.19,.55,1,.87,.97,.71,.57,.3,.42,.09,0])
x=np.tanh((voice(1)+.7*voice(.762))*2.4)*envelope
x+=.065*air(100,900)*np.exp(-((t-.16)/.12)**2)
ir=air(120,2600)*np.exp(-5*t)*(t>.054)
x+=.24*fftconvolve(x,ir/np.linalg.norm(ir))[:len(t)]
x*=np.clip(t/.05,0,1)*np.clip((3-t)/.44,0,1)
x*=.81/np.max(abs(x))
subprocess.run(["ffmpeg","-loglevel","error","-y","-f","f32le","-ar",str(sr),"-ac","1","-i","-","-c:a","libvorbis","-q:a","5","assets/dragon_roar.ogg"],input=x.astype("<f4").tobytes(),check=True)
