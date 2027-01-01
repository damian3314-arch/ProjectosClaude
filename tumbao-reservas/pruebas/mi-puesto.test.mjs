/** Mi puesto (0299): la persona con mensualidad aparta su lugar, trae un invitado, y recepción ve qué marcar en el tablero. */
import { chromium } from 'playwright-core';
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { readFileSync } from 'node:fs';
const RAIZ = new URL('../../docs/', import.meta.url).pathname;
let fallos = 0; const ok = (n, c, x = '') => { if (!c) fallos++; console.log(`${c ? '✓' : '✗'} ${n}${!c && x ? '  → ' + x : ''}`); };
const b = await chromium.launch({ executablePath: '/opt/pw-browsers/chromium-1194/chrome-linux/chrome' });
const srv = createServer(async (q, s) => { try { const f = RAIZ + q.url.split('?')[0].slice(1); const c = await readFile(f);
  s.writeHead(200, { 'Content-Type': f.endsWith('.html') ? 'text/html; charset=utf-8' : f.endsWith('.js') ? 'text/javascript' : f.endsWith('.css') ? 'text/css' : 'application/octet-stream' }); s.end(c); } catch (_) { s.writeHead(404); s.end(); } });
await new Promise(r => srv.listen(0, r)); const U = `http://localhost:${srv.address().port}/`;
const json = (o, st = 200) => ({ status: st, contentType: 'application/json', headers: { 'Access-Control-Allow-Origin': '*' }, body: JSON.stringify(o) });
const C1 = '11111111-1111-4111-8111-111111111111', C2 = '22222222-2222-4222-8222-222222222222';
for (const ancho of [320, 390, 820]) {
  const base = { mio: null, ocupados: [3, 9], invitado: null, invita: true, cerrada: false, profesor: null };
  const est = [{ ...base, id: C1, fecha_hora: '2027-01-06T23:00:00Z', hasta: '2027-01-06T21:00:00Z' }, { ...base, id: C2, fecha_hora: '2027-01-07T23:00:00Z', invita: false, cerrada: true }];
  const p = await b.newPage({ viewport: { width: ancho, height: 844 } }); const errs = [], pedido = []; p.on('pageerror', e => errs.push(String(e)));
  await p.route('**/tumbao/puesto/*', r => { const q = r.request(); if (q.method() === 'OPTIONS') return r.fulfill({ status: 204, headers: { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': '*' } });
    const a = q.url().split('/').pop(), d = q.postDataJSON(); pedido.push([a, d]); const c = est.find(x => x.id === d.clase_id);
    if (a === 'ver') return r.fulfill(d.celular === '3000000001' ? json({ ok: true, nombre: 'Ana <b>', clases: est }) : json({ ok: false, mensaje: 'No encontramos una mensualidad activa con ese celular.' }, 409));
    if (a === 'apartar') { if (d.puesto === 5) { c.ocupados.push(5); return r.fulfill(json({ ok: false, mensaje: 'Ese puesto lo acaban de apartar. Escoge otro.' }, 409)); } c.mio = d.puesto; return r.fulfill(json({ ok: true })); }
    c.invitado = d.nombre; c.invita = false; r.fulfill(json({ ok: true })); });
  await p.goto(U + 'mi-puesto.html'); const t = () => p.locator('main').innerText();
  await p.fill('#tel', '300'); await p.click('#f-tel .btn'); ok(`${ancho}: celular corto no viaja`, /10 dígitos/.test(await t()) && !pedido.length);
  await p.fill('#tel', '3009999999'); await p.click('#f-tel .btn'); await p.waitForTimeout(150); ok(`${ancho}: sin mensualidad lo dice claro`, /No encontramos una mensualidad/.test(await t()));
  await p.fill('#tel', '+57 300 000 0001'); await p.click('#f-tel .btn'); await p.waitForSelector('#mapa [data-p]');
  ok(`${ancho}: 35 puestos, los ocupados no se tocan y no dicen de quién son`, await p.locator('#mapa [data-p]').count() === 35 && await p.locator('#mapa :disabled').count() === 2 && await p.locator('h1 b').count() === 0);
  if (process.env.CAPTURAS) await p.screenshot({ path: `${process.env.CAPTURAS}/puesto-${ancho}.png`, fullPage: true });
  ok(`${ancho}: dice hasta qué hora`, /hasta el miércoles,? 6, 4:00/.test(await t()), await p.innerText('#limite'));
  await p.click(`[data-c="${C2}"]`); ok(`${ancho}: pasada la hora no deja tocar puestos`, /Ya se cerró la hora/.test(await t()) && await p.locator('#mapa button:not(:disabled)').count() === 0); await p.click(`[data-c="${C1}"]`);
  await p.click('[data-p="5"]'); await p.click('#apartar'); await p.waitForTimeout(200);
  ok(`${ancho}: si se lo ganan, avisa y lo muestra ocupado`, /lo acaban de apartar/.test(await t()) && await p.locator('[data-p="5"]').isDisabled());
  await p.click('[data-p="8"]'); ok(`${ancho}: el botón dice qué puesto`, (await p.innerText('#apartar')) === 'Apartar el puesto 8'); await p.click('#apartar'); await p.waitForTimeout(200);
  ok(`${ancho}: queda apartado`, /es el 8/.test(await t()) && await p.locator('#pie').isHidden());
  await p.click('#f-inv .btn'); ok(`${ancho}: el invitado pide datos`, /nombre y el celular de tu amigo/.test(await t()));
  await p.fill('#i-nom', 'Leo'); await p.fill('#i-tel', '3000000002'); await p.click('#f-inv .btn'); ok(`${ancho}: y su permiso`, /está de acuerdo\.$/.test((await p.innerText('#error')).trim()));
  await p.check('#i-ok'); await p.click('#f-inv .btn'); await p.waitForTimeout(200); ok(`${ancho}: invitado apuntado y se cierra la invitación`, /Leo viene contigo/.test(await t()) && await p.locator('#inv').isHidden());
  await p.click('#soltar'); await p.waitForTimeout(200); ok(`${ancho}: soltar lo deja libre`, pedido.at(-2)[1].puesto === null && !/es el 8/.test(await t()));
  ok(`${ancho}: cabe en la pantalla, botones tocables y sin errores`, !errs.length && await p.evaluate(() => document.documentElement.scrollWidth <= innerWidth), errs.join());
  await p.close();
}
for (const ancho of [360, 1180]) {
  const p = await b.newPage({ viewport: { width: ancho, height: 900 } }); const errs = []; p.on('pageerror', e => errs.push(String(e))); let marcado = null;
  let P = { ok: true, hoy: true, dia: '2027-01-06', leido_at: '2027-01-06T22:00:00Z', clases: [{ id: C1, fecha_hora: '2027-01-06T23:00:00Z', borrar: [12], invitados: [{ nombre: 'Leo', de: 'Ana' }], puestos: [{ puesto: 8, nombre: 'Ana <i>Ruiz</i>', marcado: false }, { puesto: 20, nombre: 'Bea', marcado: true }] },
    { id: C2, fecha_hora: '2027-01-07T00:00:00Z', borrar: [], invitados: [], puestos: [] }] };
  await p.route('**/api/**', r => r.fulfill(json({ ok: true, dias: [], clases: [], reservas: [] })));
  await p.route('**/api/admin/puestos', r => r.fulfill(json(P)));
  await p.route('**/api/admin/puestos-marcar', r => { marcado = r.request().postDataJSON(); P.clases[0].puestos[0].marcado = true; P.clases[0].borrar = []; r.fulfill(json({ ok: true })); });
  await p.addInitScript(() => localStorage.setItem('tumbao_admin_token', JSON.stringify({ token: 'x', rol: 'cajero', nombre: 'Prueba' })));
  await p.goto(U + 'admin.html'); await p.waitForSelector('#puestos-tablero .salon', { timeout: 8000 }); const t = async () => (await p.innerText('#puestos-tablero')).replace(/\s+/g, ' ');
  if (process.env.CAPTURAS) await p.screenshot({ path: `${process.env.CAPTURAS}/puestos-admin-${ancho}.png` });
  let x = await t();
  ok(`${ancho}: recepción entra y lo primero es qué marcar`, /Marca en el tablero este puesto/.test(x) && /8 Ana <i>Ruiz/.test(x) && /12 Bórralo/.test(x) && /Leo \(con Ana\)/.test(x) && await p.locator('.pto.marca').count() === 1 && await p.locator('.pto.borra').count() === 1, x);
  await p.click('#puestos-listo'); await p.waitForTimeout(250); x = await t();
  ok(`${ancho}: al marcar queda al día, solo con lo que la pantalla mostró`, /El tablero está al día/.test(x) && marcado.hasta === P.leido_at && marcado.clase_id === C1 && await p.locator('#puestos-listo').count() === 0, x);
  await p.click(`[data-puestos-clase="${C2}"]`); ok(`${ancho}: la clase sin puestos lo dice`, /Nadie ha apartado puesto/.test(await t()));
  ok(`${ancho}: sin errores ni desborde`, !errs.length && await p.evaluate(() => document.documentElement.scrollWidth <= innerWidth), errs.join()); await p.close();
}
// ── dentro de la reserva: Tengo mensualidad → clase → datos → puesto → listo ──
for (const ancho of [360, 820]) {
  const p = await b.newPage({ viewport: { width: ancho, height: 800 } }); const errs = [], pedido = []; p.on('pageerror', e => errs.push(String(e)));
  let modo = 'cubre', abajo = false;
  const clase = (id, h) => ({ clase_id: id, nombre: 'Clase ' + h, hora: h, duracion_min: 45, precio_cop: 16000, cupo_total: 15, cupos_disponibles: 0, lugar: 'Sede Tumbao', profesor: 'Por asignar' });
  const est = [{ id: C1, fecha_hora: '2027-01-06T23:00:00Z', hasta: '2027-01-06T21:00:00Z', mio: null, ocupados: [3], cerrada: false, invita: true }, { id: C2, fecha_hora: '2027-01-07T23:00:00Z', hasta: '2027-01-07T21:00:00Z', mio: null, ocupados: [], cerrada: false, invita: true }];
  const H = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': '*' };
  await p.route('https://tumbao-caja.damian3314.workers.dev/**', r => { const q = r.request(), u = new URL(q.url()).pathname; if (q.method() === 'OPTIONS') return r.fulfill({ status: 204, headers: H });
    if (u === '/tumbao/clases') return r.fulfill(json({ ok: true, dias: [{ fecha: '2027-01-06', etiqueta: 'miércoles, 6 de enero', clases: [clase(C1, '6:00 pm')] }] }));
    if (u === '/tumbao/reservar') { pedido.push('reservar'); return r.fulfill(modo === 'cubre' ? json({ ok: false, error: 'PLAN_YA_CUBRE', mensaje: 'Tu plan ya te cubre' }, 409) : json({ ok: true, codigo: 'AB12CD', requiere_pago: false, clase: 'Clase 6:00 pm', fecha: 'miércoles', hora: '6:00 pm' })); }
    if (u.startsWith('/tumbao/puesto/')) { const a = u.split('/').pop(), d = q.postDataJSON(); pedido.push([a, d]); if (abajo) return r.abort();
      if (a === 'ver') return r.fulfill(json({ ok: true, nombre: 'Ana', clases: est })); const c = est.find(x => x.id === d.clase_id);
      if (d.puesto === 5) { c.ocupados.push(5); return r.fulfill(json({ ok: false, error: 'OCUPADO', mensaje: 'Ese puesto lo acaban de apartar. Escoge otro.' }, 409)); } c.mio = d.puesto; return r.fulfill(json({ ok: true })); }
    return r.fulfill(json({ ok: false }, 404)); });
  await p.addInitScript(() => { localStorage.setItem('tumbao_promo_visto', '1'); localStorage.setItem('tumbao_pista_opina', '1'); });
  const hasta = async () => { await p.goto(U + 'index.html'); await p.click('.opcion[data-tipo="miembro"]'); await p.click('.clase'); await p.fill('#nombre', 'Ana Ruiz'); await p.fill('#celular', '3000000001'); await p.check('#habeas'); await p.click('#enviar'); await p.waitForTimeout(500); };
  await p.goto(U + 'index.html'); await p.click('.opcion[data-tipo="miembro"]'); await p.waitForSelector('.clase');
  ok(`reserva ${ancho}: la clase llena no frena a la mensualidad y el paso 4 es Puesto`, await p.locator('.clase').isEnabled() && !/Agotada/.test(await p.innerText('#clases')) && /Puesto/.test(await p.innerText('#chip-pago')));
  await hasta(); ok(`reserva ${ancho}: después de los datos sale el plano`, await p.locator('#sp.on [data-p]').count() === 35 && /hasta las 4:00/.test(await p.innerText('#sp-sub')) && await p.locator('#burbuja').isHidden() && await p.locator('#sp-ok').isDisabled(), await p.innerText('#sp-sub').catch(() => ''));
  if (process.env.CAPTURAS) await p.screenshot({ path: `${process.env.CAPTURAS}/reserva-puesto-${ancho}.png` });
  await p.click('#sp-mapa [data-p="5"]'); await p.click('#sp-ok'); await p.waitForTimeout(250); ok(`reserva ${ancho}: si se lo ganan puede escoger otro`, /lo acaban de apartar/.test(await p.innerText('#sp')) && await p.locator('#sp-mapa [data-p="5"]').isDisabled());
  await p.click('#sp-mapa [data-p="8"]'); await p.click('#sp-ok'); await p.waitForSelector('#s5.on'); await p.waitForTimeout(300);
  ok(`reserva ${ancho}: termina con su puesto, sin código vacío, y ofrece otro día y el amigo`, /Tu puesto en la pista\s*8/.test(await p.innerText('#s5')) && await p.locator('.codigo').isHidden() && await p.locator('[data-otro]').count() === 1 && await p.locator('#ok-amigo').count() === 1, await p.innerText('#s5'));
  if (process.env.CAPTURAS) await p.screenshot({ path: `${process.env.CAPTURAS}/reserva-ok-${ancho}.png` });
  await p.click('[data-otro]'); await p.click('#sp-mapa [data-p="8"]'); await p.click('#sp-ok'); await p.waitForSelector('#s5.on'); ok(`reserva ${ancho}: otro día sin volver a llenar datos`, pedido.at(-1)[1].clase_id === C2 && est[1].mio === 8 && await p.locator('[data-otro]').count() === 0);
  modo = 'codigo'; est[0].mio = null; await hasta(); await p.click('#sp-saltar'); await p.waitForSelector('#s5.on'); ok(`reserva ${ancho}: el sábado queda con código aunque no escoja puesto`, /AB12CD/.test(await p.innerText('#s5')) && await p.locator('#ok-puesto').isHidden());
  modo = 'cubre'; est[0].cerrada = true; await hasta(); ok(`reserva ${ancho}: pasada la hora no muestra el plano y lo explica`, await p.locator('#s5.on').count() === 1 && /Ya se cerró la hora/.test(await p.innerText('#s5')));
  modo = 'codigo'; abajo = true; await hasta(); ok(`reserva ${ancho}: si los puestos fallan, la reserva queda igual`, await p.locator('#s5.on').count() === 1 && /AB12CD/.test(await p.innerText('#s5')));
  ok(`reserva ${ancho}: sin errores ni desborde`, !errs.length && await p.evaluate(() => document.documentElement.scrollWidth <= innerWidth), errs.join()); await p.close();
}
const sql = readFileSync(new URL('../supabase/migrations/0299_mi_puesto_e_invitado.sql', import.meta.url), 'utf8');
ok('0299: no borra datos y cierra tablas y funciones', !/\b(delete from|drop |truncate)/i.test(sql) && (sql.match(/enable row level security/g) || []).length === 2 && /revoke all on function public\.puesto_clases/.test(sql));
await b.close(); srv.close(); console.log(fallos ? `\n${fallos} fallo(s)` : '\nTodo bien'); process.exit(fallos ? 1 : 0);
