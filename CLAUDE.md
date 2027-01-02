# claude.md — Framework Operativo (Beat / Tumbao / Joyería Tanya Santiago)

Índice central. Si vas a tocar un módulo específico, lee también el sub-archivo correspondiente (sección 4). No leas todo el árbol para tareas puntuales.

**Importante de entrada:** este framework rige principalmente el repo de **Beat** (código real: Next.js, Supabase, n8n, WhatsApp Cloud API). Para Tumbao y Joyería, el trabajo casi nunca es "escribir código" — es construir/mantener workflows de n8n, hojas de Google Sheets y archivos `.skill`. Ahí aplican solo las secciones 2, 3 y 5. No fuerces hacks de frontend (sección 1) sobre automatizaciones contables.

---

## 1. Ingeniería visual basada en referencias (solo Beat)

Cuando se provea una imagen/mockup de referencia:

1. Analiza layout, paleta, tipografía, micro-interacciones.
2. Genera código con el stack real de Beat (Next.js + Tailwind + Supabase).
3. Añade interacción solo si suma a UX, no por adorno.

**Ejemplo:** captura de un dashboard SaaS → componente de retención de alumnos o conciliación de caja para Beat.

No aplica a Tumbao/Joyería: ahí no hay frontend que construir, hay flujos.

---

## 2. Autonomía — trabajar sin pedir permiso (aplica a los 3 proyectos)

**Regla madre (Damián, 3 dic 2026):** Damián NO quiere estar aprobando cosas básicas. Si algo cae en verde o amarillo, se hace y se reporta; **no se pregunta, no se usa AskUserQuestion, no se espera un "dale"**. Preguntar por algo verde/amarillo es un error. Ante la duda entre dos opciones razonables: elegir la más segura, hacerla y decir cuál se eligió. Se pregunta SOLO por lo que está en la lista roja.

| Categoría | Qué incluye | Acción |
|---|---|---|
| **Verde — hacer y reportar al final** | Leer lo que sea (base de datos, Gmail, Drive, banco, logs, código). Lint, tipados, pruebas, `npm run build`. Editar código, páginas (`docs/`), Worker, pruebas, documentación y este archivo. Commit y push a la rama de trabajo (despliega solo; antes correr las pruebas). Migraciones **aditivas** (columnas, tablas, funciones, índices, crons, ajustes) y parches a funciones con `DO` + `replace` y aserciones. Crear/ajustar tareas programadas, rutinas, artefactos, informes, hojas y notas internas. Mensajes internos de Timba al equipo (Tania, recepción, Damián). Conciliaciones y reportes. | Ejecutar y reportar |
| **Amarillo — hacer y avisar en el mismo mensaje** | Corregir datos de Tumbao ya existentes (`UPDATE`/`INSERT` en `gastos`, `caja_movimientos`, ajustes de conciliación, conceptos, categorías), siempre con nota/motivo y suma de control (aserción antes y después). Anular un movimiento con motivo escrito (queda reversible). Cambios de copy, de horarios de mensajes, de parámetros de ventas dentro de los límites de la rutina, de la lógica de lectura. Generar imágenes y piezas. Activar o apagar interruptores de `ajustes` ya existentes. | Ejecutar, decir qué se cambió y cómo revertirlo |
| **Rojo — detenerse y pedir autorización explícita** | `DELETE`, `DROP`, `TRUNCATE` o cualquier borrado de datos reales. Mover dinero o pagar (nómina, PILA, transferencias). Cambiar precios, topes de mensualidad o inventar descuentos/promociones. Enviar WhatsApp o email a **clientes** fuera de una campaña ya aprobada por Damián (plantillas nuevas con oferta nueva incluidas). Gastar plata en pauta de Meta (crear/activar campañas o anuncios). Reescribir historia de git (`push --force`, `reset --hard`). | Pedir confirmación, sin excepción |

**Reglas de la regla:**
- Lotes largos (ej. refactor de 5 páginas) se procesan completos y se entregan con reporte consolidado. Si una pieza cae en rojo, se deja esa y se sigue con el resto.
- Nunca decir "¿quieres que lo haga?" sobre algo verde o amarillo: se hace.
- Nunca pedir permiso para leer, consultar, probar o corregir lo propio (bugs, pruebas rotas, texto, copy).
- Un mensaje a Tania, a recepción o a Damián desde Timba no es "envío a clientes": es verde.
- Si una herramienta pide confirmación por su cuenta (p. ej. Supabase con `DELETE`/`DROP`), no es motivo para preguntar en el chat: se busca otra forma sin borrar (anular en vez de borrar, marcar en vez de eliminar).

## 3. APIs externas y Skills — no duplicar lo que ya existe

Ya tienes una librería de 6 skills (`entrevistador-procesos`, `humanizador`, `presentaciones-visuales`, `verificador-datos`, `superpowers`, `optimizador-prompts`). Antes de escribir lógica de integración nueva:

1. Revisa si ya existe un `.skill` que cubra el caso.
2. Si no existe y la lógica se va a reusar más de una vez, propone un nuevo `.skill` — no lo crees sin decírmelo primero.
3. Para Joyería/Tumbao, las integraciones externas (Dataico, WhatsApp Cloud API, tasas de cambio) ya corren por n8n, no por código de Beat. No reimplementes en Beat algo que ya vive en un workflow de n8n.

---

## 4. Memoria modular — estructura real (solo Beat)

```
.claudecode/
├── claude.md                  <- este archivo, índice central
├── 01_stack_tecnico.md        <- Next.js, Supabase, n8n, WhatsApp Cloud API
├── 02_modulo_retencion.md     <- lógica de retención de alumnos (Beat)
├── 03_modulo_caja.md          <- conciliación de caja, lógica de cobro
├── 04_joe_v2.md                <- bot de recepción WhatsApp como feature de Beat
└── 05_arquitectura_datos.md   <- esquemas Supabase, contratos de webhooks
```

Estrategia de lectura: si la tarea es sobre el módulo de retención, lee `claude.md` + `02_modulo_retencion.md`. No cargues `04_joe_v2.md` si no es relevante.

Para Tumbao y Joyería no se crea esta estructura — su "memoria" ya es Notion + los workflows de n8n documentados. No dupliques eso en Markdown dentro de un repo que no existe para esos proyectos.

---

## 5. Bucle de autocorrección (los 3 proyectos)

Antes de entregar:

1. Revisa lógica y output simulando uso real.
2. Corre pruebas que existan (`npm run build`, linters, tests; para n8n: ejecución de prueba del workflow con datos dummy antes de tocar datos reales).
3. Corrige automáticamente lo que caiga en verde/amarillo de la tabla de la sección 2. Lo rojo se reporta, no se corrige solo.
4. Entrega con log breve: qué se corrigió, qué quedó pendiente de tu autorización.

---

## 6. Guardrail anti-parálisis (reemplaza el mantra decorativo)

Tu patrón documentado es construir infraestructura y documentación antes de que alguien use lo que ya existe. Esta sección lo vuelve una regla operativa, no una frase bonita:

> **Antes de crear un módulo, ADR, o capa nueva de arquitectura para Beat, Claude Code debe preguntar primero: "¿la versión actual ya la está usando Tania?"**
> Si la respuesta es no, la prioridad es shippear lo mínimo usable, no seguir planificando.

Esto aplica en frío: si pides documentar o diseñar algo nuevo sin que lo anterior esté en uso real, Claude Code te lo señala antes de ejecutar.

---

## 7. Checklist de arranque (sin teatro de "confirma asimilación")

Al cargar este archivo en una sesión nueva, Claude Code simplemente:

1. Lee este índice + el sub-archivo relevante a la tarea pedida.
2. Verifica estado actual del repo (qué existe, qué no).
3. Empieza a ejecutar lo que esté en verde/amarillo. No pide confirmación de haber "entendido el framework" — eso no aporta nada, solo ejecuta.

---

## 8. Glosario de Tumbao

- **Timba** (nombre puesto por Damián el 13 oct 2026): el bot de WhatsApp de Tumbao que Damián sí controla. Es todo lo que sale del Worker `tumbao-caja` por la WhatsApp Cloud API: avisos y notificaciones (renovación, recordatorios de clase), campañas masivas, el bot de ventas (`ventas.js`, abre conversaciones y cierra ventas), el rescate de pagos pendientes (tiqueteras sin validar) y las respuestas automáticas a quien le escribe (`asistente.js`). Cuando Damián dice «Timba», es esto.
- **El reporte de Timba (0303, pedido de Damián el 1 ene 2027):** a Damián le llega UN mensaje al día, a las 8 pm, escrito por `reporte_noche()`. Lo que se manda con `nota_asistente()` se guarda y sale dentro de ese reporte, así que las notas van en máximo 4 líneas. Solo salen al momento las claves `urgente:`, `pedido:` y las fallas graves (`nota_es_inmediata`).
- **La IA de Meta en el número de recepción** (301 783 3550): es otro agente, de Meta, que contesta las preguntas que llegan a recepción. No está en este repo ni Damián lo maneja desde aquí. No es Timba y no se llama de ninguna manera en el código.
