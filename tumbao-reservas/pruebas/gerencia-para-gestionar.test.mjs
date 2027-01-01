/**
 * Gerencia para gestionar (0293, 1 ene 2027, Damián: «que esta página sea una herramienta real para gestionar Tumbao»).
 *   node gerencia-para-gestionar.test.mjs
 */
import { chromium } from 'playwright-core';
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { readFileSync } from 'node:fs';
const RAIZ = new URL('../../docs/', import.meta.url).pathname;
const b = await chromium.launch({ executablePath: '/opt/pw-browsers/chromium-1194/chrome-linux/chrome' });
let fallos = 0;
const ok = (n, c, extra = '') => { if (!c) fallos++; console.log(`${c ? '✓' : '✗'} ${n}${!c && extra ? '  → ' + extra : ''}`); };
const clase = (dia, hora, cupo, sueltas, mensualidades) => ({ dia, hora, clase: 'Clase', cupo, sueltas, libres: cupo - sueltas, mensualidades });
const G = {
  ok: true, hoy: '2027-01-01', rol: 'propietario',
  ventas: { mes: '2027-01', meta_cop: 16000000, vendido_cop: 0, falta_cop: 16000000, pct: 0, pct_esperado: 0, dias_restantes: 21, por_dia_cop: 761905,
    cumplida: false, ritmo_cop_dia: null, proyeccion_cop: null, mes_anterior_mismo_punto_cop: 680000, mensualidades_n: 0, tiqueteras_n: 0 },
  ruta: [{ que: 'Mensualidades', van: 0, meta: 70 }, { que: 'Clases sueltas', van: 0, meta: 300 }, { que: 'Tiqueteras', van: 0, meta: 22 }],
  retencion: { vigentes: 41, vencen_7: 2, vencidas: 1, enfriandose_n: 58,
    lista: [{ nombre: 'Persona Cero', celular: '3000000009', dias: -3, horario: '18:00', aviso: null, baja: true },
      { nombre: 'Persona Uno', celular: '3000000001', dias: 2, horario: '18:00', aviso: null },
      { nombre: 'Persona Dos', celular: '3000000002', dias: 1, horario: '19:00', aviso: { cuando: '2026-12-30', entrega: 'read' } },
      { nombre: 'Persona <b>Tres</b>', celular: '3000000003', dias: 6, horario: '07:00', aviso: { cuando: '2026-12-30', entrega: 'failed' } }],
    enfriandose: [{ nombre: 'Persona', celular: '3000000004', visitas_60: 13, dias_sin_venir: 21 }] },
  renovacion: { avisadas: 26, siguieron: 6, pct: 23, meta_pct: 65 },
  cupos: { libres_total: 43, por_horario: [{ etiqueta: '7:00 am', libres: 21, tope: 34, ocupan_cupo: 13, ocupacion_pct: 38, semaforo: 'rojo', espera: 0 },
    { etiqueta: '6:00 pm', libres: 7, tope: 25, ocupan_cupo: 18, ocupacion_pct: 72, semaforo: 'ambar', espera: 0 }] },
  plata: { sin_deposito: { n: 11, cop: 576000 }, sin_dueno: { n: 1, cop: 125000 } },
  proximas: [clase('2027-01-06', '07:00', 21, 1, 13), clase('2027-01-06', '18:00', 16, 16, 18), clase('2027-01-09', '08:00', 34, 0, 0)],
  acciones: [['2 reservas sin pagar o por validar', 'pendientes', 'Ir a Por validar'], ['6 mensualidades pagadas sin procesar', 'mensualidad', 'Ir a Mensualidad'],
    ['Confirma $576.000 en el banco', 'caja', 'Ir a Caja'], ['El horario de 7:00 am va flojo', 'gerencia-retencion', 'Ver a quién escribir']]
    .map(([titulo, destino, boton]) => ({ titulo, destino, boton, detalle: 'Detalle de la tarea, en una o dos líneas para saber qué hacer.' })),
  acciones_total: 4,
};
const srv = createServer(async (q, s) => {
  try { const u = q.url.split('?')[0]; const f = RAIZ + (u === '/' ? 'admin.html' : u.slice(1)); const c = await readFile(f);
    s.writeHead(200, { 'Content-Type': f.endsWith('.html') ? 'text/html; charset=utf-8' : f.endsWith('.png') ? 'image/png' : 'application/octet-stream' }); s.end(c);
  } catch (_) { s.writeHead(404); s.end('no'); }
});
await new Promise(r => srv.listen(8147, r));
async function abrir(g, ancho = 390, rol = 'propietario') {
  const p = await b.newPage({ viewport: { width: ancho, height: 860 } });
  p.errs = []; p.on('pageerror', e => p.errs.push(String(e))); p.pedidas = [];
  const json = (o) => ({ status: 200, contentType: 'application/json', body: JSON.stringify(o) });
  await p.route('**/api/**', r => { p.pedidas.push(r.request().url().split('/api/admin/')[1]); r.fulfill(json({ ok: true, dias: [], reservas: [], pagos_libres: [], movimientos: [], resumen_conceptos: [], salidas: [], solas: [], cuantas: 0 })); });
  await p.route('**/api/admin/gerencia', r => { p.pedidas.push('gerencia'); r.fulfill(json(g)); });
  await p.addInitScript((rl) => localStorage.setItem('tumbao_admin_token', JSON.stringify({ token: 'x', rol: rl, nombre: 'Prueba' })), rol);
  await p.goto('http://localhost:8147/', { waitUntil: 'load' }); await p.waitForTimeout(900);
  return p;
}
const txt = async (p, s) => (await p.locator(s).innerText()).replace(/\s+/g, ' ');
for (const ancho of [360, 1280]) {
  const p = await abrir(G, ancho);
  if (process.env.CAPTURAS) await p.screenshot({ path: `${process.env.CAPTURAS}/gerencia-${ancho}.png`, fullPage: true });
  ok(`${ancho}: el dueño arranca en Gerencia y lo primero es qué hacer hoy`, await p.evaluate(() => document.querySelector('#ger-grid').firstElementChild.id) === 'ger-hoy');
  ok(`${ancho}: salen todas las tareas, no solo tres`, await p.locator('#ger-hoy .ger-tareas li').count() === 4);
  ok(`${ancho}: nada se sale de la pantalla`, await p.evaluate(() => document.documentElement.scrollWidth <= innerWidth));
  const v = await txt(p, '#ger-ventas');
  ok(`${ancho}: antes del primer día de clase no dice que va atrás`, /Arranca el mes/.test(v) && !/atrás|deberías/.test(v), v);
  ok(`${ancho}: la ruta a la meta dice cuánto falta de cada cosa`, /Mensualidades 0 de 70 · faltan 70/.test(v) && /Clases sueltas 0 de 300/.test(v) && /Tiqueteras 0 de 22/.test(v), v);
  const r = await txt(p, '#ger-retencion');
  ok(`${ancho}: a quien vence se le ve el aviso de Timba`, /Sin aviso de Timba/.test(r) && /Pidió no recibir mensajes/.test(r) && /lo leyó/.test(r) && /no le llegó/.test(r), r);
  ok(`${ancho}: la renovación dice de cuántas personas sale`, /23 %/.test(r) && /De 26 personas .* 6 siguen/.test(r), r);
  ok(`${ancho}: los nombres no se interpretan como HTML`, await p.locator('#ger-retencion .q b b').count() === 0);
  const c = await txt(p, '#ger-proximas');
  ok(`${ancho}: próximas clases con día, hora y puestos`, /miércoles,? 6 · 7:00 am 20 libres/.test(c) && /Llena/.test(c) && /1 reserva de 21 · además 13 de mensualidad/.test(c), c);
  const d = await txt(p, '#ger-plata');
  ok(`${ancho}: la plata anotada sin ver en el banco no cuenta como ingreso`, /\$576\.000 11 pagos anotados .* No cuentan como ingreso/.test(d) && /\$125\.000 1 depósito que llegó/.test(d), d);
  ok(`${ancho}: los botones de tareas se pueden tocar (44 px)`, await p.evaluate(() => [...document.querySelectorAll('#ger-hoy .btn')].every(x => x.getBoundingClientRect().height >= 43.5)));
  await p.click('#ger-hoy [data-ger-ir="caja"]'); await p.waitForTimeout(200);
  ok(`${ancho}: el botón de la tarea lleva a donde se hace`, await p.locator('#p-caja').evaluate(x => x.classList.contains('on')));
  ok(`${ancho}: sin errores de JS`, p.errs.length === 0, p.errs.join(' | '));
  await p.close();
}
{
  const p = await abrir({ ...G, ventas: { ...G.ventas, vendido_cop: 2000000, pct: 13, pct_esperado: 40, ritmo_cop_dia: 250000, proyeccion_cop: 5250000 } });
  ok('con días de clase ya pasados sí avisa el atraso y la proyección', /Muy atrás/.test(await txt(p, '#ger-ventas')) && /cierras el mes en \$5\.250\.000/.test(await txt(p, '#ger-ventas')));
  await p.close();
  const { ruta, proximas, plata, renovacion, ...viejo } = G;
  const q = await abrir(viejo);
  ok('si la base aún responde como antes, la pantalla no se rompe', q.errs.length === 0 && await q.locator('#ger-ventas').isVisible(), q.errs.join());
  await q.close();
  const k = await abrir(G, 390, 'cajero');
  ok('la cajera no pide ni ve Gerencia', !k.pedidas.includes('gerencia') && await k.locator('#tab-gerencia').isHidden());
  await k.close();
}
const sql = readFileSync(new URL('../supabase/migrations/0293_gerencia_para_gestionar.sql', import.meta.url), 'utf8');
ok('0293: sin borrar datos y cerrada al público', !/\b(delete from|drop |truncate)/i.test(sql) && /revoke all on function public\.gerencia_extra\(\) from public, anon, authenticated/.test(sql));
await b.close(); srv.close();
console.log(fallos ? `\n${fallos} fallo(s)` : '\nTodo bien'); process.exit(fallos ? 1 : 0);
