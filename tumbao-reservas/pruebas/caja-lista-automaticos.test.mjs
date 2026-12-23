/** 1 dic (0227): la lista de Caja incluye los ingresos cruzados solos, sin tocar totales. node caja-lista-automaticos.test.mjs */
import { readFileSync } from 'node:fs';
const adm = readFileSync(new URL('../../docs/admin.html', import.meta.url), 'utf8');
const mig = readFileSync(new URL('../supabase/migrations/0227_caja_lista_incluye_ingresos_automaticos.sql', import.meta.url), 'utf8');
let fallos = 0;
const ok = (n, c) => { if (!c) fallos++; console.log(`${c ? '✓' : '✗'} ${n}`); };
ok('la migración documenta que es solo para mostrar y no toca totales', /SOLO PARA MOSTRAR/.test(mig) && /exactamente igual/.test(mig));
ok('las filas automáticas no llevan botón Anular', /d\.cerrado \|\| m\.automatico \? ''/.test(adm));
ok('la lista sigue mostrando el visto del banco y el nombre del concepto', /ok-banco/.test(adm) && /nombreConcepto\(m\.concepto\)/.test(adm));
ok('los cobros enlazables siguen siendo solo los sin depósito (los automáticos ya traen banco)', /m\.sentido === 'ingreso' && m\.medio === 'transferencia' && !m\.con_banco/.test(adm));
ok('el modal avisa si hoy ya entró un ingreso automático con el mismo concepto y valor', /m\.automatico && m\.concepto === cajaElegido\.c && Number\(m\.valor_cop\) === v/.test(adm) && /no lo registres otra vez/.test(adm));
ok('la migración dice que solo se muestra lo del mismo día y cómo evita duplicar', /SOLO si la clase es el mismo día del pago/.test(mig) && /Contra la duplicidad/.test(mig));
console.log(fallos ? '\n✗ fallos' : '\n✓ todo bien'); process.exit(fallos ? 1 : 0);
