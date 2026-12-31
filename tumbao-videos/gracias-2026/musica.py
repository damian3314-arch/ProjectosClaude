# python3 musica.py salida.wav [carpeta_sfx] — tema propio, sin derechos de terceros: piano, colchón, bajo tumbao, clave, maracas y congas. 90 bpm, 21 compases.
import numpy as np, sys, wave, os
SR=48000; BPM=90; b=60/BPM; bar=4*b; D=21*bar; N=int(SR*(D+4)); rng=np.random.default_rng(3)
seco=np.zeros((N,2)); mojado=np.zeros((N,2))
def pon(a,t,g=1,pan=0,rev=.25):
    i=int(t*SR); 
    if i>=N: return
    a=a[:N-i]; st=np.stack([a*np.cos((pan+1)*np.pi/4),a*np.sin((pan+1)*np.pi/4)],1)*g*1.3; seco[i:i+len(a)]+=st; mojado[i:i+len(a)]+=st*rev
hz=lambda m:440*2**((m-69)/12)
def piano(m,d,v=.6):
    n=int(SR*(d+1.4)); t=np.arange(n)/SR; f=hz(m); a=np.zeros(n)
    for k in range(1,9):
        fk=f*k*np.sqrt(1+.0004*k*k)
        if fk>9000: break
        a+=np.sin(2*np.pi*fk*t+k)*np.exp(-t*(1.0+.55*k)*(f/260)**.4)*(v**(k*.38))/k**1.25
    a*=np.minimum(1,t/.004); r=np.maximum(0,t-d); return a*np.exp(-r*5)*v
def colchon(m,d):
    n=int(SR*(d+.8)); t=np.arange(n)/SR; f=hz(m); a=sum(np.sin(2*np.pi*f*q*t+ph)*g for q,ph,g in((1,0,.5),(1.003,1,.4),(.997,2,.4),(2.002,.5,.14),(3,.2,.05)))
    return a*np.minimum(1,t/.9)*np.clip((d+.8-t)/.8,0,1)
def bajo(m,d,v=.8):
    n=int(SR*(d+.15)); t=np.arange(n)/SR; f=hz(m); return (np.sin(2*np.pi*f*t)+.35*np.sin(4*np.pi*f*t)*np.exp(-t*5)+.12*np.sin(6*np.pi*f*t)*np.exp(-t*9))*np.minimum(1,t/.006)*np.exp(-t*1.6)*np.clip((d+.15-t)/.15,0,1)*v
def bombo():
    t=np.arange(int(SR*.32))/SR; return np.sin(2*np.pi*(48*t+ (110-48)*(1-np.exp(-t*30))/30))*np.exp(-t*11)
def clave():
    t=np.arange(int(SR*.09))/SR; return (np.sin(2*np.pi*2350*t)+.4*np.sin(2*np.pi*3710*t))*np.exp(-t*62)
def maraca(v):
    n=int(SR*.07); r=rng.standard_normal(n); r=np.diff(r,prepend=0); t=np.arange(n)/SR; return r*np.exp(-t*70)*np.minimum(1,t/.006)*v
def conga(f,tapa=False):
    t=np.arange(int(SR*.28))/SR; a=np.sin(2*np.pi*f*(t+.012*(1-np.exp(-t*40))))*np.exp(-t*(34 if tapa else 13)); return a+rng.standard_normal(len(t))*np.exp(-t*160)*(.35 if tapa else .12)
# Re mayor: D – A/C# – Bm – G, y un puente Em – G – A para subir al corazón
AC={'D':(38,[62,66,69,74]),'A':(37,[61,64,69,73]),'Bm':(35,[62,66,71,74]),'G':(43,[62,67,71,74]),'Em':(40,[64,67,71,76]),'As':(45,[62,64,69,76])}
PR=['D','A','Bm','G','D','A','Bm','G','Bm','G','D','A','Bm','G','Em','As','D','A','Bm','G','D']
MEL={8:[(0,78,1.5),(1.5,76,.5),(2,74,2)],9:[(0,71,1.5),(1.5,74,.5),(2,76,2)],10:[(0,78,1.5),(1.5,81,.5),(2,78,2)],11:[(0,76,3)],12:[(0,78,1.5),(1.5,76,.5),(2,74,1),(3,78,1)],13:[(0,79,1.5),(1.5,78,.5),(2,74,2)],14:[(0,76,1),(1,79,1),(2,83,2)],15:[(0,81,1.5),(1.5,79,.5),(2,76,2)],
 16:[(0,78,1),(1,81,1),(2,86,2)],17:[(0,85,1.5),(1.5,81,.5),(2,76,2)],18:[(0,78,1),(1,81,1),(2,83,2)],19:[(0,81,1.5),(1.5,79,.5),(2,78,1),(3,76,1)],20:[(0,74,4)]}
for i,ac in enumerate(PR):
    t0=i*bar; ba,no=AC[ac]; fin=i==20
    for m in no[:3]: pon(colchon(m,bar),t0,.045+.03*min(i,16)/16,rng.uniform(-.5,.5),.5)
    if fin:
        for k,m in enumerate([38,50,62,66,69,74]): pon(piano(m,4,.7),t0+k*.035,.2,(k-3)*.12,.6)
        continue
    if i<8:  # arpegio tranquilo
        for k,j in enumerate([0,1,2,3,2,1,2,1] if i>1 else [0,None,2,None,3,None,1,None]):
            if j is not None: pon(piano(no[j],b*.9,.42+.12*(k==0)+.02*i),t0+k*b/2+rng.uniform(0,.008),.2,(j-1.5)*.18,.5)
        if i>1: pon(piano(ba+12,bar*.9,.5),t0,.2,-.2,.4)
    else:    # montuno suave: el tumbao
        for k,(p,j) in enumerate([(0,0),(.5,2),(1,1),(1.5,3),(2.5,2),(3,1),(3.5,3)]):
            pon(piano(no[j],b*.42,.5),t0+p*b,.15,(j-1.5)*.2,.35)
            if j in(0,3): pon(piano(no[j]-12,b*.42,.42),t0+p*b,.11,-.25,.35)
    if i>=4:
        for p,m,d in ([(0,ba,3.6)] if i<8 else [(0,ba,1.4),(1.5,ba+7 if ba<41 else ba-5,1.3),(3,ba,1)]): pon(bajo(m if m>=33 else m+12,d*b),t0+p*b,.34,0,.03)
    if i>=6:
        for k in range(8): pon(maraca(.5+.4*(k%2==0)),t0+k*b/2,.05+.02*(i>=8),.35,.12)
    if i>=8:
        for p in ([0,1.5,3] if i%2==0 else [1,2]): pon(clave(),t0+p*b,.1,-.4,.4)
        for p,f,ta in [(0,190,True),(1,190,True),(1.5,235,False),(2,190,True),(3,175,False),(3.5,175,False)]: pon(conga(f,ta),t0+p*b,.13,.2,.2)
        pon(bombo(),t0,.42,0,.03); pon(bombo(),t0+2*b,.34,0,.03)
    for p,m,d in MEL.get(i,[]):
        pon(piano(m,d*b,.72),t0+p*b,.2,.1,.6)
        if i>=16: pon(piano(m-12,d*b,.55),t0+p*b,.12,-.15,.5)
n=int(SR*2.6); t=np.arange(n)/SR; ir=rng.standard_normal((n,2))*np.exp(-t*2.4)[:,None]; k=np.ones(9)/9; ir=np.stack([np.convolve(ir[:,q],k,'same') for q in(0,1)],1); ir/=np.sqrt((ir**2).sum(0))
L=2**int(np.ceil(np.log2(N+n))); rev=np.fft.irfft(np.fft.rfft(mojado,L,axis=0)*np.fft.rfft(ir,L,axis=0),L,axis=0)[:N]
m=seco+rev*.9
if len(sys.argv)>2 and os.path.exists(sys.argv[2]+'/golpe.raw'):
    s=lambda q:np.fromfile(f'{sys.argv[2]}/{q}.raw','<f4').reshape(-1,2).astype(float)
    def add(a,t0,g):
        i=int(t0*SR); a=a[:N-i]/abs(a).max(); m[i:i+len(a)]+=a*g
    for t0 in (18*bar+.1,18.9*bar,19.6*bar): add(s('golpe'),t0,.22)
    add(s('gente'),18*bar+.1,.2)
m=m[:int(D*SR)]; f=int(SR*1.6); m[-f:]*=np.cos(np.linspace(0,np.pi/2,f))[:,None]
m/=np.percentile(abs(m),99.7)*1.25; m=np.tanh(m); m*=.86/abs(m).max()
w=wave.open(sys.argv[1],'wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((m*32767).astype('<i2').tobytes()); w.close()
print(D,[round(float(20*np.log10(np.sqrt((m[int(i*bar*SR):int((i+1)*bar*SR)]**2).mean())+1e-9)),1) for i in range(21)])
