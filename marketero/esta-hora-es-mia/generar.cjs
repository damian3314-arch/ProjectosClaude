// Versión anterior (barras). El carrusel y las historias vigentes salen de tumbao-videos/esta-hora-es-mia: correr esto pisa el carrusel.
// «Esta hora es mía» (ene 2027): carrusel 1080x1350 e historias 1080x1920. Uso: node marketero/esta-hora-es-mia/generar.cjs
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
const DOCS = path.resolve(__dirname, '../../docs');
const b64 = (f) => fs.readFileSync(path.join(DOCS, f)).toString('base64');
const LOGO = 'data:image/png;base64,' + b64('img/logo-tumbao.png');
// Las 24 horas del día: una sola es tuya (la 19, las 7 pm).
const ALT = [26,22,20,20,24,38,62,80,92,86,95,88,70,90,96,84,93,78,66,100,58,48,40,30];
const dia = (cls = '') => `<div class="dia ${cls}">${ALT.map((h, i) => `<i style="height:${h}%"${i === 19 ? ' class="mia"' : ''}></i>`).join('')}</div>`;
const agenda = `<ul class="agenda"><li><span>6 am</span>El desayuno de todos</li><li><span>8 am</span>El trabajo</li><li><span>1 pm</span>La casa</li><li><span>4 pm</span>Los mandados</li><li class="yo"><span>7 pm</span><em>Yo</em></li></ul>`;
const pie = (t) => `<footer><u></u><b>${t}</b></footer>`;
const P = {
  'carrusel-1': ['noche', `<h1>Todo el día es para los demás.</h1>${dia('alto')}<h1 class="der"><em>Una hora, para ti.</em></h1>`, 'Desliza'],
  'carrusel-2': ['papel', `<h2>¿En qué parte de tu día <em>estás tú?</em></h2>${agenda}`, ''],
  'carrusel-3': ['fucsia', `<h1 class="g">No tienes que saber <em>bailar.</em></h1><p>Dile al profe que es tu primera vez y ve a tu ritmo.</p>`, ''],
  'carrusel-4': ['lav', `<div class="num">10</div><h2>clases en 30 días</h2><div class="pts">${'<i></i>'.repeat(10)}</div><p>Dos o tres por semana, a las 7&nbsp;am, 6&nbsp;pm o 7&nbsp;pm. Si una semana se complica, sigues donde ibas.</p>`, ''],
  'carrusel-5': ['noche', `<h1>Esta hora <em>es mía.</em></h1><div class="planes"><div><b>Mensualidad</b><strong>$138.000</strong><span>Tu horario fijo de lunes a viernes, y también los sábados.</span></div><div><b>Tiquetera de 9</b><strong>$117.000</strong><span>Completa las 9 en 30 días y nosotros ponemos la clase 10.</span></div></div>`, 'tumbaobaila.com'],
  'historia-1': ['papel st', `<h2>¿En qué parte de tu día <em>estás tú?</em></h2>${agenda}`, ''],
  'historia-2': ['fucsia st', `<h1 class="g">¿Qué te frena para <em>venir a bailar?</em></h1><div class="hueco"></div>`, ''],
  'historia-3': ['noche st', `<h1>Esta hora <em>es mía.</em></h1>${dia()}<p>10 clases en 30 días, para volver a tener un rato tuyo. Escoge: 7&nbsp;am, 6&nbsp;pm o 7&nbsp;pm.</p><div class="hueco chico"></div>`, ''],
};
const css = `@font-face{font-family:IT;font-weight:100 900;src:url(data:font/woff2;base64,${b64('fonts/intertight.woff2')})}
@font-face{font-family:IT;font-style:italic;font-weight:100 900;src:url(data:font/woff2;base64,${b64('fonts/intertight-italic.woff2')})}
*{box-sizing:border-box;margin:0;padding:0}body{font-family:IT;width:1080px}
main{width:1080px;height:1350px;padding:96px 84px 84px;display:flex;flex-direction:column;justify-content:space-between;--ac:#CFC6F7;--tenue:rgba(207,198,247,.26);--mia:#FF7DBB}
main.st{height:1920px;padding:270px 84px 350px}
.cuerpo{flex:1;display:flex;flex-direction:column;justify-content:center;gap:56px;min-height:0}
.noche{background:#2A1145;color:#fff}.papel{background:#FBFAF8;color:#2A1145;--ac:#C4177A}.fucsia{background:#C4177A;color:#fff;--ac:#fff}.lav{background:#CFC6F7;color:#2A1145;--ac:#C4177A}
h1{font-weight:500;font-size:128px;line-height:.98;letter-spacing:-.05em;text-wrap:balance}h1.g{font-size:160px;line-height:1.04}h2{font-weight:500;font-size:104px;line-height:1;letter-spacing:-.045em;text-wrap:balance}
em{font-style:italic;font-weight:300;color:var(--ac)}.der{text-align:right}
p{font-size:48px;line-height:1.32;letter-spacing:-.015em;max-width:880px;text-wrap:pretty}
.dia{display:flex;align-items:flex-end;gap:14px;height:300px}.dia.alto{height:380px}.dia i{flex:1;border-radius:99px;background:var(--tenue)}.dia i.mia{background:var(--mia)}
.agenda{list-style:none}.agenda li{display:flex;align-items:baseline;gap:40px;padding:26px 0;border-top:3px solid #DDD5EA;font-size:54px;letter-spacing:-.02em;color:#4C4655}.agenda span{width:150px;font-size:40px;font-weight:600;color:#665E72;font-variant-numeric:tabular-nums}
.agenda .yo{align-items:center;border-top-color:#C4177A;border-top-width:6px}.agenda .yo em{font-size:190px;line-height:.95;letter-spacing:-.05em}.agenda .yo span{color:#C4177A}
.num{font-size:520px;line-height:.74;font-weight:600;font-style:italic;letter-spacing:-.07em;color:#C4177A;margin-left:-14px}
.pts{display:flex;gap:22px}.pts i{width:66px;height:66px;border-radius:50%;background:#2A1145}.pts i:last-child{background:#C4177A}
.planes{display:grid;gap:0}.planes div{display:grid;grid-template-columns:1fr auto;gap:10px 30px;align-items:baseline;padding:40px 0;border-top:3px solid rgba(207,198,247,.4)}.planes b{font-size:58px;font-weight:600;letter-spacing:-.03em}.planes strong{font-size:84px;font-weight:600;letter-spacing:-.05em;color:#CFC6F7}.planes span{grid-column:1/-1;font-size:42px;line-height:1.3;color:#EDE6FB}
.hueco{height:420px}.hueco.chico{height:190px}
footer{display:flex;align-items:center;justify-content:space-between;height:92px}footer u{width:229px;height:86px;background:#2A1145;-webkit-mask:url(${LOGO}) center/contain no-repeat}footer b{font-size:44px;font-weight:600;letter-spacing:-.02em}
.noche footer u,.fucsia footer u{background:#fff}.planes span{text-wrap:balance}`;
(async () => {
  const b = await chromium.launch(), pg = await b.newPage({ viewport: { width: 1080, height: 1920 } });
  for (const [n, [c, h, t]] of Object.entries(P)) {
    await pg.setContent(`<style>${css}</style><main class="${c}"><div class="cuerpo">${h}</div>${pie(t)}</main>`);
    await pg.evaluate(() => document.fonts.ready);
    const mal = await pg.evaluate(() => { const c = document.querySelector('.cuerpo'); return c.scrollHeight > c.clientHeight + 2 || c.scrollWidth > c.clientWidth + 2; });
    if (mal) console.log('DESBORDE', n);
    await pg.locator('main').screenshot({ path: path.join(__dirname, n + '.png') });
  }
  await b.close();
})();
