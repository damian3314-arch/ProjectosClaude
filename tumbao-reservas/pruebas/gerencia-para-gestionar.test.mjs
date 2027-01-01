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
    ['Confirma $576.000 en el banco', 'caja', 'Ir a Caja']]
    .map(([titulo, destino, boton]) => ({ titulo, destino, boton, detalle: 'Detalle de la tarea, en una o dos líneas para saber qué hacer.' })),
  acciones_total: 3,
  radar: {
    plan: { mes: '2027-01', campana: 'Volver a bailar', que: 'Reto de 21 días y tres tribus piloto que bailan en el mismo horario.', numero: '45 mensualidades', meta: 45, van: 0,
      pasos: [{ id: 1, fecha: '2027-01-08', quien: 'Damián', tarde: false, texto: 'Decidir si va el Reto de 21 días y qué gana quien trae a una amiga' }, { id: 2, fecha: '2027-01-08', quien: 'Tania', tarde: true, texto: 'Elegir a las capitanas de las tres tribus piloto' },
        { id: 3, fecha: '2027-01-12', quien: 'Tania', tarde: false, texto: 'Arranca el Reto de 21 días (el lunes 11 es festivo)' }], objetivos: [
        { orden: 1, tipo: 'objetivo', nombre: 'Que se queden', kpi: 'renovación de mensualidades', base: 38, meta: 65, unidad: '%', plazo: 'en junio', van: 38, pasos: [{ id: 1, fecha: '2027-01-06', quien: 'Tania', tarde: true, texto: 'Marcar la asistencia de todas al llegar, también las de mensualidad' }, { id: 2, fecha: '2027-01-08', quien: 'Tania', tarde: false, texto: 'Elegir a los tres embajadores' }, { id: 3, fecha: '2027-01-12', quien: 'Tania', tarde: false, texto: 'Arranca «Esta hora es mía»' }] },
        { orden: 2, tipo: 'objetivo', nombre: '70 mensualidades al mes', kpi: 'mensualidades vendidas en el mes', base: 33, meta: 70, unidad: '', plazo: 'desde marzo', van: 0, pasos: [{ id: 4, fecha: '2027-02-01', quien: 'Damián', tarde: false, texto: 'Cierre de enero' }] },
        { orden: 3, tipo: 'objetivo', nombre: 'Camiseta Tumbao', kpi: 'camisetas pagadas en preventa', base: 0, meta: 40, unidad: '', plazo: 'el 22 de febrero', van: 0, pasos: [{ id: 5, fecha: '2027-01-29', quien: 'Damián', tarde: false, texto: 'Tener las fotos <b>y</b> el precio' }, { id: 6, fecha: '2027-02-08', quien: 'Damián', tarde: false, texto: 'Abrir la preventa' }] },
        { orden: 4, tipo: 'objetivo', nombre: 'Noches Tumbao', kpi: 'noches llenas y sin perder plata', base: 0, meta: 3, unidad: '', plazo: 'en septiembre', van: 0, pasos: [] },
        { orden: 5, tipo: 'prueba', nombre: 'Clase «Desde cero»', detalle: 'Cuatro sábados a las 9 am, paso básico y despacio.', pasos: [{ id: 7, fecha: '2027-01-13', quien: 'Tania', tarde: false, texto: 'Confirmar al profe' }] }],
      fuera: ['Tumbao en tu empresa', 'Campaña de Halloween'], hechos: [], sigue: { mes: '2027-02', campana: 'Camiseta Tumbao' } },
    observaciones: [['3 de cada 10 personas nuevas volvieron en 14 días', '30 de 93 que vinieron por primera vez en los últimos dos meses. La meta es 45 %.', 'Que el profe pregunte quién viene por primera vez y las ubique donde vean bien.'],
      ['3 personas nuevas pidieron lo mismo: ir más despacio', 'Se pierden cuando el paso cambia de repente. Lo dijeron en la encuesta después de su primera clase.', 'Un bloque para principiantes al empezar, o una clase básica al mes.'],
      ['De 46 con mensualidad, 17 no tienen ninguna asistencia marcada', 'En los últimos 30 días. Hoy solo se marca a quien llega con reserva, y la mensualidad no reserva.', 'Marcarlas al llegar. Es la única forma de ver quién afloja antes de que se vaya.'],
      ['El lunes 11 es festivo', 'Ese día no hay clases.', 'Avisarlo en clase la semana antes y proponer otro horario esa semana.']].map(([titulo, dato, idea]) => ({ tipo: 'x', titulo, dato, idea })),
    voz: { elogios: 28, elogio: 'Le encantó la alegría y el ambiente cálido de la clase.', para_mejorar: [{ texto: 'Sugiere mostrar los movimientos <b>más despacio</b>.', cuando: '2026-12-21', urgente: false, de: 'Timba' }, { texto: 'Pide más ventilación en la clase de las 7.', cuando: '2026-12-10', urgente: true, de: 'Opina' }] },
    fechas: [{ fecha: '2027-01-06', nombre: 'Regreso a clases', idea: 'La primera canción del año la escogen ellas: una votación rápida al llegar.', dias: 5 }, { fecha: '2027-02-06', nombre: 'Sábado de Carnaval de Barranquilla', idea: 'Clase de cumbia, mapalé y champeta. Que vengan con flores o antifaz.', dias: 36 }],
    celebrar: [{ clase: 30, nombre: 'Persona Prueba' }],
    ideas: [{ titulo: 'Clases con tema', que_pasa: 'Una hora de un solo artista o de los 2000 está llenando listas de espera en otros estudios.', en_tumbao: 'Un sábado al mes con tema.', fuente: 'Inspire360', url: 'https://www.inspire360.com/blog/' }, { titulo: 'Mala', que_pasa: 'x', en_tumbao: 'y', fuente: 'z', url: 'javascript:alert(1)' }],
  },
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
  await p.route('**/api/admin/plan-marcar', r => { p.marcado = r.request().postDataJSON(); r.fulfill(json({ ok: true })); });
  await p.addInitScript((rl) => localStorage.setItem('tumbao_admin_token', JSON.stringify({ token: 'x', rol: rl, nombre: 'Prueba' })), rol);
  await p.goto('http://localhost:8147/', { waitUntil: 'load' }); await p.waitForTimeout(900);
  return p;
}
const txt = async (p, s) => (await p.locator(s).innerText()).replace(/\s+/g, ' ');
for (const ancho of [360, 1280]) {
  const p = await abrir(G, ancho);
  if (process.env.CAPTURAS) await p.screenshot({ path: `${process.env.CAPTURAS}/gerencia-${ancho}.png`, fullPage: true });
  ok(`${ancho}: el dueño arranca en Gerencia y lo primero es el siguiente paso del plan`, await p.evaluate(() => document.querySelector('#ger-grid').firstElementChild.id) === 'ger-plan');
  const pl = await txt(p, '#ger-plan');
  ok(`${ancho}: cuatro objetivos con su número y su meta, y una sola prueba`, await p.locator('#ger-plan .ger-obj:not(.prueba)').count() === 4 && await p.locator('#ger-plan .prueba').count() === 1 && /1\. Que se queden 38 % meta 65 % en junio/.test(pl) && /0 meta 40 el 22 de febrero/.test(pl), pl);
  ok(`${ancho}: cada objetivo muestra su siguiente paso con fecha y quién, y avisa si ya pasó`, /6 ene\.? Marcar la asistencia.*Tania · ya pasó la fecha/.test(pl) && await p.locator('#ger-plan .sig').count() === 4 && /Sin pasos pendientes/.test(pl) && await p.locator('#ger-plan .t b b').count() === 0, pl);
  ok(`${ancho}: lo que sigue y lo que no se hace quedan a un toque`, /Ver los 2 pasos que siguen/.test(pl) && /Lo que no hacemos este año/.test(pl) && !/Halloween/.test(pl), pl);
  ok(`${ancho}: el panel no manda a escribirle a nadie ni lista a quién contactar`, await p.evaluate(() => !document.querySelector('#ger-grid a[href*="wa.me"]') && !/escr[ií]b(e|ele|eles|ir)\b|enfri/i.test(document.querySelector('#ger-grid').innerText)) && !/Persona (Cero|Uno|Dos)/.test(await txt(p, '#ger-grid')));
  ok(`${ancho}: lo que se escapa trae el dato y qué hacer en el estudio`, await p.locator('#ger-ojo article').count() === 4 && /30 de 93/.test(await txt(p, '#ger-ojo')));
  const vz = await txt(p, '#ger-voz');
  ok(`${ancho}: los comentarios de Timba y de Opina se ven, sin HTML`, /por Timba/.test(vz) && /Urgente · .*por Opina/.test(vz) && /28 personas contaron/.test(vz) && await p.locator('#ger-voz p b').count() === 0, vz);
  ok(`${ancho}: fechas para una clase especial y a quién celebrar`, /6 feb\.? Sábado de Carnaval/.test(await txt(p, '#ger-fechas')) && /clase número 30/.test(await txt(p, '#ger-celebrar')));
  ok(`${ancho}: las ideas citan la fuente y solo enlazan https`, await p.locator('#ger-ideas a').count() === 1);
  ok(`${ancho}: nada se sale de la pantalla`, await p.evaluate(() => document.documentElement.scrollWidth <= innerWidth));
  const v = await txt(p, '#ger-ventas');
  ok(`${ancho}: antes del primer día de clase no dice que va atrás`, /Arranca el mes/.test(v) && !/atrás|deberías/.test(v), v);
  ok(`${ancho}: la ruta a la meta dice cuánto falta de cada cosa`, /Mensualidades 0 de 70 · faltan 70/.test(v) && /Clases sueltas 0 de 300/.test(v) && /Tiqueteras 0 de 22/.test(v), v);
  ok(`${ancho}: la renovación y los cupos siguen a la vista`, /23 % renovó/.test(await txt(p, '#ger-cupos')) && /43 cupos por vender/.test(await txt(p, '#ger-cupos')));
  const c = await txt(p, '#ger-proximas');
  ok(`${ancho}: próximas clases con día, hora y puestos`, /miércoles,? 6 · 7:00 am 20 libres/.test(c) && /Llena/.test(c) && /1 reserva de 21 · además 13 de mensualidad/.test(c), c);
  const d = await txt(p, '#ger-plata');
  ok(`${ancho}: la plata anotada sin ver en el banco no cuenta como ingreso`, /\$576\.000 11 pagos anotados .* No cuentan como ingreso/.test(d) && /\$125\.000 1 depósito que llegó/.test(d), d);
  ok(`${ancho}: los botones de tareas se pueden tocar (44 px)`, await p.evaluate(() => [...document.querySelectorAll('#ger-hoy .btn, #ger-plan .btn')].every(x => x.getBoundingClientRect().height >= 43.5)));
  await p.locator('#ger-plan .sig .btn').first().click(); await p.waitForTimeout(250);
  ok(`${ancho}: «Hecho» marca ese paso y vuelve a leer`, p.marcado && p.marcado.id === 1 && p.marcado.hecho === true && p.pedidas.filter(x => x === 'gerencia').length >= 2, JSON.stringify(p.marcado));
  await p.click('#ger-hoy [data-ger-ir="caja"]'); await p.waitForTimeout(200);
  ok(`${ancho}: el botón de la tarea lleva a donde se hace`, await p.locator('#p-caja').evaluate(x => x.classList.contains('on')));
  ok(`${ancho}: sin errores de JS`, p.errs.length === 0, p.errs.join(' | '));
  await p.close();
}
{
  const p = await abrir({ ...G, ventas: { ...G.ventas, vendido_cop: 2000000, pct: 13, pct_esperado: 40, ritmo_cop_dia: 250000, proyeccion_cop: 5250000 } });
  ok('con días de clase ya pasados sí avisa el atraso y la proyección', /Muy atrás/.test(await txt(p, '#ger-ventas')) && /cierras el mes en \$5\.250\.000/.test(await txt(p, '#ger-ventas')));
  await p.close();
  const { ruta, proximas, plata, renovacion, radar, ...viejo } = G;
  const q = await abrir(viejo);
  ok('si la base aún responde como antes, la pantalla no se rompe', q.errs.length === 0 && await q.locator('#ger-ventas').isVisible(), q.errs.join());
  await q.close();
  const k = await abrir(G, 390, 'cajero');
  ok('la cajera no pide ni ve Gerencia', !k.pedidas.includes('gerencia') && await k.locator('#tab-gerencia').isHidden());
  await k.close();
}
const sql = readFileSync(new URL('../supabase/migrations/0293_gerencia_para_gestionar.sql', import.meta.url), 'utf8');
ok('0293: sin borrar datos y cerrada al público', !/\b(delete from|drop |truncate)/i.test(sql) && /revoke all on function public\.gerencia_extra\(\) from public, anon, authenticated/.test(sql));
const s94 = readFileSync(new URL('../supabase/migrations/0294_radar_del_estudio.sql', import.meta.url), 'utf8');
ok('0294: sin borrar datos, tablas con RLS y funciones cerradas', !/\b(delete from|drop |truncate)/i.test(s94) && (s94.match(/enable row level security/g) || []).length === 4 && /revoke all on function public\.radar_estudio\(\)/.test(s94) && /revoke all on function public\.admin_plan_marcar/.test(s94));
const s98 = readFileSync(new URL('../supabase/migrations/0298_plan_de_cuatro_objetivos.sql', import.meta.url), 'utf8');
ok('0298: sin borrar datos y tabla cerrada', !/\b(delete from|drop |truncate)/i.test(s98) && /plan_objetivos enable row level security/.test(s98) && /revoke all on public\.plan_objetivos/.test(s98));
await b.close(); srv.close();
console.log(fallos ? `\n${fallos} fallo(s)` : '\nTodo bien'); process.exit(fallos ? 1 : 0);
