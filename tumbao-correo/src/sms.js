/* El SMS de Bancolombia que llega al iPhone de recepción.
 *
 * El atajo del iPhone manda el texto aquí. Se lee igual que el correo
 * (mismas frases del banco) y, si la frase es distinta, con una lectura
 * de respaldo que saca valor, nombre y hora. Lo que se lee con respaldo
 * lleva confianza baja: NO confirma reservas solo, queda en la lista de
 * depósitos por asociar. El camino principal sigue siendo el correo; el
 * SMS lo respalda y cubre cuando el correo no llega. */
import { parsearCorreoBancolombia, parsearMonto, parsearFecha } from '../../tumbao-reservas/n8n/parser-bancolombia.js';

const SALIDA = /\b(transferiste|pagaste|compraste|retiraste|avance|enviaste|giraste)\b/i;
const ENTRADA = /(recibiste|recibi[oó]|te (?:enviaron|transfirieron|consignaron)|abono|consignaci[oó]n|dep[oó]sito|llegaron|ingres[oó])/i;

export function parsearSms(texto, recibidoISO) {
  const cuerpo = String(texto || '').replace(/\s+/g, ' ').trim();
  if (!cuerpo) return { es_ingreso: false, motivo: 'vacio' };
  if (SALIDA.test(cuerpo)) return { es_ingreso: false, motivo: 'salida' };

  const a = parsearCorreoBancolombia(cuerpo);
  if (a && a.es_ingreso) return { ...a, via: 'patron_correo' };

  if (!ENTRADA.test(cuerpo)) return { es_ingreso: false, motivo: 'no_es_entrada' };
  const m = /\$\s*([\d.,]+)/.exec(cuerpo);
  const valor = m ? parsearMonto(m[1]) : null;
  if (!valor) return { es_ingreso: false, motivo: 'sin_valor', parece_ingreso: true };

  const rem = /\bde\s+([A-ZÁÉÍÓÚÑ][A-ZÁÉÍÓÚÑ .]{2,60}?)(?=\s+(?:por|en|el|a las|a tu|\$)|[.,]|$)/.exec(cuerpo);
  const f = /(\d{1,2}\/\d{1,2}\/\d{2,4})[^\d]{0,12}(\d{1,2}:\d{2})?/.exec(cuerpo);
  const cuenta = /\*+(\d{4})\b/.exec(cuerpo);
  const fecha = (f && parsearFecha(f[1], f[2])) || recibidoISO || new Date().toISOString();

  return {
    es_ingreso: true,
    via: 'respaldo',
    patron: 'sms_respaldo',
    confianza: 0.6,
    banco: 'bancolombia',
    valor_cop: valor,
    fecha_pago: fecha,
    remitente: rem ? rem[1].trim().replace(/\s+/g, ' ') : null,
    ultimos_4: cuenta ? cuenta[1] : null,
    llave: null,
  };
}
