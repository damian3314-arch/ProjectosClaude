/**
 * Las pruebas de navegador del panel, todas de un tirón.
 *
 * POR QUÉ
 * Que no existiera es parte de por qué esto se pudrió sin que nadie lo
 * viera: siete archivos sueltos que había que acordarse de correr uno a
 * uno, con una ruta a mano cada vez. Llevaban semanas sin ejecutarse y
 * ninguna arrancaba.
 *
 * QUÉ MIRA PARA DECIDIR SI PASÓ
 * El código de salida Y las marcas ✗ del texto. Las dos cosas, porque no
 * todas las suites se acuerdan de salir con código distinto de cero:
 * deposito-a-caja.test.mjs imprime sus ✗ y termina en 0. Contando las
 * marcas, un fallo suyo se ve aquí igual que el de las demás sin tener
 * que tocarla.
 *
 *   node pruebas/todas.mjs
 */
import { spawnSync } from 'node:child_process';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { panelInstrumentado, PANEL } from './instrumentar.mjs';

const AQUI = dirname(fileURLToPath(import.meta.url));

const SUITES = [
  'caja-contador-y-enlace',
  'gerencia-para-gestionar',
  'confirmar-pide-referencia',
  'deposito-a-caja',
  'juntar-depositos',
  'mensualidad-pagina',
  'mensualidad-registro',
  'mensualidad-procesar',
  'pulso-ingesta',
  'tarjeta-sabado',
  'ranking-clientes',
  'salidas-por-clasificar',
  'soporte-solo-si-hace-falta',
  'tarjetas-del-dueno',
  'tesoreria',
  'tirilla-de-la-duena',
  'tirilla-cuando-pagaron',
  'usuarios-invitacion',
  'tiquetera-reserva',
  'tiquetera-panel',
  'tiquetera-mensualidad',
  'oferta-tiquetera',
  'oferta-mensualidad',
  'premium-bot',
  'cupo-sin-pago',
  'recordatorio-clase',
  'tiquetera-oferta',
  'tiquetera-constancia',
  'tiquetera-rescate',
  'pausa-renovaciones',
  'tiquetera-cierre',
  'fidelidad-pausada',
  'campana-14-oct',
  'tope-25',
  'objetivo-7pm',
  'incidente-profe-7am',
  'timba-horarios-y-mensajes',
  'timba-datos-de-valor',
  'timba-imagenes-y-automaticos',
  'timba-modo-redes',
  'timba-sin-repetir',
  'halloween-29',
  'campana-constancia',
  'navidad-enero-regalo',
  'plantillas-imagen',
  'encuesta-masiva',
  'calendario-campanas',
  'promo-dia-invitados',
  'auditoria-caja',
  'experimento-6pm',
  'por-validar-sin-liberar',
  'gracias-2027',
  'caja-lista-automaticos',
  'reprogramar-autogestion',
  'valor-especial',
  'promo-fin-de-ano',
  'espera-de-comprobante',
  'revivir-por-pago-tardio',
  'promo-jueves-26',
  'pendientes-solo-planes',
  'opina-panel',
  'campana-rescate-mes',
  'salidas-timba',
  'ingresos-timba',
  'wompi',
  'panel-meta-y-limpieza',
  'ventas-whatsapp',
  'novedades',
  'informes-tranqui',
  'freno-automatico',
  'paginas-venta',
  'cupos-gracia',
  'recordatorio-pago',
  'pago-whatsapp',
  'asistente-whatsapp',
  'apuntar-con-plan',
  'cifras-ia',
];

// Se instrumenta una vez aquí para que, si el marcador del panel cambió,
// se sepa de entrada y con el mensaje bueno — y no siete veces seguidas
// enterrado entre la salida de cada suite.
const copia = panelInstrumentado();
console.log(`Panel:  ${PANEL}`);
console.log(`Copia:  ${copia}\n`);

const resultados = [];

for (const nombre of SUITES) {
  console.log(`\n─── ${nombre} ${'─'.repeat(Math.max(0, 56 - nombre.length))}`);
  const r = spawnSync(process.execPath, [join(AQUI, `${nombre}.test.mjs`), copia],
                      { encoding: 'utf8' });
  const salida = (r.stdout || '') + (r.stderr || '');
  process.stdout.write(salida);
  const marcas = (salida.match(/✗/g) || []).length;
  const bien = r.status === 0 && marcas === 0;
  resultados.push({ nombre, bien, marcas, codigo: r.status,
                    checks: (salida.match(/[✓✗]/g) || []).length });
}

console.log(`\n${'═'.repeat(64)}`);
for (const x of resultados) {
  console.log(
    `${x.bien ? '✓' : '✗'} ${x.nombre.padEnd(30)} ` +
    `${String(x.checks).padStart(3)} comprobaciones` +
    (x.bien ? '' : `  → ${x.marcas} fallo(s), salió con ${x.codigo}`));
}

const malas = resultados.filter(x => !x.bien);
console.log(malas.length
  ? `\n${malas.length} de ${resultados.length} suites con fallos.`
  : `\nLas ${resultados.length} suites en verde.`);
process.exit(malas.length ? 1 : 0);
