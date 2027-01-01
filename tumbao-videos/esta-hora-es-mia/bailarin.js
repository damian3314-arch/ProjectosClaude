/* Bailarines de papel recortado. bailarin(ctx, x, y, escala, c, estilo): (x,y) = piso entre los pies; c = conteos de salsa (8 por básico, 200 por minuto). */
(function(){
const PI=Math.PI, mix=(a,b,u)=>a+(b-a)*u, cl=(x)=>Math.max(0,Math.min(1,x)), sn=(u)=>{u=cl(u);return u*u*(3-2*u)};
const pista=(A,c)=>{const n=A.length,i=Math.floor(c),u=c-i;return mix(A[((i-1)%n+n)%n],A[(i%n+n)%n],sn(u*1.5))};
const golpe=(A,c)=>{const n=A.length,i=Math.floor(c),u=cl((c-i)*1.5);return A[(i%n+n)%n]*Math.sin(PI*u)};
const PASOS={
  basico:{L:[-50,-50,-17,-17,-17,-17,-17,-17],R:[17,17,17,17,50,50,17,17],aL:[16,0,16,0,0,12,0,0],aR:[0,12,0,0,16,0,16,0],P:[-28,0,-12,10,28,0,12,-10],H:[-1,.9,-1,.8,1,-.9,1,-.8]},
  marcha:{L:[-20,-20,-20,-20],R:[20,20,20,20],aL:[30,0,30,0],aR:[0,30,0,30],P:[13,-13,13,-13],H:[1,-1,1,-1]},
  cruzado:{L:[-20,26,-20,-20,-20,-20,-20,-20],R:[20,20,20,20,20,-26,20,20],aL:[0,18,14,0,0,0,0,8],aR:[0,0,0,8,0,18,14,0],P:[-8,14,-8,10,8,-14,8,-10],H:[-.8,1,-1,.8,.8,-1,1,-.8]},
};
const BRAZOS={
  salsa:(k,c)=>{const s=Math.sin(PI*c/1+ (k>0?0:PI));return[.55+.28*s,-2.25+.25*s]},
  cielo:(k,c)=>{const s=Math.sin(PI*c/2+(k>0?0:.9));return[2.5+.22*s,.45+.4*Math.sin(PI*c/2+1)]},
  uno:(k,c)=>k>0?[2.55+.25*Math.sin(PI*c/2),.35+.45*Math.sin(PI*c/2+.9)]:[1.02,-2.05],
  falda:(k,c)=>{const s=Math.sin(PI*c/2+(k>0?0:PI));return[1.25+.5*s,.35+.35*s]},
  abre:(k,c)=>{const s=Math.sin(PI*c/2+(k>0?0:PI*.5));return[1.45+.3*s,.3+.55*s]},
};
function hull(g,a,b,ra,rb){const d=Math.hypot(b[0]-a[0],b[1]-a[1])||1,t=Math.atan2(b[1]-a[1],b[0]-a[0]),q=Math.acos(Math.max(-1,Math.min(1,(ra-rb)/d)));g.beginPath();g.arc(a[0],a[1],ra,t+q,t-q+2*PI);g.arc(b[0],b[1],rb,t-q,t+q);g.closePath();g.fill()}
const rodilla=(h,f,k,l)=>{const dx=f[0]-h[0],dy=f[1]-h[1],d=Math.min(Math.hypot(dx,dy),2*l-.5),u=Math.atan2(dy,dx),q=Math.acos(d/2/l);return[h[0]+l*Math.cos(u-k*q),h[1]+l*Math.sin(u-k*q)]};
window.bailarin=function(g,x,y,S,c,e){
  const p=PASOS[e.paso||'basico'],cc=c+(e.fase||0)+.5,br=BRAZOS[e.brazos||'salsa'],piel=e.piel,ropa=e.ropa,ropa2=e.ropa2||ropa,pelo=e.pelo;
  let giro=1,vuelo=0; if(e.gira!=null){const m=((cc-e.gira)%16+16)%16;if(m<4){const a=sn(m/4)*2*PI;giro=Math.cos(a);giro=Math.sign(giro||1)*Math.max(.22,Math.abs(giro));vuelo=Math.sin(PI*m/4)}}
  g.save();g.translate(x,y);g.scale(S*(e.espejo?-1:1),S);
  const fL=[pista(p.L,cc),-9-golpe(p.aL,cc)],fR=[pista(p.R,cc),-9-golpe(p.aR,cc)];
  const reb=Math.abs(Math.sin(PI*cc)),px=pista(p.P,cc),H=pista(p.H,cc)*.24,pv=pista(p.P,cc-.45);
  g.translate(px,0);g.scale(giro,1);g.translate(-px,0);
  const pel=[px,-103+reb*4],c1=Math.cos(H),s1=Math.sin(H),hL=[pel[0]-12*c1,pel[1]-12*s1],hR=[pel[0]+12*c1,pel[1]+12*s1];
  const in_=-px*.0062-H*.25,pecho=[pel[0]+52*Math.sin(in_),pel[1]-52*Math.cos(in_)],T=-H*.75,cT=Math.cos(T),sT=Math.sin(T);
  const sL=[pecho[0]-20*cT,pecho[1]-20*sT],sR=[pecho[0]+20*cT,pecho[1]+20*sT];
  const cab=[pecho[0]+Math.sin(in_*.3)*26+H*5,pecho[1]-29],ang=H*.45;
  const mano=(s,k)=>{const[a,b]=br(k,cc);const el=[s[0]+k*31*Math.sin(a),s[1]+31*Math.cos(a)];return[el,[el[0]+k*30*Math.sin(a+b),el[1]+30*Math.cos(a+b)]]};
  const mL=mano(sL,-1),mR=mano(sR,1),brazo=(s,m)=>{g.fillStyle=piel;hull(g,s,m[0],7,5.6);hull(g,m[0],m[1],5.8,4);g.beginPath();g.arc(m[1][0],m[1][1],5.6,0,7);g.fill();if(e.manga){g.fillStyle=ropa;hull(g,s,[mix(s[0],m[0][0],.5),mix(s[1],m[0][1],.5)],8.5,8.5)}};
  // pelo de atrás
  g.fillStyle=pelo; const lag=(px-pv)*1.1+H*26;
  if(e.peinado==='largo'){g.beginPath();g.moveTo(cab[0]-15,cab[1]-5);g.bezierCurveTo(cab[0]-22,cab[1]+22,cab[0]-20-lag,cab[1]+38,cab[0]-15-lag*1.5,cab[1]+56);g.quadraticCurveTo(cab[0]-lag*1.2,cab[1]+46,cab[0]+15-lag*1.5,cab[1]+55);g.bezierCurveTo(cab[0]+20-lag,cab[1]+34,cab[0]+22,cab[1]+18,cab[0]+15,cab[1]-5);g.fill()}
  if(e.peinado==='coleta'){g.beginPath();g.moveTo(cab[0]-3,cab[1]-20);g.bezierCurveTo(cab[0]-26-lag*.6,cab[1]-38,cab[0]-40-lag*.9,cab[1]-12,cab[0]-34-lag*1.2,cab[1]+24);g.bezierCurveTo(cab[0]-28-lag*.7,cab[1]-2,cab[0]-20-lag*.4,cab[1]-10,cab[0]-6,cab[1]-10);g.fill()}
  // piernas
  const pierna=(h,f,k)=>{const r=rodilla(h,[f[0],f[1]-3],k,46.5);g.fillStyle=e.pantalon?ropa2:piel;hull(g,h,r,e.pantalon?13:11.5,8.4);hull(g,r,[f[0],f[1]-3],e.pantalon==='ancho'?10:8.2,e.pantalon==='ancho'?11:4.8);
    g.fillStyle=e.zapato||pelo;g.save();g.translate(f[0],f[1]);g.beginPath();g.moveTo(-5*k,-6);g.quadraticCurveTo(8*k,-6,17*k,4);g.quadraticCurveTo(18*k,9,13*k,9);g.lineTo(-7*k,9);g.quadraticCurveTo(-9*k,0,-5*k,-6);g.fill();g.restore()};
  pierna(hL,fL,-1);pierna(hR,fR,1);
  // torso
  g.fillStyle=e.top||ropa;g.beginPath();g.moveTo(sL[0]-5,sL[1]-5);g.quadraticCurveTo(pecho[0],pecho[1]-10,sR[0]+5,sR[1]-5);
  const ci=[mix(pel[0],pecho[0],.36),mix(pel[1],pecho[1],.36)];
  g.bezierCurveTo(sR[0]+1,sR[1]+20,ci[0]+12,ci[1]-6,ci[0]+13,ci[1]);g.quadraticCurveTo(hR[0]+10,hR[1]-12,hR[0]+10,hR[1]+6);g.lineTo(hL[0]-10,hL[1]+6);g.quadraticCurveTo(hL[0]-10,hL[1]-12,ci[0]-13,ci[1]);g.bezierCurveTo(ci[0]-12,ci[1]-6,sL[0]-1,sL[1]+20,sL[0]-5,sL[1]-5);g.fill();
  // falda
  if(e.falda){const larga=e.falda==='pollera',La=larga?78:40,W=(larga?46:30)+vuelo*26+reb*3,s=lag*.9;g.fillStyle=ropa2;g.beginPath();g.moveTo(hL[0]-6,hL[1]-15);
    if(larga){const a=mL[1],b=mR[1];g.bezierCurveTo(hL[0]-20,hL[1],a[0]+6,a[1]-4,a[0],a[1]);g.bezierCurveTo(a[0]-10,a[1]+34,pel[0]-W-s,pel[1]+La-14,pel[0]-W*.9-s,pel[1]+La);for(let i=0;i<5;i++){const x0=mix(-W*.9,W*.9,(i+.5)/5),x1=mix(-W*.9,W*.9,(i+1)/5);g.quadraticCurveTo(pel[0]+x0-s,pel[1]+La+11,pel[0]+x1-s,pel[1]+La)}g.bezierCurveTo(pel[0]+W-s,pel[1]+La-14,b[0]+10,b[1]+34,b[0],b[1]);g.bezierCurveTo(b[0]-6,b[1]-4,hR[0]+20,hR[1],hR[0]+6,hR[1]-15)}
    else{g.quadraticCurveTo(pel[0]-W*.8,pel[1]+6,pel[0]-W-s,pel[1]+La-H*26-vuelo*14);for(let i=0;i<4;i++){const u0=(i+.5)/4,u1=(i+1)/4,yy=(u)=>pel[1]+La+mix(-H*26,H*26,u)-vuelo*14;g.quadraticCurveTo(pel[0]+mix(-W,W,u0)-s,yy(u0)+9,pel[0]+mix(-W,W,u1)-s,yy(u1))}g.quadraticCurveTo(pel[0]+W*.8,pel[1]+6,hR[0]+6,hR[1]-15)}
    g.closePath();g.fill();
    if(larga&&e.ribete){g.strokeStyle=e.ribete;g.lineWidth=5;g.lineCap='round';g.beginPath();for(let i=0;i<5;i++){const x0=mix(-W*.84,W*.84,i/5),xm=mix(-W*.84,W*.84,(i+.5)/5),x1=mix(-W*.84,W*.84,(i+1)/5);if(!i)g.moveTo(pel[0]+x0-s,pel[1]+La-13);g.quadraticCurveTo(pel[0]+xm-s,pel[1]+La-3,pel[0]+x1-s,pel[1]+La-13)}g.stroke()}}
  // cuello, cabeza, brazos
  g.fillStyle=piel;hull(g,[pecho[0],pecho[1]-2],[cab[0],cab[1]+6],6.5,6);
  brazo(sL,mL);brazo(sR,mR);
  g.save();g.translate(cab[0],cab[1]);g.rotate(ang);g.fillStyle=pelo;
  if(e.peinado==='afro'){g.beginPath();for(let i=0;i<11;i++){const a=i/11*2*PI;g.moveTo(0,0);g.arc(Math.cos(a)*16,-6+Math.sin(a)*15,10.5,0,7)}g.fill()}
  if(e.peinado==='mono'){g.beginPath();g.arc(2,-24,9,0,7);g.fill()}
  g.fillStyle=piel;g.beginPath();g.ellipse(0,0,13,16,0,0,7);g.fill();
  g.fillStyle=pelo;
  if(e.peinado==='sombrero'){g.beginPath();g.ellipse(0,-9,29,5.5,-.06,0,7);g.fill();g.beginPath();g.moveTo(-14,-10);g.quadraticCurveTo(-13,-29,-3,-26);g.quadraticCurveTo(12,-31,14,-10);g.fill();g.fillStyle=ropa;g.fillRect(-14,-14.5,28,4)}
  else{g.beginPath();g.moveTo(-14,1);g.quadraticCurveTo(-16,-18,1,-18);g.quadraticCurveTo(16,-17,14,1);g.quadraticCurveTo(10,-9,-3,-9);g.quadraticCurveTo(-11,-8,-14,1);g.fill()}
  g.restore();
  if(e.flor){g.fillStyle=e.flor;for(let i=0;i<5;i++){g.beginPath();g.arc(cab[0]+13+4.2*Math.cos(i*1.257),cab[1]-11+4.2*Math.sin(i*1.257),3.8,0,7);g.fill()}}
  g.restore();
};
const N='#2A1145',F='#C4177A',R='#FF2E8F',A='#FF8A3D',L='#CFC6F7',W='#FBFAF8',RO='#FF7DBB';
window.GENTE={
  ana:{paso:'basico',brazos:'uno',piel:'#FF8A3D',ropa:R,ropa2:R,pelo:W,falda:'corta',peinado:'coleta',gira:12,zapato:W},
  luz:{paso:'marcha',brazos:'cielo',piel:L,ropa:A,ropa2:F,pantalon:'si',pelo:F,peinado:'afro',zapato:A},
  sol:{paso:'cruzado',brazos:'falda',piel:RO,ropa:W,ropa2:W,ribete:A,pelo:F,falda:'pollera',peinado:'mono',flor:A,zapato:F},
  leo:{paso:'basico',brazos:'salsa',piel:RO,ropa:W,ropa2:L,pantalon:'ancho',manga:1,pelo:W,peinado:'sombrero',espejo:1,zapato:W},
  mar:{paso:'cruzado',brazos:'abre',piel:W,ropa:F,ropa2:A,pantalon:'si',pelo:A,peinado:'largo',zapato:F,gira:4},
};
})();
