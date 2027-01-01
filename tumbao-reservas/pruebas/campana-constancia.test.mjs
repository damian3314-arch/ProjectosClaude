/**
 * Campaña de constancia (25 al 31 oct): quien compra una tiquetera esta semana y cumple todas sus clases recibe una clase
 * adicional. La página lo dice, Timba lo sabe y nadie lo llama premio, regalo ni promoción.
 *
 *   node campana-constancia.test.mjs
 */
import { readFileSync } from 'node:fs';
import { INSTRUCCIONES_VENTAS } from '../../tumbao-caja/src/ventas.js';
import { INSTRUCCIONES_ASISTENTE } from '../../tumbao-caja/src/asistente.js';

let fallos = 0;
const ok = (n, c, extra = '') => { if (!c) fallos++; console.log(`${c ? '✓' : '✗'} ${n}${extra ? '  → ' + extra : ''}`); };
const titulo = t => console.log(`\n-- ${t} ${'-'.repeat(Math.max(0, 54 - t.length))}`);
const mens = readFileSync(new URL('../../docs/mensualidad.html', import.meta.url), 'utf8');

titulo('1. La clase adicional por constancia se desmontó (26 oct, la dueña no la aprobó)');
ok('la página anuncia la clase 10 solo con la tiquetera de 9 (1 ene 2027)', /EXTRA: \(clases\) => \(Number\(clases\) === 9 \? 1 : 0\)/.test(mens) && /con la clase 10/.test(mens) && /premiamos tu constancia/.test(mens));
ok('no se promete como descuento ni se pone fecha de fin cercana', !/descuento/i.test(mens.match(/CAMPANA:[^\n]*/)[0]) && /desde: '2027-01-01', hasta: '2099-12-31'/.test(mens));

titulo('1b. Los pases');
ok('la mensualidad va primero y cada producto es un pase con su botón', mens.indexOf("tipo: 'mensualidad'") < mens.indexOf('for (const p of [...tiqPaquetes]') && /class="pase /.test(mens) && /id="btn-pase" data-elegir=/.test(mens));
ok('el botón del pase sigue llevando al flujo de siempre (mensualidad o tiquetera)', /elegirTiqueteraDirecta\(p\.clave\)/.test(mens) && /\$\('#pasos'\)\.hidden = false/.test(mens));
ok('el botón de comprar va pegado a los pases, antes de lo que incluye', mens.indexOf('id="cta-pase"') > mens.indexOf('id="tarjetas-eleccion"') && mens.indexOf('id="cta-pase"') < mens.indexOf('id="detalle"'));
ok('tocar el pase elegido arranca la compra', /if \(i === paseActivo\) \{ comprarPase\(pasesActuales\[i\]\); return; \}/.test(mens));
ok('hay preguntas frecuentes y el enlace a WhatsApp para más dudas', /Preguntas frecuentes/.test(mens) && /¿Tengo más dudas\?/.test(mens));
ok('orden: mensualidad, la de 9 y luego la de 4 (Damián, 25 oct)', /sort\(\(a, b\) => Number\(b\.clases\) - Number\(a\.clases\)\)/.test(mens));
ok('sin la palabra «Elegido» en los pases', !/>Elegido</.test(mens));
ok('cada pase lleva su foto de gente bailando (CONFIG.FOTOS)', /FOTOS: \{ mensualidad: '', '4': 'img\/pase-4\.jpg', '9': 'img\/pase-8\.jpg' \}/.test(mens));
ok('el movimiento respeta a quien pide menos movimiento', /prefers-reduced-motion:reduce\)\{\s*\.pase,\.puntos-pager i,\.detalle \.det\{transition:none\}/.test(mens));

titulo('2. Timba');
for (const [n, t] of [['ventas', INSTRUCCIONES_VENTAS], ['asistente', INSTRUCCIONES_ASISTENTE]]) {
  ok(`${n}: la clase 10 es solo para la tiquetera de 9 comprada desde el 1 de enero, y no dice que trae 10 clases`, /PREMIAMOS LA CONSTANCIA/.test(t) && /recibe UNA clase más, la clase 10/.test(t) && /La tiquetera de 4 NO tiene este beneficio/.test(t) && /nunca digas que la tiquetera «trae 10 clases»/.test(t) && /nunca comentes que cambiaron/.test(t));
  ok(`${n}: no inventa descuentos ni otras promociones`, /NO prometas nada distinto/.test(t) && /Sin descuentos ni ofertas: lo único que se ofrece son los planes de siempre/.test(t));
}

console.log(`\n${fallos ? '✗ ' + fallos + ' con problemas' : '✓ todo bien'}`);
process.exit(fallos ? 1 : 0);
