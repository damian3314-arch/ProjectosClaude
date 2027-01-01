/**
 * Timba 22 dic 2026: personalidad («el amigo que todos quieren») con las barandas intactas, y las campañas calientes
 * (plantillas nuevas + migraciones 0250-0252). Solo lee archivos; no usa red ni base.   node timba-personalidad-campanas.test.mjs
 */
import { readFileSync } from 'node:fs';
import { INSTRUCCIONES_VENTAS, guardarRespuestaVentas } from '../../tumbao-caja/src/ventas.js';
import { INSTRUCCIONES_ASISTENTE, guardarRespuestaAsistente } from '../../tumbao-caja/src/asistente.js';

let fallos = 0;
const ok = (n, c, extra = '') => { if (!c) fallos++; console.log(`${c ? '✓' : '✗'} ${n}${extra ? '  → ' + extra : ''}`); };
const titulo = t => console.log(`\n-- ${t} ${'-'.repeat(Math.max(0, 54 - t.length))}`);
const leer = (p) => readFileSync(new URL(p, import.meta.url), 'utf8');
const index = leer('../../tumbao-caja/src/index.js');
const mig = (n) => leer(`../supabase/migrations/${n}`);

titulo('1. Personalidad en los dos prompts');
for (const [n, p] of [['ventas', INSTRUCCIONES_VENTAS], ['asistente', INSTRUCCIONES_ASISTENTE]]) {
  ok(`${n}: tiene la sección PERSONALIDAD DE TIMBA con ejemplos BUENO/MALO`, /PERSONALIDAD DE TIMBA/.test(p) && /BUENO:/.test(p) && /MALO:/.test(p));
  ok(`${n}: cálido, frases cortas, recuerda, celebra, una pregunta, invita sin presionar, emojis con moderación, cierra con el siguiente paso`,
     /CÁLIDO Y CERCANO/.test(p) && /FRASES CORTAS/.test(p) && /RECUERDAS/.test(p) && /CELEBRAS/.test(p) && /UNA PREGUNTA A LA VEZ/.test(p) && /INVITAS, NO PRESIONAS/.test(p) && /EMOJIS CON MODERACIÓN/.test(p) && /SABES CERRAR/.test(p));
  ok(`${n}: barandas intactas (sin 2027, sin descuentos, solo Bre-B y transferencia, sin débito automático ni tarjeta, Ley 2300)`,
     /jamás menciones valores de 2027/.test(p) && /no inventes descuentos/.test(p) && /SOLO por Bre-B o transferencia a Bancolombia/.test(p) && /NO existe débito automático, cobro automático ni pago con tarjeta/.test(p) && !/permanencia de 3 meses|activa el cobro automático|mensualidad con cobro automático/.test(p) && /Ley 2300/.test(p));
  ok(`${n}: no inventa recuerdos`, /jamás inventes un recuerdo/.test(p));
}
ok('asistente: sabe contestar a quien toca los botones de las campañas calientes (punto 10)', /Cuéntame cómo[\s\S]{0,400}Sí, arma mi plan/.test(INSTRUCCIONES_ASISTENTE) && /\n10\. /.test(INSTRUCCIONES_ASISTENTE));
const perfil = { precio_suelta: 15000, valor_mensualidad: 125000, paquetes_tiquetera: [{ clases: 8, precio_cop: 96000 }] };
ok('la baranda sigue frenando «promo», «descuento» y valores que no son de la base',
   !guardarRespuestaVentas('Tenemos una promo con descuento', perfil).ok && !guardarRespuestaVentas('Va a costar $140.000 en enero', perfil).ok && !guardarRespuestaAsistente('Va a costar $140.000 en enero', { perfil }).ok);
ok('y deja pasar la voz buena (un emoji, una pregunta, el enlace de la página)', guardarRespuestaVentas('¡Hola, Laura! 🧡 La mensualidad vale $125.000. ¿En qué horario te queda mejor? tumbaobaila.com/mensualidad', perfil).ok);
ok('el enlace de reprogramar (que los prompts mandan decir) ya no lo frena la baranda', guardarRespuestaVentas('Reprograma en https://tumbaobaila.com/reprogramar 💛', perfil).ok && guardarRespuestaAsistente('Reprograma en tumbaobaila.com/reprogramar 💛', { perfil }).ok);

titulo('2. Plantillas nuevas (solo se crean en Meta)');
const nombres = ['timba_segunda_vuelta', 'timba_vuelve_semanas', 'timba_cuenta_tiquetera', 'receso_fin_de_ano'];
const bloque = (n) => { const i = index.indexOf(`name: '${n}'`); return i < 0 ? '' : index.slice(i, index.indexOf("\n  {\n", i) > 0 ? index.indexOf("\n  {\n", i) : i + 2500); };
for (const n of nombres) {
  const b = bloque(n);
  ok(`${n}: existe`, !!b);
  ok(`${n}: sin palabras prohibidas ni valores de 2027`, !/(descuento|promo|gratis|regalo|140\.000)/i.test(b.split('\n').filter(l => !/^\s*\/\//.test(l)).join('\n')));
}
ok('las tres de ventas son MARKETING con UN solo botón de acción y la baja', ['timba_segunda_vuelta', 'timba_vuelve_semanas', 'timba_cuenta_tiquetera'].every(n => { const b = bloque(n); return /category: 'MARKETING'/.test(b) && (b.match(/QUICK_REPLY/g) || []).length === 2 && !/type: 'URL'/.test(b) && !/HEADER/.test(b); }));
ok('el aviso de receso es UTILITY, sin botones ni oferta', /category: 'UTILITY'/.test(bloque('receso_fin_de_ano')) && !/BUTTONS/.test(bloque('receso_fin_de_ano')));
ok('la de cobro automático dice la permanencia y la tarifa de 2026', /permanencia de 3 meses/.test(bloque('timba_segunda_vuelta')) && /\$125\.000/.test(bloque('timba_segunda_vuelta')));

{
  const b = bloque('timba_dia_despues'), m = mig('0281_timba_dia_despues_de_clase.sql');
  ok('día después: texto aprobado, sin precio ni palabras prohibidas, con botón de baja', /Qué rico tenerte \{\{2\}\} en clase/.test(b) && !/\$\d|promo|descuento|gratis|regalo/i.test(b) && /No quiero más mensajes/.test(b));
  ok('día después: solo a quien vino de verdad, sin plan, sin deuda, sin baja y una vez por persona', /from asistencias a where a\.reserva_id = r\.id/.test(m) && /reserva_por_cobrar/.test(m) && /wa_bajas/.test(m) && /'dia_despues:' \|\|/.test(m) && /membresias/.test(m));
  ok('Timba sabe contestar sus dos botones', /«Quiero repetir»[\s\S]*«Muéstrame los planes» →/.test(INSTRUCCIONES_ASISTENTE));
}

titulo('3. Migraciones aditivas');
const m0 = mig('0250_campanas_calientes_y_medicion.sql'), m1 = mig('0251_campanas_calientes_tope_3.sql'), m2 = mig('0252_campanas_calendario_propuesto.sql');
ok('no borran nada', ![m0, m1, m2].some(m => /\bdrop\s+(table|function|column)|\bdelete\s+from|\btruncate\b/i.test(m)));
ok('públicos calientes con tope por persona y respeto a bajas, dueños y filtro 131049', /caliente_leyeron/.test(m1) && /caliente_ex_21_60/.test(m1) && /caliente_sueltas_3/.test(m1) && /wa_bajas/.test(m1) && /wa_es_dueno/.test(m1) && /131049/.test(m1) && /interval '7 days'/.test(m1) && /< 3/.test(m1));
ok('campanas_del_dia respeta un «max» por campaña y manda «dato» a las plantillas timba_*', /e->>'max'/.test(m0) && /timba_vuelve_semanas/.test(m0));
ok('hay medición por venta atribuida y costo por venta', /create or replace function public\.campanas_resultado/.test(m0) && /costo_por_venta_cop/.test(m0));
ok('el calendario propuesto es INERTE: va en otra clave y sin «respaldo»', /campanas_calendario_propuesto/.test(m2) && !/insert into ajustes \(clave, valor, nota\)\s*values \('campanas_calendario'/.test(m2) && !/"respaldo"/.test(m2));


/* ── 22 dic: Timba acompaña a quien ya tiene plan (onboarding, dudas, seguimiento, lealtad, churn) + bienvenida de mensualidad ── */
{
  const asis = leer('../../tumbao-caja/src/asistente.js');
  const idx = leer('../../tumbao-caja/src/index.js');
  const mig = leer('../supabase/migrations/0257_mensualidad_bienvenida.sql');
  ok('el asistente tiene la regla de acompañar a quien ya tiene plan', /11\. TIMBA PARA QUIEN YA TIENE PLAN/.test(asis) && /EVITAR QUE SE VAYA/.test(asis) && /No escribas tú primero a quien tiene plan/.test(asis));
  ok('sin presión ni cifras de 2027 en esa regla', !/2027|\$1[34]\d\.000/.test(asis.slice(asis.indexOf('11. TIMBA PARA QUIEN'), asis.indexOf('REGLAS DURAS'))));
  ok('plantilla de bienvenida UTILITY con lo esencial de reservar', /name: 'mensualidad_bienvenida'[\s\S]{0,200}category: 'UTILITY'/.test(idx) && /Tengo mensualidad/.test(idx));
  ok('la bienvenida no lleva oferta ni palabras de promoción', !/(descuento|promo|gratis|regalo|oferta)/i.test(idx.slice(idx.indexOf("name: 'mensualidad_bienvenida'"), idx.indexOf("Tumbao · Baila pa' sanar", idx.indexOf("name: 'mensualidad_bienvenida'")))));
  ok('la migración encola una sola vez al pasar a pagada y es apagable', /on conflict \(clave\) do nothing/.test(mig) && /wa_bienvenida_mensualidad/.test(mig) && /after update of estado/.test(mig));
}


/* ── 23 dic: pagos reportados que no aparecen en el banco → Timba pide el comprobante y le insiste a recepción y a Damián ── */
{
  const idx = leer('../../tumbao-caja/src/index.js');
  const mig = leer('../supabase/migrations/0260_pagos_sin_confirmar_escalar.sql');
  const t = idx.slice(idx.indexOf("name: 'pago_sin_confirmar'"), idx.indexOf("Tumbao · Baila pa' sanar", idx.indexOf("name: 'pago_sin_confirmar'")));
  ok('plantilla pago_sin_confirmar UTILITY que pide el comprobante a recepción', /category: 'UTILITY'/.test(t) && /301 783 3550/.test(t) && /comprobante/.test(t));
  ok('sin oferta, promoción ni cifras de 2027 en esa plantilla', !/(descuento|promo|gratis|regalo|oferta|2027)/i.test(t));
  ok('un solo aviso por solicitud, solo con plantilla aprobada y a las 24 h', /'pago_sin_confirmar:' \|\| r\.id/.test(mig) && /on conflict \(clave\) do nothing/.test(mig) && /24 hours/.test(mig) && /wa_plantillas_aprobadas/.test(mig));
  ok('la insistencia a recepción es diaria y a Damián desde los 3 días', /sin-deposito:/.test(mig) && /v_max >= 3/.test(mig) && /tumbao-pagos-sin-confirmar/.test(mig));
}

console.log(`\n${fallos ? '✗ ' + fallos + ' con problemas' : '✓ todo bien'}`);
process.exit(fallos ? 1 : 0);
