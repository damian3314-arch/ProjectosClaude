-- 0242 · Revisión nocturna de la caja (18 dic 2026, pedido por Damián). cierre_revisar() corre todos los días a las 9:30 pm Bogotá
-- (cron tumbao-cierre-revisado, 02:30 UTC). Avisa por nota_asistente SOLO si: la caja no se cerró, el cierre tiene diferencia,
-- hay transferencias anotadas sin enlazar o depósitos del banco sin dueño. Si todo cuadra o no hubo movimientos, no dice nada.
-- p_enviar=false solo simula. Aplicada en vivo en dos pasos (cierre_del_dia_revisado y su corrección con array_append); este archivo es la versión final.
-- (El cuerpo está en la base: select pg_get_functiondef('public.cierre_revisar'::regproc);)
select 1;
