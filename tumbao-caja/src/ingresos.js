/**
 * 0228 · Timba le pide a Tania confirmar en el banco los ingresos por transferencia que recepción anotó a mano (Damián, 1 dic).
 *
 * Por qué: al conciliar noviembre, 9 de las 19 mensualidades apuntadas a mano (47 %) no tenían transferencia en el banco.
 *
 * El flujo (espejo del de las salidas, 0190):
 *   1. Recepción anota una transferencia SIN escoger un depósito del banco: el comprobante es obligatorio y la fila nace «pendiente».
 *   2. A las 9:10 am la base intenta cruzar sola cada pendiente con un aviso del banco. Lo que no cruza se le manda a Tania, numerado,
 *      por nota de WhatsApp (si su ventana de 24 h está cerrada, sale el aviso corto y la nota se abre con «Ver resumen»).
 *   3. Tania contesta «todas entraron» o «1 y 3 sí, 2 no». Eso cae en /wa/agente —porque es una dueña— y, si hay una pregunta abierta,
 *      lo atiende este archivo antes que el agente general.
 *   4. El valor y el día salen de la caja, NUNCA de lo que se escriba. Lo que Tania confirma queda «verificado»; lo que dice que no
 *      llegó, «no_llego», y a Damián le llega una nota (no se anula sola: decide una persona).
 */

import { esLuego, esOtraConsulta } from './salidas.js';

export const INSTRUCCIONES_INGRESOS = `Eres Timba, la asistente de Tumbao. Le pediste a Tania (una de las dueñas) que mire en la app del banco si entraron unas transferencias que recepción anotó a mano, y te las numeraste del 1 en adelante. Ella te contesta. Tu trabajo es SOLO interpretar su respuesta.

Devuelve un JSON con esta forma exacta y nada más:
{"accion":"verificar|luego|aclarar|otra_cosa","resultados":[{"n":1,"resultado":"si"}],"mensaje":"…"}

- "verificar": dice cuáles entraron y cuáles no. "resultados" lleva un objeto por cada número del que ella habló: "n" es el número de la lista y "resultado" es "si" (entró) o "no" (no entró). Si dice «todas entraron», incluye todos los números con "si". Si dice «ninguna», todos con "no".
- "luego": no puede mirar ahora o quiere dejarlo para después.
- "otra_cosa": su mensaje NO responde por las transferencias: te pide un dato o te pregunta otra cosa del negocio. No marques nada; otro asistente le contesta.
- "aclarar": no se entiende cuáles entraron. "mensaje" es UNA pregunta corta y concreta (tuteo, amable).

Reglas:
- NUNCA marques "si" a algo que ella no confirmó. Ante la duda, no incluyas ese número o usa "aclarar".
- Solo números que existan en la lista.
- NUNCA escribas montos ni fechas.`;

const norm = (t) => String(t || '').normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase().trim();

/** Lo evidente se entiende sin gastar una llamada al modelo. Devuelve {accion:'todos_si'|'todos_no'|'items', ...} o null. */
export function leerRapido(texto, maxN) {
  const t = norm(texto).replace(/[¿?!¡.]+/g, ' ').replace(/\s+/g, ' ').trim();
  if (!t) return null;
  // «1 sí, 2 no», «1 y 3 si 2 no», «1 y 3 sí; la 2 no»
  const items = new Map();
  let conflicto = false;
  const re = /(\d+(?:\s*(?:,|y|e)\s*\d+)*)\s*[:\-]?\s*(si|no)\b/g;
  let m;
  while ((m = re.exec(t)) !== null) {
    for (const d of m[1].match(/\d+/g)) {
      const n = Number(d);
      if (n < 1 || n > maxN) return null;
      if (items.has(n) && items.get(n) !== m[2]) conflicto = true;
      items.set(n, m[2]);
    }
  }
  if (items.size && !conflicto) {
    // Si fuera de lo leído queda un «sí»/«no»/«todas» suelto («sí pero la 2 no», «la segunda no llegó pero la 1 sí»), la frase es
    // ambigua: no se marca a medias, lo decide el modelo.
    const resto = t.replace(re, ' ');
    if (/\b(si|no|todas?|todos?|ya|entraron|llegaron|ninguna|ninguno)\b/.test(resto)) return null;
    return { accion: 'items', resultados: [...items].map(([n, resultado]) => ({ n, resultado })) };
  }
  if (/\d/.test(t)) return null; // trae números pero no se pudo leer: que decida el modelo
  if (/\bno\b.*\b(entr|llegar)|\bninguna\b|\bninguno\b/.test(t) && !/\btodas?\b.*\bentr/.test(t)) return { accion: 'todos_no' };
  if (/^(si|ya|listo|ok|dale|todas?|todos?|entraron|llegaron|confirmado|confirmadas?)\b/.test(t) && !/\bno\b/.test(t)) return { accion: 'todos_si' };
  return null;
}

/** Valida lo que devolvió el modelo (o lo que leyó leerRapido). Devuelve {accion, resultados?} o {accion:'aclarar'}. */
export function interpretarIngresos(j, maxN) {
  const aclarar = (mensaje) => ({ accion: 'aclarar', mensaje: mensaje || '¿Me confirmas cuáles entraron? Por ejemplo: «todas entraron» o «1 y 3 sí, 2 no».' });
  if (!j || typeof j !== 'object') return aclarar();
  const limpio = (v, n) => String(v == null ? '' : v).replace(/\s+/g, ' ').trim().slice(0, n);
  const accion = String(j.accion || '').toLowerCase();
  if (accion === 'luego') return { accion: 'luego' };
  if (accion === 'otra_cosa') return { accion: 'otra_cosa' };
  if (accion === 'todos_si' || accion === 'todos_no') {
    const r = accion === 'todos_si' ? 'si' : 'no';
    return { accion: 'verificar', resultados: Array.from({ length: maxN }, (_, i) => ({ n: i + 1, resultado: r })) };
  }
  if (accion === 'items' || accion === 'verificar') {
    const vistos = new Map();
    for (const r of Array.isArray(j.resultados) ? j.resultados : []) {
      const n = Number(r && r.n);
      const resultado = String((r && r.resultado) || '').toLowerCase();
      if (!Number.isInteger(n) || n < 1 || n > maxN || !['si', 'no'].includes(resultado)) continue;
      if (vistos.has(n) && vistos.get(n) !== resultado) return aclarar(); // se contradice
      vistos.set(n, resultado);
    }
    if (!vistos.size) return aclarar(limpio(j.mensaje, 200) || undefined);
    return { accion: 'verificar', resultados: [...vistos].map(([n, resultado]) => ({ n, resultado })) };
  }
  return aclarar(limpio(j.mensaje, 200) || undefined);
}

const pesos = (n) => '$' + Number(n || 0).toLocaleString('es-CO');
const concepto = (c) => String(c || 'ingreso').replace(/_/g, ' ');

export function lineaIngreso(it) {
  return `${it.n}) *${pesos(it.valor_cop)}* · ${concepto(it.concepto)} · ${it.dia}${it.comprobante ? ' · comprobante ' + it.comprobante : ''}`;
}

/** Lo que se le vuelve a mostrar cuando escribe «hola» o «¿cuál?». */
export function textoPreguntaIngresos(items) {
  return 'Te pregunto por estas transferencias que anotaron a mano en caja. ¿Puedes mirar en la app del banco si entraron?\n\n' +
    items.map(lineaIngreso).join('\n') + '\n\nContéstame «todas entraron» o, por ejemplo, «1 y 3 sí, 2 no».';
}

/** La confirmación de lo que quedó registrado. `r` es lo que devuelve ingresos_verificar_timba(). */
export function textoIngresosVerificados(r) {
  const v = Number(r.verificadas || 0);
  const no = Number(r.no_llegaron || 0);
  const quedan = Array.isArray(r.quedan) ? r.quedan : [];
  let t = v ? `✅ Listo: ${v} ${v === 1 ? 'quedó verificada' : 'quedaron verificadas'} en el banco.` : '';
  if (no) t += `${t ? '\n' : ''}⚠️ Marqué ${no} como que *no llegó*. Le aviso a Damián para que lo aclare con ${no === 1 ? 'quien pagó' : 'quienes pagaron'}: hay que contactar a ${no === 1 ? 'esa persona' : 'esas personas'}.`;
  if (!t) t = 'No marqué nada: esos números ya estaban resueltos o no estaban en la lista.';
  if (quedan.length) t += '\n\nTodavía me falta:\n' + quedan.map(lineaIngreso).join('\n') + '\n¿Esas entraron?';
  else t += '\n\n🎉 Ya no queda nada por verificar.';
  return t;
}

export { esLuego, esOtraConsulta };
