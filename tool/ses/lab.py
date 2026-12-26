"""Kayıt kesme, katlama ve döngü araçları (bkz. arttirma.py)."""
import subprocess,numpy as np,os,sys
from scipy.signal import butter,sosfilt
from scipy.ndimage import uniform_filter1d
B=sys.argv[1].rstrip('/')+'/' # npm pack ile açılmış paketler: game-sound-effects, _storytype_sounds-earshot
G=B+'game-sound-effects/package/public/sounds/';EA=B+'_storytype_sounds-earshot/package/files/'
SR=44100
used=set()
def src(n):
    p=EA+n[2:]+'.mp3' if n.startswith('e:') else G+n+'.mp3'
    assert os.path.exists(p),p
    used.add(n);r=subprocess.run(['ffmpeg','-v','error','-i',p,'-ac','1','-ar',str(SR),'-f','f32le','-'],capture_output=True).stdout
    x=np.frombuffer(r,np.float32).astype(float).copy();a=np.abs(x);on=np.where(a>a.max()*.01)[0]
    return x[max(0,on[0]-60):on[-1]+1]
def rs(x,k): # k>1 tiz
    n=int(len(x)/k);return np.interp(np.arange(n)*k,np.arange(len(x)),x)
def f(x,kind,fr): return sosfilt(butter(2,fr,kind,fs=SR,output='sos'),x)
def lp(x,fr):return f(x,'low',fr)
def hp(x,fr):return f(x,'high',fr)
def fade(x,a=.002,b=.03):
    x=x.copy();n=min(len(x)//2,int(a*SR)+1);m=min(len(x)//2,int(b*SR)+1);x[:n]*=np.linspace(0,1,n);x[-m:]*=np.linspace(1,0,m)**2;return x
def cut(x,s,d):return x[int(s*SR):int((s+d)*SR)]
def add(base,x,t,g=1):
    i=int(t*SR);n=i+len(x)
    if n>len(base):base=np.pad(base,(0,n-len(base)))
    base[i:n]+=x*g;return base
def lay(*p):
    b=np.zeros(1)
    for x,t,g in p:b=add(b,x/np.abs(x).max(),t,g)
    return b
def peak(x,p=.8):return x/np.abs(x).max()*p
def rms(x,r):
    x=x/np.sqrt((x**2).mean())*r;return np.tanh(x*1.0) if np.abs(x).max()>.95 else x
def even(x,w=.5): # yavaş ses farklarını düzle
    n=int(w*SR);e=np.sqrt(uniform_filter1d(x**2,n)+1e-9);return x*(np.median(e)/np.maximum(e,np.median(e)*.4))
def loop(x,L,cf=.8): # dikişsiz döngü: son kısım başa karışır
    n=int(L*SR);c=int(cf*SR);x=x[:n+c];assert len(x)==n+c,(len(x)/SR,L)
    w=np.linspace(0,1,c);y=x[:n].copy();y[:c]=x[:c]*np.sqrt(w)+x[n:n+c]*np.sqrt(1-w);return y
def grains(xs,L,rate,g=(.5,1),k=(.8,1.1),seed=1):
    r=np.random.default_rng(seed);n=int(L*SR);b=np.zeros(n);t=0
    while t<L:
        x=xs[r.integers(len(xs))];x=rs(x/np.abs(x).max(),r.uniform(*k));x=fade(x,.03,.08)*r.uniform(*g);i=(int(t*SR)+np.arange(len(x)))%n;np.add.at(b,i,x);t+=r.exponential(1/rate)*.5+.5/rate
    return b
def wrap(y,e=.2):return np.concatenate([y,y[:int(e*SR)]])
def save(p,x,sr=SR,q=6):
    os.makedirs(os.path.dirname(p),exist_ok=True);a=['ffmpeg','-v','error','-y','-f','f32le','-ar',str(SR),'-ac','1','-i','-','-ar',str(sr)]
    a+=['-c:a','libmp3lame','-q:a',str(q)] if p.endswith('mp3') else ['-c:a','pcm_s16le'] if p.endswith('wav') else ['-c:a','aac','-b:a','64k']
    subprocess.run(a+[p],input=x.astype(np.float32).tobytes(),check=True)

# Gerçek çalgı kayıtları: MuseScore General ses bankası (MIT), fluidsynth ile çalınır.
BANK='/usr/share/sounds/sf3/MuseScore_General_Full.sf3'
def calgi(notes,L,rev=40,sr=SR,gain=.6,stereo=False): # notes: (saniye, program | 'd' davul, nota, güç, süre)
    import struct,tempfile
    chs={};ev=[]
    for t,p,k,v,d in notes:
        if p=='d':c=9
        else:
            if p not in chs:
                c=len(chs);c+=c>=9;chs[p]=c;ev.append((0,bytes([0xC0|c,p])));ev.append((0,bytes([0xB0|c,91,rev])))
            c=chs[p]
        ev.append((t,bytes([0x90|c,k,v])));ev.append((t+d,bytes([0x80|c,k,0])))
    ev.sort(key=lambda e:e[0]);out=b'';last=0
    def var(n):
        b=bytes([n&127]);n>>=7
        while n:b=bytes([n&127|128])+b;n>>=7
        return b
    for t,m in ev:
        k=int(t*1000);out+=var(k-last)+m;last=k
    out+=var(max(0,int(L*1000)-last))+b'\xff\x2f\x00'
    with tempfile.TemporaryDirectory() as d:
        open(d+'/a.mid','wb').write(b'MThd'+struct.pack('>IHHH',6,0,1,500)+b'MTrk'+struct.pack('>I',len(out)+7)+b'\x00\xff\x51\x03\x07\xa1\x20'+out)
        subprocess.run(['fluidsynth','-ni','-q','-g',str(gain),'-r',str(sr),'-F',d+'/a.wav',BANK,d+'/a.mid'],check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        r=subprocess.run(['ffmpeg','-v','error','-i',d+'/a.wav','-f','f32le','-'],capture_output=True).stdout
    x=np.frombuffer(r,np.float32).astype(float).reshape(-1,2)[:int(L*sr)]
    return x if stereo else x.mean(1)
def pad(x,d): # tam d saniye
    n=int(d*SR);return x[:n] if len(x)>=n else np.pad(x,(0,n-len(x)))
