/** La cara de 2027 y la noche de fin de año (31 dic 2026): qué se ve según la fecha.  node anio-2027.test.mjs */
import { readFileSync } from 'node:fs';
import vm from 'node:vm';
const leer = (r) => readFileSync(new URL(r, import.meta.url), 'utf8');
const js = leer('../../docs/anio-2027.js');
let fallos = 0;
const ok = (n, c) => { if (!c) fallos++; console.log(`${c ? '✓' : '✗'} ${n}`); };
function cara(iso, { portada = true, search = '' } = {}) {
  const clases = new Set(), T = Date.parse(iso);
  class F extends Date { constructor(...a) { a.length ? super(...a) : super(T); } static now() { return T; } }
  const w = { Date: F, Intl, location: { search }, addEventListener() {}, document: {
    documentElement: { classList: { add: (c) => clases.add(c), toggle() {} } }, readyState: 'loading', addEventListener() {}, querySelector: () => null,
    currentScript: { hasAttribute: () => portada } } };
  w.window = w; vm.runInNewContext(js, w); return [...clases].sort().join('+');
}
ok('31 dic 11:59 pm: fuegos y gracias, todavía sin el estilo 2027', cara('2026-12-31T23:59:00-05:00') === 'fiesta');
ok('1 ene 12:00 am: Feliz 2027 con el estilo nuevo', cara('2027-01-01T00:00:00-05:00') === 'a27+fiesta');
ok('5 ene sigue la fiesta; el 6 queda solo el estilo nuevo', cara('2027-01-05T23:00:00-05:00') === 'a27+fiesta' && cara('2027-01-06T00:00:00-05:00') === 'a27');
ok('las demás páginas toman el estilo pero no los fuegos', cara('2027-01-02T10:00:00-05:00', { portada: false }) === 'a27');
ok('?ver= permite mirar antes', cara('2026-12-31T10:00:00-05:00', { search: '?ver=2027' }) === 'a27');
ok('lo que se ve antes del 1 de enero no nombra la tarifa nueva', !/138|16\.000/.test(js.slice(js.indexOf('function gracias'), js.indexOf('function feliz'))));
for (const p of ['index', 'mensualidad', '2027', 'reprogramar', 'privacidad', 'eliminar-datos']) {
  const h = leer(`../../docs/${p}.html`);
  ok(`${p}.html carga el estilo después del suyo`, h.lastIndexOf('</style>') < h.indexOf('anio-2027.css') && h.includes('anio-2027.js'));
}
const m = leer('../supabase/migrations/0291_la_semana_se_abre_con_la_tarifa_de_su_fecha.sql');
ok('las clases de enero se abren el 1 de enero y con el precio de su fecha', /'3 5 1 1 \*'/.test(m) && /coalesce\(p_precio_cop, precio_suelta_de\(dias\.dia\)\)/.test(m));
console.log(fallos ? `\n✗ ${fallos} con problemas` : '\n✓ todo bien'); process.exit(fallos ? 1 : 0);
