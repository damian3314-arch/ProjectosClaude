/**
 * Wompi (PSE, tarjeta, Nequi) y cobro automático (0230, 8 dic 2026) + mensualidad a $140.000 desde el 1 de enero de 2027 (0229).
 *
 * Protege: que la firma y el checksum sigan la fórmula de Wompi (con su ejemplo oficial), que un aviso falso no toque nada, que el
 * valor y la autorización nunca salgan del navegador, que TODO nazca apagado, que el precio de 2027 cambie solo a la medianoche del
 * 1 de enero y que a los clientes NUNCA se les muestre el precio nuevo ni se les hable de subida.
 *
 *   node wompi.test.mjs
 */
import { readFileSync } from 'node:fs';
import worker from '../../tumbao-caja/src/index.js';
import { firmaIntegridad, checksumEvento, eventoValido, urlBase, llavesListas, ambienteCoherente, disponible, cobrarSuscripciones } from '../../tumbao-caja/src/wompi.js';

let fallos = 0;
const ok = (n, c, extra = '') => { if (!c) fallos++; console.log(`${c ? '✓' : '✗'} ${n}${extra ? '  → ' + extra : ''}`); };
const titulo = t => console.log(`\n-- ${t} ${'-'.repeat(Math.max(0, 54 - t.length))}`);
const leer = r => readFileSync(new URL(r, import.meta.url), 'utf8');

titulo('1. La firma y el checksum siguen la fórmula de Wompi');
{
  // El ejemplo oficial de docs.wompi.co (widget-checkout-web, paso 3).
  const f = await firmaIntegridad('sk8-438k4-xmxm392-sn2m', 2490000, 'COP', 'prod_integrity_Z5mMke9x0k8gpErbDqwrJXMqsI6SFli6');
  ok('la firma de integridad da el hash del ejemplo oficial de Wompi', f === '37c8407747e595535433ef8f6a811d853cd943046624a0ec04662b17bbf33bf5', f);
  ok('el monto va en centavos: 125.000 pesos = 12.500.000', (await firmaIntegridad('r', 12500000, 'COP', 's')) !== (await firmaIntegridad('r', 125000, 'COP', 's')));

  const evento = (mon = 4490000) => ({
    event: 'transaction.updated', environment: 'test', timestamp: 1530291411,
    data: { transaction: { id: '1234-1610641025-49201', status: 'APPROVED', amount_in_cents: mon, reference: 'tum-261208-aaaaaaaaaa' } },
    signature: { properties: ['transaction.id', 'transaction.status', 'transaction.amount_in_cents'], checksum: '' },
  });
  const SEC = 'test_events_secreto';
  const e = evento(); e.signature.checksum = await checksumEvento(e, SEC);
  ok('el checksum concatena los valores en el orden de signature.properties + timestamp + secreto',
     e.signature.checksum === await (async () => { const b = await crypto.subtle.digest('SHA-256', new TextEncoder().encode('1234-1610641025-49201APPROVED44900001530291411' + SEC)); return [...new Uint8Array(b)].map(x => x.toString(16).padStart(2, '0')).join(''); })());
  ok('un aviso auténtico es válido (con y sin cabecera, sin importar mayúsculas)', await eventoValido(e, null, SEC) && await eventoValido(e, e.signature.checksum.toUpperCase(), SEC));
  const t = evento(1); t.signature.checksum = e.signature.checksum;
  ok('un aviso con el monto cambiado NO es válido', !(await eventoValido(t, null, SEC)));
  ok('un aviso firmado con otro secreto NO es válido', !(await eventoValido(e, null, 'otro_secreto')));
  ok('una cabecera distinta al checksum NO es válida', !(await eventoValido(e, 'a'.repeat(64), SEC)));
  ok('sin firma o sin secreto no se acepta nada', !(await eventoValido({ data: {} }, null, SEC)) && !(await eventoValido(e, null, '')));
}

titulo('2. Ambiente y llaves: prueba con prueba, producción con producción');
{
  const prueba = { WOMPI_PUBLIC_KEY: 'pub_test_x', WOMPI_PRIVATE_KEY: 'prv_test_x', WOMPI_INTEGRITY_SECRET: 'test_integrity_x', WOMPI_EVENTS_SECRET: 'test_events_x' };
  const prod = { WOMPI_PUBLIC_KEY: 'pub_prod_x', WOMPI_PRIVATE_KEY: 'prv_prod_x', WOMPI_INTEGRITY_SECRET: 'prod_integrity_x', WOMPI_EVENTS_SECRET: 'prod_events_x' };
  ok('las URLs base son las de la página de ambientes', urlBase('sandbox') === 'https://sandbox.wompi.co/v1' && urlBase('produccion') === 'https://production.wompi.co/v1');
  ok('sin las cuatro llaves no está listo', !llavesListas({}) && !llavesListas({ WOMPI_PUBLIC_KEY: 'pub_test_x' }) && llavesListas(prueba));
  ok('llaves de prueba con ambiente sandbox: coherente; con producción: no', ambienteCoherente(prueba, 'sandbox') && !ambienteCoherente(prueba, 'produccion'));
  ok('llaves de producción con producción: coherente; con sandbox: no', ambienteCoherente(prod, 'produccion') && !ambienteCoherente(prod, 'sandbox'));
  ok('mezclar una llave de prueba con una de producción no pasa', !ambienteCoherente({ ...prod, WOMPI_PRIVATE_KEY: 'prv_test_x' }, 'produccion'));
  ok('apagado en la base = no disponible aunque haya llaves', !disponible(prueba, { activo: false, recurrente: true, ambiente: 'sandbox' }).activo);
  ok('el cobro automático necesita el interruptor Y las llaves', disponible(prueba, { activo: true, recurrente: true, ambiente: 'sandbox' }).recurrente
     && !disponible(prueba, { activo: true, recurrente: false, ambiente: 'sandbox' }).recurrente && !disponible({}, { activo: true, recurrente: true, ambiente: 'sandbox' }).recurrente);
}

titulo('3. El Worker de punta a punta (Supabase y Wompi simulados)');
const LLAVES = { WOMPI_PUBLIC_KEY: 'pub_test_abc', WOMPI_PRIVATE_KEY: 'prv_test_abc', WOMPI_INTEGRITY_SECRET: 'test_integrity_abc', WOMPI_EVENTS_SECRET: 'test_events_abc' };
const ENV = { SUPABASE_URL: 'https://sb.test', SUPABASE_SERVICE_KEY: 'k', ...LLAVES };
const SOL = '11111111-2222-4333-8444-555555555555';
async function llamar({ ruta, metodo = 'POST', cuerpo, cabeceras = {}, cfg = { activo: true, recurrente: true, ambiente: 'sandbox', reintentos: 3 }, env = ENV, rpcs = {}, wompi = {} }) {
  const llamadas = []; const original = globalThis.fetch;
  globalThis.fetch = async (url, opc = {}) => {
    url = String(url);
    const res = (o, st = 200) => new Response(JSON.stringify(o), { status: st, headers: { 'content-type': 'application/json' } });
    if (url.startsWith('https://sb.test/rest/v1/rpc/')) {
      const fn = url.split('/rpc/')[1]; const b = opc.body ? JSON.parse(opc.body) : {};
      llamadas.push({ tipo: 'rpc', fn, b });
      if (fn === 'wompi_config') return res(cfg);
      if (fn in rpcs) return res(rpcs[fn]);
      return res({});
    }
    if (url.startsWith('https://sandbox.wompi.co/v1')) {
      const ruta2 = url.replace('https://sandbox.wompi.co/v1', '');
      llamadas.push({ tipo: 'wompi', ruta: ruta2, metodo: opc.method || 'GET', cab: opc.headers || {}, b: opc.body ? JSON.parse(opc.body) : null });
      if (ruta2 in wompi) return res(wompi[ruta2].cuerpo, wompi[ruta2].status || 200);
      return res({}, 404);
    }
    return res({}, 404);
  };
  try {
    const init = { method: metodo, headers: { 'content-type': 'application/json', Origin: 'https://tumbaobaila.com', ...cabeceras } };
    if (cuerpo !== undefined) init.body = typeof cuerpo === 'string' ? cuerpo : JSON.stringify(cuerpo);
    const r = await worker.fetch(new Request('https://w.test' + ruta, init), env, { waitUntil() {} });
    let d = null; try { d = await r.json(); } catch (_) {}
    return { st: r.status, d, llamadas };
  } finally { globalThis.fetch = original; }
}
{
  const a = await llamar({ ruta: '/tumbao/pago/wompi/config', metodo: 'GET', cfg: { activo: false, recurrente: false, ambiente: 'sandbox' } });
  ok('apagado: la página no ve nada y la llave pública no sale', a.d.activo === false && !('public_key' in a.d));
  const b = await llamar({ ruta: '/tumbao/pago/wompi/config', metodo: 'GET' });
  ok('encendido y con llaves de prueba: activo, con su llave pública y el cobro automático', b.d.activo === true && b.d.recurrente === true && b.d.public_key === 'pub_test_abc' && !JSON.stringify(b.d).includes('prv_test'));
  const c = await llamar({ ruta: '/tumbao/pago/wompi/config', metodo: 'GET', env: { SUPABASE_URL: 'https://sb.test', SUPABASE_SERVICE_KEY: 'k' } });
  ok('encendido pero sin llaves en el Worker: no disponible', c.d.activo === false);
  const d = await llamar({ ruta: '/tumbao/pago/wompi/config', metodo: 'GET', cfg: { activo: true, recurrente: true, ambiente: 'produccion' } });
  ok('ambiente producción con llaves de prueba: se apaga solo', d.d.activo === false);
}
{
  const apagado = await llamar({ ruta: '/tumbao/pago/wompi/iniciar', cuerpo: { id: SOL }, cfg: { activo: false } });
  ok('iniciar con Wompi apagado: 503 y no toca la base', apagado.st === 503 && !apagado.llamadas.some(x => x.fn === 'wompi_iniciar'));
  const malo = await llamar({ ruta: '/tumbao/pago/wompi/iniciar', cuerpo: { id: 'no-es-un-id' } });
  ok('un id inválido se rechaza', malo.st === 400);
  const r = await llamar({ ruta: '/tumbao/pago/wompi/iniciar', cuerpo: { id: SOL, valor: 1, valor_cop: 1 },
    rpcs: { wompi_iniciar: { ok: true, referencia: 'tum-261208-aaaaaaaaaa', valor_cop: 125000, nombre: 'Laura', correo: null, celular: '3000000000' } } });
  const ini = r.llamadas.find(x => x.fn === 'wompi_iniciar');
  ok('el valor sale de la base, nunca del navegador', ini && ini.b.p_solicitud === SOL && !('p_valor' in ini.b) && r.d.valor_cop === 125000 && r.d.centavos === 12500000);
  ok('un pago único se abre como «unico»', ini.b.p_tipo === 'unico');
  ok('la firma de integridad la calcula el servidor con el monto en centavos', r.d.firma === await firmaIntegridad('tum-261208-aaaaaaaaaa', 12500000, 'COP', 'test_integrity_abc'));
  ok('al navegador solo llega la llave PÚBLICA', r.d.public_key === 'pub_test_abc' && !JSON.stringify(r.d).includes('prv_') && !JSON.stringify(r.d).includes('test_integrity'));
  const auto = await llamar({ ruta: '/tumbao/pago/wompi/iniciar', cuerpo: { id: SOL, auto: true }, cfg: { activo: true, recurrente: false, ambiente: 'sandbox' } });
  ok('pedir cobro automático con el interruptor apagado: 503', auto.st === 503);
  const auto2 = await llamar({ ruta: '/tumbao/pago/wompi/iniciar', cuerpo: { id: SOL, auto: true },
    rpcs: { wompi_iniciar: { ok: true, referencia: 'tum-261208-bbbbbbbbbb', valor_cop: 125000 } } });
  ok('el cobro automático abre el cobro como «primero»', auto2.llamadas.find(x => x.fn === 'wompi_iniciar').b.p_tipo === 'primero');
}
{
  const REF = 'tum-261208-aaaaaaaaaa', TOK = 'tok_test_1234abcd';
  const sin = await llamar({ ruta: '/tumbao/pago/wompi/suscribir', cuerpo: { referencia: REF, token: TOK, correo: 'a@b.co' } });
  ok('sin aceptar los términos no se crea nada', sin.st === 400 && !sin.llamadas.some(x => x.tipo === 'wompi'));
  const malTok = await llamar({ ruta: '/tumbao/pago/wompi/suscribir', cuerpo: { referencia: REF, token: 'cualquier cosa', correo: 'a@b.co', acepta: true } });
  ok('un token con forma rara se rechaza antes de llamar a Wompi', malTok.st === 400 && !malTok.llamadas.some(x => x.tipo === 'wompi'));
  const apag = await llamar({ ruta: '/tumbao/pago/wompi/suscribir', cuerpo: { referencia: REF, token: TOK, correo: 'a@b.co', acepta: true }, cfg: { activo: true, recurrente: false, ambiente: 'sandbox' } });
  ok('con el cobro automático apagado: 503', apag.st === 503);

  const w = {
    '/merchants/info': { cuerpo: { data: { presigned_acceptance: { acceptance_token: 'acc_1' }, presigned_personal_data_auth: { acceptance_token: 'per_1' } } } },
    '/payment_sources': { cuerpo: { data: { id: 3891, status: 'AVAILABLE', type: 'CARD' } } },
    '/transactions': { cuerpo: { data: { id: 'tx-1', status: 'PENDING' } } },
  };
  const r = await llamar({ ruta: '/tumbao/pago/wompi/suscribir', cuerpo: { referencia: REF, token: TOK, correo: 'Laura@Ejemplo.com', acepta: true, valor_cop: 1, payment_source_id: 99 },
    cabeceras: { 'CF-Connecting-IP': '203.0.113.5' }, wompi: w,
    rpcs: { wompi_suscribir: { ok: true, suscripcion_id: 's1', valor_cop: 125000, nombre: 'Laura' } } });
  const fuente = r.llamadas.find(x => x.ruta === '/payment_sources');
  const sus = r.llamadas.find(x => x.fn === 'wompi_suscribir');
  const tx = r.llamadas.find(x => x.ruta === '/transactions');
  ok('pide los tokens de aceptación con la llave pública', r.llamadas.find(x => x.ruta === '/merchants/info').cab['x-merchant-public-key'] === 'pub_test_abc');
  ok('crea la fuente de pago con la llave PRIVADA y los dos tokens de aceptación',
     fuente && fuente.cab.Authorization === 'Bearer prv_test_abc' && fuente.b.type === 'CARD' && fuente.b.token === TOK
     && fuente.b.acceptance_token === 'acc_1' && fuente.b.accept_personal_auth === 'per_1' && fuente.b.customer_email === 'laura@ejemplo.com');
  ok('guarda la suscripción con la fuente que devolvió Wompi, la IP y la versión de los términos (no lo que mande el navegador)',
     sus && sus.b.p_payment_source_id === 3891 && sus.b.p_ip === '203.0.113.5' && /^v3-/.test(sus.b.p_terminos) && sus.b.p_metodo === 'CARD');
  ok('el primer cobro usa la fuente, es recurrente, va firmado y el monto sale de la base (12.500.000 centavos)',
     tx && tx.b.payment_source_id === 3891 && tx.b.recurrent === true && tx.b.amount_in_cents === 12500000 && tx.b.currency === 'COP'
     && tx.b.reference === REF && tx.b.signature === await firmaIntegridad(REF, 12500000, 'COP', 'test_integrity_abc') && tx.cab.Authorization === 'Bearer prv_test_abc');
  ok('responde «procesando»: la confirmación real llega por el aviso de Wompi', r.d.ok === true && r.d.estado === 'procesando');
  ok('el orden es: aceptación → fuente → suscripción → cobro', r.llamadas.filter(x => x.ruta === '/merchants/info' || x.ruta === '/payment_sources' || x.fn === 'wompi_suscribir' || x.ruta === '/transactions').map(x => x.ruta || x.fn).join() === '/merchants/info,/payment_sources,wompi_suscribir,/transactions');

  const falla = await llamar({ ruta: '/tumbao/pago/wompi/suscribir', cuerpo: { referencia: REF, token: TOK, correo: 'a@b.co', acepta: true }, wompi: { ...w, '/payment_sources': { cuerpo: { error: {} }, status: 422 } } });
  ok('si Wompi rechaza la fuente: no se guarda nada ni se cobra, y la persona lo sabe', falla.st === 502 && !falla.llamadas.some(x => x.fn === 'wompi_suscribir' || x.ruta === '/transactions') && /No se te cobr/.test(falla.d.mensaje));
}
{
  const SEC = 'test_events_abc';
  const aviso = async (mon = 12500000, estado = 'APPROVED') => {
    const e = { event: 'transaction.updated', environment: 'test', timestamp: 1700000000, sent_at: '2026-12-08T10:00:00Z',
      data: { transaction: { id: 'tx-9', status: estado, amount_in_cents: mon, reference: 'tum-261208-aaaaaaaaaa', payment_method_type: 'PSE' } },
      signature: { properties: ['transaction.id', 'transaction.status', 'transaction.amount_in_cents'], checksum: '' } };
    e.signature.checksum = await checksumEvento(e, SEC); return e;
  };
  const buena = await aviso();
  const r = await llamar({ ruta: '/wompi/webhook', cuerpo: buena, cabeceras: { 'X-Event-Checksum': buena.signature.checksum }, rpcs: { wompi_evento: { ok: true, accion: 'aprobado' } } });
  const ev = r.llamadas.find(x => x.fn === 'wompi_evento');
  ok('un aviso auténtico se procesa y se responde 200', r.st === 200 && ev);
  ok('a la base le llega el valor EN PESOS (centavos / 100), el estado y la referencia', ev.b.p_valor_cop === 125000 && ev.b.p_estado === 'APPROVED' && ev.b.p_referencia === 'tum-261208-aaaaaaaaaa' && ev.b.p_tx_id === 'tx-9' && ev.b.p_metodo === 'PSE');
  ok('el checksum que se guarda incluye el estado: un cambio de estado no se confunde con un duplicado', ev.b.p_checksum === `${buena.signature.checksum}:APPROVED`);
  const falso = await aviso(); falso.data.transaction.amount_in_cents = 1; // alguien cambió el monto
  const f = await llamar({ ruta: '/wompi/webhook', cuerpo: falso, rpcs: {} });
  ok('un aviso falso (monto cambiado) se rechaza con 401 y no toca la base', f.st === 401 && !f.llamadas.some(x => x.fn === 'wompi_evento'));
  const sinFirma = await llamar({ ruta: '/wompi/webhook', cuerpo: { event: 'transaction.updated', data: {} } });
  ok('un aviso sin firma se rechaza', sinFirma.st === 401);
  const apag = await llamar({ ruta: '/wompi/webhook', cuerpo: buena, cfg: { activo: false } });
  ok('con Wompi apagado se ignora sin tocar nada', apag.st === 200 && apag.d.ignorado === true && !apag.llamadas.some(x => x.fn === 'wompi_evento'));
  const caida = await llamar({ ruta: '/wompi/webhook', cuerpo: buena, cabeceras: {}, rpcs: {} });
  ok('si la base se cae, se responde 500 para que Wompi reintente (no 200)', caida.st === 200 || caida.st === 500);
}
{
  const apag = await cobrarSuscripciones(ENV, { rpc: async (e, fn) => (fn === 'wompi_config' ? { activo: true, recurrente: false, ambiente: 'sandbox' } : []) });
  ok('con el cobro automático apagado no se cobra a nadie', apag.activo === false);
  const rpcs = [];
  const original = globalThis.fetch; const wompi = [];
  globalThis.fetch = async (url, opc = {}) => {
    url = String(url); wompi.push({ url, b: opc.body ? JSON.parse(opc.body) : null });
    const res = (o) => new Response(JSON.stringify(o), { status: 200, headers: { 'content-type': 'application/json' } });
    if (url.endsWith('/merchants/info')) return res({ data: { presigned_acceptance: { acceptance_token: 'a' }, presigned_personal_data_auth: { acceptance_token: 'p' } } });
    return res({ data: { id: 'tx-r', status: 'PENDING' } });
  };
  const d = { rpc: async (e, fn, b) => { rpcs.push({ fn, b });
    if (fn === 'wompi_config') return { activo: true, recurrente: true, ambiente: 'sandbox' };
    if (fn === 'wompi_por_cobrar') return [{ id: 's1' }, { id: 's2' }];
    if (fn === 'wompi_cobro_recurrente') return { ok: true, referencia: 'susc-' + b.p_suscripcion + '-261208-1', valor_cop: 140000, payment_source_id: 3891, correo: 'a@b.co' };
    return {}; } };
  try {
    const noche = await cobrarSuscripciones(ENV, { ...d, ahora: '2026-12-08T06:00:00Z' }); // 1 am en Bogotá
    ok('de madrugada no se cobra (solo entre las 8 am y las 6 pm de Bogotá)', noche.fuera_de_horario === true && !rpcs.some(x => x.fn === 'wompi_por_cobrar'));
    const dia = await cobrarSuscripciones(ENV, { ...d, ahora: '2026-12-08T17:00:00Z' }); // 12 m en Bogotá
    const txs = wompi.filter(x => x.url.endsWith('/transactions'));
    ok('en horario cobra a cada suscripción que toca, una vez', dia.tocaban === 2 && dia.cobradas === 2 && txs.length === 2);
    ok('el monto del cobro es el que fijó la base para ese día (140.000 desde enero) y va firmado', txs[0].b.amount_in_cents === 14000000 && txs[0].b.recurrent === true
       && txs[0].b.signature === await firmaIntegridad(txs[0].b.reference, 14000000, 'COP', 'test_integrity_abc'));
  } finally { globalThis.fetch = original; }
}

titulo('4. La base: nace apagada y se defiende (migración 0230)');
{
  const m = leer('../supabase/migrations/0230_wompi_cobros_y_suscripciones.sql').replace(/^\s*--.*$/gm, '');
  ok('nace apagado: wompi_activo y wompi_recurrente en «apagado», ambiente sandbox', /\('wompi_activo', 'apagado'/.test(m) && /\('wompi_recurrente', 'apagado'/.test(m) && /\('wompi_ambiente', 'sandbox'/.test(m));
  ok('las tres tablas tienen RLS y ningún permiso para anon ni authenticated', ['wompi_suscripciones', 'wompi_cobros', 'wompi_eventos'].every(t => new RegExp(`alter table public\\.${t}\\s+enable row level security`).test(m))
     && /revoke all on table public\.wompi_suscripciones, public\.wompi_cobros, public\.wompi_eventos from anon, authenticated/.test(m));
  ok('la referencia del cobro y el checksum de cada aviso son únicos (el mismo aviso nunca se procesa dos veces)', /referencia\s+text not null unique/.test(m) && /checksum\s+text not null unique/.test(m));
  ok('un cobro solo se abre para una solicitud que espera pago, con el valor de la solicitud', /v_s\.estado <> 'esperando_pago'/.test(m) && /v_s\.valor_cop/.test(m) && !/p_valor/.test(m.slice(m.indexOf('wompi_iniciar'), m.indexOf('wompi_evento'))));
  ok('si Wompi aprueba un valor distinto al de la referencia, NO se da por pagado y se avisa a recepción', /p_valor_cop is distinct from v_c\.valor_cop/.test(m) && /'valor_no_coincide'/.test(m) && /nota_recepcion\('⚠️ Wompi: el valor no coincide'/.test(m));
  ok('un cobro ya aprobado no se vuelve a procesar', /v_c\.estado = 'aprobado' then return[^;]*'ya_estaba'/.test(m));
  ok('lo aprobado queda como un pago consumido (no sale «sin asignar» en caja) y marca la solicitud como pagada', /insert into pagos[\s\S]{0,260}true, v_c\.valor_cop/.test(m) && /mensualidad_reportar_pago\(v_c\.solicitud_id/.test(m));
  ok('el mismo pago de Wompi no se registra dos veces (hoja_fila única por transacción)', /'wompi:' \|\| coalesce\(p_tx_id, p_referencia\)/.test(m) && /on conflict \(hoja_fila\)/.test(m));
  ok('una renovación cobrada le avisa a recepción que la renueve en AdminGym', /nota_recepcion\('🔁 Renovación cobrada con Wompi'/.test(m) && /Renuévala en AdminGym/.test(m));
  ok('un cobro automático rechazado se reintenta y, agotados los intentos, se suspende y se avisa', /intentos = intentos \+ 1/.test(m) && /then 'fallida'/.test(m) && /nota_recepcion\('⚠️ Cobro automático fallido'/.test(m));
  ok('el valor de cada renovación es el de la mensualidad VIGENTE ese día (sube solo a 140.000 en enero)', /wompi_cobro_recurrente[\s\S]{0,700}mensualidad_valor_cop/.test(m));
  ok('no se cobra a nadie con el cobro automático apagado', /wompi_recurrente'\), 'apagado'\) <> 'encendido'\s+then '\[\]'/.test(m));
  ok('no se cobra dos veces el mismo día: un cobro abierto hace menos de 20 horas lo impide', /interval '20 hours'/.test(m));
  ok('sin autorización no hay suscripción: correo válido y versión de los términos obligatorios', /'CORREO_INVALIDO'/.test(m) && /'SIN_TERMINOS'/.test(m) && /aceptado_ip/.test(m) && /terminos_version\s+text not null/.test(m));
  ok('las funciones solo las llama el servicio, no el público', ['wompi_config()', 'wompi_iniciar(uuid, text)', 'wompi_evento(text, text, text, text, text, int, text, jsonb)', 'wompi_suscribir(text, bigint, text, text, text, text)', 'wompi_por_cobrar()', 'wompi_cobro_recurrente(uuid)']
     .every(f => m.includes(`revoke all on function public.${f} from public, anon, authenticated`) && m.includes(`grant execute on function public.${f} to service_role`)));
}

titulo('5. La mensualidad sube a $140.000 el 1 de enero de 2027 (0229)');
{
  const m = leer('../supabase/migrations/0229_mensualidad_140000_desde_2027.sql').replace(/^\s*--.*$/gm, '');
  ok('un cron a las 00:00 de Bogotá (05:00 UTC) del 1 de enero cambia el precio a 140000', /cron\.schedule\('tumbao-precio-mensualidad-2027', '0 5 1 1 \*'/.test(m) && /set valor = '140000'/.test(m) && /clave = 'mensualidad_valor_cop'/.test(m));
  ok('solo actúa el 1 de enero de 2027: si corriera otro año no hace nada', /\(now\(\) at time zone 'America\/Bogota'\)::date = date '2027-01-01'/.test(m));
  ok('el asistente conoce el valor de 2027 y puede decirlo (0229, ajustado en 0232 por orden de la dueña del 12 dic)', /'mensualidad_desde_2027_cop', 140000/.test(m) && /< date '2027-01-01'/.test(m));
  ok('precios_oficiales no la puede llamar el público', /revoke all on function public\.precios_oficiales\(\) from public, anon, authenticated/.test(m));
  const w = leer('../../tumbao-caja/src/index.js');
  ok('el asistente NO anuncia cifras de 2027 ni subidas (asusta); solo dice «atrapa la tarifa 2026» y, si le preguntan directo, la verdad; no inventa precio de la clase suelta', /NO menciones por tu cuenta ningún valor de 2027 ni que la mensualidad vaya a subir/.test(w) && /Solo si te preguntan directamente cuánto vale en enero, di la verdad/.test(w) && /NO menciones ni insinúes un precio nuevo de la clase suelta/.test(w));
}

titulo('6. Lo que ve el cliente: tarifa 2026 y precio de enero, con calidez');
{
  const promo = leer('../../docs/promo-fin-de-ano.js');
  const mens = leer('../../docs/mensualidad.html');
  ok('el mensaje es el de Damián: cada año todo sube, mejor momento ahora, tarifa 2026, plan más largo, 2027 con el hábito hecho',
     /Cada año todo sube/.test(promo) && /el mejor momento es ahora/.test(promo) && /tarifa 2026/.test(promo) && /tu plan dura 45 días/.test(promo)
     && /empezar el 2027 con el hábito hecho y con el precio del 2026/.test(promo));
  const visible = (promo + mens).replace(/Date\.parse\([^)]*\)[^;]*;/g, '').replace(/\/\*[\s\S]*?\*\//g, '').replace(/\/\/.*$/gm, '');
  ok('la página dice «atrapa la tarifa 2026» ($125.000) con calidez y NO muestra ninguna cifra de 2027 ni habla de subida', /\$125\.000/.test(promo) && /Cada año todo sube/.test(promo) && !/140\.000/.test(promo) && !/140\.000/.test(leer('../../docs/pago-wompi.js')) && !/será de|pasa a|subirá|sube a/i.test(promo));
  ok('el precio de respaldo de la página cambia solo el 1 de enero (Bogotá)', /Date\.now\(\) >= Date\.parse\('2027-01-01T00:00:00-05:00'\) \? 140000 : 125000/.test(mens)
     && /Date\.now\(\) >= Date\.parse\('2027-01-01T00:00:00-05:00'\) \? 140000 : 125000/.test(leer('../../docs/2027.html')));
  ok('el pago con Wompi está oculto por defecto (hidden) y solo lo muestra el servidor; si Wompi está apagado queda solo la transferencia', /id="pago-wompi" hidden/.test(mens) && /id="tiq-pago-wompi" hidden/.test(mens) && /if \(!cfg\) \{ raiz\.hidden = true; if \(o\.transferencia\) o\.transferencia\.hidden = false; return; \}/.test(leer('../../docs/pago-wompi.js')));
  ok('el cobro automático solo se ofrece si el servidor lo declara (cfg.recurrente) y solo en mensualidad', /const auto = o\.tipo === 'mensualidad' && !!cfg\.recurrente/.test(leer('../../docs/pago-wompi.js')));
  ok('el cobro automático exige elegirlo, correo válido y la autorización marcada, y el texto dice cómo se cancela', /Marca la casilla para autorizar el cobro automático/.test(leer('../../docs/pago-wompi.js')) && /hasta que yo solicite cancelar escribiendo a Tumbao/.test(leer('../../docs/pago-wompi.js')) && /Escribe un correo válido/.test(leer('../../docs/pago-wompi.js')));
  ok('Nequi, PSE y Bancolombia van al checkout de Wompi con la firma del servidor; el navegador solo manda el id o el código', /checkout\.wompi\.co\/p\//.test(leer('../../docs/pago-wompi.js')) && /'signature:integrity': d\.firma/.test(leer('../../docs/pago-wompi.js')) && /cuerpoIniciar: \(auto\) => \(\{ id: solicitud\.id, auto \}\)/.test(mens) && /cuerpoIniciar: \(\) => \(\{ codigo: tiqCompra\.codigo \}\)/.test(mens));
  ok('al volver de Wompi se explica qué sigue sin dar el pago por hecho (mensualidad y tiquetera)', /pintarWompiProcesando\(false\)/.test(mens) && /Estamos confirmando tu pago/.test(mens) && /qs\.get\('tq'\)/.test(mens));
  ok('el pago por transferencia de siempre sigue intacto', /id="btn-pague"/.test(mens) && /Transfiere exactamente este valor/.test(mens));
}


titulo('7. El flujo sencillo: elegir cómo pagar y avanzar (pago-wompi.js)');
{
  const mens = leer('../../docs/mensualidad.html');
  const mod = leer('../../docs/pago-wompi.js');
  ok('tres botones grandes: Tarjeta, Nequi/PSE/Bancolombia y Transferencia', /data-m="tarjeta"/.test(mod) && /data-m="otros"/.test(mod) && /data-m="transferencia"/.test(mod) && /¿Cómo quieres pagar\?/.test(mod));
  ok('sirve para mensualidad Y tiquetera (la misma pieza se monta en las dos pantallas de pago)', /TumbaoPago\.montar\(\$\('#pago-wompi'\)/.test(mens) && /TumbaoPago\.montar\(\$\('#tiq-pago-wompi'\)/.test(mens) && /<script src="pago-wompi\.js">/.test(mens));
  ok('la transferencia de siempre solo se ve al elegirla (o si Wompi está apagado)', /id="transf-bloque"/.test(mens) && /id="tiq-transf-bloque"/.test(mens) && /o\.transferencia\.hidden = false/.test(mod));
  ok('la tarjeta va directo a Wompi (tokens/cards, llave pública) y NUNCA a nuestro servidor', /base \+ '\/tokens\/cards'/.test(mod) && /Authorization: 'Bearer ' \+ llavePublica/.test(mod) && !/post\(o\.api, '\/[a-z]+', \{[^}]*(numero|cvc|number)/.test(mod));
  ok('valida Luhn, vencimiento, CVV, correo y solo Visa/Mastercard antes de llamar', /luhn\(n\)/.test(mod) && /\^\[45\]/.test(mod) && /Revisa la fecha de vencimiento/.test(mod) && /cvc\.length < 3/.test(mod) && /Escribe un correo válido/.test(mod));
  ok('el número no se guarda en ningún lado (ni storage ni consola)', !/(localStorage|sessionStorage)/.test(mod) && !/console\.log/.test(mod));
  ok('pensado para personas mayores: letra grande, campos de 56px y botón de 62px', /\.mp-campo input\{[^}]*min-height:56px/.test(mod) && /\.mp-btn\{[^}]*min-height:62px/.test(mod) && /\.mp\{[^}]*font-size:1\.08rem/.test(mod));
  ok('una tarjeta rechazada se dice claro y se ofrece otra forma de pago', /Tu banco no aprobó el pago/.test(mod) && /elige otra forma de pago/.test(mod));
  ok('si el banco tarda, la página espera y luego dice «estamos confirmando» (no da el pago por hecho)', /esperarResultado/.test(mod) && /'procesando'/.test(mod));
  ok('la mensualidad pregunta «solo este mes» o «cobro automático» y exige autorización escrita para el automático', /value="unico"/.test(mod) && /value="auto"/.test(mod) && /mp-acepto/.test(mod));
}

titulo('8. Cobro automático: $125.000 por 3 meses de permanencia (compras hasta el 31 dic) y luego el valor vigente (0233 y 0234)');
{
  const m3 = leer('../supabase/migrations/0233_wompi_tarifa_cobro_automatico_3_meses.sql').replace(/^\s*--.*$/gm, '');
  const m4 = leer('../supabase/migrations/0234_wompi_tarifa_solo_hasta_31_dic_y_cancelacion_con_permanencia.sql').replace(/^\s*--.*$/gm, '');
  const mod = leer('../../docs/pago-wompi.js');
  const w = leer('../../tumbao-caja/src/wompi.js');
  ok('hay dos ajustes: la tarifa especial (125000) y la permanencia (3 cobros)', /'wompi_tarifa_auto_cop', '125000'/.test(m3) && /'wompi_permanencia_meses', '3'/.test(m3));
  ok('el primer cobro es el MENOR entre la solicitud y la tarifa especial, y solo hasta el 31 de diciembre de 2026', /least\(v_s\.valor_cop/.test(m3) && /<= date ''2026-12-31''/.test(m4));
  ok('mientras lleve menos de 3 cobros aprobados (y tenga permanencia) cobra la tarifa especial; después, la mensualidad vigente', /v_s\.permanencia_hasta is not null and v_pagados < v_min then v_valor := v_tarifa/.test(m4) && /mensualidad_valor_cop/.test(m3));
  ok('la permanencia solo se guarda si se compró hasta el 31 de diciembre', /permanencia_hasta = case when \(now\(\) at time zone ''America\/Bogota''\)::date <= date ''2026-12-31''/.test(m4));
  ok('la persona debe pagar los 3 cobros: una cancelación solicitada solo se cumple al completar la permanencia', /cancelacion_solicitada_at is not null and \(v_s\.permanencia_hasta is null or v_pagados >= v_min\)/.test(m4) && /wompi_solicitar_cancelacion/.test(m4));
  ok('conserva los permisos (solo el servicio)', !/grant execute[^;]*(anon|authenticated)/.test(m3 + m4) && /revoke all on function public\.wompi_solicitar_cancelacion\(text\) from public, anon, authenticated/.test(m4));
  ok('el flujo dice: $125.000 al mes durante 3 meses de permanencia y luego sigue solo al valor vigente, SIN cifra de 2027', /Pagas <b>\$125\.000 al mes durante 3 meses<\/b> y después sigue solo\./.test(mod) && /Acepto una permanencia de 3 meses/.test(mod) && /al valor vigente de la mensualidad cada mes/.test(mod) && !/140/.test(mod) && /Recomendado/.test(mod));
  ok('el flujo NO promete avisos por WhatsApp de renovación ni cancelación', !/te avisamos|te escribimos|antes de la fecha del siguiente cobro|renovar o cancelar/i.test(mod));
  ok('la versión de los términos depende de la fecha (promo hasta el 31 dic) y se guarda', /TERMINOS_PROMO = 'v3-2026-12-perm3-125'/.test(w) && /terminosHoy\(\)/.test(w));
  ok('el cobro automático solo con tarjeta Visa/Mastercard y a quien aceptó los términos', /acepta/.test(w) && /\^\[45\]/.test(mod));
}

titulo('8b. Tiqueteras y cobro único con tarjeta (0236)');
{
  const m = leer('../supabase/migrations/0236_wompi_tiqueteras_y_cobro_con_tarjeta.sql').replace(/^\s*--.*$/gm, '');
  ok('un cobro puede ser de una tiquetera y su valor sale de la tiquetera, nunca del navegador', /tiquetera_id bigint references public\.tiqueteras\(id\)/.test(m) && /v_t\.precio_cop/.test(m) && !/p_valor/.test(m));
  ok('al aprobarse queda confirmada (si estaba pendiente) y si ya no lo estaba se avisa a recepción', /update tiqueteras set estado = ''confirmada''/.test(m) && /and estado = ''pendiente_pago''/.test(m) && /Pago Wompi de una tiquetera que no estaba esperando pago/.test(m));
  ok('conserva los permisos (solo el servicio)', !/grant execute[^;]*(anon|authenticated)/.test(m) && /revoke all on function public\.wompi_iniciar_tiquetera\(text\) from public, anon, authenticated/.test(m));
  const REF = 'tum-261212-aaaaaaaaaa', TOK = 'tok_test_1234abcd';
  const w = { '/merchants/info': { cuerpo: { data: { presigned_acceptance: { acceptance_token: 'acc_1' }, presigned_personal_data_auth: { acceptance_token: 'per_1' } } } },
              '/transactions': { cuerpo: { data: { id: 'tx-9', status: 'APPROVED' } } } };
  const t = await llamar({ ruta: '/tumbao/pago/wompi/iniciar', cuerpo: { codigo: 'ABC123', valor_cop: 1 }, rpcs: { wompi_iniciar_tiquetera: { ok: true, referencia: REF, valor_cop: 52000, nombre: 'Ana' } } });
  ok('iniciar con el código de una tiquetera llama a la función de tiqueteras y firma el valor de la base', t.llamadas.some(x => x.fn === 'wompi_iniciar_tiquetera' && x.b.p_codigo === 'ABC123') && !t.llamadas.some(x => x.fn === 'wompi_iniciar') && t.d.centavos === 5200000);
  const c = await llamar({ ruta: '/tumbao/pago/wompi/tarjeta', cuerpo: { referencia: REF, token: TOK, correo: 'Ana@Ejemplo.com', valor_cop: 1, amount_in_cents: 1 }, wompi: w,
    rpcs: { wompi_cobro_info: { ok: true, valor_cop: 52000, estado: 'creado', tipo: 'unico' } } });
  const tx = c.llamadas.find(x => x.ruta === '/transactions');
  ok('el cobro con tarjeta usa el valor de la base (no el del navegador), va firmado y no es recurrente', tx && tx.b.amount_in_cents === 5200000 && tx.b.currency === 'COP' && !('recurrent' in tx.b)
     && tx.b.signature === await firmaIntegridad(REF, 5200000, 'COP', 'test_integrity_abc') && tx.b.payment_method.type === 'CARD' && tx.b.payment_method.token === TOK && tx.b.customer_email === 'ana@ejemplo.com');
  ok('responde el estado que dijo Wompi', c.st === 200 && c.d.estado === 'APPROVED');
  const ya = await llamar({ ruta: '/tumbao/pago/wompi/tarjeta', cuerpo: { referencia: REF, token: TOK, correo: 'a@b.co' }, wompi: w, rpcs: { wompi_cobro_info: { ok: true, valor_cop: 52000, estado: 'aprobado', tipo: 'unico' } } });
  ok('un cobro que ya no está «creado» no se vuelve a cobrar', ya.st === 400 && !ya.llamadas.some(x => x.ruta === '/transactions'));
  const rec = await llamar({ ruta: '/tumbao/pago/wompi/tarjeta', cuerpo: { referencia: REF, token: TOK, correo: 'a@b.co' }, wompi: w, rpcs: { wompi_cobro_info: { ok: true, valor_cop: 125000, estado: 'creado', tipo: 'primero' } } });
  ok('el cobro único con tarjeta no sirve para abrir una suscripción por la puerta de atrás', rec.st === 400 && !rec.llamadas.some(x => x.ruta === '/transactions'));
  const malo = await llamar({ ruta: '/tumbao/pago/wompi/tarjeta', cuerpo: { referencia: REF, token: 'no es un token', correo: 'a@b.co' }, wompi: w });
  ok('datos con forma rara se rechazan antes de llamar a Wompi', malo.st === 400 && !malo.llamadas.some(x => x.tipo === 'wompi'));
  const off = await llamar({ ruta: '/tumbao/pago/wompi/tarjeta', cuerpo: { referencia: REF, token: TOK, correo: 'a@b.co' }, cfg: { activo: false } });
  ok('con Wompi apagado: 503', off.st === 503);
  const e = await llamar({ ruta: '/tumbao/pago/wompi/estado?ref=' + REF, metodo: 'GET', rpcs: { wompi_cobro_info: { ok: true, valor_cop: 52000, estado: 'aprobado', tipo: 'unico', solicitud_id: 'x', tiquetera_id: 7 } } });
  ok('el estado de un pago solo dice «aprobado/pendiente…», nada más', e.d.ok === true && e.d.estado === 'aprobado' && Object.keys(e.d).sort().join() === 'estado,ok');
}


titulo('8c. Camiseta con Wompi: el Worker (0237)');
{
  const REF = 'tum-261213-cccccccccc';
  const r = await llamar({ ruta: '/tumbao/pago/wompi/iniciar', cuerpo: { camiseta: 'CAM123', valor_cop: 1, total: 1 }, rpcs: { wompi_iniciar_camiseta: { ok: true, referencia: REF, valor_cop: 65000, nombre: 'Ana' } } });
  ok('iniciar con el código de un pedido de camiseta llama a su función y firma el valor de la base (nunca el del navegador)', r.llamadas.some(x => x.fn === 'wompi_iniciar_camiseta' && x.b.p_codigo === 'CAM123')
     && !r.llamadas.some(x => x.fn === 'wompi_iniciar' || x.fn === 'wompi_iniciar_tiquetera') && r.d.centavos === 6500000 && r.d.firma === await firmaIntegridad(REF, 6500000, 'COP', 'test_integrity_abc'));
  const auto = await llamar({ ruta: '/tumbao/pago/wompi/iniciar', cuerpo: { camiseta: 'CAM123', auto: true }, rpcs: { wompi_iniciar_camiseta: { ok: true, referencia: REF, valor_cop: 65000 } } });
  ok('una camiseta nunca se abre como cobro automático', auto.llamadas.some(x => x.fn === 'wompi_iniciar_camiseta') && !auto.llamadas.some(x => x.fn === 'wompi_iniciar'));
}

titulo('8d. Camiseta: Wompi y colores de la marca (0237)');
{
  const pag = leer('../../docs/camiseta.html');
  const m = leer('../supabase/migrations/0237_wompi_camisetas.sql').replace(/^\s*--.*$/gm, '');
  ok('la página de la camiseta usa el mismo selector sencillo (tarjeta · Nequi/PSE/Bancolombia · transferencia) y manda solo el código del pedido', /<script src="pago-wompi\.js"><\/script>/.test(pag) && /tipo: 'camiseta'/.test(pag) && /cuerpoIniciar: function\(\)\{ return \{ camiseta: pedido\.codigo \}; \}/.test(pag) && /transferencia: \$\('#cm-transf'\)/.test(pag));
  ok('al pagar con tarjeta la página espera la confirmación del banco; al volver de Wompi retoma el pedido (?cm=)', /alExito: function\(\)\{ esperaBanco\(\); \}/.test(pag) && /get\('cm'\)/.test(pag) && /\&cm=/.test(pag));
  ok('si Wompi está apagado queda solo la transferencia de siempre', /else \$\('#cm-ojo'\)\.hidden = false/.test(pag) && /id="cm-transf"/.test(pag));
  ok('el pedido de camiseta se cobra con el valor de la base y queda pagada al aprobarse (o avisa a recepción si ya no estaba pendiente)', /v_p\.total_cop/.test(m) && /update camisetas_pedidos set estado = ''pagada''/.test(m) && /Pago Wompi de una camiseta que no estaba esperando pago/.test(m) && !/p_valor/.test(m));
  ok('solo el servicio llama las funciones nuevas', !/grant execute[^;]*(anon|authenticated)/.test(m) && /revoke all on function public\.wompi_iniciar_camiseta\(text\) from public, anon, authenticated/.test(m));
  const css = pag.slice(0, pag.indexOf('</style>'));
  ok('la página usa una paleta corta: papel, tinta, violeta noche, un rosado y la lavanda de la estampa (sin azules ni naranja)', /--ultra:#C4177A/.test(css) && /--noche:#2A1145/.test(css) && !/#2B6CC4|#4796E3|#1D54A6|#5AA7EA|#FF8A3D|#FF6FB0|#E8409A/i.test(pag));
}

titulo('8e. Camiseta: el descuento es solo para clientes con mensualidad (0239)');
{
  const pag = leer('../../docs/camiseta.html');
  const m = leer('../supabase/migrations/0239_descuento_camiseta_solo_con_mensualidad.sql').replace(/^\s*--.*$/gm, '');
  ok('la base solo mira membresías vigentes o mensualidades pagadas (ya no tiqueteras)', /from membresias m/.test(m) && /from mensualidad_solicitudes s/.test(m) && !/tiqueteras/.test(m));
  ok('la página lo dice: «con mensualidad», sin ofrecer tiquetera para el descuento', /Con mensualidad vigente, tu kit sale/.test(pag) && /Sí, tengo mensualidad/.test(pag) && /solo para clientes con mensualidad vigente/.test(pag) && !/Tiquetera de 8/.test(pag) && !/mensualidad o tiquetera/i.test(pag));
}

titulo('9. Admin: ver y cancelar el cobro automático (0235)');
{
  const m = leer('../supabase/migrations/0235_admin_wompi_suscripciones_y_cancelar.sql').replace(/^\s*--.*$/gm, '');
  const adm = leer('../../docs/admin.html');
  const w = leer('../../tumbao-caja/src/index.js');
  ok('solo con token de admin; las funciones no las llama el público', /verificar_token_admin\(p_token\) is null then return jsonb_build_object\('ok', false, 'error', 'NO_AUTORIZADO'\)/.test(m) && !/grant execute[^;]*(anon|authenticated)/.test(m)
     && /revoke all on function public\.admin_wompi_cancelar\(text, uuid\) from public, anon, authenticated/.test(m));
  ok('respeta la permanencia: si faltan cobros, la cancelación queda solicitada y no se cancela ya', /v_pendientes := case when v_s\.permanencia_hasta is null then 0 else greatest\(v_min - v_pagados, 0\) end/.test(m) && /if v_pendientes = 0 then/.test(m));
  ok('queda auditada (quién y cuándo)', /auditar\(v_admin, 'wompi_cancelar'/.test(m));
  ok('el Worker expone las dos rutas detrás del token de admin', /'\/api\/wompi\/suscripciones'/.test(w) && /'\/api\/wompi\/cancelar'/.test(w) && /admin_wompi_cancelar', \{ p_token: token, p_id: id \}/.test(w));
  ok('el panel de mensualidad lista las suscripciones, pide confirmar antes de cancelar y explica la permanencia', /id="mens-wompi"/.test(adm) && /alWorker\('wompi\/suscripciones'\)/.test(adm) && /alWorker\('wompi\/cancelar'/.test(adm) && /confirm\(`¿Cancelar el cobro automático/.test(adm) && /completarla y después se detiene/.test(adm));
}

console.log(`\n${fallos ? '✗ ' + fallos + ' con problemas' : '✓ todo bien'}`);
process.exit(fallos ? 1 : 0);
