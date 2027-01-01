// Reglas de contenido Tumbao. Usadas por generar.mjs y programar.mjs.
export const PROHIBIDAS = [
  [/va a subir|vamos a subir|subir[áa] (el )?(precio|valor)|aumento de precio|sube(n)? (el )?precio/i, 'no anunciar alzas de precio'],
  [/\b2027\b/, 'no mencionar cifras/valores de 2027'],
  [/\d+\s*%\s*(de )?(descuento|dto)|descuento|rebaja|2x1|gratis|promoci[oó]n|promo\b/i, 'no inventar promociones/descuentos (solo las aprobadas)'],
  [/testimonio|"[^"]{10,}"\s*[—-]\s*[A-Z]/i, 'nada de testimonios (no se inventan)'],
  [/\bazul\b|\bamarillo\b/i, 'palabras de color fuera de marca'],
];
// Cifras de dinero permitidas (aprobadas por Damián).
export const PRECIOS_OK = new Set(['$12.000', '$125.000', '$16.000', '$56.000', '$117.000', '$138.000']);
export const FECHAS_SIN_CLASE = ['2026-12-25', '2026-12-26', '2026-12-31', '2027-01-01', '2027-01-02', '2027-01-03', '2027-01-04', '2027-01-05'];
export const VUELVEN = '2027-01-06'; // miércoles

// Ventanas de aprobación de oferta
export const OFERTAS = [
  { etiqueta: 'Especial navideño $12.000', precio: '$12.000', desde: '2026-12-22', hasta: '2026-12-24' },
  { etiqueta: 'Tarifa 2026 $125.000 x3 meses', precio: '$125.000', desde: '2026-12-01', hasta: '2026-12-31' },
  ...['$16.000', '$56.000', '$117.000', '$138.000'].map((precio) => ({ etiqueta: 'Precio vigente ' + precio, precio, desde: '2027-01-01', hasta: '2099-12-31' })),
];

export function revisarTexto(texto, fecha) {
  const errores = [];
  for (const [re, msg] of PROHIBIDAS) if (re.test(texto)) errores.push(msg + ` («${(texto.match(re) || [])[0]}»)`);
  for (const m of texto.match(/\$\s?\d[\d.,]*/g) || []) {
    const p = m.replace(/\s/g, '');
    if (!PRECIOS_OK.has(p)) errores.push(`precio no aprobado: ${p}`);
    else if (fecha) {
      const o = OFERTAS.find(o => o.precio === p);
      if (o && (fecha < o.desde || fecha > o.hasta)) errores.push(`${p} fuera de su ventana (${o.desde} a ${o.hasta})`);
    }
  }
  return errores;
}
