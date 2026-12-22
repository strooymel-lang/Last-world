"""Original loopable Last World score. Run from project root with numpy, scipy and ffmpeg."""
from pathlib import Path
from functools import lru_cache
import subprocess
import numpy as np
from scipy.signal import butter,sosfilt,fftconvolve
S=32000
tau=2*np.pi
def noise(r,n,lo,hi):
    a=sosfilt(butter(2,[lo,hi],fs=S,btype='band',output='sos'),r.normal(size=n))
    return a/(a.std()+1e-8)
@lru_cache(maxsize=512)
def voice(kind,note,ms):
    r=np.random.default_rng(1308+note+ms+sum(map(ord,kind)))
    d=ms/1000
    t=np.arange(int(S*d))/S
    f=440*2**((note-69)/12)
    def env(a,b):
        return np.minimum(1,t/a)*np.clip((d-t)/b,0,1)**1.6
    def pitch(rate,depth):
        return tau*f*t+depth*f/1000*np.sin(tau*rate*t)*np.minimum(t*3,1)
    if kind in ('drum','skin','rim'):
        low=kind=='drum'
        x=tau*(f*t+2.4*(1-np.exp(-t*42)))
        a=(np.sin(x)+.46*np.sin(1.54*x)*np.exp(-6*t)+.2*np.sin(2.15*x))*np.exp(-(5 if low else 10)*t)
        a+=noise(r,t.size,150,3200)*np.exp(-t*36)*.35
        if kind=='rim': a+=noise(r,t.size,600,6200)*np.exp(-t*14)*.63
        a*=env(.0015,.04)
    elif kind=='air':
        a=noise(r,len(t),3700,12400)*np.exp(-5*t/d)*env(.004,.09)
    elif kind in ('harp','bell','lute'):
        a=0
        for h in range(1,10):
            if h*f>13500: break
            rat = [1,2.003,2.992,4.152,5.41,6.76,8.7,10.2,12][h-1] if kind=='bell' else h*(1+.000055*h*h)
            x=tau*f*rat*t
            a+=(np.sin(x)+.38*np.sin(x*1.0028))*np.exp(-t*(1+.25*h)*{'harp':1.55,'lute':3.6,'bell':.7}[kind])/h**1.24
        a+=.07*noise(r,len(t),800,4900)*np.exp(-90*t)
        a*=env(.004,.18)
    elif kind=='reed':
        x=pitch(5.2,.96)-.77*(1-np.exp(-t*43))
        a=(np.sin(x)+.21*np.sin(2*x)+.08*np.sin(3*x)+.048*noise(r,len(t),1350,4500))*env(.11,.19)*(1+.065*np.sin(31*t))
    else:
        short=kind=='bow'
        a=np.zeros_like(t)
        for j in range(5):
            x=pitch(r.uniform(4,6),r.uniform(.55,1.5))*(1+r.normal()*.0036)+r.uniform(0,6)
            for h in range(1,min(22,int(11500/f))):
                weight=1/h**1.22
                if kind=='horn': weight*=.32+1.5*np.exp(-((f*h-565)/380)**2)
                if kind=='choir': weight*=.2+1.8*np.exp(-((f*h-470)/160)**2)+1.3*np.exp(-((f*h-1030)/200)**2)
                a+=weight*np.sin(x*h)*(.90+.10*np.sin(tau*t*r.uniform(.3,2)))
        a+=.03*noise(r,len(t),1300,4100)
        attack={'horn':.16,'choir':.66,'bow':.028,'strings':.36}[kind]
        a*=env(attack,min(.42,.44*d))*(np.exp(-3*t) if short else .72+.28*np.sin(np.pi*t/d))
    return (a/(np.sqrt(np.mean(a*a))+.0001)*.12).astype('f')
# root, tempo, harmonic path, four call/response phrases (in scale degrees)
scores=[
('hearth',50,88,[0,3,6,0,5,3,4,0],[[2,4,5,4,2],[1,2,4,6],[7,6,4,2],[3,2,1,0]]),
('valley',48,80,[0,4,5,3,0,6,3,4],[[4,7,8,9],[8,7,5,4],[2,3,5,7],[6,5,4,1]]),
('watch',45,68,[0,5,2,6,0,3,5,4],[[7,4,2],[3,5,4,2],[6,5,2],[3,1,0]]),
('frost',47,72,[0,6,3,5,2,3,6,0],[[9,8,7,4],[6,4,5,3],[2,4,7],[8,6,7]]),
('iron',50,120,[0,0,5,3,0,6,5,4],[[0,0,4,3,2],[5,4,2,0],[7,6,5,4],[3,2,1,0]]),
('siege',45,132,[0,3,0,6,5,2,3,4],[[4,4,3,0],[0,2,3,4,6],[7,5,4,2],[4,3,1,0]])]
def render(i):
    name,root,bpm,path,mel=scores[i]
    raid=i>=4
    r=np.random.default_rng(762+i)
    scale=[[0,2,3,5,7,9,10],[0,2,4,5,7,9,11],[0,2,3,5,7,8,10],[0,2,3,5,7,8,10],[0,2,3,5,7,8,10],[0,1,3,5,7,8,10]][i]
    def key(k): return root+12*(k//7)+scale[k%7]
    bars=40 if raid else 24
    beat=60/bpm
    length=round(bars*4*beat*S)
    out=np.zeros((length,2),'f')
    def play(k,at,n,b,vol,pan=0):
        start=round((at*beat+r.uniform(-.009,.009))*S)%length
        v=voice(k,n,round(1000*b*beat))*vol*r.uniform(.9,1.09)
        end=min(length,start+len(v))
        for ch,gain in enumerate([np.sqrt(1-pan),np.sqrt(1+pan)]):
            out[start:end,ch]+=gain*v[:end-start]
            if end-start<len(v): out[:len(v)-end+start,ch]+=gain*v[end-start:]
    for bar in range(bars):
        m=bar*4
        part=bar//8
        chord=path[bar%8]
        strength=([.86,1,.57,1.08,.96] if raid else [.62,1,.8])[part]
        bass=key(chord)-12
        if bass>46:bass-=12
        for j in range(3):
            k=chord+2*j
            play('strings' if j!=1 or part==0 else 'choir',m-.22,key(k),4.65,.39*strength,[-.54,.38,.64][j])
        play('strings',m-.1,bass,4.45,.63*strength,-.04)
        if bar%2==0:
            phrase=mel[(bar//2)%4]
            times={3:[0,3,5.5,8],4:[0,1.5,3,5,8],5:[0,1,2.5,4,6,8]}[len(phrase)]
            for j,degree in enumerate(phrase):
                note=key(degree)+(12 if i in (0,1,3) else 0)
                lead=['reed','reed','horn','bell','horn','horn'][i]
                if part==1 and not raid:lead=['lute','harp','reed','reed'][i]
                play(lead,m+times[j],note,3 if lead=='bell' else times[j+1]-times[j]+.19,.63 if raid else .39,.16)
                if raid and part in (1,3,4):play('strings',m+times[j],note+12,times[j+1]-times[j]+.24,.36,-.38)
        if raid:
            for j in range(8):
                if part==2 and j%2:continue
                k=[0,0,4,0,2,0,4,2][j]
                play('bow',m+.5*j,bass+key(chord+k)-key(chord)+12,.52,.56*strength if j%3==0 else .32*strength,-.42)
            if part!=2 or bar%2==0:
                for t in ([0,1.5,2,3.25] if i==4 else [0,.75,1.5,2.5,3]):
                    play('drum',m+t,34 if i==4 else 33,1.65,1.14*strength if t==0 else .78*strength)
                for t in ([1,2.75,3.5] if i==4 else [.5,1.75,2,3.5]):
                    play('skin',m+t,43+(bar%2)*2,1,.61*strength,.37)
                if part in (1,3,4):play('rim',m+2,48,.85,.46,-.2)
                if bar%4==3:
                    for j in range(4):play('rim',m+3+j*.25,48-j,.55,.27+.06*j,-.4+j*.22)
            if bar%4==0:play('air',m,60,4,.27,.38)
            if part==3:
                for j in range(8):play('air',m+j*.5,60,.38,.09,.44)
        else:
            arps=[[0,4,7,2,4,9,7,4],[0,2,4,7,9,4,7,2],[0,4,9,7,2,4,7,4],[7,4,2,0,4,7,9,11]][i]
            for j,k in enumerate(arps):
                if (i>=2 or part==0) and j%2:continue
                if j==7 and bar%2:continue
                play('lute' if i==0 else 'harp',m+j*.5,key(chord+k),2,.32 if j%4==0 else .22,-.45+j*.08)
            if i==0 or (i==1 and part==1):
                play('skin',m,40,1,.34)
                play('skin',m+2.5,47,.8,.23,-.23)
                for j in [1,1.5,3,3.75]:play('air',m+j,60,.32,.06,.48)
            if part==2 and bar%2:play('bell',m+2,key(chord+7),4,.14,.47)
    for ch in range(2):
        t=np.arange(int(S*2.65))/S
        ir=noise(r,len(t),130,4900)*np.exp(-2.45*t)
        ir[:int(.029*S)]=0
        ir=ir/np.linalg.norm(ir)
        wet=fftconvolve(out.mean(axis=1),ir)
        wet[:len(wet)-length]+=wet[length:]
        out[:,ch]+=(.25 if raid else .32)*wet[:length]
    out=np.tanh(out*(.174 if raid else .128)/np.std(out))*.89
    out=np.roll(out,int(.14*S),axis=0)
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(S),'-ac','2','-i','-','-c:a','libvorbis','-q:a','2','assets/score_'+name+'.ogg'],input=out.astype('<f').tobytes(),check=True)
    print(name,round(length/S,2),flush=True)
if __name__=='__main__':
    for i in [4,0,5,1,2,3]:
        render(i)
        voice.cache_clear()

# Separate stronghold cycle: arrangement, mode, tempo, bass motion and motifs.
fortress=[
(2,'vigil',48,84,[0,0,5,6,0,4,3,4],[[0,1,4],[3,2,1,0],[4,5,7],[6,4,3]]),
(5,'march',47,108,[0,0,1,3,0,1,4,0],[[0,0,1,4],[5,4,3,1],[0,3,4,5],[4,1,0]]),
(4,'breach',48,136,[0,5,3,4,0,2,6,4],[[0,2,4,7,6],[5,3,4,0],[7,4,6,2],[3,4,2,1,0]]),
(4,'rampart',45,116,[0,4,5,3,0,5,6,4],[[4,3,2,0],[0,5,6,7],[9,7,4,2,3],[1,0,4]]),
(3,'embers',49,89,[0,1,0,4,5,3,4,1],[[4,5,4],[1,0,3,2],[6,4,3],[2,4,1]]),
(1,'triumph',50,104,[0,3,4,0,5,3,4,0],[[0,4,7,9],[8,7,4,5],[4,0,3,5],[4,6,7]]),
(5,'giants',43,96,[0,1,0,1,5,3,1,0],[[0,1,0,4],[3,1,0],[0,0,4,5,4],[3,1,0]]),
(0,'market',48,94,[0,2,3,6,0,4,6,3],[[0,2,3,4,7],[6,5,3],[4,5,7,8,7],[3,6,4,0]]),
(3,'moonwall',46,76,[0,2,5,4,3,0,6,4],[[4,7,5,3],[2,1,0],[3,7,9,8],[4,6,4]]),
(4,'crown',52,125,[0,3,6,5,0,2,4,0],[[0,2,4,5,7],[9,8,7,4],[6,4,7,9],[8,7,6,4,7]])]

def stronghold():
    for i,*song in fortress:
        scores[i]=song
        render(i)
        voice.cache_clear()
if __name__=='__main__':stronghold()
