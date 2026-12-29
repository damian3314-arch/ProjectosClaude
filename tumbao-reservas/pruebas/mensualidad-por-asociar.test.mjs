// 0287: la mensualidad pagada en la pagina queda por asociar en caja y cuenta el dia que la cajera la registra.
import { readFileSync } from 'node:fs';
const l = p => readFileSync(new URL(p, import.meta.url), 'utf8');
const sql = l('../supabase/migrations/0287_mensualidad_de_la_pagina_se_asocia_en_caja.sql'), html = l('../../docs/admin.html');
let mal = 0;
const ok = (t, c) => { console.log((c ? '  ok  ' : '  MAL ') + t); if (!c) mal++; };
ok('sale en las dos listas (Caja y Pendientes)', (sql.match(/'de_pagina', a\.nombres/g) || []).length === 2);
ok('no gasta el deposito dos veces', /p_pago_id is not null and not v_de_pagina then/.test(sql));
ok('sale de la lista apenas se anota', /where q\.debe > q\.anotado/.test(sql));
ok('anular no suelta el deposito de su mensualidad', /not exists \(select 1 from mensualidad_solicitudes s where s\.pago_id = v_mov\.pago_id\)/.test(sql));
ok('la cajera ve de quien es, en ambas listas', (html.match(/mensualidad de \$\{esc\(p\.de_pagina\)\}, pagada en la página/g) || []).length === 2);
process.exit(mal ? 1 : 0);
