/**
 * Ingresos por transferencia anotados a mano: comprobante obligatorio y verificación al día siguiente con Timba (0228, 1 dic).
 *
 * Protege: que sin comprobante no se guarde una transferencia sin depósito, que Timba solo interprete (nunca el valor ni el día),
 * que lo que Tania confirma o niega llegue a la base tal cual, que lo que dice «no llegó» NO se anule solo y que el cierre lo cuente.
 *
 *   node ingresos-timba.test.mjs
 */
import { readFileSync } from 'node:fs';
import worker from '../../tumbao-caja/src/index.js';
import { INSTRUCCIONES_INGRESOS, leerRapido, interpretarIngresos, textoPreguntaIngresos, textoIngresosVerificados, lineaIngreso } from '../../tumbao-caja/src/ingresos.js';

let fallos = 0;
const ok = (n, c, extra = '') => { if (!c) fallos++; console.log(`${c ? '✓' : '✗'} ${n}${extra ? '  → ' + extra : ''}`); };
const titulo = t => console.log(`\n-- ${t} ${'-'.repeat(Math.max(0, 54 - t.length))}`);
const igual = (a, b) => JSON.stringify(a) === JSON.stringify(b);

titulo('1. Lo evidente se lee sin gastar una llamada al modelo');
{
  ok('«todas entraron» → todas sí', leerRapido('Todas entraron', 3).accion === 'todos_si');
  ok('«sí» y «ya» y «listo» → todas sí', ['sí', 'Ya entraron', 'listo', 'ok'].every(t => leerRapido(t, 3).accion === 'todos_si'));
  ok('«ninguna entró» y «no entró ninguna» → todas no', leerRapido('ninguna entró', 3).accion === 'todos_no' && leerRapido('no entró ninguna', 3).accion === 'todos_no');
  ok('«1 y 3 sí, 2 no» → por número', igual(leerRapido('1 y 3 sí, 2 no', 3).resultados.sort((a, b) => a.n - b.n),
     [{ n: 1, resultado: 'si' }, { n: 2, resultado: 'no' }, { n: 3, resultado: 'si' }]));
  ok('«1 si 2 no» sin comas también', igual(leerRapido('1 si 2 no', 2).resultados.sort((a, b) => a.n - b.n), [{ n: 1, resultado: 'si' }, { n: 2, resultado: 'no' }]));
  ok('un número fuera de la lista no se acepta (lo decide el modelo)', leerRapido('1 si 7 no', 3) === null);
  ok('un número contradicho no se acepta', leerRapido('2 si 2 no', 3) === null);
  ok('«sí» con un «no» dentro no pasa por «todas sí»', leerRapido('sí pero la 2 no', 3) === null);
  ok('una frase rara con números la decide el modelo', leerRapido('la segunda no llegó pero la 1 sí', 3) === null);
  ok('una pregunta cualquiera no se toma por respuesta', leerRapido('cuántas reservas hay hoy', 3) === null);
}

titulo('2. Lo que se acepta del modelo');
{
  ok('verificar con números válidos', igual(interpretarIngresos({ accion: 'verificar', resultados: [{ n: 1, resultado: 'si' }, { n: 2, resultado: 'no' }] }, 3),
     { accion: 'verificar', resultados: [{ n: 1, resultado: 'si' }, { n: 2, resultado: 'no' }] }));
  ok('todos_si se expande a toda la lista', igual(interpretarIngresos({ accion: 'todos_si' }, 3).resultados.map(r => r.n + r.resultado), ['1si', '2si', '3si']));
  ok('un número que no existe se ignora', igual(interpretarIngresos({ accion: 'verificar', resultados: [{ n: 9, resultado: 'si' }, { n: 1, resultado: 'no' }] }, 3).resultados, [{ n: 1, resultado: 'no' }]));
  ok('un resultado inventado no pasa', interpretarIngresos({ accion: 'verificar', resultados: [{ n: 1, resultado: 'quizás' }] }, 3).accion === 'aclarar');
  ok('si se contradice, se aclara y no se marca nada', interpretarIngresos({ accion: 'verificar', resultados: [{ n: 1, resultado: 'si' }, { n: 1, resultado: 'no' }] }, 3).accion === 'aclarar');
  ok('«luego» y «otra_cosa» se respetan', interpretarIngresos({ accion: 'luego' }, 3).accion === 'luego' && interpretarIngresos({ accion: 'otra_cosa' }, 3).accion === 'otra_cosa');
  ok('basura o JSON roto: se aclara, no se marca nada', interpretarIngresos(null, 3).accion === 'aclarar' && interpretarIngresos({ accion: 'borrar' }, 3).accion === 'aclarar');
  ok('el guion prohíbe marcar lo no confirmado y escribir montos', /NUNCA marques "si"/.test(INSTRUCCIONES_INGRESOS) && /NUNCA escribas montos/.test(INSTRUCCIONES_INGRESOS));
}

titulo('3. Qué se le dice a Tania');
{
  const items = [{ n: 1, valor_cop: 125000, concepto: 'mensualidad', dia: '30/11', comprobante: 'M04096718' }, { n: 2, valor_cop: 15000, concepto: 'clase_suelta', dia: '30/11', comprobante: null }];
  const p = textoPreguntaIngresos(items);
  ok('la lista dice número, valor, concepto, día y comprobante', /1\) \*\$125\.000\* · mensualidad · 30\/11 · comprobante M04096718/.test(p) && /2\) \*\$15\.000\* · clase suelta/.test(p), p);
  ok('explica cómo contestar', /todas entraron/.test(p) && /1 y 3 sí, 2 no/.test(p));
  ok('lineaIngreso no inventa comprobante', !/comprobante/.test(lineaIngreso(items[1])));
  const r1 = textoIngresosVerificados({ verificadas: 2, no_llegaron: 0, quedan: [] });
  ok('si todo quedó verificado, lo dice y felicita', /2 quedaron verificadas/.test(r1) && /Ya no queda nada/.test(r1), r1);
  const r2 = textoIngresosVerificados({ verificadas: 1, no_llegaron: 1, quedan: [items[1]] });
  ok('lo que no llegó se dice claro, se avisa a Damián y se muestra lo que falta', /1 quedó verificada/.test(r2) && /no llegó/.test(r2) && /recepción/.test(r2) && /Damián/.test(r2) && /Todavía me falta/.test(r2), r2);
}

titulo('4. La migración: comprobante obligatorio, verificación y nada se anula solo');
{
  const m = readFileSync(new URL('../supabase/migrations/0228_ingresos_a_mano_con_comprobante_y_verificacion_con_timba.sql', import.meta.url), 'utf8').replace(/^\s*--.*$/gm, '');
  ok('las filas nuevas por transferencia sin depósito nacen «pendiente» con su comprobante', /new\.pago_id is null[\s\S]{0,160}new\.verificacion := 'pendiente'/.test(m) && /new\.comprobante := nullif\(btrim\(coalesce\(new\.nota/.test(m));
  ok('los ajustes de conciliación no se marcan', /<> 'ajuste_conciliacion'/.test(m));
  ok('caja_registrar rechaza una transferencia sin depósito ni comprobante', /'COMPROBANTE_REQUERIDO'/.test(m) && /length\(btrim\(coalesce\(p_nota, ''''\)\)\) < 4/.test(m));
  ok('los estados válidos son solo pendiente, verificado y no_llego', /verificacion in \('pendiente', 'verificado', 'no_llego'\)/.test(m));
  ok('el cruce automático exige mismo valor, ±1 día y que nadie más reclamara ese aviso', /x\.valor_cop = r\.valor_cop/.test(m) && /between r\.dia - 1 and r\.dia \+ 1/.test(m)
     && /c\.pago_id = x\.id or c\.verificado_pago_id = x\.id/.test(m) && /not exists \(select 1 from reservas rs where rs\.pago_id = x\.id\)/.test(m));
  ok('Timba solo pregunta lo de días anteriores, de a 8, y no los domingos', /m\.dia < \(now\(\) at time zone 'America\/Bogota'\)::date/.test(m) && /ingresos_por_verificar_lista\(8\)/.test(m) && /isodow from v_hoy\) = 7/.test(m));
  ok('no abre otra pregunta si hay una de menos de 20 horas', /interval '20 hours'/.test(m));
  ok('la pregunta solo existe para el número de Tania y vence a los 3 días', /<> v_tania then return null/.test(m) && /interval '3 days' then return null/.test(m));
  ok('lo que Tania contesta solo toca filas de su pregunta abierta que sigan pendientes', /v_abierta -> 'ids'/.test(m) && /verificacion = 'pendiente' and not anulado for update/.test(m));
  ok('lo que Tania dice que sí queda «verificado» por tania; lo que dice que no, «no_llego»', /verificacion = 'verificado', verificado_at = now\(\), verificado_por = 'tania'/.test(m)
     && /verificacion = 'no_llego', verificado_at = now\(\), verificado_por = 'tania'/.test(m));
  ok('lo que no llegó NO se anula solo: se avisa a Damián', !/anulado = true/.test(m) && /nota_asistente\('⚠️ Ingreso anotado en caja que NO llegó al banco'/.test(m));
  ok('lo que Tania dice que no llegó se le manda a recepción para que valide con quien pagó', /perform nota_recepcion\(''⚠️ Plata anotada en caja que NO llegó al banco''/.test(m) && /escríbele o llama a quien pagó/.test(m));
  ok('y a recepción se le recuerda una vez al día mientras no se aclare', /ingresos-no-llego-recordar:/.test(m) && /verificacion = ''no_llego'' and not anulado and verificado_at < now\(\) - interval ''20 hours''/.test(m));
  ok('el valor sale de la caja: la función solo recibe números y «si/no»', /p_resultados jsonb/.test(m) && !/p_valor/.test(m));
  ok('el cierre suma lo sin verificar de días anteriores', /'sin_verificar_cop'/.test(m) && /'sin_verificar_n'/.test(m) && /'no_llego_n'/.test(m) && /m\.dia < v_dia/.test(m));
  ok('las funciones de Timba no las puede llamar el público', ['ingresos_verificar_auto()', 'ingresos_por_verificar_lista(int)', 'ingresos_preguntar_a_tania()', 'ingresos_pregunta_actual(text)', 'ingresos_verificar_timba(jsonb)', 'ingresos_saltar_timba()']
     .every(f => m.includes(`revoke all on function public.${f} from public, anon, authenticated`)));
  ok('corre a las 9:10 am hora de Bogotá, de lunes a sábado', /cron\.schedule\('tumbao-ingresos-tania', '10 14 \* \* 1-6'/.test(m));
  ok('solo aplica de hoy en adelante: no toca filas viejas', !/update public\.caja_movimientos set verificacion/.test(m) && !/update caja_movimientos set verificacion = 'pendiente'/.test(m));
}

titulo('5. El panel pide el comprobante y el cierre cuenta lo sin verificar');
{
  const a = readFileSync(new URL('../../docs/admin.html', import.meta.url), 'utf8');
  ok('sin comprobante (nota de 4+ letras) una transferencia sin depósito no se guarda', /cajaMedio === 'transferencia' && !cajaPago\s*&&\s*\(\$\('#modal-nota'\)\.value \|\| ''\)\.trim\(\)\.length < 4/.test(a));
  ok('el aviso del botón «No está en la lista» dice que el comprobante es obligatorio y que Timba lo verifica', /NÚMERO DEL COMPROBANTE/.test(a) && /Timba le pide a Tania/.test(a));
  ok('el cierre muestra lo de días anteriores sin verificar y lo que Tania dice que no llegó', /sin_verificar_cop/.test(a) && /de días anteriores sin verificar en el banco/.test(a) && /que Tania dice que NO llegó/.test(a));
}

titulo('6. La conversación de punta a punta (base y modelo simulados)');
const ENV = { SUPABASE_URL: 'https://sb.test', SUPABASE_SERVICE_KEY: 'k', WHATSAPP_TOKEN: 't', WHATSAPP_PHONE_ID: '111', WHATSAPP_WABA_ID: '222', OPENAI_API_KEY: 'o' };
const ITEMS = [
  { n: 1, id: 'I1', valor_cop: 125000, concepto: 'mensualidad', dia: '30/11', comprobante: 'M04096718' },
  { n: 2, id: 'I2', valor_cop: 125000, concepto: 'mensualidad', dia: '30/11', comprobante: 'M04092678' },
  { n: 3, id: 'I3', valor_cop: 15000, concepto: 'clase_suelta', dia: '28/11', comprobante: 'TRX998877' },
];
async function conversacion({ texto, modelo = null, abierta = true, verifica = { ok: true, verificadas: 3, no_llegaron: 0, quedan: [] }, salida = false }) {
  const rpcs = []; const enviados = []; let llamadasModelo = 0;
  const original = globalThis.fetch;
  globalThis.fetch = async (url, opc = {}) => {
    url = String(url);
    const res = (o, st = 200) => new Response(JSON.stringify(o), { status: st, headers: { 'content-type': 'application/json' } });
    if (url.startsWith('https://sb.test/rest/v1/rpc/')) {
      const fn = url.split('/rpc/')[1]; const b = opc.body ? JSON.parse(opc.body) : {};
      rpcs.push({ fn, b });
      if (fn === 'wa_tomar_mensaje') return res({ id: 7, telefono: '573006121806', tipo: 'text', texto, wa_msg_id: 'w1', historial: [] });
      if (fn === 'ingresos_pregunta_actual') return res(abierta ? { at: '2026-12-02T14:10:00Z', items: ITEMS } : null);
      if (fn === 'ingresos_verificar_timba') return res(verifica);
      if (fn === 'salida_pregunta_actual') return res(salida ? { id: 'S1', valor_cop: 60000, cuando: '20/10 14:03' } : null);
      return res({});
    }
    if (url.includes('api.openai.com/v1/responses')) { llamadasModelo++; return res({ output: [{ type: 'message', content: [{ type: 'output_text', text: JSON.stringify(modelo) }] }], output_text: JSON.stringify(modelo) }); }
    if (url.includes('/messages')) { enviados.push(JSON.parse(opc.body)); return res({ messages: [{ id: 'wamid.X' }] }); }
    return res({}, 404);
  };
  try {
    const r = await worker.fetch(new Request('https://w.test/wa/agente', { method: 'POST', body: JSON.stringify({ id: 7 }) }), ENV, { waitUntil() {} });
    return { rpcs, enviados, llamadasModelo, d: await r.json() };
  } finally { globalThis.fetch = original; }
}
const textoEnviado = (t) => t.enviados.map(e => e.text && e.text.body).filter(Boolean).join('\n---\n');
const verificacion = (t) => { const v = t.rpcs.find(r => r.fn === 'ingresos_verificar_timba'); return v && v.b.p_resultados; };
{
  const t = await conversacion({ texto: 'Todas entraron' });
  ok('«todas entraron» verifica las tres, sin gastar el modelo', igual(verificacion(t), [{ n: 1, resultado: 'si' }, { n: 2, resultado: 'si' }, { n: 3, resultado: 'si' }]) && t.llamadasModelo === 0);
  ok('responde confirmando y cierra el mensaje del agente', /3 quedaron verificadas/.test(textoEnviado(t)) && t.rpcs.some(r => r.fn === 'wa_cerrar_mensaje' && r.b.p_estado === 'respondido'), textoEnviado(t));
}
{
  const t = await conversacion({ texto: '1 y 3 sí, 2 no', verifica: { ok: true, verificadas: 2, no_llegaron: 1, quedan: [] } });
  ok('«1 y 3 sí, 2 no» manda exactamente eso a la base', igual(verificacion(t).sort((a, b) => a.n - b.n), [{ n: 1, resultado: 'si' }, { n: 2, resultado: 'no' }, { n: 3, resultado: 'si' }]));
  ok('NO manda ningún valor ni día: salen de la caja', !JSON.stringify(t.rpcs.find(r => r.fn === 'ingresos_verificar_timba').b).match(/valor|dia|125000/));
  ok('avisa lo que no llegó y que recepción va a validar', /no llegó/.test(textoEnviado(t)) && /recepción/.test(textoEnviado(t)));
  ok('nunca anula nada por su cuenta', !t.rpcs.some(r => /anular|caja_anular/.test(r.fn)));
}
{
  const t = await conversacion({ texto: 'la primera sí entró pero la otra no la veo', modelo: { accion: 'verificar', resultados: [{ n: 1, resultado: 'si' }, { n: 2, resultado: 'no' }] },
    verifica: { ok: true, verificadas: 1, no_llegaron: 1, quedan: [ITEMS[2]] } });
  ok('una frase libre la interpreta el modelo y se valida igual', t.llamadasModelo === 1 && igual(verificacion(t), [{ n: 1, resultado: 'si' }, { n: 2, resultado: 'no' }]));
  ok('si quedan pendientes, se los vuelve a mostrar', /Todavía me falta/.test(textoEnviado(t)) && /3\) \*\$15\.000\*/.test(textoEnviado(t)), textoEnviado(t));
}
{
  const t = await conversacion({ texto: 'la 9 sí', modelo: { accion: 'verificar', resultados: [{ n: 9, resultado: 'si' }] } });
  ok('un número que no está en la lista no marca nada: se le vuelve a preguntar', !verificacion(t) && /todas entraron/.test(textoEnviado(t)), textoEnviado(t));
}
{
  const t = await conversacion({ texto: 'luego' });
  ok('«luego» lo deja pendiente sin marcar nada', t.rpcs.some(r => r.fn === 'ingresos_saltar_timba') && !verificacion(t) && /Sin problema/.test(textoEnviado(t)));
}
{
  const t = await conversacion({ texto: 'hola' });
  ok('«hola» le vuelve a mostrar la lista', /125\.000/.test(textoEnviado(t)) && /M04096718/.test(textoEnviado(t)) && !verificacion(t));
}
{
  const t = await conversacion({ texto: 'cuantas reservas hay para clase de 5 pm ?', modelo: 'Hoy hay 2 reservas a las 5 pm' });
  ok('una consulta de otra cosa no se toma por respuesta y sigue al asistente general', !verificacion(t) && /Hoy hay 2 reservas/.test(textoEnviado(t)), textoEnviado(t));
}
{
  const t = await conversacion({ texto: 'todas entraron', verifica: { ok: false, error: 'SIN_PREGUNTA' } });
  ok('si la base rechaza, Tania lo sabe y queda pendiente', /No pude registrarlo/.test(textoEnviado(t)));
}
{
  const t = await conversacion({ texto: 'todas entraron', abierta: false });
  ok('sin pregunta abierta (o Timba apagado) el mensaje sigue su camino normal y NO se marca nada', !verificacion(t));
}
{
  const t = await conversacion({ texto: 'es de Nagle', abierta: true, modelo: { accion: 'otra_cosa' }, salida: true });
  ok('si Tania contesta algo que no es de ingresos y hay una salida abierta, la atiende la de salidas', !verificacion(t) && t.rpcs.some(r => r.fn === 'salida_pregunta_actual'));
}

console.log(`\n${fallos ? '✗ ' + fallos + ' con problemas' : '✓ todo bien'}`);
process.exit(fallos ? 1 : 0);
