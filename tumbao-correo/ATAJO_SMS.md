# Atajo del iPhone: el SMS del banco entra solo al sistema

El iPhone de recepción recibe el SMS cuando entra plata. Este atajo lo manda al sistema.
El SMS se une con la alerta del correo (mismo valor, ±15 min). Si el correo no llega en 8 minutos,
el SMS crea el depósito. Así lo que se transfiera por Bre-B, Nequi o Bancolombia queda en la lista
de depósitos sin necesidad de anotarlo a mano.

## Crear el atajo (app Atajos, iPhone)
1. Atajos > **Automatización** > **+** > **Mensaje**.
2. Remitente: el del banco (el que ves en los SMS de Bancolombia, p. ej. «85540» o «Bancolombia»).
   «Mensaje contiene»: déjalo vacío. Marca **Ejecutar inmediatamente** y desactiva «Notificar al ejecutar».
3. Acción **Obtener contenido de URL**:
   - URL: `https://tumbao-correo.<tu-subdominio>.workers.dev/sms`
   - Método: **POST**, Cuerpo de la solicitud: **JSON**
   - Campos: `token` (texto: el token que te entregó Claude), `texto` = **Entrada del atajo**, `recibido` = **Fecha actual** (formato ISO 8601).
4. Prueba: pídele a alguien un envío de $1.000 y mira que el SMS llegue (ver abajo).

## Cómo comprobar que funciona
- Cada mañana (9:25) el sistema avisa a Damián si entran correos del banco pero ningún SMS (atajo caído),
  o cuántos depósitos llegaron solo por SMS.
- Tabla `sms_banco_log`: estados `unido_correo` (todo bien), `esperando_correo`, `solo_sms`, `descartado` (no se pudo leer).

## Seguridad
El token se guarda solo como hash en `ajustes.sms_banco_token_hash`. Para cambiarlo, generar otro y actualizar el hash.
