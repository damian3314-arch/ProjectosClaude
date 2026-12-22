# Marketero Tumbao

Generador de piezas y calendario de redes. Nada de esto publica por sí mismo.

## Uso
```
node marketero/generar.mjs --todos                      # todos los briefs/*.json
node marketero/generar.mjs marketero/briefs/x.json      # uno (opcional: --out carpeta)
node marketero/programar.mjs                            # valida calendario.json
node marketero/programar.mjs --escribir                 # deja marketero/lote-listo.json
```
Requiere `tumbao-reservas/node_modules/playwright-core` y Chromium (`CHROME_PATH` para otra ruta). Reglas en `reglas.mjs`; skill en `.claude/skills/marketero/SKILL.md`.

## Estado
- Semana 28 dic–3 ene: piezas listas en `docs/img/campana/marketero-*` (estado + post de «Cierra diciembre bailando», «Año nuevo, ritmo nuevo», «Vuelven las clases el 6 de enero»).
- `calendario.json`: 52 entradas, 4 semanas. Las que dicen `por-generar` o `guion:` faltan por producir (crear brief y correr el generador, o grabar el reel).

## Publicación (pendiente de aprobación de Damián)
Nada está conectado. Para publicar hay que:
1. **Instagram posts/reels**: conectar la cuenta de Instagram Business en Postiz (skill `postiz`) o en Meta Business, y cargar `lote-listo.json` como programación.
2. **Estados de WhatsApp**: la API de WhatsApp Cloud no publica estados; se suben a mano desde el celular de recepción (o con la app Business) a la hora del calendario.
3. **TikTok**: el MCP de Higgsfield tiene `tiktok_accounts`, `tiktok_connect` y `tiktok_prepare_publish`. No usarlos hasta que Damián apruebe; requieren conectar la cuenta.
4. **No** se usa Meta Ads ni créditos de Higgsfield en este flujo (pauta es rojo).

## Qué debe aprobar Damián
- El lote completo (`lote-listo.json`) y el copy de cada semana.
- Conectar cuentas (Instagram/Postiz/TikTok) y autorizar la publicación automática.
- Cualquier oferta o precio nuevo; hoy solo valen $12.000 (22–24 dic 2026) y $125.000 x 3 meses (hasta 31 dic 2026), que además dejan de mostrarse después.
- Reels: grabación o generación del video (Higgsfield cuesta créditos).
