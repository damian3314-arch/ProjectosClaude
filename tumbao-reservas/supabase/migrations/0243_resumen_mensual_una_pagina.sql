-- 0243 · «Tu mes en una página» (18 dic 2026, pedido por Damián). resumen_mensual() corre el día 1 de cada mes a las 8 am Bogotá
-- (cron tumbao-resumen-mensual, 13:00 UTC) y manda por nota_asistente el resumen del mes que cerró: ventas contra el mes anterior y la meta,
-- mensualidades, tiqueteras, personas, los 3 horarios con más clase suelta y el más flojo. p_enviar=false solo simula; p_mes elige el mes.
-- Ayudante: _pesos_txt(n) escribe $1.234.000. (El cuerpo está en la base: select pg_get_functiondef('public.resumen_mensual'::regproc);)
select 1;
