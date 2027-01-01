/* «Esta hora es mía»: tres historias. cuadro(v, t) pinta el video v en el segundo t. 1 pulso = 0,6 s · 1 compás = 2,4 s. Textos entre y=250 y y=1560. */
const N='#2A1145',F='#C4177A',R='#FF2E8F',A='#FF8A3D',L='#CFC6F7',W='#FBFAF8',RO='#FF7DBB',M='#5B2C93';
const luzF={...G0().luz,pelo:N,ropa2:N},marF={...G0().mar,ropa:N},anaF={...G0().ana,ropa:W,ropa2:W,pelo:N},solF={...G0().sol,ropa:L,ropa2:L,pelo:N},leoL={...G0().leo,ropa:F,ropa2:N,pelo:N,zapato:N};function G0(){return GENTE}
const B=.6,C=2.4,PI=Math.PI,g=cv.getContext('2d'),G=GENTE;
const cl=x=>Math.max(0,Math.min(1,x)),sal=u=>1-Math.pow(1-cl(u),4),rebote=u=>{u=cl(u);return 1+2.4*Math.pow(u-1,3)+1.4*Math.pow(u-1,2)},azar=i=>{const x=Math.sin(i*127.1+311.7)*43758.5453;return x-Math.floor(x)};
const late=(t,f=.16)=>Math.exp(-((t%B+B)%B)/f);               // latido: 1 en el golpe y cae
function fondo(c){g.fillStyle=c;g.fillRect(-600,-600,2280,3120)}
function rayos(c,t,x=540,y=1100,n=14,al=1){g.save();g.globalAlpha=al;g.translate(x,y);g.rotate(t*.12+Math.floor(t/B)*.06+.06*sal((t%B)/.25));g.fillStyle=c;for(let i=0;i<n;i++){g.beginPath();g.moveTo(0,0);g.arc(0,0,1700,i*2*PI/n,(i+.5)*2*PI/n);g.fill()}g.restore()}
function disco(c,x,y,r){g.fillStyle=c;g.beginPath();g.arc(x,y,Math.max(0,r),0,7);g.fill()}
function txt(s,x,y,z,o={}){g.save();g.translate(x,y);if(o.rot)g.rotate(o.rot);const e=o.esc??1;g.scale(e,e);g.globalAlpha=o.al??1;g.font=`${o.it?'italic ':''}${o.w||(o.it?300:600)} ${z}px IT`;g.letterSpacing=(-z*(o.ls??.045))+'px';g.textAlign=o.al2||'center';g.textBaseline='alphabetic';g.fillStyle=o.c||W;g.fillText(s,(o.al2?0:-z*.02),0);g.restore()}
// palabra que entra con golpe en el segundo t0
function pum(s,x,y,z,t,t0,o={}){const u=(t-t0)/.28;if(u<0)return;txt(s,x,y+(1-sal(u))*70,z,{...o,esc:(.6+.4*rebote(u))*(1+.035*late(t)*(o.late??1)),al:cl(u*4),rot:(o.rot||0)+(1-sal(u))*.08})}
function b(e,x,y,s,t,t0=-9){const u=(t-t0)/.36;if(u<0)return;const k=sal(u);g.save();g.fillStyle='rgba(20,6,38,.22)';g.beginPath();g.ellipse(x,y+4*s,62*s*k,9*s,0,0,7);g.fill();g.restore();bailarin(g,x,y+(1-rebote(u))*420,s,t/.3,e)}
function confeti(t,t0,col,n=70){const u=t-t0;if(u<0||u>4.5)return;for(let i=0;i<n;i++){const a=azar(i)*2*PI,v=700+azar(i+50)*1500,d=v*(1-Math.exp(-u*2.2))/2.2,x=540+Math.cos(a)*d*1.15,y=1000+Math.sin(a)*d*1.3+190*u*u*(.6+azar(i+9)),w=18+azar(i+20)*30;g.save();g.translate(x,y);g.rotate(a+u*(azar(i+3)-.5)*12);g.scale(1,Math.cos(u*(5+azar(i)*8)));g.fillStyle=col[i%col.length];i%3?g.fillRect(-w/2,-w/4,w,w/2):(g.beginPath(),g.arc(0,0,w*.42,0,7),g.fill());g.restore()}}
function onda(t,t0,c,c2,x=540,y=1100){const u=(t-t0)/.42;if(u<0)return;disco(c2,x,y,1750*sal(u*1.25));disco(c,x,y,1750*sal(u-.12))}   // cambio de color que nace en la pista
const LG={};function logo(x,y,w,c){if(!LG[c]){const k=document.createElement('canvas');k.width=LOGO.width;k.height=LOGO.height;const q=k.getContext('2d');q.drawImage(LOGO,0,0);q.globalCompositeOperation='source-in';q.fillStyle=c;q.fillRect(0,0,k.width,k.height);LG[c]=k}const h=w*LOGO.height/LOGO.width;g.drawImage(LG[c],x-w/2,y-h/2,w,h)}
function cierre(t,t0,l1,l2){ // logo arriba, mensaje, hueco para el sticker y todos bailando abajo
  onda(t,t0,F,A);if(t<t0+.1)return;rayos('rgba(255,46,143,.35)',t,540,1560);logo(540,330,330,W);
  pum(l1,540,600,178,t,t0+.05,{late:0});pum(l2,540,775,186,t,t0+.2,{it:1,late:0});
  [[luzF,150,1560,1.9],[G.leo,930,1560,1.9],[solF,345,1620,2.15],[marF,745,1620,2.15],[anaF,540,1680,2.5]].forEach(([e,x,y,s],i)=>b(e,x,y+40,s,t,t0+.1+i*.06))}

function v1(t){
  if(t<2*C){ // el día de los demás: reloj y lista, todo apagado
    fondo(N);const ap=cl((t-3.5)/.3),k=Math.floor(t/.3),h=(k+sal((t%.3)/.12))*PI/12-PI/2;
    g.save();g.translate(540,1010);g.globalAlpha=.9;g.strokeStyle='#3D2060';g.lineWidth=10;g.beginPath();g.arc(0,0,470,0,7);g.stroke();for(let i=0;i<24;i++){g.save();g.rotate(i*PI/12);g.fillStyle='#4A2A72';g.fillRect(-5,-455,10,i%6?26:54);g.restore()}g.strokeStyle='#4A2A72';g.lineWidth=16;g.lineCap='round';g.beginPath();g.moveTo(0,0);g.lineTo(Math.cos(h)*380,Math.sin(h)*380);g.stroke();g.restore();
    const al=1-ap;txt('Todo el día es',540,400,128,{c:W,al,w:500});txt('para los demás.',540,530,128,{c:W,al,w:500});
    [['6 am','El desayuno'],['8 am','El trabajo'],['1 pm','La casa'],['4 pm','Los mandados'],['5 pm','Las tareas']].forEach(([a,q],i)=>{const u=(t-.6-i*.6)/.14;if(u<0)return;const y=800+i*140,d=(1-sal(u))*40;txt(a,170,y+d,56,{al2:'left',c:'#B9A8DC',w:500,al:al*cl(u*2),ls:.02});txt(q,370,y+d,96,{al2:'left',c:L,w:500,al:al*cl(u*2)})});
    if(t>3.6)txt('¿Y tú?',540,1090,330,{it:1,c:RO,esc:.9+.14*cl((t-3.6)/1.2)+.012*Math.sin(t*70)*cl((t-4.1)/.7),al:cl((t-3.6)/.12)});return}
  if(t<3*C){fondo(N);onda(t,2*C,F,A,540,1200);rayos(R,t,540,1250,14,.55*cl((t-4.9)*5));disco(N,540,1250,(430+30*late(t))*sal((t-4.85)/.4));
    pum('7 pm',540,560,330,t,2*C+.02,{w:700});confeti(t,2*C,[A,W,L,RO]);b(G.ana,540,1600,4.4,t,2*C+.05);return}
  if(t<4*C){fondo(F);onda(t,3*C,L,W);rayos('#DDD6FB',t,540,1250);pum('Esta hora',540,520,210,t,3*C+.02,{c:N});pum('es mía.',540,800,330,t,3*C+1.2,{it:1,c:F,w:400});
    b(G.luz,235,1480,2.9,t,3*C+.1);b(G.mar,845,1480,2.9,t,3*C+.22);b(leoL,540,1640,3.3,t,3*C+.34);if(t>3*C+1.2)confeti(t,3*C+1.2,[F,A,W,N],50);return}
  if(t<5*C){fondo(L);onda(t,4*C,A,RO);rayos('#FF9D5C',t,540,1250);const n=Math.min(10,Math.floor((t-4*C)/.12)+1);
    txt(String(n),540,690,520,{it:1,w:600,c:N,ls:.07,esc:1+.05*late(t)});pum('clases en 30 días',540,850,118,t,4*C+.3,{c:N,late:.3});
    for(let i=0;i<n;i++){const f=i<5?0:1,x=160+(i%5)*190,o=Object.values(G)[(i*2+f)%5];b({...o,fase:0,gira:null,piel:[W,L,RO][i%3],ropa:[F,N,W][i%3],ropa2:[N,F,F][i%3],pelo:[N,N,N][0],zapato:N,ribete:A,flor:F},x,f?1620:1260,1.72,t,4*C+i*.12)}return}
  if(t<6*C){fondo(A);onda(t,5*C,N,F);rayos('#3A1A5E',t,540,1200);pum('Sin saber bailar.',540,470,138,t,5*C+.02,{w:500});pum('Sin compañía.',540,635,138,t,5*C+.6,{w:500});pum('Como vengas.',540,810,150,t,5*C+1.2,{it:1,c:RO,w:400});
    b(G.sol,290,1600,3.3,t,5*C+.1);b(G.leo,800,1600,3.3,t,5*C+.2);return}
  fondo(N);cierre(t,6*C,'Esta hora','es mía.')}

function v2(t){
  if(t<C){fondo(F);rayos(R,t,540,1250,14,.5);txt('¿Qué te frena',540,480,160,{w:600,esc:1+.03*late(t)});txt('para venir',540,650,190,{w:600,esc:1+.03*late(t)});txt('a bailar?',540,860,250,{it:1,w:400,esc:1+.05*late(t)});
    b(luzF,230,1540,2.7,t);b(G.leo,850,1540,2.7,t);b(anaF,540,1650,3.3,t);return}
  const ex=(t0,c0,f1,ray,tc,ec,q,r1,r2,e,z2=230)=>{fondo(c0);onda(t,t0,f1,ec);rayos(ray,t,540,1250,14,.6*cl((t-t0)*4));const u=t-t0-1.2,emp=cl(u/.26);
    // la excusa es un letrero; el bailarín la saca de un caderazo
    const x=540+1300*emp*emp,ro=-.05+.9*emp+.02*Math.sin(t*9);if(emp<1){g.save();g.translate(x,540-260*emp);g.rotate(ro);const s=.7+.3*rebote((t-t0-.03)/.28);g.scale(s,s);g.fillStyle=W;g.beginPath();g.roundRect(-450,-170*q.length/1.6,900,340*q.length/1.6,54);g.fill();q.forEach((l,i)=>txt(l,0,(i-(q.length-1)/2)*145+46,136,{c:N,w:600}));g.restore()}
    if(u>0)confeti(t,t0+1.2,[W,ec,f1===N?A:N],26);b(e,540+(u>0?60*Math.exp(-u*7):-60*cl((u+.35)/.35)),1600,3.75,t,t0+.05);if(u>0){pum(r1,540,500,128,t,t0+1.42,{c:tc,w:500});pum(r2,540,725,z2,t,t0+1.62,{it:1,c:tc,w:400})}};
  if(t<2*C)return ex(C,F,L,'#DDD6FB',N,A,['No sé bailar'],'Se aprende','bailando.',G.mar,230);
  if(t<3*C)return ex(2*C,L,A,'#FF9D5C',N,RO,['No me queda','tiempo'],'Son dos o tres','por semana.',{...G.leo,piel:N,ropa2:F,pelo:F,zapato:N},178);
  if(t<4*C)return ex(3*C,A,N,'#3A1A5E',W,F,['Me da pena'],'La pena dura','una canción.',G.sol,178);
  if(t<5*C){fondo(N);onda(t,4*C,RO,W);rayos('#FF93C6',t,540,1250);pum('Ven',540,540,300,t,4*C+.02,{c:N,w:700});pum('como estás.',540,765,182,t,4*C+.6,{it:1,c:N,w:400});
    confeti(t,4*C,[F,W,A,N],60);const q=(e)=>({...e,piel:e.piel===RO?N:e.piel,ropa:e.ropa===R?F:e.ropa,ropa2:e.ropa2===R?F:e.ropa2});b(q(G.luz),180,1470,2.5,t,4*C+.05);b(q(G.sol),880,1480,2.5,t,4*C+.15);b(q(G.ana),365,1630,3,t,4*C+.25);b(q(G.mar),690,1640,3,t,4*C+.35);return}
  fondo(RO);cierre(t,5*C,'¿Y a ti,','qué te frena?')}

function v3(t){
  if(t<2*C){const c=Math.floor(t/.3),k=c%8,d=[1,2,3,0,5,6,7,0][k],u=(t%.3)/.3,cols=[[F,W],[F,W],[A,W],[A,W],[L,F],[L,F],[N,A],[N,A]],[bg,fg]=cols[k];fondo(bg);
    const nn=d||[1,2,3,3,5,6,7,7][k],uu=d?u:1;txt(String(nn),540,1310,980,{w:700,c:fg,ls:.02,esc:.94+.1*Math.exp(-uu*5),al:d?1:.45});
    const tc=bg===A||bg===L?N:W;if(t<C){txt('¿Sabes contar',540,385,138,{c:tc,w:600});txt('hasta siete?',540,535,158,{c:tc,it:1,w:400})}else{txt('Ese es',540,385,138,{c:tc,w:600});txt('el paso básico.',540,535,158,{c:tc,it:1,w:400})}
    const e={...G.leo,espejo:0,...(bg===F?{piel:RO,ropa:N,ropa2:N,pelo:N,zapato:N}:bg===A?{piel:N,ropa:F,ropa2:N,pelo:N,zapato:N}:bg===L?{piel:N,ropa:W,ropa2:N,pelo:N,zapato:N}:{})};b(e,540,1610,4,t);return}
  if(t<3*C){fondo(N);onda(t,2*C,L,W);rayos('#DDD6FB',t,540,1250);const n=Math.min(10,Math.floor((t-2*C)/.15)+1);txt(String(n),540,690,520,{it:1,w:600,c:F,ls:.07,esc:1+.05*late(t)});pum('clases para soltarte',540,850,108,t,2*C+.3,{c:N,late:.3});
    for(let i=0;i<n;i++){const f=i<5?0:1,x=160+(i%5)*190,o=Object.values(G)[(i*2+f)%5];b({...o,gira:null,piel:[N,F,A][i%3],ropa:[F,A,N][i%3],ropa2:[A,N,F][i%3],pelo:[F,N,N][i%3],zapato:N,ribete:W,flor:W},x,f?1620:1260,1.72,t,2*C+i*.15)}return}
  if(t<4*C){fondo(L);onda(t,3*C,A,RO);rayos('#FF9D5C',t,540,1250);pum('Dos o tres',540,480,170,t,3*C+.02,{c:N});pum('por semana',540,650,170,t,3*C+.15,{c:N,it:1,w:400});
    [['7 am',230],['6 pm',540],['7 pm',850]].forEach(([s,x],i)=>{const u=(t-3*C-.6-i*.3)/.28;if(u<0)return;const e=.6+.4*rebote(u);g.save();g.translate(x,830);g.scale(e,e);g.fillStyle=i===Math.floor(t/B)%3?F:N;g.beginPath();g.roundRect(-140,-75,280,150,75);g.fill();txt(s,0,26,84,{w:600});g.restore()});
    const o=(e)=>({...e,piel:e.piel===A?N:e.piel,ropa:e.ropa===A?W:e.ropa});b(o(G.luz),230,1560,3,t,3*C+.1);b(o(G.ana),540,1630,3.4,t,3*C+.2);b(o(G.sol),850,1560,3,t,3*C+.3);return}
  if(t<5*C){fondo(A);onda(t,4*C,N,F);rayos('#3A1A5E',t,540,1250);disco(F,540,1230,(450+35*late(t))*sal((t-4*C-.1)/.4));pum('Una hora',540,470,200,t,4*C+.02);pum('solo para ti.',540,675,190,t,4*C+.6,{it:1,c:RO,w:400});confeti(t,4*C,[A,W,L,RO]);b(marF,540,1620,4.1,t,4*C+.1);return}
  fondo(N);cierre(t,5*C,'Esta hora','es mía.')}
// lámina 4:5 del carrusel: el mismo cuadro, encuadrado entre y0 e y1
window.lamina=(v,t,y0,y1,url)=>{cv.height=1350;const e=1350/(y1-y0);window.MARCO=[e,0,0,e,540-540*e,-y0*e];cuadro(v,t);if(url)txt(url,540,985,84,{w:600});window.MARCO=null};
window.cuadro=(v,t)=>{g.setTransform(...(window.MARCO||[1,0,0,1,0,0]));g.globalAlpha=1;[v1,v2,v3][v-1](t)};
window.DURA={1:16.8,2:14.4,3:14.4};
