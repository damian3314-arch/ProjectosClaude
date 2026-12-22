#!/usr/bin/env node
// Valida marketero/calendario.json contra las reglas y deja el lote listo para aprobación.
// NO publica nada. Uso: node marketero/programar.mjs [calendario.json] [--escribir]
import fs from 'fs'; import path from 'path'; import { fileURLToPath } from 'url';
import { revisarTexto, FECHAS_SIN_CLASE } from './reglas.mjs';
const AQUI = path.dirname(fileURLToPath(import.meta.url)); const REPO = path.resolve(AQUI, '..');
const args = process.argv.slice(2);
const archivo = args.find(a => !a.startsWith('--')) || path.join(AQUI, 'calendario.json');
const cal = JSON.parse(fs.readFileSync(archivo, 'utf8'));
const CANALES = new Set(['instagram_post', 'instagram_reel', 'whatsapp_estado', 'tiktok']);
const problemas = []; const semanas = {};
const lunes = f => { const d = new Date(f + 'T12:00:00Z'); d.setUTCDate(d.getUTCDate() - ((d.getUTCDay() + 6) % 7)); return d.toISOString().slice(0, 10); };
cal.forEach((e, i) => {
  const id = `#${i + 1} ${e.fecha} ${e.hora} ${e.canal}`; const err = [];
  if (!/^\d{4}-\d\d-\d\d$/.test(e.fecha) || !/^\d\d:\d\d$/.test(e.hora)) err.push('fecha/hora inválida (hora Bogotá HH:MM)');
  if (!CANALES.has(e.canal)) err.push('canal inválido');
  err.push(...revisarTexto([e.copy, e.hashtags, e.pieza].filter(Boolean).join(' '), e.fecha));
  if (e.canal === 'instagram_reel' && !(e.duracion_s > 0 && e.duracion_s <= 15)) err.push('reel debe durar máx 15 s');
  if (FECHAS_SIN_CLASE.includes(e.fecha) && /\b(hoy|ahora)\b[^.]*\bclase|\bclase[^.]*\bhoy\b/i.test(e.copy)) err.push('día sin clase: no invitar a reservar/ir hoy');
  if (/\.png$|\.jpg$/.test(e.pieza || '') && !fs.existsSync(path.join(REPO, e.pieza))) err.push('pieza no existe: ' + e.pieza);
  const s = (semanas[lunes(e.fecha)] ??= { reel: 0, post: 0, estado: {} });
  if (e.canal === 'instagram_reel') s.reel++; else if (e.canal === 'instagram_post') s.post++;
  else if (e.canal === 'whatsapp_estado') s.estado[e.fecha] = (s.estado[e.fecha] || 0) + 1;
  if (err.length) problemas.push({ id, err });
});
for (const [sem, s] of Object.entries(semanas)) {
  if (s.reel !== 3) problemas.push({ id: 'semana ' + sem, err: [`reels=${s.reel} (esperado 3)`] });
  if (s.post !== 3) problemas.push({ id: 'semana ' + sem, err: [`posts=${s.post} (esperado 3)`] });
  const dias = Object.keys(s.estado).length; if (dias !== 7 || Object.values(s.estado).some(n => n > 1)) problemas.push({ id: 'semana ' + sem, err: [`estados: ${dias} días, esperado 1 por día x 7`] });
}
for (const p of problemas) console.error('X', p.id, '\n   -', p.err.join('\n   - '));
const pendientesPieza = cal.filter(e => /^(por-generar|guion)/.test(e.pieza)).length;
console.log(`${cal.length} entradas, ${problemas.length} problemas, ${pendientesPieza} con pieza/guion aún por producir.`);
if (problemas.length) process.exit(2);
if (args.includes('--escribir')) {
  const lote = cal.map(e => ({ ...e, estado: 'listo_para_aprobar' }));
  const out = path.join(AQUI, 'lote-listo.json'); fs.writeFileSync(out, JSON.stringify(lote, null, 1));
  console.log('Lote escrito en', out, '(NADA se publicó; requiere aprobación de Damián).');
} else console.log('Validación OK. Usa --escribir para dejar el lote en lote-listo.json (sin publicar).');
