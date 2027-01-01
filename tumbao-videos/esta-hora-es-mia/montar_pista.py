"""Arma la pista de cada video con «Brass Heat» (ElevenLabs, 100 pulsos por minuto exactos): empalma compases enteros.
Uso: python3 montar_pista.py <1|2|3> brass_heat.wav salida.wav"""
import sys, numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt
import musica as M
SR=44100; C=2.4; OFF=.03; X=int(.03*SR)          # OFF: lo que tarda en sonar el golpe; X: cruce entre compases
COMPASES={1:[6,7,40,41,42,43,61],2:[28,29,30,31,46,61],3:[6,7,26,27,46,61]}   # 6-7 percusión sola · 26-46 con metales · 61 final de la canción
v,src,out=int(sys.argv[1]),sys.argv[2],sys.argv[3]
_,a=wavfile.read(src); a=a/32768; cs=COMPASES[v]; n=int(len(cs)*C*SR); y=np.zeros((n,2)); i=0
while i<len(cs):                                 # tramos seguidos de la canción van sin corte
    j=i
    while j+1<len(cs) and cs[j+1]==cs[j]+1: j+=1
    p=int(i*C*SR)-(X if i else 0); s=int((cs[i]*C+OFF)*SR)-(X if i else 0); L=int((j+1-i)*C*SR)+(X if i else 0); L=min(L,n-p); t=a[s:s+L].copy()
    if i: u=np.sin(np.linspace(0,np.pi/2,X))[:,None]; t[:X]*=u; y[p:p+X]*=np.sqrt(1-u**2)
    y[p:p+L]+=t; i=j+1
def pon(x,t,g,pan=0):
    k=int(t*SR); x=x[:n-k]; y[k:k+len(x)]+=np.c_[x*(1-pan),x*(1+pan)]*g
if v==1:   # el baile suena detrás de una puerta que se abre en «¿Y tú?»; encima, el reloj
    k=int(2*C*SR); w=np.clip((np.arange(k)/SR-3.5)/1.1,0,1)[:,None]; f=sosfilt(butter(2,420,'lp',fs=SR,output='sos'),y[:k].T).T; y[:k]=f*(1-w)*1.1+y[:k]*w*1.3
    for q in range(26): pon(M.TIC if q%2==0 else M.TAC,q*.15,.2 if q%4==0 else .11)
if v==3:   # palmas en 1, 2, 3 · 5, 6, 7
    y[:int(2*C*SR)]*=1.5
    for h in range(4):
        for q in range(3): pon(M.PALMA,h*1.2+q*.3,.3,(-.25,0,.25)[q])
if v!=2: pon(M.PLATO,2*C,.14)
z=int(.08*SR); y[-z:]*=np.linspace(1,0,z)[:,None]
wavfile.write(out,SR,(y/np.abs(y).max()*.97*32767).astype(np.int16))
