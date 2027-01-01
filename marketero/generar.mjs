#!/usr/bin/env node
// Uso: node marketero/generar.mjs briefs/x.json [mas.json ...] [--out docs/img/campana]
// o:   node marketero/generar.mjs --todos     (todos los briefs/*.json)
import { createRequire } from 'module';
import fs from 'fs'; import path from 'path'; import { fileURLToPath } from 'url';
import { revisarTexto } from './reglas.mjs';
const AQUI = path.dirname(fileURLToPath(import.meta.url));
const REPO = path.resolve(AQUI, '..');
const require = createRequire(REPO + '/tumbao-reservas/');
const { chromium } = require('playwright-core');
const CHROME = process.env.CHROME_PATH || '/opt/pw-browsers/chromium-1194/chrome-linux/chrome';
const FORMATOS = { estado: [1080, 1920], post: [1080, 1350], 'reel-portada': [1080, 1920] };
const FOTO = 'file://' + REPO + '/docs/img/pase-mensualidad.jpg';
const LOGO = 'file://' + REPO + '/docs/img/logo-tumbao.png';
const FONT = 'file://' + REPO + '/docs/fonts/outfit-latin-wght.woff2';

const esc = s => String(s ?? '').replace(/&/g, '&amp;').replace(/</g, '&lt;');
// *palabra* => énfasis naranja ; \n => salto
const rich = s => esc(s).replace(/\*([^*]+)\*/g, '<em>$1</em>').replace(/\n/g, '<br>');

export function html(b) {
  const [W, H] = FORMATOS[b.formato];
  const tall = H > 1500;
  const k = tall ? 1 : 0.8; // escala vertical post
  const tpl = b.plantilla;
  const hs = b.tamTitular || (tpl === 'recordatorio' ? 130 : 148);
  const fx = b.fotoPos || '50% 50%';
  const fecha = b.fecha ? `<div class="fecha">${rich(b.fecha)}</div>` : '';
  const precio = b.precio ? `<div class="precio"><span>${esc(b.precio)}</span><small>${esc(b.precioNota || '')}</small></div>` : '';
  const items = (b.items || []).map(i => `<li><b>${esc(i[0])}</b><span>${esc(i[1])}</span></li>`).join('');
  const lista = items ? `<ul class="lista">${items}</ul>` : '';
  const sub = b.subtitulo ? `<p class="sub">${rich(b.subtitulo)}</p>` : '';
  const cta = b.cta ? `<div class="btn">${rich(b.cta)}${b.ctaSmall ? `<small>${esc(b.ctaSmall)}</small>` : ''}</div>` : '';
  const url = `<div class="url">${esc(b.url || 'tumbaobaila.com')}</div>`;
  const pie = b.pie ? `<div class="pie">${esc(b.pie)}</div>` : '';
  const velo = tpl === 'comunidad'
    ? 'linear-gradient(180deg,rgba(20,8,31,.55) 0%,rgba(42,17,69,.25) 40%,rgba(42,17,69,.82) 100%)'
    : 'linear-gradient(180deg,rgba(20,8,31,.88) 0%,rgba(80,25,120,.32) 40%,rgba(42,17,69,.55) 65%,rgba(20,8,31,.96) 100%)';
  return `<!doctype html><html><head><meta charset="utf-8"><style>
@font-face{font-family:Outfit;font-weight:100 900;src:url(${FONT})}
*{box-sizing:border-box;margin:0;padding:0}
body{width:${W}px;height:${H}px;overflow:hidden;position:relative;font-family:Outfit,sans-serif;color:#fff;background:#14081F}
.foto{position:absolute;inset:0;background:radial-gradient(1000px 800px at 90% 4%,rgba(255,46,143,.42),transparent 68%),radial-gradient(900px 800px at 0% 62%,rgba(110,40,190,.55),transparent 70%),linear-gradient(180deg,#2A1145 0%,#14081F 100%)}
.planeta{position:absolute;left:-180px;bottom:-520px;width:1300px;height:1300px;border-radius:50%;background:radial-gradient(circle at 30% 26%,rgba(255,255,255,.30),rgba(255,255,255,0) 42%),linear-gradient(135deg,#ff2e8f,#7a2bd0);opacity:.55}
.anillo{position:absolute;left:-260px;bottom:-40px;width:1560px;height:400px;border-radius:50%;border:8px solid rgba(255,190,120,.7);border-bottom-color:rgba(255,190,120,.25);transform:rotate(-14deg)}
.vel{position:absolute;inset:0;background:${velo}}
.glow{position:absolute;width:900px;height:900px;border-radius:50%;right:-300px;bottom:-250px;background:radial-gradient(circle,rgba(255,46,143,.45),transparent 65%)}
.col{position:absolute;left:72px;right:72px;top:${tall ? 110 : 80}px;bottom:${tall ? 90 : 70}px;display:flex;flex-direction:column}
.logo{width:${tall ? 250 : 210}px}
.fecha{align-self:flex-start;margin-top:${tall ? 60 : 36}px;padding:14px 30px;border-radius:999px;background:rgba(207,198,247,.18);border:3px solid #CFC6F7;color:#CFC6F7;font-weight:700;font-size:${tall ? 38 : 32}px;letter-spacing:.04em;text-transform:uppercase}
h1{margin-top:${tall ? 40 : 28}px;font-weight:900;font-size:${hs * (tall ? 1 : .86)}px;line-height:.94;letter-spacing:-.035em;text-transform:uppercase;text-shadow:0 8px 40px rgba(0,0,0,.55);overflow-wrap:break-word}
h1 em{font-style:normal;background:linear-gradient(90deg,#ff8a3d,#ff2e8f);-webkit-background-clip:text;background-clip:text;color:transparent;text-shadow:none}
.sub{text-shadow:0 3px 18px rgba(20,8,31,.9);margin-top:${tall ? 34 : 24}px;font-size:${tall ? 52 : 42}px;font-weight:600;line-height:1.12;letter-spacing:-.01em;color:#fff}
.sub em{font-style:normal;font-weight:900;color:#ff9a52}
.lista{list-style:none;margin-top:${tall ? 40 : 26}px;display:flex;flex-direction:column;gap:16px}
.lista li{display:flex;align-items:center;gap:24px;padding:20px 30px;border-radius:26px;background:rgba(42,17,69,.78);border:2px solid rgba(207,198,247,.4)}
.lista b{font-weight:900;font-size:${tall ? 54 : 44}px;color:#ff9a52;min-width:${tall ? 250 : 210}px}
.lista span{font-size:${tall ? 40 : 34}px;font-weight:600;color:#fff}
.precio{margin-top:${tall ? 40 : 26}px;display:inline-flex;align-items:baseline;gap:20px;padding:22px 44px;border-radius:36px;background:linear-gradient(100deg,#ff8a3d,#ff2e8f);box-shadow:0 20px 70px rgba(255,46,143,.5);align-self:flex-start}
.precio span{font-weight:900;font-size:${tall ? 120 : 96}px;letter-spacing:-.05em;line-height:1}
.precio small{font-weight:800;font-size:38px;text-transform:uppercase}
.sp{flex:1}
.btn{align-self:center;text-align:center;padding:${tall ? 32 : 24}px 64px;border-radius:30px;background:#fff;border:6px solid #ff2e8f;color:#2A1145;font-weight:900;font-size:${tall ? 66 : 54}px;letter-spacing:-.02em;text-transform:uppercase;box-shadow:0 0 60px rgba(255,46,143,.6);transform:rotate(-2deg)}
.btn em{font-style:normal;color:#ff2e8f}
.btn small{display:block;font-size:30px;letter-spacing:.06em;margin-top:6px;color:#ff2e8f}
.url{margin-top:${tall ? 34 : 22}px;text-align:center;font-weight:800;font-size:40px;color:#CFC6F7;letter-spacing:.02em}
.pie{margin-top:14px;text-align:center;font-size:24px;line-height:1.3;color:#e6d9f5}
</style></head><body><div class="foto"></div><div class="planeta"></div><div class="anillo"></div><div class="vel"></div><div class="glow"></div>
<div class="col"><img class="logo" src="${LOGO}">${fecha}<h1>${rich(b.titular)}</h1>${sub}${precio}${lista}<div class="sp"></div>${cta}${url}${pie}</div>
</body></html>`;
}

export function revisarBrief(b) {
  if (!FORMATOS[b.formato]) return [`formato inválido: ${b.formato}`];
  if (!['oferta', 'recordatorio', 'comunidad'].includes(b.plantilla)) return [`plantilla inválida: ${b.plantilla}`];
  const t = [b.titular, b.subtitulo, b.cta, b.ctaSmall, b.fecha, b.precio, b.precioNota, b.pie, ...(b.items || []).flat()].filter(Boolean).join(' · ');
  return revisarTexto(t, b.publica);
}

async function main() {
  const args = process.argv.slice(2);
  let out = path.join(REPO, 'docs/img/campana'); let files = [];
  for (let i = 0; i < args.length; i++) {
    if (args[i] === '--out') out = path.resolve(args[++i]);
    else if (args[i] === '--todos') files.push(...fs.readdirSync(path.join(AQUI, 'briefs')).filter(f => f.endsWith('.json')).map(f => path.join(AQUI, 'briefs', f)));
    else files.push(path.resolve(args[i]));
  }
  if (!files.length) { console.error('Uso: node marketero/generar.mjs brief.json ... | --todos [--out dir]'); process.exit(1); }
  fs.mkdirSync(out, { recursive: true });
  const b = await chromium.launch({ executablePath: CHROME, args: ['--no-sandbox', '--allow-file-access-from-files'] });
  let bad = 0;
  for (const f of files) {
    const j = JSON.parse(fs.readFileSync(f, 'utf8'));
    for (const br of Array.isArray(j) ? j : [j]) {
      const err = revisarBrief(br);
      if (err.length) { bad++; console.error('RECHAZADO', br.id, err); continue; }
      const [W, H] = FORMATOS[br.formato];
      const pg = await b.newPage({ viewport: { width: W, height: H } });
      const tmp = path.join(out, '.tmp-' + br.id + '.html');
      fs.writeFileSync(tmp, html(br));
      await pg.goto('file://' + tmp); await pg.evaluate(() => document.fonts.ready); await pg.waitForTimeout(400);
      // detección de desborde: contenido más alto que el lienzo
      const sobra = await pg.evaluate(() => { const c = document.querySelector('.col'); return c.scrollHeight - c.clientHeight; });
      const dest = path.join(out, `marketero-${br.id}-${br.formato}.png`);
      await pg.screenshot({ path: dest }); await pg.close(); fs.unlinkSync(tmp);
      console.log(sobra > 0 ? 'DESBORDE ' + sobra + 'px' : 'ok', dest);
      if (sobra > 0) bad++;
    }
  }
  await b.close(); process.exit(bad ? 2 : 0);
}
if (process.argv[1] === fileURLToPath(import.meta.url)) main();
