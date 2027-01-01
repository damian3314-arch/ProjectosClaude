# python3 audio.py letras.json carpeta_sfx salida.wav — teclas y tictac sintetizados; campanas y celebración grabadas.
import numpy as np, json, sys, wave
SR=48000; N=SR*20; rng=np.random.default_rng(12); mix=np.zeros((N+SR*8,2))
L=json.load(open(sys.argv[1]))['letras']; D=sys.argv[2]
sfx=lambda n: np.fromfile(f'{D}/{n}.raw','<f4').reshape(-1,2).astype(float)
def pon(a,t,g=1,pan=0):
    if a.ndim==1: a=np.stack([a*(1-max(0,pan)),a*(1+min(0,pan))],1)
    i=round(t*SR); a=a[:len(mix)-i]; mix[i:i+len(a)]+=a*g
def suave(x,k): return np.convolve(x,np.ones(k)/k,'same')
def tecla():
    n=int(SR*.045); t=np.arange(n)/SR; r=suave(rng.standard_normal(n),int(rng.integers(5,9)))
    f=rng.uniform(1500,2000); a=r*np.exp(-t*260)*1.6+np.sin(2*np.pi*f*t)*np.exp(-t*330)*.35+np.sin(2*np.pi*230*t)*np.exp(-t*170)*.35
    a[:24]*=np.linspace(0,1,24); return a
for t in L: pon(tecla(),t,.3*rng.uniform(.75,1.1),rng.uniform(-.2,.2))
def tic(f):
    n=int(SR*.07); t=np.arange(n)/SR
    a=np.sin(2*np.pi*f*t)*np.exp(-t*120)+.5*np.sin(2*np.pi*f*2.76*t)*np.exp(-t*220)+.35*suave(rng.standard_normal(n),4)*np.exp(-t*400); a[:20]*=np.linspace(0,1,20); return a
for k in range(32):
    t=k*.5; pon(tic(1250 if k%2==0 else 940),t,.2+.42*(t/16)**1.4,(-.12,.12)[k%2])
g=sfx('golpe'); g/=abs(g).max()
for t,v in ((4,.42),(8.5,.46),(11,.5),(13.5,.54),(16,.8)): pon(g,t,v)
c=sfx('campanas')[:int(SR*4.1)]; c/=abs(c).max(); f=np.minimum(1,np.arange(len(c))/(SR*.08)); pon(c*f[:,None],16.05,.6)
p=sfx('gente')[int(SR*.08):]; p/=abs(p).max(); pon(p,16.02,.6)
m=mix[:N]; fin=int(SR*.35); m[-fin:]*=np.linspace(1,0,fin)[:,None]
m=np.tanh(m*1.15); m*=.89/abs(m).max()
w=wave.open(sys.argv[3],'wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((m*32767).astype('<i2').tobytes()); w.close()
for s in range(0,20): print(s,round(20*np.log10(np.sqrt((m[s*SR:(s+1)*SR]**2).mean())+1e-9),1),end=' | ')
