/**
 * Wompi (PSE, tarjeta, Nequi) y cobro automático mensual — 8 dic 2026.
 *
 * NACE APAGADO. Se enciende con ajustes.wompi_activo = 'encendido' (y wompi_recurrente para el cobro automático) y con estos cuatro
 * secretos del Worker, que Damián saca del panel de Wompi (Desarrolladores):
 *   WOMPI_PUBLIC_KEY       pub_test_… / pub_prod_…
 *   WOMPI_PRIVATE_KEY      prv_test_… / prv_prod_…        (solo backend: crea fuentes de pago y cobra)
 *   WOMPI_INTEGRITY_SECRET test_integrity_… / prod_integrity_…   (firma de cada cobro)
 *   WOMPI_EVENTS_SECRET    test_events_… / prod_events_…         (verifica los avisos de Wompi)
 * Cada ambiente usa sus propias llaves: si wompi_ambiente = 'produccion' con llaves de prueba (o al revés), se apaga solo.
 *
 * Lo que se hizo según la documentación de Wompi (docs.wompi.co/docs/colombia, leída el 8 dic 2026):
 *   · firma de integridad: SHA-256 de referencia + monto en centavos + moneda + secreto de integridad;
 *   · aviso (webhook): SHA-256 de los valores de signature.properties, en orden, + timestamp + secreto de eventos;
 *   · cobro recurrente: fuente de pago (POST /payment_sources, llave privada, con los tokens de aceptación) y luego
 *     POST /transactions con payment_source_id y recurrent: true.
 * LO QUE HAY QUE PROBAR EN SANDBOX ANTES DE ENCENDER (la documentación se contradice o calla en estos puntos):
 *   1. si POST /transactions con payment_source_id pide acceptance_token y signature (aquí se mandan los dos);
 *   2. que el widget de tokenización de tarjeta devuelva el token y la página lo reciba (tumbao-pago-wompi en mensualidad.html);
 *   3. la URL base vigente (sandbox.wompi.co/v1 y production.wompi.co/v1 según la página de ambientes);
 *   4. Nequi y cuenta Bancolombia como fuentes de pago: la base ya los admite, la página todavía no los ofrece.
 */

const ENC = new TextEncoder();

export async function sha256Hex(texto) {
  const b = await crypto.subtle.digest('SHA-256', ENC.encode(texto));
  return [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, '0')).join('');
}

/** Firma de integridad de un cobro. El monto va en CENTAVOS (125000 pesos = 12500000). */
export function firmaIntegridad(referencia, centavos, moneda, secreto) {
  return sha256Hex(`${referencia}${centavos}${moneda}${secreto}`);
}

function valorEn(obj, ruta) {
  return String(ruta).split('.').reduce((o, k) => (o == null ? undefined : o[k]), obj);
}

/** El checksum que Wompi debió calcular para este aviso. Las propiedades vienen en el propio aviso: no se fijan en el código. */
export async function checksumEvento(evento, secreto) {
  const props = (evento && evento.signature && evento.signature.properties) || [];
  const cadena = props.map((p) => { const v = valorEn(evento.data, p); return v == null ? '' : String(v); }).join('')
    + String(evento.timestamp) + secreto;
  return sha256Hex(cadena);
}

function igualesSinMayusculas(a, b) {
  a = String(a || '').toLowerCase(); b = String(b || '').toLowerCase();
  if (a.length !== b.length || !a) return false;
  let d = 0;
  for (let i = 0; i < a.length; i++) d |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return d === 0;
}

/** Un aviso solo vale si su checksum coincide con el calculado con NUESTRO secreto (y con la cabecera, si vino). */
export async function eventoValido(evento, cabecera, secreto) {
  if (!evento || !evento.signature || !evento.signature.checksum || !secreto) return false;
  const calculado = await checksumEvento(evento, secreto);
  if (!igualesSinMayusculas(calculado, evento.signature.checksum)) return false;
  return !cabecera || igualesSinMayusculas(calculado, cabecera);
}

export const urlBase = (ambiente) => (ambiente === 'produccion' ? 'https://production.wompi.co/v1' : 'https://sandbox.wompi.co/v1');

export function llavesListas(env) {
  return !!(env.WOMPI_PUBLIC_KEY && env.WOMPI_PRIVATE_KEY && env.WOMPI_INTEGRITY_SECRET && env.WOMPI_EVENTS_SECRET);
}

/** Las llaves tienen que ser del mismo ambiente que dice la base (prueba con prueba, producción con producción). */
export function ambienteCoherente(env, ambiente) {
  const pref = ambiente === 'produccion' ? 'prod' : 'test';
  const otro = ambiente === 'produccion' ? 'test' : 'prod';
  const pub = String(env.WOMPI_PUBLIC_KEY || ''), prv = String(env.WOMPI_PRIVATE_KEY || '');
  return pub.startsWith(`pub_${pref}_`) && prv.startsWith(`prv_${pref}_`) && !pub.includes(`_${otro}_`) && !prv.includes(`_${otro}_`);
}

/** Qué está realmente disponible: lo que dice la base Y que las llaves estén y sean del ambiente correcto. */
export function disponible(env, cfg) {
  const c = cfg || {};
  const listo = !!c.activo && llavesListas(env) && ambienteCoherente(env, c.ambiente);
  const r = { activo: listo, recurrente: listo && !!c.recurrente, ambiente: c.ambiente || 'sandbox' };
  // Solo cuando la base la tiene encendida y algo falla: dice QUÉ falta (nombres, nunca valores) para poder corregirlo.
  if (c.activo && !listo) {
    r.faltan = ['WOMPI_PUBLIC_KEY', 'WOMPI_PRIVATE_KEY', 'WOMPI_INTEGRITY_SECRET', 'WOMPI_EVENTS_SECRET'].filter((k) => !env[k]);
    if (!r.faltan.length) r.ambiente_incoherente = true;
  }
  return r;
}

async function api(base, ruta, { metodo = 'GET', llave, cuerpo, cabeceras = {} } = {}) {
  const r = await fetch(base + ruta, {
    method: metodo,
    headers: { 'Content-Type': 'application/json', ...(llave ? { Authorization: `Bearer ${llave}` } : {}), ...cabeceras },
    body: cuerpo ? JSON.stringify(cuerpo) : undefined,
  });
  const texto = await r.text();
  let json = {};
  try { json = JSON.parse(texto); } catch (_) {}
  return { status: r.status, json };
}

/** Los dos tokens de aceptación (política de privacidad y tratamiento de datos) que Wompi exige en fuentes y cobros. */
export async function tokensDeAceptacion(env, base) {
  const r = await api(base, '/merchants/info', { cabeceras: { 'x-merchant-public-key': env.WOMPI_PUBLIC_KEY } });
  const d = r.json && r.json.data;
  const a = d && d.presigned_acceptance && d.presigned_acceptance.acceptance_token;
  const p = d && d.presigned_personal_data_auth && d.presigned_personal_data_auth.acceptance_token;
  if (r.status !== 200 || !a || !p) throw new Error(`wompi aceptacion ${r.status}`);
  return { acceptance_token: a, accept_personal_auth: p };
}

/** Guarda el medio de pago (hoy, tarjeta tokenizada) para poder cobrar cada mes sin que la persona intervenga. */
export async function crearFuente(env, base, { token, correo }) {
  const acc = await tokensDeAceptacion(env, base);
  const r = await api(base, '/payment_sources', {
    metodo: 'POST', llave: env.WOMPI_PRIVATE_KEY,
    cuerpo: { type: 'CARD', token, customer_email: correo, ...acc },
  });
  const d = r.json && r.json.data;
  if (!(r.status >= 200 && r.status < 300) || !d || d.status !== 'AVAILABLE' || !d.id) throw new Error(`wompi fuente ${r.status}`);
  return { id: d.id, acc };
}

/** Un cobro contra una fuente de pago guardada. `recurrent: true` = cobros periódicos del mismo monto (la mensualidad). */
export async function cobrarConFuente(env, base, { referencia, valorCop, correo, fuenteId, acc }) {
  const centavos = Math.round(valorCop * 100);
  const aceptacion = acc || await tokensDeAceptacion(env, base);
  const r = await api(base, '/transactions', {
    metodo: 'POST', llave: env.WOMPI_PRIVATE_KEY,
    cuerpo: {
      ...aceptacion,
      amount_in_cents: centavos, currency: 'COP', customer_email: correo, reference: referencia,
      signature: await firmaIntegridad(referencia, centavos, 'COP', env.WOMPI_INTEGRITY_SECRET),
      payment_source_id: fuenteId, payment_method: { installments: 1 }, recurrent: true,
    },
  });
  const d = r.json && r.json.data;
  if (!(r.status >= 200 && r.status < 300) || !d) throw new Error(`wompi cobro ${r.status}`);
  return { id: d.id, estado: d.status };
}

/** Cobro único con una tarjeta tokenizada en el navegador (sin guardar la tarjeta ni cobrar de nuevo después). */
export async function cobrarConTarjeta(env, base, { referencia, valorCop, correo, token }) {
  const centavos = Math.round(valorCop * 100);
  const acc = await tokensDeAceptacion(env, base);
  const r = await api(base, '/transactions', {
    metodo: 'POST', llave: env.WOMPI_PRIVATE_KEY,
    cuerpo: {
      ...acc,
      amount_in_cents: centavos, currency: 'COP', customer_email: correo, reference: referencia,
      signature: await firmaIntegridad(referencia, centavos, 'COP', env.WOMPI_INTEGRITY_SECRET),
      payment_method: { type: 'CARD', token, installments: 1 },
    },
  });
  const d = r.json && r.json.data;
  if (!(r.status >= 200 && r.status < 300) || !d) throw new Error(`wompi tarjeta ${r.status}`);
  return { id: d.id, estado: d.status };
}

// v3 (12 dic 2026): hasta el 31 de diciembre de 2026, tarifa especial de $125.000 por 3 cobros de permanencia obligatoria y después el valor vigente
// automático; desde el 1 de enero de 2027, cobro automático al valor vigente. Cambia si cambia el texto de la página.
const TERMINOS_PROMO = 'v3-2026-12-perm3-125';
const terminosHoy = () => (Date.now() < Date.parse('2027-01-01T00:00:00-05:00') ? TERMINOS_PROMO : 'v3-auto-vigente');
export const VERSION_TERMINOS = TERMINOS_PROMO;

/**
 * Las rutas de Wompi que cuelgan de /tumbao/pago/wompi/*. Devuelve null si la ruta no es de aquí.
 * `d` trae las herramientas del Worker (rpc, json, txt) para no importar index.js.
 */
export async function rutaPagina(request, env, ruta, metodo, b, origen, d) {
  const { rpc, json, txt } = d;
  if (ruta === '/tumbao/pago/wompi/config' && metodo === 'GET') {
    const cfg = await rpc(env, 'wompi_config', {}).catch(() => null);
    const disp = disponible(env, cfg);
    return json({ ok: true, ...disp, ...(disp.activo ? { public_key: env.WOMPI_PUBLIC_KEY, terminos: terminosHoy() } : {}) }, 200, origen);
  }

  if (ruta === '/tumbao/pago/wompi/iniciar' && metodo === 'POST') {
    const cfg = await rpc(env, 'wompi_config', {}).catch(() => null);
    const disp = disponible(env, cfg);
    if (!disp.activo) return json({ ok: false, error: 'WOMPI_APAGADO', mensaje: 'El pago con tarjeta, PSE o Nequi todavía no está disponible.' }, 503, origen);
    const codigoTiq = txt(b.codigo, 20);       // tiquetera
    const codigoCam = txt(b.camiseta, 20);     // pedido de la camiseta (0237)
    const id = txt(b.id, 40);
    if (!codigoTiq && !codigoCam && !/^[0-9a-f-]{36}$/i.test(id)) return json({ ok: false, error: 'ID_INVALIDO' }, 400, origen);
    const auto = !codigoTiq && !codigoCam && (b.auto === true || b.auto === 'true');
    if (auto && !disp.recurrente) return json({ ok: false, error: 'RECURRENTE_APAGADO', mensaje: 'El cobro automático todavía no está disponible.' }, 503, origen);
    const r = codigoCam
      ? await rpc(env, 'wompi_iniciar_camiseta', { p_codigo: codigoCam })
      : codigoTiq
        ? await rpc(env, 'wompi_iniciar_tiquetera', { p_codigo: codigoTiq })
        : await rpc(env, 'wompi_iniciar', { p_solicitud: id, p_tipo: auto ? 'primero' : 'unico' });
    if (!r || !r.ok) return json({ ok: false, error: (r && r.error) || 'desconocido', mensaje: (r && r.mensaje) || 'No pudimos iniciar el pago.' }, 400, origen);
    const centavos = Math.round(r.valor_cop * 100);
    return json({
      ok: true, referencia: r.referencia, valor_cop: r.valor_cop, centavos, moneda: 'COP',
      firma: await firmaIntegridad(r.referencia, centavos, 'COP', env.WOMPI_INTEGRITY_SECRET),
      public_key: env.WOMPI_PUBLIC_KEY, auto, terminos: terminosHoy(),
    }, 200, origen);
  }

  // Cobro único con tarjeta desde la página (mensualidad o tiquetera): el navegador manda el token de la tarjeta; el valor sale de la base.
  if (ruta === '/tumbao/pago/wompi/tarjeta' && metodo === 'POST') {
    const cfg = await rpc(env, 'wompi_config', {}).catch(() => null);
    const disp = disponible(env, cfg);
    if (!disp.activo) return json({ ok: false, error: 'WOMPI_APAGADO', mensaje: 'El pago con tarjeta todavía no está disponible.' }, 503, origen);
    const referencia = txt(b.referencia, 60), token = txt(b.token, 120), correo = txt(b.correo, 120).toLowerCase();
    if (!/^tum-[0-9]{6}-[0-9a-f]{10}$/.test(referencia) || !/^tok_(test|prod)_[A-Za-z0-9_]+$/.test(token) || !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(correo)) {
      return json({ ok: false, error: 'DATOS_INVALIDOS', mensaje: 'Revisa tu correo y los datos de la tarjeta.' }, 400, origen);
    }
    const info = await rpc(env, 'wompi_cobro_info', { p_referencia: referencia }).catch(() => null);
    if (!info || !info.ok || info.tipo !== 'unico' || info.estado !== 'creado') {
      return json({ ok: false, error: 'COBRO_INVALIDO', mensaje: 'Este pago ya no se puede hacer. Vuelve a empezar.' }, 400, origen);
    }
    try {
      const tx = await cobrarConTarjeta(env, urlBase(disp.ambiente), { referencia, valorCop: info.valor_cop, correo, token });
      return json({ ok: true, estado: tx.estado, transaccion: tx.id }, 200, origen);
    } catch (e) {
      console.log('wompi tarjeta', e && e.message);
      return json({ ok: false, error: 'FALLA', mensaje: 'No pudimos completar el pago. No se te cobró nada; inténtalo de nuevo o elige otra forma de pago.' }, 502, origen);
    }
  }

  // Cómo va un pago (para que la página muestre «aprobado» sin recargar). Solo dice el estado de esa referencia.
  if (ruta === '/tumbao/pago/wompi/estado' && metodo === 'GET') {
    const referencia = txt(new URL(request.url).searchParams.get('ref') || '', 60);
    if (!/^tum-[0-9]{6}-[0-9a-f]{10}$/.test(referencia)) return json({ ok: false, error: 'DATOS_INVALIDOS' }, 400, origen);
    const info = await rpc(env, 'wompi_cobro_info', { p_referencia: referencia }).catch(() => null);
    return json({ ok: !!(info && info.ok), estado: info && info.estado }, 200, origen);
  }

  // La persona autorizó el cobro automático y el widget de Wompi devolvió el token de su tarjeta.
  if (ruta === '/tumbao/pago/wompi/suscribir' && metodo === 'POST') {
    const cfg = await rpc(env, 'wompi_config', {}).catch(() => null);
    const disp = disponible(env, cfg);
    if (!disp.recurrente) return json({ ok: false, error: 'RECURRENTE_APAGADO', mensaje: 'El cobro automático todavía no está disponible.' }, 503, origen);
    const referencia = txt(b.referencia, 60), token = txt(b.token, 120), correo = txt(b.correo, 120).toLowerCase();
    if (!(b.acepta === true || b.acepta === 'true')) return json({ ok: false, error: 'SIN_ACEPTACION', mensaje: 'Para el cobro automático hay que aceptar los términos.' }, 400, origen);
    if (!/^tum-[0-9]{6}-[0-9a-f]{10}$/.test(referencia) || !/^tok_(test|prod)_[A-Za-z0-9_]+$/.test(token)) {
      return json({ ok: false, error: 'DATOS_INVALIDOS' }, 400, origen);
    }
    try {
      const base = urlBase(disp.ambiente);
      const f = await crearFuente(env, base, { token, correo });
      const s = await rpc(env, 'wompi_suscribir', {
        p_referencia: referencia, p_payment_source_id: f.id, p_metodo: 'CARD', p_correo: correo,
        p_ip: request.headers.get('CF-Connecting-IP') || '', p_terminos: terminosHoy(),
      });
      if (!s || !s.ok) return json({ ok: false, error: (s && s.error) || 'desconocido', mensaje: 'No pudimos guardar tu autorización. Escríbenos por WhatsApp.' }, 400, origen);
      const tx = await cobrarConFuente(env, base, { referencia, valorCop: s.valor_cop, correo, fuenteId: f.id, acc: f.acc });
      return json({ ok: true, estado: 'procesando', transaccion: tx.id }, 200, origen);
    } catch (e) {
      console.log('wompi suscribir', e && e.message);
      return json({ ok: false, error: 'FALLA', mensaje: 'No pudimos completar el pago. No se te cobró nada; inténtalo de nuevo o escríbenos por WhatsApp.' }, 502, origen);
    }
  }
  return null;
}

/** El aviso de Wompi (webhook). Siempre se responde 200 a un aviso auténtico; uno falso se rechaza y no toca nada. */
export async function recibirEvento(request, env, origen, d) {
  const { rpc, json } = d;
  let evento = null;
  try { evento = await request.json(); } catch (_) {}
  const cfg = await rpc(env, 'wompi_config', {}).catch(() => null);
  if (!cfg || !cfg.activo || !env.WOMPI_EVENTS_SECRET) return json({ ok: true, ignorado: true }, 200, origen);
  if (!(await eventoValido(evento, request.headers.get('X-Event-Checksum'), env.WOMPI_EVENTS_SECRET))) {
    return json({ ok: false, error: 'FIRMA_INVALIDA' }, 401, origen);
  }
  const t = (evento.data && evento.data.transaction) || {};
  try {
    const r = await rpc(env, 'wompi_evento', {
      p_checksum: `${evento.signature.checksum}:${t.status || ''}`, p_tipo: evento.event || null, p_referencia: t.reference || null,
      p_estado: t.status || null, p_tx_id: t.id || null,
      p_valor_cop: Number.isFinite(Number(t.amount_in_cents)) ? Math.round(Number(t.amount_in_cents) / 100) : null,
      p_metodo: t.payment_method_type || null, p_datos: { event: evento.event, environment: evento.environment, transaction: t },
    });
    return json({ ok: true, accion: r && r.accion }, 200, origen);
  } catch (e) {
    // Wompi reintenta si no recibe 200; un fallo nuestro merece el reintento.
    console.log('wompi evento', e && e.message);
    return json({ ok: false, error: 'FALLA' }, 500, origen);
  }
}

/** Cobra las suscripciones que hoy tocan. No hace nada con el cobro automático apagado. */
export async function cobrarSuscripciones(env, d) {
  const { rpc } = d;
  const cfg = await rpc(env, 'wompi_config', {}).catch(() => null);
  const disp = disponible(env, cfg);
  if (!disp.recurrente) return { ok: true, activo: false };
  // Solo en horas de gente despierta: ni a medianoche ni de madrugada.
  const hora = Number(new Intl.DateTimeFormat('en-US', { timeZone: 'America/Bogota', hour: '2-digit', hour12: false }).format(d.ahora ? new Date(d.ahora) : new Date())) % 24;
  if (hora < 8 || hora >= 18) return { ok: true, activo: true, fuera_de_horario: true };
  const lista = await rpc(env, 'wompi_por_cobrar', {});
  const res = { ok: true, activo: true, tocaban: Array.isArray(lista) ? lista.length : 0, cobradas: 0, fallas: 0 };
  const base = urlBase(disp.ambiente);
  for (const s of Array.isArray(lista) ? lista : []) {
    try {
      const c = await rpc(env, 'wompi_cobro_recurrente', { p_suscripcion: s.id });
      if (!c || !c.ok) { res.fallas++; continue; }
      await cobrarConFuente(env, base, { referencia: c.referencia, valorCop: c.valor_cop, correo: c.correo, fuenteId: c.payment_source_id });
      res.cobradas++;
    } catch (e) {
      console.log('wompi cobrar', s.id, e && e.message);
      res.fallas++;
    }
  }
  return res;
}
