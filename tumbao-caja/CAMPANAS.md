# Campañas masivas que sí funcionan (Timba) — plan del 22 dic 2026

Para Damián. Todo lo de abajo está construido y **apagado**: no se envió nada, no se programó nada, no se gastó nada.

## 1. Qué pasó con la campaña del 12 de diciembre

| Paso | Cifra |
|---|---|
| Enviados (`prima_tarifa_2026`, público `toda_la_base`) | 400 |
| Entregados | 349 |
| Leídos | 166 (47,6 % de los entregados) |
| Respondieron en 48 h | 6 |
| Compras atribuibles (pago ≤ 7 días después) | 1 (una mensualidad de $125.000) |
| Costo | ≈ $18.400 (400 × $46) → **$18.400 por venta** |
| Fallidos | 48: 26 por Meta «131049» (filtro de ecosistema), 12 «130472» (número en experimento), 10 «131026» |

Causas, con datos:

1. **Público equivocado.** `toda_la_base` se salta `wa_en_descanso` (el tope por persona). Resultado: 160 de las 170 personas que leyeron una campaña reciente ya habían recibido 2 mensajes de campaña en 30 días (`navidad_45_dias` el 27 nov y `prima_tarifa_2026` el 12 dic). Meta lo nota: la gente que ignora marketing deja de recibirlo (131049).
2. **Afiche, no conversación.** Imagen + 3 párrafos + precio. Solo 6 de 349 respondieron. El único mensaje que vendió barato fue el personal con una cuenta concreta (`tiquetera_semana`: $4.186 por venta).
3. **Cero medición.** No existía forma de ver «enviados → ventas». Ahora existe: `select * from campanas_resultado(60);`.
4. **Pendiente roto.** La campaña del 29 dic (`ultimos-dias-tarifa-2026`) usa el público `sin_plan`, que **no existe** en `campana_publico`: hoy da 0 candidatos (probado con `campanas_del_dia(false,'2026-12-29')`). Si se deja así, no envía a nadie. Mejor reemplazarla por las de abajo.
5. **Aviso:** el texto ya enviado de `prima_tarifa_2026` dice «pasa a $140.000» en enero. Es un valor de 2027 y rompe la regla de Timba. No se reutiliza; las plantillas nuevas no lo mencionan.

## 2. El diseño nuevo: pocos, calientes, uno por uno

**Reglas de toda campaña**
- Segmentos chicos con intención real (no «toda la base»).
- Mensaje corto, firmado por Timba, con **una sola salida**: un botón de respuesta rápida que abre la charla con Timba. Dentro de las 24 h la conversación es gratis; ahí se cierra la venta con el cobro automático o la tiquetera.
- Sin afiche (más barato de crear, se siente persona) y sin las palabras promo / descuento / gratis / regalo ni valores de 2027.
- **Tope por persona:** nada si recibió campaña o ventas en los últimos 7 días, y la 3.ª en 30 días es la última (después descansa). Nadie con baja, dueños, filtro 131049 de 60 días, chat de Timba activo, escribió en las últimas 48 h o ya está pagando.
- **Tope por campaña:** campo `max` en cada entrada del calendario (ya lo respeta `campanas_del_dia`).
- **Horario:** el envío corre a las 10:00 am hora de Bogotá (cron `15 15 * * 1-6`) con reintento hasta las 12:00; lunes a sábado, sin festivos. Hipótesis a medir: martes a jueves rinden más que lunes y sábado. Recomendado: no programar lunes.
- **UTILITY cuando es informativo** (≈ $3 en vez de ≈ $46): avisos de servicio a quien tiene plan. Una plantilla de ventas **no** debe disfrazarse de UTILITY: Meta la reclasifica y baja la calidad del número.

**Públicos** (función `campana_publico_caliente`, tamaño medido el 22 dic)

| Público | Quién | Hoy |
|---|---|---|
| `caliente_leyeron` | Leyó una campaña en los últimos 14 días y sigue sin plan | 112 |
| `caliente_ex_21_60` | Bailó con nosotros (2+ clases en 180 días) y su última clase fue hace 21–60 días; sin plan | 57 |
| `caliente_sueltas_3` | 3+ clases sueltas en 45 días, sin plan ni tiquetera vigente | 25 |

Son ≈ 194 mensajes posibles en vez de 400, y todos con una razón para escribirles. Costo máximo ≈ $8.900.

## 3. Las plantillas (en `src/index.js`, solo se crean en Meta; enviarlas es otra decisión)

| Plantilla | Categoría | Para | Texto |
|---|---|---|---|
| `timba_segunda_vuelta` | MARKETING | `caliente_leyeron` | «Hola {{1}} 💛 Soy Timba, de Tumbao. Te escribo cortico por si se te pasó mi mensaje. Hasta el 31 de diciembre tu mensualidad cuesta $125.000, y con el cobro automático (tarjeta) ese es tu valor los primeros 3 meses, con permanencia de 3 meses, y no tienes que acordarte de renovar. ¿Te cuento cómo funciona?» Botones: **Cuéntame cómo** · No quiero más mensajes |
| `timba_cuenta_tiquetera` | MARKETING | `caliente_sueltas_3` | «Hola {{1}} 💛 Soy Timba. Vi que en las últimas semanas bailaste {{2}} veces con nosotros… Hice la cuenta: con la tiquetera de 8 clases ($96.000) cada clase te sale en $12.000 en vez de $15.000, y la usas cuando quieras. ¿Te armo tu plan?» Botones: **Sí, arma mi plan** · No quiero más mensajes |
| `timba_vuelve_semanas` | MARKETING | `caliente_ex_21_60` | «Hola {{1}} 🧡 Soy Timba, de Tumbao. Hace como {{2}} semanas no te vemos por la pista y se te extraña. Si quieres volver sin compromiso, con una sola clase, aquí te esperamos. ¿Te cuento qué horarios hay?» Botones: **Sí, cuéntame** · No quiero más mensajes |
| `receso_fin_de_ano` | **UTILITY** | `con_plan` (tienen plan o tiquetera) | «Hola {{1}}, te informamos los días sin clase en Tumbao: 25, 26 y 31 de diciembre, y receso del 1 al 5 de enero. Regresamos a clases el miércoles 6 de enero. Si tienes dudas con tu plan o tus reservas, escríbenos al 301 783 3550.» Sin botones, sin oferta |

Cuando alguien toca el botón, contesta Timba (punto 10 del prompt del asistente): explica el cobro automático con permanencia y valor posterior, o la cuenta de la tiquetera, o pregunta el horario; un paso a la vez y con el enlace tumbaobaila.com/mensualidad.

## 4. Calendario propuesto (INERTE)

Guardado en `ajustes.campanas_calendario_propuesto` (ninguna función lo lee). Sin «respaldo» a propósito: si la plantilla nueva aún no está aprobada por Meta, no se envía nada (con respaldo se mandaría la plantilla vieja).

| Fecha | Campaña | Público | Tope |
|---|---|---|---|
| mié 23 dic | `receso_fin_de_ano` | `con_plan` | 400 (≈ $1.200) |
| mié 23 dic | `timba_segunda_vuelta` | `caliente_leyeron` | 120 (≈ $5.500) |
| mar 29 dic | `timba_cuenta_tiquetera` | `caliente_sueltas_3` | 40 (≈ $1.800) |
| jue 7 ene 2027 | `timba_vuelve_semanas` | `caliente_ex_21_60` | 80 (≈ $3.700) |

Para activarla: (1) Damián aprueba; (2) llamar a `/wa/plantillas` para crearlas en Meta y esperar la aprobación; (3) agregar los nombres a `ajustes.wa_plantillas_aprobadas`; (4) copiar las entradas al `campanas_calendario` y quitar la de `ultimos-dias-tarifa-2026` (público inexistente).

## 5. Cómo se mide el éxito

`select * from campanas_resultado(60);` (por plantilla; compra pagada ≤ 7 días después del último mensaje de campaña):

| Métrica | Hoy (prima 12 dic) | Meta |
|---|---|---|
| Costo por venta | $18.400 | **≤ $5.000** (hoy lo logra `tiquetera_semana`: $4.186) |
| Ventas / entregados | 0,29 % | **≥ 2 %** |
| Respondieron / entregados | 1,7 % | **≥ 8 %** |
| Leídos / entregados | 47,6 % | ≥ 60 % |
| Fallos 131049 | 6,5 % | **< 2 %** |
| Bajas por campaña | 2 | < 1 % de los enviados |

Regla de decisión: si una campaña de 40 envíos o más termina con costo por venta mayor de $12.000, no se repite ni el texto ni el público. Una mensualidad de $125.000 paga ≈ 2.700 mensajes de marketing: el costo del mensaje no es el problema; lo que hay que cuidar es la calidad del número (131049) y que cada envío tenga una razón.

## 6. Lo que Damián debe aprobar (rojo)

1. Enviar a clientes cualquiera de las campañas del punto 4 (incluye `receso_fin_de_ano`, aunque sea de servicio).
2. Crear las 4 plantillas nuevas en Meta (gratis) y marcarlas como aprobadas cuando Meta las apruebe.
3. El presupuesto: ≈ $12.200 en total para las 4 campañas (el tope actual de `campanas_presupuesto_cop` es $120.000).
4. Que el cobro automático se ofrezca a quien no ha comprado, con permanencia de 3 meses, solo hasta el 31 dic.
5. Reemplazar la campaña del 29 dic de `ultimos-dias-tarifa-2026` (hoy sin destinatarios) por las del calendario propuesto.
6. Encender el recordatorio de clase (`wa_recordatorio_clase`, hoy apagado; es de servicio y de utilidad ≈ $3) si quiere bajar las inasistencias.

## 7. Qué se construyó

- `src/index.js`: 4 plantillas nuevas (`timba_segunda_vuelta`, `timba_cuenta_tiquetera`, `timba_vuelve_semanas`, `receso_fin_de_ano`).
- `src/ventas.js` y `src/asistente.js`: sección **PERSONALIDAD DE TIMBA** con ejemplos buenos y malos y las barandas sin tocar; el asistente atiende los botones de estas campañas; la baranda ya deja pasar `tumbaobaila.com/reprogramar` (los prompts lo mandaban decir y la baranda lo bloqueaba).
- Migraciones `0250` (públicos calientes, `max` por campaña, `campanas_resultado`), `0251` (tope 3 en 30 días, chats viejos no bloquean), `0252` (calendario propuesto inerte), ya aplicadas en Supabase y copiadas en `tumbao-reservas/supabase/migrations/`.
- Prueba nueva: `tumbao-reservas/pruebas/timba-personalidad-campanas.test.mjs`.
