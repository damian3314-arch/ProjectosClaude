import { parsearSms } from '../src/sms.js';
let mal = 0;
const ok = (n, c, x) => { console.log((c ? '✓ ' : '✗ ') + n + (c ? '' : '  ' + (x || ''))); if (!c) mal++; };
const rec = '2026-12-23T17:36:00-05:00';

let a = parsearSms('Bancolombia: Recibiste una transferencia por $125,000 de LUZ PEREZ en tu cuenta *8084, el 23/12/2026 a las 17:36.', rec);
ok('frase del correo (transferencia_simple) se lee igual', a.es_ingreso && a.valor_cop === 125000 && a.remitente === 'LUZ PEREZ' && a.confianza === 1, JSON.stringify(a));

a = parsearSms('Bancolombia le informa que recibio un abono de $96.000 de ANA GOMEZ en su cuenta *8084', rec);
ok('frase distinta: respaldo con confianza baja', a.es_ingreso && a.valor_cop === 96000 && a.confianza < 0.9 && a.fecha_pago === rec, JSON.stringify(a));
ok('el respaldo saca el nombre', a.remitente === 'ANA GOMEZ', JSON.stringify(a));

a = parsearSms('Transferiste $650000 desde tu cuenta *4619 a la cuenta *3007726093 el 19/09/26 a las 19:21', rec);
ok('una salida se ignora', !a.es_ingreso);

a = parsearSms('Bancolombia: aprovecha tu promo de tarjeta, hasta 36 cuotas', rec);
ok('una promoción se ignora', !a.es_ingreso && !a.parece_ingreso);

a = parsearSms('Recibiste dinero en tu cuenta *8084', rec);
ok('ingreso sin valor se marca como ingreso no leído', !a.es_ingreso && a.parece_ingreso, JSON.stringify(a));
console.log(mal ? `\n${mal} fallo(s)` : '\nTodo bien');
process.exit(mal ? 1 : 0);
