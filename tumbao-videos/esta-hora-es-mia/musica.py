"""Salsa original de «Esta hora es mía», compuesta por código (sin muestras ni derechos de terceros).
100 pulsos por minuto; 1 compás = 16 semicorcheas = 2,4 s = una clave 3-2 completa. Uso: python3 musica.py <video 1|2|3> salida.wav"""
import sys, numpy as np
from scipy.signal import butter, sosfilt, fftconvolve
from scipy.io import wavfile
SR=44100; P=0.15; C=16*P; R=np.random.default_rng(7)
f=lambda m:440*2**((m-69)/12)
def env(n,a,d): t=np.arange(n)/SR; return np.minimum(1,t/a)*np.exp(-t/d)
def filt(x,fc,k,o=2): return sosfilt(butter(o,fc,k,fs=SR,output='sos'),x)
def tono(f0,d,caida=0,a=.001,L=None):
    n=int((L or d*5)*SR); t=np.arange(n)/SR; fr=f0*(1+caida*np.exp(-t/.02)); return np.sin(2*np.pi*np.cumsum(fr)/SR)*env(n,a,d)
def ruido(d,lo,hi=None,a=.001):
    n=int(d*6*SR); x=R.standard_normal(n); x=filt(x,lo,'hp') if hi is None else filt(x,[lo,hi],'bp'); return x/np.abs(x).max()*env(n,a,d)
def suma(*xs):
    o=np.zeros(max(map(len,xs)))
    for x in xs:o[:len(x)]+=x
    return o
BOMBO=suma(tono(52,.13,1.6)*1.0,ruido(.004,1500)*.25)
ABIERTA=suma(tono(212,.11,.18),tono(212*1.52,.05)*.35,ruido(.006,900,4000)*.3)
TUMBA=suma(tono(148,.14,.18),tono(148*1.5,.06)*.3,ruido(.006,700,3000)*.25)
SLAP=suma(ruido(.022,1200,5200),tono(365,.025,.2)*.6)
TALON=suma(tono(125,.035)*.5,ruido(.01,300,1400)*.35)
CLAVE=suma(tono(2480,.028),tono(3720,.014)*.35)
CAMP=suma(tono(562,.07),tono(845,.06)*.8,tono(1690,.03)*.3); CAMPc=suma(tono(562,.02),tono(845,.018)*.7)
MARACA=ruido(.016,6500,None,.004); PALMA=suma(ruido(.02,900,3800),np.r_[np.zeros(500),ruido(.045,1000,3500)*.8])
TIC=suma(tono(1900,.006),ruido(.003,3000)*.6); TAC=suma(tono(1300,.007),ruido(.003,2000)*.5)
PLATO=ruido(.5,5000)
def timbal(h): return suma(tono(h,.09,.12),ruido(.008,1800,7000)*.5)
def piano(m,d=.34,v=1):
    f0=f(m); n=int(d*3.2*SR); t=np.arange(n)/SR; x=sum(np.sin(2*np.pi*f0*k*np.sqrt(1+.0004*k*k)*t+k)*k**-1.15*np.exp(-t*(1+.55*k)/d) for k in range(1,11))
    g=np.minimum(1,t/.002); g*=np.clip((n/SR-t)/.03,0,1); return v*(x*g+np.pad(ruido(.003,800,4000)*.15,(0,n))[:n])
def bajo(m,d):
    f0=f(m); n=int(d*SR); t=np.arange(n)/SR; x=np.sin(2*np.pi*f0*t)+.5*np.sin(4*np.pi*f0*t)*np.exp(-t/.25)+.22*np.sin(6*np.pi*f0*t)*np.exp(-t/.12)
    return np.tanh(1.5*x)*np.minimum(1,t/.004)*np.exp(-t/.5)*np.clip((d-t)/.03,0,1)
def metal(ms,d):
    n=int(d*SR); t=np.arange(n)/SR; x=np.zeros(n)
    for m in ms:
        for de in(-7,0,6):
            vib=1+.004*np.sin(2*np.pi*5.5*t)*np.clip((t-.18)/.2,0,1); ph=np.cumsum(f(m)*2**(de/1200)*vib*(1-.03*np.exp(-t/.018)))/SR+R.random(); x+=2*(ph%1)-1
    osc=filt(x,1100,'lp'); bri=filt(x,4800,'lp'); e=np.exp(-t/.09); y=osc*(1-.55*e)+bri*(.35+.5*e)
    return y/len(ms)/3*np.minimum(1,t/.012)*np.clip((d-t)/.05,0,1)
AC=[(57,[69,72,76]),(53,[69,72,77]),(48,[67,72,76]),(55,[67,71,74])]   # Am F C G, medio compás cada uno
class Pista:
    def __init__(s,T): s.n=int((T+1.5)*SR); s.T=T; s.b={k:np.zeros((s.n,2)) for k in('perc','bajo','arm','met','fx')}
    def p(s,b,x,t,g=1,pan=0):
        i=int(round(t*SR)); x=x[:max(0,s.n-i)]; s.b[b][i:i+len(x)]+=np.c_[x*np.cos((pan+1)*np.pi/4),x*np.sin((pan+1)*np.pi/4)]*g*1.3
    def perc(s,c,camp=True,palmas=False,lleno=False):
        t0=c*C
        for i in range(16):
            t=t0+i*P; j=i%8; h=R.uniform(.9,1.08)
            s.p('perc',MARACA,t,(.16 if i%2 else .26)*h,.45)
            if lleno and i>=12: continue
            k={0:(TALON,.5),1:(TALON,.3),2:(SLAP,.62),3:(TALON,.3),4:(TALON,.45),5:(TALON,.3),6:(ABIERTA,.72),7:(ABIERTA,.8)}[j]
            if i in(14,15): k=(TUMBA,.85)
            s.p('perc',k[0],t,k[1]*h,-.3)
            if i%4==0: s.p('perc',BOMBO,t,.85)
            if camp: s.p('perc',CAMP if i%4==0 else CAMPc,t,.2 if i%4==0 else(.13 if i%2==0 or j==7 else 0),.25)
            if palmas and i%8==4: s.p('perc',PALMA,t,.5,-.1)
        for i in(0,3,6,10,12): s.p('perc',CLAVE,t0+i*P,.34,.55)
        if lleno:
            for i,(h,g) in enumerate([(330,.5),(330,.4),(262,.6),(262,.5),(220,.7),(196,.8)]): s.p('perc',timbal(h),t0+12*P+i*P*4/6,g,-.2+.1*i)
    def armonia(s,c,pn=True):
        t0=c*C
        for h in range(2):
            a=(c*2+h)%4; ra,ac=AC[a]; rb,_=AC[(a+1)%4]; t=t0+h*8*P
            s.p('bajo',bajo(ra-12 if ra>50 else ra,.42),t+3*P,.62); s.p('bajo',bajo(rb-12 if rb>50 else rb,.5),t+6*P,.72)
            if c*2+h==s.ini: s.p('bajo',bajo(ra-12 if ra>50 else ra,.4),t,.7)
            if pn:
                for i,g in((0,'oct'),(1,'ac'),(3,'oct'),(4,'ac'),(6,'oct'),(7,'ac')) if h==0 else((1,'oct'),(2,'ac'),(3,'oct'),(5,'oct'),(6,'ac'),(7,'oct')):
                    ns=[ac[0],ac[0]+12] if g=='oct' and i%3 else([ac[2]-12,ac[2]] if g=='oct' else[ac[1],ac[2],ac[1]+12])
                    for m in ns: s.p('arm',piano(m,.26),t+i*P,.115*R.uniform(.9,1.1),.12 if m<72 else -.25)
    def riff(s,c,v=0):
        t0=c*C
        for i,d,m in([(0,2,[69,76,81]),(3,1,[69,76,81]),(6,4,[72,77,81]),(12,1,[71,76,79]),(13,3,[74,79,83])] if v==0 else[(0,1,[72,76,84]),(2,1,[72,76,84]),(3,3,[74,77,83]),(8,1,[71,74,79]),(10,1,[71,74,79]),(11,5,[72,76,84])]):
            s.p('met',metal(m,d*P*.95),t0+i*P,.34,.1)
    def fin(s,t): # golpe final
        s.p('perc',BOMBO,t,1); s.p('perc',PLATO,t,.3); s.p('met',metal([69,72,76,81],.5),t,.45); s.p('bajo',bajo(45,.9),t,.8)
        for m in(57,69,76,81): s.p('arm',piano(m,.8),t,.2)
    def sube(s,t,d): # aire que sube antes del golpe
        n=int(d*SR); x=R.standard_normal(n); u=np.linspace(0,1,n); s.p('fx',filt(x,2500,'hp')*u**3*.2,t,1)
    def mezcla(s,puerta=None):
        for b,g in(('arm',2.5),('met',3.2)):
            n=int(.9*SR); ir=R.standard_normal((n,2))*np.exp(-np.arange(n)/SR/.22)[:,None]*.022
            w=np.c_[fftconvolve(s.b[b][:,0],ir[:,0])[:s.n],fftconvolve(s.b[b][:,1],ir[:,1])[:s.n]]; s.b[b]=s.b[b]*g+filt(w.T,400,'hp').T
        s.b['bajo']*=.6; s.b['perc']+=1.3*filt(s.b['perc'].T,1800,'hp',1).T   # brillo: que se oiga en un celular
        mus=sum(s.b[k] for k in('perc','bajo','arm','met'))
        if puerta: # la música suena detrás de la puerta hasta `puerta` (s)
            i=int(puerta*SR); m=filt(filt(mus[:i].T,260,'lp'),60,'hp').T*np.linspace(.3,.75,i)[:,None]; mus[:i]=m
        x=mus+s.b['fx']; x=filt(x.T,32,'hp').T; x=x/np.percentile(np.abs(x),99.7)*1.15; x=np.tanh(x)
        n=int(s.T*SR); x=x[:n]; x[-int(.25*SR):]*=np.linspace(1,0,int(.25*SR))[:,None]**1.5; return (x/np.abs(x).max()*.89*32767).astype(np.int16)
def hacer(v):
    R.bit_generator.state=np.random.default_rng(7).bit_generator.state
    s=Pista({1:16.8,2:14.4,3:14.4}[v]); s.ini=0
    if v==1:
        for c in(0,1): s.perc(c,palmas=False); s.armonia(c)
        for i in range(0,26): s.p('fx',TIC if i%2==0 else TAC,i*P,.55 if i%4==0 else .3)     # el reloj; calla antes del golpe
        s.sube(2*C-6*P,6*P); s.p('fx',PLATO,2*C,.35)
        for c in range(2,6): s.perc(c,palmas=True,lleno=c==3); s.armonia(c); s.riff(c,c%2)
        s.fin(6*C); return s.mezcla(puerta=2*C-.02)
    if v==2:
        for c in range(0,5): s.perc(c,palmas=c>=3,camp=c>0,lleno=c==2); s.armonia(c,pn=True); (s.riff(c,c%2) if c>=3 else [s.p('met',metal([69,76,81],.2),c*C+8*P,.5),s.p('met',metal([72,77,84],.35),c*C+10*P,.5)])
        s.p('fx',PLATO,3*C,.35); s.fin(5*C)
    if v==3:
        for c in(0,1): # conteo: percusión y golpe en 1,2,3 y 5,6,7
            s.perc(c,camp=True,lleno=c==1); s.armonia(c,pn=c==1)
            for h in range(2):
                for k in range(3): s.p('met',metal([69+[0,3,5][k],76+[0,1,3][k]],.16),c*C+h*8*P+k*2*P,.5)
        for c in(2,3,4): s.perc(c,palmas=True); s.armonia(c); s.riff(c,c%2)
        s.p('fx',PLATO,2*C,.35); s.fin(5*C)
    return s.mezcla()
if __name__=='__main__': wavfile.write(sys.argv[2],SR,hacer(int(sys.argv[1])))
