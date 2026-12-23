"""14 extra playlist tracks. Run from project root: python3 tools/score_village.py [name...]"""
import sys, subprocess
from functools import lru_cache
import numpy as np
from scipy.signal import butter,sosfilt,fftconvolve,lfilter
from score import voice as base, noise, S, tau

@lru_cache(maxsize=1024)
def voice(kind,note,ms):
    if kind not in ('flute','guitar'): return base(kind,note,ms)
    r=np.random.default_rng(note*7919+ms)
    d=ms/1000
    n=int(S*d)
    t=np.arange(n)/S
    f=440*2**((note-69)/12)
    if kind=='guitar':  # Karplus-Strong plucked string
        p=max(2,int(round(S/f-.5)))
        x=np.zeros(n)
        x[:p]=sosfilt(butter(1,3800,fs=S,output='sos'),r.uniform(-1,1,p))
        x[:p]-=x[:p].mean()
        g=.996
        a=np.zeros(p+2); a[0]=1; a[p]=-g/2; a[p+1]=-g/2
        a=lfilter([1],a,x)*np.minimum(1,t/.003)*np.clip((d-t)/.12,0,1)
    else:
        vib=.0045*np.sin(tau*5*t)*np.clip((t-.18)*3,0,1)
        ph=tau*f*(t+np.cumsum(vib)/S)
        a=np.sin(ph)+.24*np.sin(2*ph)+.07*np.sin(3*ph)
        a+=.11*noise(r,n,min(f*1.5,9000),min(f*4,12000))*(.35+np.exp(-18*t))
        a*=np.minimum(1,t/.07)*np.clip((d-t)/.16,0,1)**1.3
    return (a/(np.sqrt(np.mean(a*a))+1e-4)*.12).astype('f')

MAJ=[0,2,4,5,7,9,11]; MIN=[0,2,3,5,7,8,10]; DOR=[0,2,3,5,7,9,10]
MIX=[0,2,4,5,7,9,10]; LYD=[0,2,4,6,7,9,11]; PHR=[0,1,3,5,7,8,10]
# name: (seed, root, scale, bpm, beats, chords A, chords B, lead, lead2, backing, kind)
T={
 'meadow':(1,50,MAJ,92,4,[0,4,5,3,0,3,4,0],[5,3,0,4,5,3,1,4],'flute','guitar','guitar','day'),
 'river':(2,53,LYD,76,3,[0,1,0,4,5,1,3,0],[3,4,2,5,3,1,4,0],'harp','flute','harp','day'),
 'dawn':(3,48,MAJ,70,4,[0,3,0,4,5,3,4,0],[2,5,3,0,1,4,3,4],'reed','flute','harp','day'),
 'fair':(4,50,MIX,116,4,[0,6,3,0,0,6,4,0],[3,0,6,4,3,0,6,0],'flute','reed','guitar','dance'),
 'orchard':(5,55,MAJ,100,3,[0,5,1,4,0,3,4,0],[3,4,2,5,1,4,0,0],'guitar','flute','guitar','waltz'),
 'road':(6,45,DOR,96,4,[0,3,0,6,0,3,4,0],[2,6,3,0,2,6,4,4],'lute','flute','guitar','dance'),
 'fireflies':(7,52,DOR,64,4,[0,3,0,6,2,3,6,0],[5,2,3,0,5,6,3,0],'bell','flute','harp','night'),
 'lullaby':(8,50,MAJ,66,3,[0,3,0,4,5,3,4,0],[3,0,4,5,1,3,4,0],'flute','bell','guitar','night'),
 'stars':(9,45,MIN,58,4,[0,5,3,4,0,5,6,0],[3,6,2,5,3,0,4,4],'harp','bell','harp','night'),
 'snowfall':(10,52,MIN,62,3,[0,5,2,6,3,0,4,0],[5,6,0,0,3,4,0,0],'bell','reed','harp','night'),
 'sleigh':(11,50,DOR,88,4,[0,3,6,2,0,3,4,0],[6,3,0,4,6,3,4,4],'reed','bell','guitar','day'),
 'wolves':(12,43,MIN,126,4,[0,0,5,6,0,3,4,4],[3,3,0,0,5,6,4,4],'horn','reed','bow','raid'),
 'shields':(13,45,PHR,108,4,[0,1,0,6,0,1,5,0],[3,5,1,0,3,5,1,1],'horn','choir','bow','raid'),
 'storm':(14,47,MIN,142,4,[0,5,2,6,0,5,3,4],[3,0,4,0,3,6,4,4],'reed','horn','bow','raid'),
}

def motif(r,beats):
    """One bar of rhythm: (start,length) pairs."""
    four=[[(0,1),(1,1),(2,2)],[(0,1.5),(1.5,.5),(2,1),(3,1)],[(0,2),(2,1),(3,1)],[(0,.5),(.5,.5),(1,1),(2,1.5),(3.5,.5)],[(0,3),(3,1)]]
    three=[[(0,1),(1,1),(2,1)],[(0,2),(2,1)],[(0,1.5),(1.5,.5),(2,1)],[(0,3)]]
    pool=four if beats==4 else three
    return pool[r.integers(len(pool))]

def phrase(r,chords,beats):
    """8 bars: a stepwise tune that lands on chord tones, bars 5-6 answer bars 1-2."""
    out=[];rhy=[motif(r,beats),motif(r,beats)];prev=int(r.choice([0,2,4]))+7
    for bar,c in enumerate(chords):
        notes=[]
        rh=rhy[bar%2] if bar!=7 else [(0,beats)]
        if bar in (4,5): notes=[n for n in out[bar-4]]
        else:
            tones=[c+k+o for k in (0,2,4) for o in (0,7,14)]
            for j,(at,ln) in enumerate(rh):
                if j==0 or ln>=2:
                    cand=sorted(tones,key=lambda x:abs(x-prev))[:3]
                    cur=int(r.choice(cand,p=[.45,.35,.2]))
                else: cur=prev+int(r.choice([-2,-1,1,2],p=[.12,.38,.38,.12]))
                if cur>13: cur-=2
                if cur<4: cur+=2
                if bar==7: cur=min((c,c+7,c+14),key=lambda x:abs(x-prev))
                notes.append((at,ln,cur));prev=cur
        out.append(notes)
    return out

def render(name):
    seed,root,scale,bpm,beats,A,B,lead,lead2,back,kind=T[name]
    r=np.random.default_rng(5000+seed)
    def key(k): return root+12*(k//7)+scale[k%7]
    a=phrase(r,A,beats);b=phrase(r,B,beats)
    # intro, A, A' (other instrument), B, A full, outro leading back to the loop
    form=[('intro',A[:4],None),('a',A,a),('a2',A,a),('b',B,b),('full',A,a),('out',A[4:],None)]
    beat=60/bpm
    while sum(len(c) for _,c,_ in form)*beats*beat<68: form.insert(-1,('b',B,b) if form[-2][0]!='b' else ('full',A,a))
    length=round(sum(len(c) for _,c,_ in form)*beats*beat*S)
    out=np.zeros((length,2),'f')
    def play(k,at,n,dur,vol,pan=0):
        start=round((at*beat+r.uniform(-.008,.008))*S)%length
        v=voice(k,n,round(1000*dur*beat))*vol*r.uniform(.9,1.08)
        idx=(start+np.arange(len(v)))%length
        out[idx,0]+=np.sqrt(1-pan)*v
        out[idx,1]+=np.sqrt(1+pan)*v
    raid=kind=='raid';night=kind=='night'
    m=0
    for part,chords,tune in form:
        for bar,c in enumerate(chords):
            bass=key(c)-12
            if bass>50: bass-=12
            pad='choir' if night and part=='b' else 'strings'
            for j,pan in ((0,-.5),(2,.45),(4,.6 if raid else .1)):
                play(pad if j else 'strings',m-.15,key(c+j),beats+.5,(.2 if night else .25 if raid else .17),pan)
            play('strings',m-.08,bass,beats+.3,.42,-.05)
            if raid:
                for j in range(beats*2):
                    if part=='intro' and j%2: continue
                    play('bow',m+j*.5,bass+key(c+[0,0,4,0,2,0,4,2][j%8])-key(c)+12,.5,.5 if j%3==0 else .3,-.4)
                hits={'wolves':[0,1.5,2,3],'shields':[0,.75,2,2.75],'storm':[0,.5,1.5,2,3,3.5]}[name]
                for t in hits: play('drum',m+t,33,1.5,.95 if t==0 else .65)
                if part!='intro':
                    for t in (1,3): play('skin',m+t,43+(bar%2)*2,1,.55,.35)
                if bar%4==3:
                    for j in range(4): play('rim',m+3+j*.25,48-j,.5,.25+.06*j,-.3+j*.2)
            else:
                steps=beats*2
                arp=[0,4,7,9,11,9,7,4] if beats==4 else [0,4,7,9,7,4]
                for j in range(steps):
                    if night and j%2: continue
                    if kind=='waltz' and j not in (0,2,4): continue
                    if kind=='waltz' and j:
                        for q,pan in ((2,-.3),(4,-.1)): play(back,m+j*.5,key(c+q),.9,.24,pan)
                        continue
                    play(back,m+j*.5,key(c+arp[j]),2.2,.34 if j==0 else .23,-.4+j*.07)
                if kind=='dance' and part!='intro':
                    for t in (0,2): play('skin',m+t,40,1,.42)
                    for t in (1,3,3.5): play('skin',m+t,48,.7,.2,.3)
                    for j in range(beats*2): play('air',m+j*.5,60,.3,.06,.45)
            if tune:
                ins=lead2 if part in ('a2','b') else lead
                up=12 if ins in ('flute','bell','harp') else 0
                for at,ln,deg in tune[bar]:
                    vol=.52 if not raid else .58
                    play(ins,m+at,key(deg)+up,ln+(1.5 if ins in ('bell','harp','guitar','lute') else .12),vol,.18)
                    if part=='full': play('flute' if not raid else 'strings',m+at,key(deg-2)+up,ln+.12,.2,-.3)
            if night and bar%4==2: play('bell',m+1,key(c+14),3,.1,.55)
            m+=beats
    for ch in range(2):
        t=np.arange(int(S*(3.2 if night else 2.2)))/S
        ir=noise(r,len(t),160,4600)*np.exp(-(1.9 if night else 2.8)*t)
        ir[:int(.028*S)]=0
        ir/=np.linalg.norm(ir)
        wet=fftconvolve(out.mean(axis=1),ir)
        n=len(wet)
        fold=np.zeros(length)
        np.add.at(fold,np.arange(n)%length,wet)
        out[:,ch]+=.3*fold
    out=np.tanh(out*(.165 if raid else .125)/np.std(out))*.89
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(S),'-ac','2','-i','-','-c:a','libvorbis','-q:a','2','assets/score_'+name+'.ogg'],input=out.astype('<f').tobytes(),check=True)
    print(name,round(length/S,1),flush=True)

if __name__=='__main__':
    for name in sys.argv[1:] or T:
        render(name)
        voice.cache_clear()
