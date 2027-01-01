/** 30 nov: «Gracias por preferirnos + qué te gustaría para 2027» (sin rebajas, sin rastrear visitas). node gracias-2027.test.mjs */
import { readFileSync } from 'node:fs';
const leer = (r) => readFileSync(new URL(r, import.meta.url), 'utf8');
const w = leer('../../tumbao-caja/src/index.js');
const a = leer('../../tumbao-caja/src/asistente.js');
let fallos = 0;
const ok = (n, c) => { if (!c) fallos++; console.log(`${c ? '✓' : '✗'} ${n}`); };
const i = w.indexOf("name: 'gracias_2027'");
const fin = i < 0 ? -1 : w.indexOf('\n  {\n    //', i + 10);
const t = i < 0 ? '' : w.slice(i, fin < 0 ? i + 1500 : fin);
ok('plantilla gracias_2027: agradece, pregunta qué le gustaría para 2027 y recuerda los 45 días',
   /gracias por preferirnos/i.test(t) && /qué te gustaría encontrar/.test(t) && /2027/.test(t) && /45 días/.test(t));
ok('no cuenta visitas ni rastrea: no dice «llevas», «has venido», «clases tomadas», «te vimos»', !/llevas|has venido|clases tomadas|te vimos|tus visitas|registrad/i.test(t));
ok('sin descuentos ni rebajas', !/descuento|rebaja|ahorra|oferta|\$\d/i.test(t));
ok('lleva el botón de baja', /No quiero más mensajes/.test(t));
const j = a.indexOf('9. Si la persona responde a un mensaje de agradecimiento');
const p9 = j < 0 ? '' : a.slice(j, j + 1400);
ok('el asistente agradece, repite lo que pidió, hace UNA pregunta y no vende ni cuenta clases', /UNA sola pregunta/.test(p9) && /NO le vendas/.test(p9) && /NO menciones cuántas clases/.test(p9));
ok('el asistente no promete que la idea se hará', /NUNCA prometas que su idea se hará/.test(p9));
ok('solo explica planes si ella pregunta, con datos y sin presionar', /Solo si ella pregunta/.test(p9) && /sin presionar/.test(p9));
console.log(fallos ? '\n✗ fallos' : '\n✓ todo bien'); process.exit(fallos ? 1 : 0);
