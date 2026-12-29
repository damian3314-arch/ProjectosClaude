// 0285: quien paga la mensualidad en la pagina queda con plan al verificarse el pago; uno sin verificar, nunca.
import { readFileSync } from 'node:fs';
const sql = readFileSync(new URL('../supabase/migrations/0285_quien_paga_en_la_pagina_queda_activa.sql', import.meta.url), 'utf8');
let mal = 0;
const ok = (t, c) => { console.log((c ? '  ok  ' : '  MAL ') + t); if (!c) mal++; };
ok('exige pago verificado (banco, Wompi o administradora)', /s\.pago_id is not null or .*Pagada con Wompi\|Validado en el banco/.test(sql));
ok('por_validar no activa', /s\.estado = 'pagada' or \(s\.estado = 'atendida'/.test(sql) && !/s\.estado = 'por_validar'/.test(sql));
ok('la importacion de AdminGym las conserva', /perform planes_provisionales\(\); -- 0285/.test(sql));
ok('una fila provisional no cierra la solicitud', /where m\.solicitud_id is null and s\.estado in/.test(sql));
ok('no dispara recordatorios de renovacion', /from membresias where solicitud_id is null/.test(sql));
ok('se puede apagar', /plan_provisional_al_pagar/.test(sql));
process.exit(mal ? 1 : 0);
