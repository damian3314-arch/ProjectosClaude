-- 0291 · 31 dic (Damián): «desde el primero de enero llegamos con las tarifas nuevas… deja listo todo para el 2027».
-- La apertura automática del sábado (abrir_semana → generar_horario) creaba las clases a $15.000 fijos: en enero habrían quedado por debajo de la tarifa.
-- Ahora, si no se pide un precio, cada clase toma el de su fecha (precio_suelta_de). Además la primera semana (6 al 9 de enero) se abre el 1 de enero a las 12:03 am.
-- Revertir: volver a DEFAULT 15000 y a p_precio_cop en generar_horario; select cron.unschedule('tumbao-abrir-primera-semana-2027').
do $m$
declare d text; n text;
begin
  d := pg_get_functiondef('public.generar_horario(date,date,int,int,text,text)'::regprocedure);
  n := replace(d, 'p_precio_cop integer DEFAULT 15000', 'p_precio_cop integer DEFAULT NULL::integer');
  assert n <> d, 'defecto'; d := n;
  n := replace(d, '           p_precio_cop, p_lugar,', '           coalesce(p_precio_cop, precio_suelta_de(dias.dia)), p_lugar,');
  assert n <> d, 'precio'; execute n;
end $m$;

select cron.schedule('tumbao-abrir-primera-semana-2027', '3 5 1 1 *',
$c$select public.generar_horario(date '2027-01-06', date '2027-01-09'), public.recalcular_cupos() where (now() at time zone 'America/Bogota')::date = date '2027-01-01'$c$);
